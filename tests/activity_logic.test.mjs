// Run: node --test tests/
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import vm from "node:vm";

const src = readFileSync(new URL("../stow/quickshell/.config/quickshell/services/ActivityLogic.js", import.meta.url), "utf8")
    .replace(/^\.pragma library\s*$/m, "");
const ctx = {};
vm.createContext(ctx);
vm.runInContext(src, ctx);
const { createState, step } = ctx;

// drive a sequence of [t_ms, ctx, opts?] and collect segments
function run(events, opts) {
    let st = createState();
    const out = [];
    for (const [t, c, o] of events) {
        const r = step(st, t, c, Object.assign({}, opts, o));
        st = r.state;
        out.push(...r.segments.map(s => ({ ...s })));
    }
    return { st, out };
}
const on = (app) => ({ app, active: true });

test("one app at a time, switch closes previous", () => {
    const { out, st } = run([[0, on("kitty")], [10_000, on("kitty")], [20_000, on("firefox")], [50_000, on("firefox")]]);
    assert.deepEqual(out, [{ app: "kitty", start: 0, end: 20 }]);
    assert.equal(st.app, "firefox");
    assert.equal(st.since, 20_000);
});

test("no focused window credits nothing", () => {
    const { out } = run([[0, on("")], [30_000, on("")], [40_000, on("kitty")], [70_000, on("")]]);
    assert.deepEqual(out, [{ app: "kitty", start: 40, end: 70 }]);
});

test("idle backdates the end to last input", () => {
    const { out } = run([
        [0, on("code")],
        [30_000, on("code")],
        [180_000, { app: "code", active: false, idleSince: 60_000 }],
        [200_000, on("code")]
    ], { maxGapMs: 1e9 });
    assert.deepEqual(out, [{ app: "code", start: 0, end: 60 }]);
});

test("locked / paused credits nothing until active again", () => {
    const { out, st } = run([
        [0, on("kitty")],
        [5_000, { app: "kitty", active: false }],
        [65_000, { app: "kitty", active: false }],
        [70_000, on("kitty")]
    ]);
    assert.deepEqual(out, [{ app: "kitty", start: 0, end: 5 }]);
    assert.equal(st.since, 70_000);
});

test("suspend gap is not credited", () => {
    // heartbeat every 30 s, then the machine sleeps for an hour
    const { out } = run([[0, on("kitty")], [30_000, on("kitty")], [3_630_000, on("kitty")], [3_660_000, on("kitty", )]],
        { maxGapMs: 90_000 });
    assert.deepEqual(out, [{ app: "kitty", start: 0, end: 30 }]);
});

test("flush closes and reopens without losing time", () => {
    const { out, st } = run([[0, on("kitty")], [300_000, on("kitty"), { flush: true }], [400_000, on("vim")]],
        { maxGapMs: 1e9 });
    assert.deepEqual(out, [{ app: "kitty", start: 0, end: 300 }, { app: "kitty", start: 300, end: 400 }]);
    assert.equal(st.app, "vim");
});

test("idleSince outside the segment is ignored", () => {
    const { out } = run([[100_000, on("a")], [110_000, { app: "a", active: false, idleSince: 50_000 }]], { maxGapMs: 1e9 });
    assert.deepEqual(out, [{ app: "a", start: 100, end: 110 }]);
});
