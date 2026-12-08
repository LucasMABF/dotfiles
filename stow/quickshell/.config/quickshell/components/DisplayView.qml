import QtQuick
import QtQuick.Layouts
import "../theme"
import "../services"
import "../state"

// Display settings: arrangement preview (drag to reposition, snaps to edges) + per-output
// resolution / refresh / scale / orientation, applied as a timed trial with automatic revert.
// Only modes advertised by the output are offered; names come from Hyprland.
FocusScope {
    id: root

    readonly property bool active: visible
    readonly property real contentHeight: 430

    property string selName: ""
    property var draft: null
    property string notice: ""

    readonly property var outputs: DisplayService.outputs
    readonly property var sel: {
        for (let i = 0; i < outputs.length; i++) if (outputs[i].output === selName) return outputs[i];
        return null;
    }
    readonly property bool editable: !!sel && !sel.mirror
    readonly property var transforms: ["Normal", "90°", "180°", "270°", "Flipped", "Flipped 90°", "Flipped 180°", "Flipped 270°"]

    function parseMode(m) {
        const r = /^(\d+)x(\d+)@([\d.]+)$/.exec(m || "");
        return r ? { w: Number(r[1]), h: Number(r[2]), hz: Number(r[3]) } : null;
    }
    function resOf(m) { const p = parseMode(m); return p ? p.w + "x" + p.h : ""; }
    readonly property var resolutions: {
        if (!sel) return [];
        const seen = [];
        for (const m of sel.modes) { const r = resOf(m); if (seen.indexOf(r) < 0) seen.push(r); }
        return seen;
    }
    readonly property var rates: {
        if (!sel || !draft) return [];
        return sel.modes.filter(m => resOf(m) === resOf(draft.mode));
    }
    readonly property var scales: (sel && draft && sel.scales[resOf(draft.mode)]) ? sel.scales[resOf(draft.mode)] : [1]

    readonly property bool dirty: !!sel && !!draft && (draft.mode !== sel.mode || Math.abs(draft.scale - sel.scale) > 1e-4
        || draft.transform !== sel.transform || draft.position[0] !== sel.position[0]
        || draft.position[1] !== sel.position[1] || draft.enabled !== sel.enabled)

    function resetDraft() {
        if (!sel) { draft = null; return; }
        draft = { mode: sel.mode, scale: sel.scale, transform: sel.transform,
                  position: [sel.position[0], sel.position[1]], enabled: sel.enabled };
    }
    function setDraft(k, v) {
        const d = Object.assign({}, draft);
        d[k] = v;
        if (k === "mode") {
            // keep the scale valid for the new resolution
            const sc = sel.scales[resOf(v)] || [1];
            if (!sc.some(s => Math.abs(s - d.scale) < 1e-4))
                d.scale = sc.reduce((a, b) => Math.abs(b - d.scale) < Math.abs(a - d.scale) ? b : a, sc[0]);
        }
        draft = d;
    }
    function applyDraft() {
        if (!dirty || !editable || DisplayService.busy || DisplayService.trial) return;
        DisplayService.apply({ output: sel.output, mode: draft.mode, scale: draft.scale,
                               position: draft.position, transform: draft.transform, enabled: draft.enabled });
    }

    focus: active
    onActiveChanged: if (active) { notice = ""; DisplayService.refresh(); }

    onOutputsChanged: {
        // hotplug: the selected output vanished → fall back to the focused one
        if (selName && !sel) {
            notice = selName + " was disconnected";
            selName = "";
        }
        if (!selName && outputs.length > 0) {
            const f = outputs.find(o => o.focused && !o.mirror) || outputs.find(o => !o.mirror) || outputs[0];
            selName = f.output;
        }
    }
    // `sel` is a binding: react to it (handlers on its inputs can run before it re-evaluates)
    onSelChanged: if (!DisplayService.trial || !draft) resetDraft()

    Keys.onPressed: function(event) {
        if (DisplayService.trial) {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_K) { DisplayService.confirm(); event.accepted = true; }
            else if (event.key === Qt.Key_R || event.key === Qt.Key_Backspace) { DisplayService.revert(); event.accepted = true; }
            return;
        }
        if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && dirty) { applyDraft(); event.accepted = true; }
    }

    // ── generic cycling selector ──
    component Selector: Rectangle {
        id: selr
        property string label: ""
        property var options: []
        property var value
        property var display: function(v) { return String(v); }
        property bool enabledSel: true
        signal picked(var v)
        readonly property int idx: {
            for (let i = 0; i < options.length; i++)
                if (typeof value === "number" ? Math.abs(options[i] - value) < 1e-4 : options[i] === value) return i;
            return -1;
        }
        function step(d) {
            if (!enabledSel || options.length === 0) return;
            const i = Math.max(0, Math.min(options.length - 1, (idx < 0 ? 0 : idx + d)));
            if (i !== idx) picked(options[i]);
        }
        Layout.fillWidth: true
        implicitHeight: 46
        radius: ThemeService.radiusSmall
        color: activeFocus ? ThemeService.surfaceHover : ThemeService.surface
        border.width: activeFocus ? 1 : 0
        border.color: ThemeService.accent
        opacity: enabledSel ? 1 : 0.5
        activeFocusOnTab: enabledSel
        Keys.onLeftPressed: step(-1)
        Keys.onRightPressed: step(1)
        Accessible.role: Accessible.ComboBox
        Accessible.name: label
        Accessible.description: idx >= 0 ? display(options[idx]) : ""

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 6
            anchors.topMargin: 5
            anchors.bottomMargin: 5
            spacing: 0
            Text {
                text: selr.label
                font.family: ThemeService.uiFont
                font.pixelSize: 10
                color: ThemeService.textSecondary
            }
            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: selr.idx >= 0 ? selr.display(selr.options[selr.idx]) : (selr.value !== undefined ? selr.display(selr.value) : "—")
                    font.family: ThemeService.monoFont
                    font.pixelSize: ThemeService.fontSmall
                    color: ThemeService.text
                }
                Repeater {
                    model: [-1, 1]
                    delegate: Text {
                        required property int modelData
                        readonly property bool can: selr.enabledSel && (modelData < 0 ? selr.idx > 0 : selr.idx < selr.options.length - 1)
                        text: modelData < 0 ? Icons.chevronLeft : Icons.chevronRight
                        font.family: ThemeService.iconFont
                        font.pixelSize: 15
                        color: can ? ThemeService.text : Qt.rgba(ThemeService.textSecondary.r, ThemeService.textSecondary.g, ThemeService.textSecondary.b, 0.35)
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -5
                            cursorShape: parent.can ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: selr.step(modelData)
                        }
                    }
                }
            }
        }
    }

    component Btn: Rectangle {
        id: btn
        property string text: ""
        property bool primary: false
        property bool enabledBtn: true
        signal activated()
        implicitHeight: 32
        implicitWidth: bt.implicitWidth + 28
        radius: 16
        opacity: enabledBtn ? 1 : 0.45
        color: primary ? (bma.containsMouse ? ThemeService.accentSecondary : ThemeService.accent)
            : (bma.containsMouse ? ThemeService.surfaceHover : ThemeService.surface)
        border.width: activeFocus ? 2 : 0
        border.color: ThemeService.accentSecondary
        activeFocusOnTab: enabledBtn
        Keys.onReturnPressed: if (enabledBtn) activated()
        Keys.onSpacePressed: if (enabledBtn) activated()
        Accessible.role: Accessible.Button
        Accessible.name: text
        Text {
            id: bt
            anchors.centerIn: parent
            text: btn.text
            font.family: ThemeService.uiFont
            font.pixelSize: ThemeService.fontSmall
            font.weight: Font.DemiBold
            color: btn.primary ? ThemeService.accentText : ThemeService.text
        }
        MouseArea {
            id: bma
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: btn.enabledBtn ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: if (btn.enabledBtn) btn.activated()
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 12

        // ── arrangement preview ──
        Rectangle {
            id: stage
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 1
            radius: ThemeService.radiusMedium
            color: ThemeService.cardBg
            border.width: 1
            border.color: ThemeService.subtleBorder
            clip: true

            // logical rectangles (draft applied to the selected output)
            readonly property var rects: {
                const out = [];
                for (const o of root.outputs) {
                    if (o.mirror || !o.enabled) continue;
                    const isSel = o.output === root.selName && root.draft;
                    const mode = root.parseMode(isSel ? root.draft.mode : o.mode) || { w: o.width, h: o.height };
                    const sc = isSel ? root.draft.scale : o.scale;
                    const tr = isSel ? root.draft.transform : o.transform;
                    let w = Math.round(mode.w / sc), h = Math.round(mode.h / sc);
                    if (tr % 2 === 1) { const t = w; w = h; h = t; }
                    const pos = isSel ? root.draft.position : o.position;
                    out.push({ name: o.output, x: pos[0], y: pos[1], w: w, h: h });
                }
                return out;
            }
            readonly property var bounds: {
                if (rects.length === 0) return { x: 0, y: 0, w: 1, h: 1 };
                let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
                for (const r of rects) { x0 = Math.min(x0, r.x); y0 = Math.min(y0, r.y); x1 = Math.max(x1, r.x + r.w); y1 = Math.max(y1, r.y + r.h); }
                return { x: x0, y: y0, w: x1 - x0, h: y1 - y0 };
            }
            readonly property real k: Math.min((width - 60) / Math.max(1, bounds.w * 1.4), (height - 60) / Math.max(1, bounds.h * 1.4))
            readonly property real ox: (width - bounds.w * k) / 2 - bounds.x * k
            readonly property real oy: (height - bounds.h * k) / 2 - bounds.y * k

            // snap a dragged rect to the closest edge-adjacent placement of the others
            function snap(name, x, y, w, h) {
                const others = rects.filter(r => r.name !== name);
                if (others.length === 0) return [0, 0];
                let best = null, bestD = Infinity;
                for (const o of others) {
                    const cands = [
                        [o.x + o.w, o.y], [o.x - w, o.y],                    // right / left, top-aligned
                        [o.x + o.w, o.y + o.h - h], [o.x - w, o.y + o.h - h], // bottom-aligned
                        [o.x, o.y - h], [o.x, o.y + o.h],                    // above / below, left-aligned
                        [o.x + o.w - w, o.y - h], [o.x + o.w - w, o.y + o.h] // right-aligned
                    ];
                    for (const c of cands) {
                        const d = Math.hypot(c[0] - x, c[1] - y);
                        if (d < bestD) { bestD = d; best = c; }
                    }
                }
                return [Math.round(best[0]), Math.round(best[1])];
            }

            Repeater {
                model: stage.rects
                delegate: Rectangle {
                    id: mon
                    required property var modelData
                    readonly property bool isSel: modelData.name === root.selName
                    readonly property bool draggable: isSel && root.editable && stage.rects.length > 1 && !DisplayService.trial
                    x: stage.ox + modelData.x * stage.k
                    y: stage.oy + modelData.y * stage.k
                    width: modelData.w * stage.k
                    height: modelData.h * stage.k
                    radius: 6
                    color: isSel ? ThemeService.accentMuted : ThemeService.surface
                    border.width: isSel ? 2 : 1
                    border.color: isSel ? ThemeService.accent : ThemeService.subtleBorder
                    Behavior on x { enabled: !monDrag.active && !ThemeService.reducedMotion; NumberAnimation { duration: ThemeService.animMed; easing.type: Easing.OutCubic } }
                    Behavior on y { enabled: !monDrag.active && !ThemeService.reducedMotion; NumberAnimation { duration: ThemeService.animMed; easing.type: Easing.OutCubic } }
                    Behavior on width { enabled: !ThemeService.reducedMotion; NumberAnimation { duration: ThemeService.animMed } }
                    Behavior on height { enabled: !ThemeService.reducedMotion; NumberAnimation { duration: ThemeService.animMed } }

                    Column {
                        anchors.centerIn: parent
                        spacing: 2
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Icons.monitor
                            font.family: ThemeService.iconFont
                            font.pixelSize: 18
                            color: mon.isSel ? ThemeService.accent : ThemeService.textSecondary
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: mon.modelData.name
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontSmall
                            font.weight: Font.DemiBold
                            color: ThemeService.text
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: mon.modelData.w + "×" + mon.modelData.h + " @ " + mon.modelData.x + "," + mon.modelData.y
                            font.family: ThemeService.monoFont
                            font.pixelSize: 9
                            color: ThemeService.textSecondary
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: mon.draggable ? Qt.SizeAllCursor : Qt.PointingHandCursor
                        onClicked: if (!DisplayService.trial) root.selName = mon.modelData.name
                    }
                    DragHandler {
                        id: monDrag
                        enabled: mon.draggable
                        onActiveChanged: if (!active) {
                            const lx = (mon.x - stage.ox) / stage.k, ly = (mon.y - stage.oy) / stage.k;
                            root.setDraft("position", stage.snap(mon.modelData.name, lx, ly, mon.modelData.w, mon.modelData.h));
                        }
                    }
                }
            }

            // mirrors / disabled outputs listed under the map
            Column {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.margins: 12
                spacing: 2
                Repeater {
                    model: root.outputs.filter(o => o.mirror || !o.enabled)
                    delegate: Text {
                        required property var modelData
                        text: modelData.output + (modelData.mirror ? " · mirrors " + (modelData.mirrorOf || "another output") : " · disabled")
                        font.family: ThemeService.uiFont
                        font.pixelSize: ThemeService.fontTiny
                        color: ThemeService.textSecondary
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.selName = modelData.output }
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: root.outputs.length === 0
                text: DisplayService.error || "Reading displays…"
                font.family: ThemeService.uiFont
                font.pixelSize: ThemeService.fontSmall
                color: ThemeService.textSecondary
            }
        }

        // ── settings column ──
        Rectangle {
            Layout.preferredWidth: 270
            Layout.fillHeight: true
            radius: ThemeService.radiusMedium
            color: ThemeService.cardBg
            border.width: 1
            border.color: ThemeService.subtleBorder

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 7

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: Icons.monitor
                        font.family: ThemeService.iconFont
                        font.pixelSize: 18
                        color: ThemeService.accent
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: root.sel ? root.sel.output : "—"
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontMedium
                            font.weight: Font.Bold
                            color: ThemeService.text
                        }
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: root.sel ? (root.sel.description || (root.sel.make + " " + root.sel.model))
                                + (root.sel.physicalWidth > 0 ? " · " + Math.round(Math.hypot(root.sel.physicalWidth, root.sel.physicalHeight) / 25.4) + "\"" : "") : ""
                            font.family: ThemeService.uiFont
                            font.pixelSize: 10
                            color: ThemeService.textSecondary
                        }
                    }
                }

                Text {
                    visible: root.notice.length > 0
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: root.notice
                    font.family: ThemeService.uiFont
                    font.pixelSize: ThemeService.fontTiny
                    color: ThemeService.warning
                }
                Text {
                    visible: !!root.sel && root.sel.mirror
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: "This output mirrors " + (root.sel && root.sel.mirrorOf ? root.sel.mirrorOf : "another output")
                        + " (configured in hyprland.lua) and is read-only here."
                    font.family: ThemeService.uiFont
                    font.pixelSize: ThemeService.fontTiny
                    color: ThemeService.textSecondary
                }

                Selector {
                    label: "Resolution"
                    enabledSel: root.editable && !DisplayService.trial
                    options: root.resolutions
                    value: root.draft ? root.resOf(root.draft.mode) : ""
                    display: function(v) { return String(v).replace("x", " × "); }
                    onPicked: function(v) {
                        // best refresh for that resolution
                        const ms = root.sel.modes.filter(m => root.resOf(m) === v);
                        ms.sort((a, b) => root.parseMode(b).hz - root.parseMode(a).hz);
                        root.setDraft("mode", ms[0]);
                    }
                }
                Selector {
                    label: "Refresh rate"
                    enabledSel: root.editable && !DisplayService.trial && root.rates.length > 1
                    options: root.rates
                    value: root.draft ? root.draft.mode : ""
                    display: function(v) { const p = root.parseMode(v); return p ? p.hz.toFixed(2) + " Hz" : "—"; }
                    onPicked: function(v) { root.setDraft("mode", v); }
                }
                Selector {
                    label: "Scale"
                    enabledSel: root.editable && !DisplayService.trial
                    options: root.scales
                    value: root.draft ? root.draft.scale : 1
                    display: function(v) {
                        const p = root.draft ? root.parseMode(root.draft.mode) : null;
                        const pct = Math.round(Number(v) * 100) + "%";
                        return p ? pct + "  (" + Math.round(p.w / v) + "×" + Math.round(p.h / v) + ")" : pct;
                    }
                    onPicked: function(v) { root.setDraft("scale", v); }
                }
                Selector {
                    label: "Orientation"
                    enabledSel: root.editable && !DisplayService.trial
                    options: [0, 1, 2, 3, 4, 5, 6, 7]
                    value: root.draft ? root.draft.transform : 0
                    display: function(v) { return root.transforms[v]; }
                    onPicked: function(v) { root.setDraft("transform", v); }
                }

                Item { Layout.fillHeight: true }

                Text {
                    visible: DisplayService.error.length > 0
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: DisplayService.error
                    font.family: ThemeService.uiFont
                    font.pixelSize: ThemeService.fontTiny
                    color: ThemeService.error
                }

                // trial confirmation
                Rectangle {
                    visible: !!DisplayService.trial
                    Layout.fillWidth: true
                    implicitHeight: trialCol.implicitHeight + 20
                    radius: ThemeService.radiusSmall
                    color: Qt.rgba(ThemeService.warning.r, ThemeService.warning.g, ThemeService.warning.b, 0.14)
                    border.width: 1
                    border.color: ThemeService.warning
                    ColumnLayout {
                        id: trialCol
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8
                        Text {
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            text: "Keep these display settings? Reverting in " + DisplayService.secondsLeft + " s"
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontSmall
                            color: ThemeService.text
                        }
                        RowLayout {
                            spacing: 8
                            Btn { text: "Keep"; primary: true; onActivated: DisplayService.confirm() }
                            Btn { text: "Revert"; onActivated: DisplayService.revert() }
                        }
                    }
                }

                RowLayout {
                    visible: !DisplayService.trial
                    Layout.fillWidth: true
                    spacing: 8
                    Btn {
                        text: "Apply"
                        primary: true
                        enabledBtn: root.dirty && root.editable && !DisplayService.busy
                        onActivated: root.applyDraft()
                    }
                    Btn {
                        text: "Reset"
                        enabledBtn: root.dirty
                        onActivated: root.resetDraft()
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        visible: !!root.sel && DisplayService.persisted.indexOf(root.sel.output) >= 0
                        text: Icons.save
                        font.family: ThemeService.iconFont
                        font.pixelSize: 13
                        color: ThemeService.textSecondary
                    }
                }
            }
        }
    }
}
