# Run: python3 -m unittest discover -s tests -p 'test_*.py'
import importlib.machinery
import importlib.util
import unittest
from pathlib import Path

_P = Path(__file__).resolve().parent.parent / "scripts" / "dynamite-weather"
_L = importlib.machinery.SourceFileLoader("dynamite_weather", str(_P))
W = importlib.util.module_from_spec(importlib.util.spec_from_loader(_L.name, _L))
_L.exec_module(W)


class ParseLocation(unittest.TestCase):
    def test_empty(self):
        self.assertIsNone(W.parse_location(""))
        self.assertIsNone(W.parse_location("   "))

    def test_coords(self):
        r = W.parse_location("-23.55, -46.63")
        self.assertEqual((r["latitude"], r["longitude"]), (-23.55, -46.63))

    def test_name(self):
        self.assertEqual(W.parse_location("São Paulo"), {"query": "São Paulo"})
        self.assertEqual(W.parse_location("Paris, FR"), {"query": "Paris, FR"})

    def test_out_of_range_is_name(self):
        self.assertIn("query", W.parse_location("200,10"))


class Geocode(unittest.TestCase):
    HITS = [
        {"name": "Lisboa", "country_code": "MZ", "admin1": "Sofala", "population": 0},
        {"name": "Lisboa", "country_code": "PT", "country": "Portugal", "admin1": "Lisbon", "population": 517802},
    ]

    def test_most_populous(self):
        self.assertEqual(W.pick_geocode_hit("Lisboa", self.HITS)["country_code"], "PT")

    def test_qualifier(self):
        self.assertEqual(W.pick_geocode_hit("Lisboa, MZ", self.HITS)["country_code"], "MZ")
        self.assertIsNone(W.pick_geocode_hit("Lisboa, BR", self.HITS))


class Freshness(unittest.TestCase):
    def test_fresh(self):
        c = {"configKey": "k", "fetchedAt": 1000}
        self.assertTrue(W.is_fresh(c, "k", 30, 1000 + 29 * 60))
        self.assertFalse(W.is_fresh(c, "k", 30, 1000 + 31 * 60))
        self.assertFalse(W.is_fresh(c, "other", 30, 1001))
        self.assertFalse(W.is_fresh(None, "k", 30, 1001))


class Normalize(unittest.TestCase):
    API = {
        "timezone": "America/Sao_Paulo",
        "current_units": {"temperature_2m": "°C", "wind_speed_10m": "km/h"},
        "current": {"time": "2026-12-08T18:45", "temperature_2m": 24.1, "apparent_temperature": 25.0,
                    "relative_humidity_2m": 70, "wind_speed_10m": 9.4, "wind_direction_10m": 120,
                    "weather_code": 2, "is_day": 1},
        "hourly": {"time": ["2026-12-08T17:00", "2026-12-08T18:00", "2026-12-08T19:00"],
                   "temperature_2m": [25, 24, 23], "weather_code": [1, 2, 3], "is_day": [1, 1, 0],
                   "precipitation_probability": [5, 10, 40]},
        "daily": {"time": ["2026-12-08"], "temperature_2m_max": [28], "temperature_2m_min": [19],
                  "weather_code": [61]},
    }

    def test_shape(self):
        d = W.normalize(self.API, {"name": "X", "latitude": 1, "longitude": 2}, "metric", 5)
        self.assertEqual(d["state"], "ok")
        self.assertEqual(d["current"]["temperature"], 24.1)
        # hourly starts at current hour; rain chance of "now" comes from that slot
        self.assertEqual(d["hourly"][0]["time"], "2026-12-08T18:00")
        self.assertEqual(len(d["hourly"]), 2)
        self.assertEqual(d["current"]["precipChance"], 10)
        # field missing upstream stays null, never invented
        self.assertIsNone(d["daily"][0]["precipChance"])
        self.assertEqual(d["units"]["temperature"], "°C")

    def test_stale(self):
        s = W.mark_stale({"state": "ok", "x": 1}, "timeout")
        self.assertEqual((s["state"], s["error"], s["x"]), ("stale", "timeout", 1))

    def test_units(self):
        self.assertEqual(W.unit_params("imperial")["temperature_unit"], "fahrenheit")
        self.assertEqual(W.unit_params("anything")["wind_speed_unit"], "kmh")


if __name__ == "__main__":
    unittest.main()
