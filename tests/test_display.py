# Run: python3 -m unittest discover -s tests -p 'test_*.py'
import importlib.machinery
import importlib.util
import unittest
from pathlib import Path

_P = Path(__file__).resolve().parent.parent / "scripts" / "dynamite-display"
_L = importlib.machinery.SourceFileLoader("dynamite_display", str(_P))
D = importlib.util.module_from_spec(importlib.util.spec_from_loader(_L.name, _L))
_L.exec_module(D)

EDP = {"id": 0, "name": "eDP-1", "width": 3200, "height": 1800, "refreshRate": 59.982, "scale": 2.0,
       "x": 0, "y": 0, "transform": 0, "disabled": False, "mirrorOf": "none",
       "availableModes": ["3200x1800@59.98Hz", "3200x1800@47.98Hz", "1920x1080@60.00Hz"]}
HDMI = {"id": 1, "name": "HDMI-A-1", "width": 1920, "height": 1080, "refreshRate": 60.0, "scale": 1.0,
        "x": 1600, "y": 0, "transform": 0, "disabled": False, "mirrorOf": "none",
        "availableModes": ["1920x1080@60.00Hz", "1280x720@60.00Hz"]}
MIRROR = {"id": 2, "name": "macintosh", "width": 1920, "height": 1080, "refreshRate": 60.0, "scale": 1.0,
          "x": 0, "y": 0, "transform": 0, "disabled": False, "mirrorOf": "0",
          "availableModes": ["1920x1080@60.00Hz"]}


class Modes(unittest.TestCase):
    def test_parse(self):
        self.assertEqual(D.parse_mode("3200x1800@59.98Hz"), (3200, 1800, 59.98))
        self.assertIsNone(D.parse_mode("preferred"))
        self.assertIsNone(D.parse_mode("3200x1800"))

    def test_advertised_dedup(self):
        m = dict(EDP, availableModes=["1920x1080@60.00Hz", "1920x1080@60.00Hz", "bogus"])
        self.assertEqual(D.advertised_modes(m), ["1920x1080@60.00"])

    def test_valid_scales(self):
        s = D.valid_scales(3200, 1800)
        self.assertIn(2.0, s)
        self.assertIn(1.25, s)
        self.assertNotIn(1.75, s)          # 3200/1.75 is not an integer
        self.assertIn(1.0, D.valid_scales(1366, 768))


class Validate(unittest.TestCase):
    mons = [EDP, HDMI, MIRROR]

    def ok(self, req):
        e, err = D.validate(req, self.mons)
        self.assertIsNotNone(e, err)
        return e

    def bad(self, req, needle):
        e, err = D.validate(req, self.mons)
        self.assertIsNone(e)
        self.assertIn(needle, err)

    def test_accepts_advertised(self):
        e = self.ok({"output": "eDP-1", "mode": "1920x1080@60", "scale": 1.5, "position": [0, 0], "transform": 1})
        self.assertEqual(e["mode"], "1920x1080@60.00")

    def test_rejects_unadvertised_mode(self):
        self.bad({"output": "eDP-1", "mode": "2560x1440@60", "scale": 1}, "not advertised")

    def test_rejects_unknown_output_and_injection(self):
        self.bad({"output": "DP-9", "mode": "1920x1080@60"}, "not connected")
        self.bad({"output": 'eDP-1" }) os.execute("x', "mode": "1920x1080@60"}, "invalid output")

    def test_rejects_bad_scale_transform(self):
        self.bad({"output": "eDP-1", "mode": "3200x1800@59.98", "scale": 1.75}, "integer logical size")
        self.bad({"output": "eDP-1", "mode": "3200x1800@59.98", "scale": 2, "transform": 9}, "0..7")

    def test_mirror_is_read_only(self):
        self.bad({"output": "macintosh", "mode": "1920x1080@60"}, "mirrors")

    def test_cannot_disable_last_output(self):
        e, err = D.validate({"output": "eDP-1", "enabled": False}, [EDP, MIRROR])
        self.assertIsNone(e)
        self.assertIn("only active", err)
        self.assertEqual(self.ok({"output": "HDMI-A-1", "enabled": False}), {"output": "HDMI-A-1", "enabled": False})


class Lua(unittest.TestCase):
    def test_spec(self):
        e = {"output": "eDP-1", "mode": "3200x1800@59.98", "scale": 2.0, "position": [0, -10], "transform": 0, "enabled": True}
        self.assertEqual(D.lua_spec(e),
                         '{ output = "eDP-1", mode = "3200x1800@59.98", position = "0x-10", scale = 2, transform = 0 }')
        self.assertEqual(D.lua_spec({"output": "HDMI-A-1", "enabled": False}), '{ output = "HDMI-A-1", disabled = true }')
        self.assertIn("scale = 1.333333", D.lua_spec(dict(e, scale=1.333333)))

    def test_merge_and_render(self):
        a = {"output": "eDP-1", "mode": "3200x1800@59.98", "scale": 2, "position": [0, 0], "transform": 0, "enabled": True}
        b = dict(a, scale=1.6)
        merged = D.merge_overrides([a], b)
        self.assertEqual(merged, [b])
        lua = D.render_overrides_lua(merged)
        self.assertTrue(lua.strip().endswith("}"))
        self.assertEqual(lua.count("output ="), 1)


class Revert(unittest.TestCase):
    def test_should_revert(self):
        t = {"token": "abc", "deadline": 100.0, "confirmed": False}
        self.assertFalse(D.should_revert(t, "abc", 99.0))          # not yet
        self.assertTrue(D.should_revert(t, "abc", 100.0))          # deadline reached
        self.assertFalse(D.should_revert(t, "other", 200.0))       # superseded by a newer trial
        self.assertFalse(D.should_revert(dict(t, confirmed=True), "abc", 200.0))
        self.assertFalse(D.should_revert(None, "abc", 200.0))      # already confirmed / reverted

    def test_snapshot_roundtrip(self):
        snap = [D.current_entry(m) for m in (EDP, HDMI, MIRROR)]
        self.assertEqual(snap[0]["mode"], "3200x1800@59.98")
        self.assertTrue(snap[2]["mirror"])
        order = [e["output"] for e in D.revert_entries(snap, "eDP-1")]
        self.assertEqual(order, ["HDMI-A-1", "eDP-1"])            # mirror skipped, touched output last
        # restoring a snapshot entry must itself pass validation
        e, err = D.validate(snap[0], [EDP, HDMI])
        self.assertIsNotNone(e, err)


if __name__ == "__main__":
    unittest.main()
