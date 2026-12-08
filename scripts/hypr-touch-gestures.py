#!/usr/bin/env python3
"""hypr-touch-gestures.py — Zero-CPU evdev multi-touch & edge gesture daemon for ELAN Touchscreen.

Listens exclusively to the physical touchscreen digitizer (never touchpad/mouse) using blocking poll()
without grabbing the device, so normal taps, scrolling, browser pinch-zoom, and Hyprland's native 1:1
3-finger workspace swipe continue working seamlessly.

Supported Gestures:
  1. Top-Center Edge 1-finger pull down  -> Toggle Dynamic Island (`quickshell ipc call island toggle`)
  2. Top-Right Edge 1-finger pull down   -> Toggle Control Center (`quickshell ipc call island control`)
  3. Bottom Edge 1-finger short flick up -> Toggle floating App Dock (`quickshell ipc call dock toggle`)
  4. Bottom Edge 1-finger long pull up   -> Open Mission Control (`quickshell ipc call overview open`)
  5. 4-finger swipe up anywhere          -> Open Mission Control (`quickshell ipc call overview open`)
  6. 4-finger swipe down anywhere        -> Close Mission Control / toggle Scratchpad (`overview swipeDown`)
  7. 4/5-finger pinch-in anywhere        -> Open touch-friendly App Launcher (`island launcher`)
"""

from __future__ import annotations

import errno
import fcntl
import glob
import math
import os
import select
import struct
import subprocess
import sys
import time
from dataclasses import dataclass, field

EV_SYN = 0x00
EV_ABS = 0x03

SYN_REPORT = 0x00

ABS_MT_SLOT = 0x2F
ABS_MT_POSITION_X = 0x35
ABS_MT_POSITION_Y = 0x36
ABS_MT_TRACKING_ID = 0x39

EVENT_STRUCT = struct.Struct("llHHi")
QS_BIN = "/usr/bin/quickshell"


def eviocgname(length: int = 256) -> int:
    return 0x80000000 | ((length & 0x3FFF) << 16) | (ord("E") << 8) | 0x06


def eviocgabs(axis: int) -> int:
    return 0x80000000 | (24 << 16) | (ord("E") << 8) | (0x40 + axis)


def is_lid_closed() -> bool:
    try:
        with open("/proc/acpi/button/lid/LID0/state", "r", encoding="utf-8") as f:
            return "closed" in f.read().lower()
    except OSError:
        return False


def run_qs_ipc(*args: str) -> None:
    try:
        subprocess.Popen(
            [QS_BIN, "ipc", "call", *args],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
        )
    except OSError:
        pass


@dataclass
class SlotState:
    active: bool = False
    tracking_id: int = -1
    raw_x: int = 0
    raw_y: int = 0
    has_x: bool = False
    has_y: bool = False


@dataclass
class FingerTrack:
    start_x: float
    start_y: float
    curr_x: float
    curr_y: float
    down_time: float


@dataclass
class GestureRecognizer:
    min_x: int = 0
    max_x: int = 3360
    min_y: int = 0
    max_y: int = 1872
    dry_run: bool = False
    triggered_actions: list[str] = field(default_factory=list)

    slots: dict[int, SlotState] = field(default_factory=lambda: {i: SlotState() for i in range(12)})
    curr_slot: int = 0

    tracks: dict[int, FingerTrack] = field(default_factory=dict)
    session_start: float = 0.0
    peak_fingers: int = 0
    fired: bool = False
    last_fire_time: float = 0.0

    multi_anchor_centroid: tuple[float, float] | None = None
    multi_anchor_radius: float = 0.0
    multi_anchor_count: int = 0

    def norm_x(self, raw_x: int) -> float:
        span = max(1, self.max_x - self.min_x)
        return max(0.0, min(1.0, (raw_x - self.min_x) / span))

    def norm_y(self, raw_y: int) -> float:
        span = max(1, self.max_y - self.min_y)
        return max(0.0, min(1.0, (raw_y - self.min_y) / span))

    def emit_action(self, action_id: str, now: float) -> None:
        if self.fired:
            return
        if not self.dry_run and (now - self.last_fire_time) < 0.25:
            return
        self.fired = True
        self.last_fire_time = now
        self.triggered_actions.append(action_id)

        if self.dry_run:
            return

        if action_id == "island_toggle":
            run_qs_ipc("island", "toggle")
        elif action_id == "control_center":
            run_qs_ipc("island", "control")
        elif action_id == "dock_toggle":
            run_qs_ipc("dock", "toggle")
        elif action_id == "overview_open":
            run_qs_ipc("overview", "open")
        elif action_id == "overview_swipe_down":
            run_qs_ipc("overview", "swipeDown")
        elif action_id == "launcher_toggle":
            run_qs_ipc("island", "launcher")

    def process_event(self, ev_type: int, ev_code: int, ev_value: int, now: float) -> None:
        if ev_type == EV_ABS:
            if ev_code == ABS_MT_SLOT:
                if 0 <= ev_value < 12:
                    self.curr_slot = ev_value
            elif ev_code == ABS_MT_TRACKING_ID:
                st = self.slots[self.curr_slot]
                if ev_value < 0:
                    st.active = False
                    st.tracking_id = -1
                    st.has_x = False
                    st.has_y = False
                else:
                    st.active = True
                    st.tracking_id = ev_value
            elif ev_code == ABS_MT_POSITION_X:
                st = self.slots[self.curr_slot]
                st.raw_x = ev_value
                st.has_x = True
            elif ev_code == ABS_MT_POSITION_Y:
                st = self.slots[self.curr_slot]
                st.raw_y = ev_value
                st.has_y = True
        elif ev_type == EV_SYN and ev_code == SYN_REPORT:
            self.on_syn_report(now)

    def _compute_geometry(self, pts: list[tuple[float, float]]) -> tuple[tuple[float, float], float]:
        n = len(pts)
        cx = sum(p[0] for p in pts) / n
        cy = sum(p[1] for p in pts) / n
        # Aspect-corrected radius (~16:9 panel so X is ~1.78x wider physically than Y)
        radius = sum(math.hypot((p[0] - cx) * 1.78, p[1] - cy) for p in pts) / n
        return (cx, cy), radius

    def on_syn_report(self, now: float) -> None:
        if not self.dry_run and is_lid_closed():
            self.reset_session()
            return

        active_slots: list[int] = []
        for idx, st in self.slots.items():
            if st.active:
                active_slots.append(idx)
                nx = self.norm_x(st.raw_x)
                ny = self.norm_y(st.raw_y)
                if idx not in self.tracks:
                    if len(self.tracks) == 0 and self.peak_fingers == 0:
                        self.session_start = now
                        self.fired = False
                    self.tracks[idx] = FingerTrack(nx, ny, nx, ny, now)
                else:
                    tr = self.tracks[idx]
                    tr.curr_x = nx
                    tr.curr_y = ny

        curr_count = len(active_slots)
        if curr_count > self.peak_fingers:
            self.peak_fingers = curr_count

        # Evaluate 1-finger edge swipes that can fire mid-gesture
        if not self.fired and self.peak_fingers == 1 and curr_count == 1:
            tr = self.tracks[active_slots[0]]
            dx = tr.curr_x - tr.start_x
            dy = tr.curr_y - tr.start_y
            elapsed = now - self.session_start

            # Top bezel pull-down (starts in top 3.2% of panel)
            if tr.start_y <= 0.032 and elapsed <= 0.95:
                if dy >= 0.075 and dy > abs(dx) * 1.35:
                    if tr.start_x > 0.72:
                        self.emit_action("control_center", now)
                    elif 0.28 <= tr.start_x <= 0.72:
                        self.emit_action("island_toggle", now)

            # Bottom bezel long pull-up -> Mission Control (fires live once dragged >= 22% up)
            elif tr.start_y >= 0.962 and elapsed <= 1.2:
                up_dist = tr.start_y - tr.curr_y
                if up_dist >= 0.22 and up_dist > abs(dx) * 1.3:
                    self.emit_action("overview_open", now)

        # Evaluate 4+ finger vertical swipes & 4/5-finger pinch-in
        if not self.fired and curr_count >= 4:
            pts = [(self.tracks[i].curr_x, self.tracks[i].curr_y) for i in active_slots]
            centroid, radius = self._compute_geometry(pts)

            if self.multi_anchor_centroid is None or curr_count > self.multi_anchor_count:
                self.multi_anchor_centroid = centroid
                self.multi_anchor_radius = radius
                self.multi_anchor_count = curr_count
            else:
                cdx = centroid[0] - self.multi_anchor_centroid[0]
                cdy = centroid[1] - self.multi_anchor_centroid[1]

                # 1) 4/5-finger Pinch-In (fingers converge >= 38% toward center)
                if (
                    self.multi_anchor_radius >= 0.11
                    and radius <= self.multi_anchor_radius * 0.62
                    and math.hypot(cdx, cdy) < 0.11
                ):
                    self.emit_action("launcher_toggle", now)

                # 2) 4-finger Vertical Swipe Up / Down
                elif abs(cdy) >= 0.085 and abs(cdy) > abs(cdx) * 1.3:
                    if cdy < 0:
                        self.emit_action("overview_open", now)
                    else:
                        self.emit_action("overview_swipe_down", now)

        # When all fingers lift, check short bottom-edge flick up for floating App Dock
        if curr_count == 0 and self.peak_fingers > 0:
            if not self.fired and self.peak_fingers == 1 and len(self.tracks) == 1:
                tr = next(iter(self.tracks.values()))
                dx = tr.curr_x - tr.start_x
                up_dist = tr.start_y - tr.curr_y
                elapsed = now - self.session_start
                if (
                    tr.start_y >= 0.962
                    and 0.055 <= up_dist < 0.22
                    and up_dist > abs(dx) * 1.25
                    and elapsed <= 0.85
                ):
                    self.emit_action("dock_toggle", now)

            self.reset_session()

    def reset_session(self) -> None:
        self.tracks.clear()
        self.peak_fingers = 0
        self.fired = False
        self.multi_anchor_centroid = None
        self.multi_anchor_radius = 0.0
        self.multi_anchor_count = 0


def find_touchscreen_device() -> tuple[int, str, int, int, int, int] | None:
    for path in sorted(glob.glob("/dev/input/event*")):
        fd = -1
        try:
            fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK)
            nbuf = bytearray(256)
            nlen = fcntl.ioctl(fd, eviocgname(256), nbuf)
            name = bytes(nbuf[:nlen]).rstrip(b"\x00").decode("utf-8", "replace")
            if "touchscreen" not in name.lower() or "virtual" in name.lower():
                os.close(fd)
                continue

            xbuf = bytearray(24)
            ybuf = bytearray(24)
            fcntl.ioctl(fd, eviocgabs(ABS_MT_POSITION_X), xbuf)
            fcntl.ioctl(fd, eviocgabs(ABS_MT_POSITION_Y), ybuf)
            _, min_x, max_x, _, _, _ = struct.unpack("6i", xbuf)
            _, min_y, max_y, _, _, _ = struct.unpack("6i", ybuf)

            if max_x > min_x and max_y > min_y:
                return (fd, f"{path} ({name})", min_x, max_x, min_y, max_y)
            os.close(fd)
        except OSError:
            if fd >= 0:
                try:
                    os.close(fd)
                except OSError:
                    pass
    return None


def run_self_test() -> int:
    rec = GestureRecognizer(0, 1000, 0, 1000, dry_run=True)

    def frame(points: list[tuple[int, int, int]], t: float) -> None:
        active_ids = {s for s, _, _ in points}
        for s in range(6):
            if s not in active_ids and rec.slots[s].active:
                rec.process_event(EV_ABS, ABS_MT_SLOT, s, t)
                rec.process_event(EV_ABS, ABS_MT_TRACKING_ID, -1, t)
        for s, x, y in points:
            rec.process_event(EV_ABS, ABS_MT_SLOT, s, t)
            if not rec.slots[s].active:
                rec.process_event(EV_ABS, ABS_MT_TRACKING_ID, 100 + s, t)
            rec.process_event(EV_ABS, ABS_MT_POSITION_X, x, t)
            rec.process_event(EV_ABS, ABS_MT_POSITION_Y, y, t)
        rec.process_event(EV_SYN, SYN_REPORT, 0, t)

    # 1. Top-center pull down -> island_toggle
    frame([(0, 500, 10)], 1.0)
    frame([(0, 505, 110)], 1.15)
    frame([], 1.2)

    # 2. Top-right pull down -> control_center
    frame([(0, 880, 12)], 2.0)
    frame([(0, 875, 120)], 2.15)
    frame([], 2.2)

    # 3. Bottom short flick up -> dock_toggle
    frame([(0, 500, 985)], 3.0)
    frame([(0, 502, 880)], 3.15)
    frame([], 3.2)

    # 4. Bottom long pull up -> overview_open
    frame([(0, 500, 988)], 4.0)
    frame([(0, 500, 720)], 4.2)
    frame([], 4.25)

    # 5. 4-finger swipe up -> overview_open
    frame([(0, 300, 600), (1, 420, 600), (2, 540, 600), (3, 660, 600)], 5.0)
    frame([(0, 300, 480), (1, 420, 480), (2, 540, 480), (3, 660, 480)], 5.15)
    frame([], 5.2)

    # 6. 4-finger swipe down -> overview_swipe_down
    frame([(0, 300, 400), (1, 420, 400), (2, 540, 400), (3, 660, 400)], 6.0)
    frame([(0, 300, 530), (1, 420, 530), (2, 540, 530), (3, 660, 530)], 6.15)
    frame([], 6.2)

    # 7. 5-finger pinch-in -> launcher_toggle
    frame([(0, 200, 250), (1, 800, 250), (2, 200, 750), (3, 800, 750), (4, 500, 180)], 7.0)
    frame([(0, 450, 460), (1, 550, 460), (2, 450, 540), (3, 550, 540), (4, 500, 450)], 7.2)
    frame([], 7.25)

    expected = [
        "island_toggle",
        "control_center",
        "dock_toggle",
        "overview_open",
        "overview_open",
        "overview_swipe_down",
        "launcher_toggle",
    ]
    if rec.triggered_actions != expected:
        print(f"SELF_TEST_FAILED: got {rec.triggered_actions}, expected {expected}", file=sys.stderr)
        return 1
    print("SELF_TEST_OK:", ", ".join(rec.triggered_actions))
    return 0


def main() -> int:
    if "--self-test" in sys.argv:
        return run_self_test()

    ev_size = EVENT_STRUCT.size
    while True:
        found = find_touchscreen_device()
        if found is None:
            time.sleep(3.0)
            continue

        fd, desc, min_x, max_x, min_y, max_y = found
        print(f"[hypr-touch-gestures] Connected to {desc} (X:{min_x}..{max_x}, Y:{min_y}..{max_y})", flush=True)
        rec = GestureRecognizer(min_x=min_x, max_x=max_x, min_y=min_y, max_y=max_y)
        poller = select.poll()
        poller.register(fd, select.POLLIN | select.POLLERR | select.POLLHUP)

        try:
            while True:
                events = poller.poll()
                now = time.monotonic()
                disconnect = False
                for _, mask in events:
                    if mask & (select.POLLERR | select.POLLHUP):
                        disconnect = True
                        break
                    if mask & select.POLLIN:
                        while True:
                            try:
                                raw = os.read(fd, ev_size * 64)
                            except OSError as e:
                                if e.errno in (errno.EAGAIN, errno.EWOULDBLOCK):
                                    break
                                disconnect = True
                                break
                            if not raw:
                                disconnect = True
                                break
                            n_events = len(raw) // ev_size
                            for i in range(n_events):
                                _, _, ev_type, ev_code, ev_val = EVENT_STRUCT.unpack_from(raw, i * ev_size)
                                rec.process_event(ev_type, ev_code, ev_val, now)
                if disconnect:
                    break
        finally:
            try:
                os.close(fd)
            except OSError:
                pass
            time.sleep(1.0)


if __name__ == "__main__":
    raise SystemExit(main())
