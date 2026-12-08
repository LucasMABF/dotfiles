.pragma library

// Pure focus-time accounting for the activity collector (no Qt, unit-tested with node).
//
// The collector feeds `step()` with what is true *now*:
//   ctx = { app: "<app id or ''>", active: <tracking on && !idle && !locked>, idleSince: <ms|0> }
// and gets back closed segments {app, start, end} in epoch **seconds**.
//
// Rules
//  - exactly one app is credited at a time (the focused one)
//  - nothing is credited while inactive (paused, idle, locked) or with no focused window
//  - when going idle, the segment ends at `idleSince` (last input), not at detection time
//  - a gap between calls larger than `maxGapMs` (suspend, frozen shell) is never credited:
//    the open segment ends at the previous call
//  - `flush` closes the open segment at `now` and reopens it (batched writes without losing
//    the running app)

function createState() {
    return { app: "", since: 0, last: 0 };
}

function step(st, now, ctx, opts) {
    const o = opts || {};
    const maxGap = o.maxGapMs !== undefined ? o.maxGapMs : 90000;
    const segs = [];
    const s = { app: st.app, since: st.since, last: st.last };

    const close = function(end) {
        if (s.app && end > s.since)
            segs.push({ app: s.app, start: s.since / 1000, end: end / 1000 });
        s.app = "";
        s.since = 0;
    };

    // 1. suspend / long stall since the last call: credit only up to the last call
    if (s.app && s.last && now - s.last > maxGap) close(s.last);

    const want = (ctx && ctx.active && ctx.app) ? String(ctx.app) : "";

    // 2. focus change / became inactive
    if (s.app && want !== s.app) {
        let end = now;
        if (ctx && !ctx.active && ctx.idleSince && ctx.idleSince > s.since && ctx.idleSince < now)
            end = ctx.idleSince;
        close(end);
    }

    // 3. periodic flush of a still-running segment
    if (s.app && o.flush) {
        close(now);
    }

    // 4. open
    if (want && !s.app) {
        s.app = want;
        s.since = now;
    }

    s.last = now;
    return { state: s, segments: segs };
}
