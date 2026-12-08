# Run: python3 -m unittest discover -s tests -p 'test_*.py'
import datetime as dt
import importlib.machinery
import importlib.util
import sqlite3
import unittest
from pathlib import Path
from zoneinfo import ZoneInfo

_P = Path(__file__).resolve().parent.parent / "scripts" / "dynamite-activity"
_L = importlib.machinery.SourceFileLoader("dynamite_activity", str(_P))
A = importlib.util.module_from_spec(importlib.util.spec_from_loader(_L.name, _L))
_L.exec_module(A)

UTC = dt.timezone.utc
SP = ZoneInfo("America/Sao_Paulo")
NY = ZoneInfo("America/New_York")


def ts(y, mo, d, h, mi=0, s=0, tz=UTC):
    return dt.datetime(y, mo, d, h, mi, s, tzinfo=tz).timestamp()


class SplitByHour(unittest.TestCase):
    def test_inside_one_hour(self):
        r = A.split_by_hour(ts(2026, 1, 1, 10, 5), ts(2026, 1, 1, 10, 35), UTC)
        self.assertEqual(r, [("2026-01-01", 10, 1800.0)])

    def test_crosses_hours(self):
        r = sorted(A.split_by_hour(ts(2026, 1, 1, 10, 50), ts(2026, 1, 1, 12, 10), UTC))
        self.assertEqual(r, [("2026-01-01", 10, 600.0), ("2026-01-01", 11, 3600.0), ("2026-01-01", 12, 600.0)])

    def test_day_rollover(self):
        r = sorted(A.split_by_hour(ts(2026, 1, 1, 23, 50), ts(2026, 1, 2, 0, 20), UTC))
        self.assertEqual(r, [("2026-01-01", 23, 600.0), ("2026-01-02", 0, 1200.0)])

    def test_local_timezone_labels(self):
        # 02:30 UTC is 23:30 of the previous day in São Paulo (UTC-3)
        r = A.split_by_hour(ts(2026, 3, 10, 2, 30), ts(2026, 3, 10, 2, 40), SP)
        self.assertEqual(r, [("2026-03-09", 23, 600.0)])

    def test_dst_spring_forward_keeps_seconds(self):
        # New York 2026-03-08: 02:00 local does not exist
        start = ts(2026, 3, 8, 1, 30, tz=NY)
        end = start + 3600
        r = A.split_by_hour(start, end, NY)
        self.assertAlmostEqual(sum(s for _, _, s in r), 3600.0)
        self.assertEqual({h for _, h, _ in r}, {1, 3})

    def test_dst_fall_back_keeps_seconds(self):
        # New York 2026-11-01: 01:00-02:00 happens twice
        start = ts(2026, 11, 1, 5, 0)      # 01:00 EDT
        end = start + 2 * 3600             # until 01:00 EST + 1h
        r = A.split_by_hour(start, end, NY)
        self.assertAlmostEqual(sum(s for _, _, s in r), 7200.0)
        self.assertEqual(dict(((d, h), s) for d, h, s in r)[("2026-11-01", 1)], 7200.0)

    def test_empty_or_reversed(self):
        self.assertEqual(A.split_by_hour(10, 10), [])
        self.assertEqual(A.split_by_hour(20, 10), [])


class Validation(unittest.TestCase):
    def test_segments(self):
        now = 1_000_000.0
        self.assertIsNone(A.valid_segment({"app": "", "start": 1, "end": 2}, now))
        self.assertIsNone(A.valid_segment({"app": "x", "start": 5, "end": 2}, now))
        self.assertIsNone(A.valid_segment({"app": "x", "start": 0, "end": A.MAX_SEGMENT_S + 1}, now))
        self.assertIsNone(A.valid_segment({"app": "x"}, now))
        self.assertEqual(A.valid_segment({"app": "kitty", "start": 1, "end": 2}, now), ("kitty", 1.0, 2.0))
        # future end gets clamped to now
        self.assertEqual(A.valid_segment({"app": "a", "start": now - 10, "end": now + 999}, now)[2], now)


class Storage(unittest.TestCase):
    def setUp(self):
        self.con = sqlite3.connect(":memory:")
        A.migrate(self.con)

    def test_schema_version(self):
        self.assertEqual(self.con.execute("PRAGMA user_version").fetchone()[0], A.SCHEMA_VERSION)
        A.migrate(self.con)  # idempotent
        self.assertEqual(self.con.execute("PRAGMA user_version").fetchone()[0], A.SCHEMA_VERSION)

    def test_newer_schema_refused(self):
        self.con.execute("PRAGMA user_version = 99")
        with self.assertRaises(RuntimeError):
            A.migrate(self.con)

    def test_record_accumulates_and_summarises(self):
        base = dt.datetime(2026, 12, 8, 10, 0).timestamp()   # local time
        now = base + 10 * 3600
        A.record(self.con, [
            {"app": "kitty", "start": base, "end": base + 600},
            {"app": "kitty", "start": base + 600, "end": base + 900},
            {"app": "firefox", "start": base + 3600, "end": base + 3600 + 1200},
            {"app": "", "start": base, "end": base + 50},
        ], now)
        s = A.summary(self.con, "2026-12-08")
        self.assertEqual(s["total"], 2100.0)
        self.assertEqual(s["apps"][0], {"app": "firefox", "seconds": 1200.0})
        self.assertEqual(s["hours"][10], 900.0)
        self.assertEqual(s["hours"][11], 1200.0)
        self.assertEqual(s["week"][-1], {"day": "2026-12-08", "seconds": 2100.0})
        self.assertEqual(s["appHours"]["kitty"][10], 900.0)
        self.assertEqual(s["appWeek"]["firefox"][-1], 1200.0)
        self.assertEqual(s["prevTotal"], 0.0)

    def test_no_titles_column(self):
        cols = [r[1] for r in self.con.execute("PRAGMA table_info(usage)")]
        self.assertEqual(cols, ["day", "hour", "app", "seconds"])


if __name__ == "__main__":
    unittest.main()
