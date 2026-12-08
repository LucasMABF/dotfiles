# Run: python3 -m unittest discover -s tests -p 'test_*.py'
import importlib.machinery
import importlib.util
import json
import os
import tempfile
import unittest
from pathlib import Path

_P = Path(__file__).resolve().parent.parent / "scripts" / "dynamite-ctl"
_L = importlib.machinery.SourceFileLoader("dynamite_ctl", str(_P))
C = importlib.util.module_from_spec(importlib.util.spec_from_loader(_L.name, _L))
_L.exec_module(C)


class ColorFamily(unittest.TestCase):
    def test_families(self):
        self.assertEqual(C.color_family(220, 30, 30), "red")
        self.assertEqual(C.color_family(240, 140, 20), "orange")
        self.assertEqual(C.color_family(230, 220, 40), "yellow")
        self.assertEqual(C.color_family(40, 200, 60), "green")
        self.assertEqual(C.color_family(30, 200, 210), "cyan")
        self.assertEqual(C.color_family(40, 80, 220), "blue")
        self.assertEqual(C.color_family(140, 50, 220), "purple")
        self.assertEqual(C.color_family(230, 60, 170), "pink")

    def test_neutrals(self):
        self.assertEqual(C.color_family(10, 12, 15), "dark")
        self.assertEqual(C.color_family(240, 240, 238), "light")
        self.assertEqual(C.color_family(128, 130, 132), "neutral")


class WallpaperListing(unittest.TestCase):
    def test_empty_or_missing_dir_does_not_break(self):
        with tempfile.TemporaryDirectory() as tmp:
            old = C.WALLPAPERS_DIR
            try:
                C.WALLPAPERS_DIR = Path(tmp) / "missing"
                self.assertEqual(C.list_wallpapers(), [])
                C.WALLPAPERS_DIR = Path(tmp)
                (Path(tmp) / "notes.txt").write_text("x")
                os.mkdir(Path(tmp) / "sub")
                self.assertEqual(C.list_wallpapers(), [])
                self.assertFalse(C.wallpaper_thumb("../etc/passwd")["ok"])
                self.assertFalse(C.wallpaper_thumb("nope.png")["ok"])
            finally:
                C.WALLPAPERS_DIR = old

    def test_slug(self):
        self.assertEqual(C.slug("  My Theme! 2 "), "my_theme_2")
        self.assertEqual(C.slug("///"), "")


if __name__ == "__main__":
    unittest.main()
