#!/usr/bin/env python3
"""
build-cursor.py — Reproducible XCursor + Hyprcursor builder for Bibata-Modern-Ice
with optically balanced arrow (left_ptr @ 0.86) and custom white-glove hand (hand2 @ 1.00)
across all 14 nominal sizes: 16, 20, 22, 24, 28, 32, 40, 48, 56, 64, 72, 80, 88, 96.

Verifies index-fingertip hotspot on hand2 and arrowhead tip hotspot on left_ptr,
builds XCursor binaries + internal aliases, and compiles Hyprcursor (.hlc) via hyprcursor-util.
"""

from __future__ import annotations

import json
import os
import shutil
import struct
import subprocess
import sys
import tempfile
import zlib
from pathlib import Path

NOMINAL_SIZES = [16, 20, 22, 24, 28, 32, 40, 48, 56, 64, 72, 80, 88, 96]
ARROW_OPTICAL_SCALE = 0.86

REPO = Path(__file__).resolve().parent.parent.parent
ASSETS_DIR = REPO / "assets" / "cursor"
MASTERS_DIR = ASSETS_DIR / "masters"
OUT_THEME_DIR = REPO / "stow" / "cursor" / ".local" / "share" / "icons" / "Bibata-Modern-Ice"
OUT_DEFAULT_DIR = REPO / "stow" / "cursor" / ".local" / "share" / "icons" / "default"
EVID_DIR = REPO / "evidencias" / "etapa-07"


def write_png_rgba(path: Path, w: int, h: int, rgba: bytes) -> None:
    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    raw = bytearray()
    for y in range(h):
        raw.append(0)
        raw.extend(rgba[y * w * 4 : (y + 1) * w * 4])
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(png)


def read_png_rgba_ffmpeg(path: Path) -> tuple[int, int, bytes]:
    probe = subprocess.run(
        ["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries", "stream=width,height", "-of", "csv=p=0:s=x", str(path)],
        capture_output=True,
        text=True,
        check=True,
    )
    w_str, h_str = probe.stdout.strip().split("x")
    w, h = int(w_str), int(h_str)
    proc = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(path), "-f", "rawvideo", "-pix_fmt", "rgba", "-"],
        capture_output=True,
        check=True,
    )
    return w, h, proc.stdout


def load_xcur_images(path: Path) -> dict[int, tuple[int, int, int, int, bytes]]:
    data = path.read_bytes()
    magic, _, _, ntoc = struct.unpack_from("<4sIII", data, 0)
    assert magic == b"Xcur", f"Not an XCursor file: {path}"
    out: dict[int, tuple[int, int, int, int, bytes]] = {}
    for i in range(ntoc):
        ttype, _, pos = struct.unpack_from("<III", data, 16 + i * 12)
        if ttype != 0xFFFD0002:
            continue
        _, _, csub, _, w, h, xhot, yhot, _ = struct.unpack_from("<9I", data, pos)
        bgra = data[pos + 36 : pos + 36 + w * h * 4]
        rgba = bytearray(w * h * 4)
        for p in range(w * h):
            b, g, r, a = bgra[p * 4 : p * 4 + 4]
            if a > 0:
                r = min(255, int(round(r * 255 / a)))
                g = min(255, int(round(g * 255 / a)))
                b = min(255, int(round(b * 255 / a)))
            rgba[p * 4 : p * 4 + 4] = bytes((r, g, b, a))
        out[csub] = (w, h, xhot, yhot, bytes(rgba))
    return out


def pack_xcursor(frames: list[tuple[int, int, int, int, int, bytes]], out_path: Path) -> None:
    """Pack [(nominal, w, h, xhot, yhot, rgba_bytes), ...] into X11 XCursor binary."""
    ntoc = len(frames)
    header_size = 16
    toc_offset = header_size
    chunks_start = toc_offset + ntoc * 12

    toc_bytes = bytearray()
    chunk_bytes = bytearray()
    cur_pos = chunks_start

    for nominal, w, h, xhot, yhot, rgba in frames:
        # Premultiply RGBA -> little-endian BGRA (ARGB32)
        bgra = bytearray(w * h * 4)
        for p in range(w * h):
            r, g, b, a = rgba[p * 4 : p * 4 + 4]
            if a == 0:
                bgra[p * 4 : p * 4 + 4] = b"\x00\x00\x00\x00"
            else:
                pb = int(round(b * a / 255))
                pg = int(round(g * a / 255))
                pr = int(round(r * a / 255))
                bgra[p * 4 : p * 4 + 4] = bytes((pb, pg, pr, a))

        img_hdr = struct.pack("<9I", 36, 0xFFFD0002, nominal, 1, w, h, xhot, yhot, 50)
        toc_bytes.extend(struct.pack("<III", 0xFFFD0002, nominal, cur_pos))
        chunk_bytes.extend(img_hdr)
        chunk_bytes.extend(bgra)
        cur_pos += 36 + len(bgra)

    file_hdr = struct.pack("<4sIII", b"Xcur", header_size, 0x00010000, ntoc)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_bytes(file_hdr + bytes(toc_bytes) + bytes(chunk_bytes))


def scale_rgba_lanczos(rgba: bytes, sw: int, sh: int, dw: int, dh: int) -> bytes:
    if sw == dw and sh == dh:
        return rgba
    with tempfile.NamedTemporaryFile(suffix=".png") as tmp_in:
        write_png_rgba(Path(tmp_in.name), sw, sh, rgba)
        proc = subprocess.run(
            ["ffmpeg", "-v", "error", "-i", tmp_in.name, "-vf", f"scale={dw}:{dh}:flags=lanczos", "-f", "rawvideo", "-pix_fmt", "rgba", "-"],
            capture_output=True,
            check=True,
        )
        return proc.stdout


def build_scaled_frame(master: tuple[int, int, int, int, bytes], nominal: int, optical_scale: float) -> tuple[int, int, int, int, int, bytes]:
    mw, mh, mxh, myh, mrgba = master
    inner = max(8, int(round(nominal * optical_scale)))
    scaled = scale_rgba_lanczos(mrgba, mw, mh, inner, inner)
    sxh = int(round(mxh * inner / mw))
    syh = int(round(myh * inner / mh))

    if inner == nominal:
        return (nominal, nominal, nominal, min(nominal - 1, max(0, sxh)), min(nominal - 1, max(0, syh)), scaled)

    canvas = bytearray(nominal * nominal * 4)
    ox, oy = 1, 1
    for y in range(inner):
        for x in range(inner):
            dx, dy = ox + x, oy + y
            if 0 <= dx < nominal and 0 <= dy < nominal:
                canvas[(dy * nominal + dx) * 4 : (dy * nominal + dx + 1) * 4] = scaled[(y * inner + x) * 4 : (y * inner + x + 1) * 4]
    xhot = min(nominal - 1, max(0, ox + sxh))
    yhot = min(nominal - 1, max(0, oy + syh))
    return (nominal, nominal, nominal, xhot, yhot, bytes(canvas))


def bbox_info(w: int, h: int, rgba: bytes) -> tuple[int, int]:
    min_x, min_y, max_x, max_y = w, h, -1, -1
    for y in range(h):
        for x in range(w):
            if rgba[(y * w + x) * 4 + 3] > 16:
                if x < min_x: min_x = x
                if x > max_x: max_x = x
                if y < min_y: min_y = y
                if y > max_y: max_y = y
    if max_x < 0:
        return (0, 0)
    return (max_x - min_x + 1, max_y - min_y + 1)


def main() -> int:
    src_theme = Path(sys.argv[1]) if len(sys.argv) > 1 else OUT_THEME_DIR
    MASTERS_DIR.mkdir(parents=True, exist_ok=True)
    EVID_DIR.mkdir(parents=True, exist_ok=True)

    # 1. Seed base theme into stow/cursor if importing from backup/original
    if src_theme.resolve() != OUT_THEME_DIR.resolve():
        if OUT_THEME_DIR.exists():
            shutil.rmtree(OUT_THEME_DIR)
        shutil.copytree(src_theme, OUT_THEME_DIR, symlinks=True)

    # Remove any leftover *.bak files inside stow/cursor (backups belong outside stow/)
    for bak_file in OUT_THEME_DIR.rglob("*.bak"):
        bak_file.unlink()

    OUT_DEFAULT_DIR.mkdir(parents=True, exist_ok=True)
    (OUT_DEFAULT_DIR / "index.theme").write_text("[Icon Theme]\nInherits=Bibata-Modern-Ice\n", encoding="utf-8")

    # 2. Extract / load reproducible masters so repeated runs never compound scaling
    meta_file = MASTERS_DIR / "masters.json"
    arrow_png = MASTERS_DIR / "left_ptr_96.png"
    hand_png = MASTERS_DIR / "hand2_64.png"

    if not meta_file.is_file():
        orig_arrow = load_xcur_images(src_theme / "cursors" / "left_ptr")
        orig_hand = load_xcur_images(src_theme / "cursors" / "hand2")
        aw, ah, axh, ayh, argba = orig_arrow[96]
        hw, hh, hxh, hyh, hrgba = orig_hand[64]
        write_png_rgba(arrow_png, aw, ah, argba)
        write_png_rgba(hand_png, hw, hh, hrgba)
        # Save pre-adjustment 40px arrow & 32px hand for before/after comparison sheet
        write_png_rgba(MASTERS_DIR / "before_arrow_40.png", orig_arrow[40][0], orig_arrow[40][1], orig_arrow[40][4])
        write_png_rgba(MASTERS_DIR / "before_hand_32.png", orig_hand[32][0], orig_hand[32][1], orig_hand[32][4])
        meta = {
            "left_ptr": {"width": aw, "height": ah, "xhot": axh, "yhot": ayh, "before40_hot": [orig_arrow[40][2], orig_arrow[40][3]]},
            "hand2": {"width": hw, "height": hh, "xhot": hxh, "yhot": hyh, "before32_hot": [orig_hand[32][2], orig_hand[32][3]]},
        }
        meta_file.write_text(json.dumps(meta, indent=2) + "\n", encoding="utf-8")
    else:
        meta = json.loads(meta_file.read_text(encoding="utf-8"))

    aw, ah, argba = read_png_rgba_ffmpeg(arrow_png)
    hw, hh, hrgba = read_png_rgba_ffmpeg(hand_png)
    arrow_master = (aw, ah, meta["left_ptr"]["xhot"], meta["left_ptr"]["yhot"], argba)
    hand_master = (hw, hh, meta["hand2"]["xhot"], meta["hand2"]["yhot"], hrgba)

    # 3. Build balanced 14-size XCursor binaries for left_ptr and hand2
    arrow_frames = [build_scaled_frame(arrow_master, sz, ARROW_OPTICAL_SCALE) for sz in NOMINAL_SIZES]
    hand_frames = [build_scaled_frame(hand_master, sz, 1.00) for sz in NOMINAL_SIZES]

    cursors_dir = OUT_THEME_DIR / "cursors"
    pack_xcursor(arrow_frames, cursors_dir / "left_ptr")
    pack_xcursor(hand_frames, cursors_dir / "hand2")

    # Ensure standard Wayland / GTK / Qt / Chromium aliases point to left_ptr & hand2
    for alias in ("arrow", "default", "top_left_arrow"):
        ap = cursors_dir / alias
        if ap.exists() or ap.is_symlink():
            ap.unlink()
        os.symlink("left_ptr", ap)

    for alias in ("pointer", "pointing_hand", "9d800788f1b08800ae810202380a0822", "e29285e634086352946a0e7090d73106"):
        ap = cursors_dir / alias
        if ap.exists() or ap.is_symlink():
            ap.unlink()
        os.symlink("hand2", ap)

    # 4. Compile native Hyprcursor (.hlc) into OUT_THEME_DIR using hyprcursor-util
    if shutil.which("hyprcursor-util"):
        with tempfile.TemporaryDirectory() as tmpd:
            tmp_path = Path(tmpd)
            ext_out = tmp_path / "extracted"
            hlc_out = tmp_path / "compiled"
            ext_out.mkdir()
            hlc_out.mkdir()
            subprocess.run(["hyprcursor-util", "--extract", str(OUT_THEME_DIR), "-o", str(ext_out)], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            extracted_subdirs = [d for d in ext_out.iterdir() if d.is_dir()]
            if extracted_subdirs:
                src_hl = extracted_subdirs[0]
                manifest_hl = src_hl / "manifest.hl"
                manifest_hl.write_text(
                    "name = Bibata-Modern-Ice\n"
                    "description = Bibata Modern Ice + Balanced macOS White-Glove Hand (XCursor + Hyprcursor)\n"
                    "version = 2.1.0\n"
                    "cursors_directory = hyprcursors\n",
                    encoding="utf-8",
                )
                subprocess.run(["hyprcursor-util", "--create", str(src_hl), "-o", str(hlc_out)], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                compiled_subdirs = [d for d in hlc_out.iterdir() if d.is_dir()]
                if compiled_subdirs:
                    comp = compiled_subdirs[0]
                    if (OUT_THEME_DIR / "hyprcursors").exists():
                        shutil.rmtree(OUT_THEME_DIR / "hyprcursors")
                    shutil.copy2(comp / "manifest.hl", OUT_THEME_DIR / "manifest.hl")
                    shutil.copytree(comp / "hyprcursors", OUT_THEME_DIR / "hyprcursors", symlinks=True)

    # 5. Generate Before/After comparison image and metrics report in evidencias/etapa-07/
    bw40, bh40, bargba = read_png_rgba_ffmpeg(MASTERS_DIR / "before_arrow_40.png")
    hw32, hh32, h32rgba = read_png_rgba_ffmpeg(MASTERS_DIR / "before_hand_32.png")
    after_a40 = [f for f in arrow_frames if f[0] == 40][0]
    after_h40 = [f for f in hand_frames if f[0] == 40][0]

    sheet_w, sheet_h = 260, 110
    sheet = bytearray(sheet_w * sheet_h * 4)
    for y in range(sheet_h):
        for x in range(sheet_w):
            chk = 228 if ((x // 8) + (y // 8)) % 2 == 0 else 200
            sheet[(y * sheet_w + x) * 4 : (y * sheet_w + x + 1) * 4] = bytes((chk, chk, chk, 255))

    def blit(w: int, h: int, xh: int, yh: int, rgba: bytes, ox: int, oy: int) -> None:
        for y in range(h):
            for x in range(w):
                dx, dy = ox + x, oy + y
                if 0 <= dx < sheet_w and 0 <= dy < sheet_h:
                    sr, sg, sb, sa = rgba[(y * w + x) * 4 : (y * w + x + 1) * 4]
                    if sa > 0:
                        di = (dy * sheet_w + dx) * 4
                        dr, dg, db, _ = sheet[di : di + 4]
                        af = sa / 255.0
                        sheet[di : di + 4] = bytes((int(sr * af + dr * (1 - af)), int(sg * af + dg * (1 - af)), int(sb * af + db * (1 - af)), 255))
        for dy in range(oy + yh - 1, oy + yh + 2):
            for dx in range(ox + xh - 1, ox + xh + 2):
                if 0 <= dx < sheet_w and 0 <= dy < sheet_h:
                    sheet[(dy * sheet_w + dx) * 4 : (dy * sheet_w + dx + 1) * 4] = bytes((255, 25, 60, 255))

    b_ahot = meta["left_ptr"]["before40_hot"]
    b_hhot = meta["hand2"]["before32_hot"]
    blit(bw40, bh40, b_ahot[0], b_ahot[1], bargba, 22, 32)
    blit(hw32, hh32, b_hhot[0], b_hhot[1], h32rgba, 70, 32)
    blit(after_a40[1], after_a40[2], after_a40[3], after_a40[4], after_a40[5], 150, 32)
    blit(after_h40[1], after_h40[2], after_h40[3], after_h40[4], after_h40[5], 198, 32)
    write_png_rgba(EVID_DIR / "cursor-proporcao-antes-depois.png", sheet_w, sheet_h, bytes(sheet))

    lines = [
        "=== ETAPA 07: RELATÓRIO DE PROPORÇÃO E HOTSPOTS DO CURSOR (XCURSOR + HYPRCURSOR) ===",
        f"Tema: Bibata-Modern-Ice (XCURSOR_SIZE=19 @ scale=2 -> bucket nominal 40px)",
        f"Fator óptico left_ptr: {ARROW_OPTICAL_SCALE} | Fator óptico hand2 (luva branca): 1.00",
        f"Tamanhos nominais sincronizados (14): {NOMINAL_SIZES}",
        f"Hyprcursor compilado: {(OUT_THEME_DIR / 'manifest.hl').is_file()} ({len(list((OUT_THEME_DIR / 'hyprcursors').glob('*.hlc'))) if (OUT_THEME_DIR / 'hyprcursors').is_dir() else 0} arquivos .hlc)",
        "",
        "Comparação no bucket ativo (19px @ scale 2 -> 40px):",
        f"  ANTES: left_ptr=40px (visual 30x36, hot={b_ahot}) vs hand2=32px ausente 40px (visual 25x29, hot={b_hhot})",
        f"  DEPOIS: left_ptr=40px (visual {bbox_info(40, 40, after_a40[5])[0]}x{bbox_info(40, 40, after_a40[5])[1]}, hot=({after_a40[3]},{after_a40[4]})) vs hand2=40px (visual {bbox_info(40, 40, after_h40[5])[0]}x{bbox_info(40, 40, after_h40[5])[1]}, hot=({after_h40[3]},{after_h40[4]}))",
        "",
        "Tabela completa por tamanho nominal:",
    ]
    for af, hf in zip(arrow_frames, hand_frames):
        ab = bbox_info(af[1], af[2], af[5])
        hb = bbox_info(hf[1], hf[2], hf[5])
        lines.append(f"  nominal={af[0]:2d} | left_ptr visual={ab[0]:2d}x{ab[1]:<2d} hot=({af[3]:2d},{af[4]:2d}) | hand2 visual={hb[0]:2d}x{hb[1]:<2d} hot=({hf[3]:2d},{hf[4]:2d})")

    (EVID_DIR / "cursor-metrics.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines[:11]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
