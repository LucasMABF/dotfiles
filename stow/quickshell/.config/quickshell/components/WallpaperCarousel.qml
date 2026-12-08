import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "../theme"
import "../state"
import "../services"

// Full-screen wallpaper carousel + theme selector (own implementation; the "fluid island"
// Reddit setup was only a behaviour reference). Wallpaper and theme are independent unless
// "link" is on (CatalogService.linkThemeWallpaper → dynamite-ctl linkThemeWallpaper).
Item {
    id: root
    anchors.fill: parent

    readonly property bool open: ShellState.wallpaperPickerOpen
    readonly property bool wallTab: ShellState.pickerTab !== "themes"
    property string query: ""
    property string family: "all"
    property string targetOutput: ""          // "" = every monitor
    property bool savePromptOpen: false

    opacity: open ? 1 : 0
    visible: opacity > 0.001                   // invisible → no animations, no delegates
    Behavior on opacity { NumberAnimation { duration: ThemeService.animMed; easing.type: Easing.OutCubic } }

    readonly property var familyColors: ({
        all: "transparent", dark: "#1b1d24", light: "#e8e8ea", neutral: "#8a8f99",
        red: "#d0485a", orange: "#e08a3c", yellow: "#e3c44f", green: "#5fb36a",
        cyan: "#4fc1c9", blue: "#4f7fd6", purple: "#9068d6", pink: "#d66bb0"
    })
    readonly property var familyOrder: ["all", "dark", "light", "neutral", "red", "orange", "yellow",
                                        "green", "cyan", "blue", "purple", "pink"]
    readonly property var presentFamilies: {
        const seen = { all: true };
        for (const w of CatalogService.wallpapers)
            for (const f of (w.families || [])) seen[f] = true;
        return familyOrder.filter(f => seen[f]);
    }

    readonly property var filteredWalls: {
        const q = query.trim().toLowerCase();
        return CatalogService.wallpapers.filter(w =>
            (q.length === 0 || String(w.label || w.name).toLowerCase().indexOf(q) !== -1
                            || String(w.name).toLowerCase().indexOf(q) !== -1)
            && (family === "all" || (w.families || []).indexOf(family) !== -1));
    }
    readonly property var filteredThemes: {
        const q = query.trim().toLowerCase();
        const list = [{ id: "__dynamic", name: "From wallpaper", subtitle: "Extract a palette from the current wallpaper", special: true }]
            .concat(CatalogService.themes);
        return list.filter(t => q.length === 0 || t.special
            || String(t.name).toLowerCase().indexOf(q) !== -1 || String(t.id).indexOf(q) !== -1);
    }
    readonly property var outputs: {
        const out = [];
        for (const s of Quickshell.screens) if (s && s.name && !s.name.startsWith("Placeholder")) out.push(s.name);
        return out;
    }

    function currentWallIndex() {
        const i = filteredWalls.findIndex(w => w.name === CatalogService.currentWallpaper);
        return i < 0 ? 0 : i;
    }
    function currentThemeIndex() {
        const id = ThemeService.themeId === "dynamic" ? "__dynamic" : ThemeService.themeId;
        const i = filteredThemes.findIndex(t => t.id === id);
        return i < 0 ? 0 : i;
    }
    function activeList() { return wallTab ? wallList : themeList; }
    function activate() {
        if (wallTab) {
            const w = filteredWalls[wallList.currentIndex];
            if (w) CatalogService.applyWallpaperTo(w.name, targetOutput);
        } else {
            const t = filteredThemes[themeList.currentIndex];
            if (!t) return;
            if (t.special) CatalogService.themeFromWallpaper(false);
            else CatalogService.applyTheme(t.id);
        }
    }

    onOpenChanged: {
        if (open) {
            query = ""; savePromptOpen = false;
            searchInput.forceActiveFocus();
            Qt.callLater(() => {
                wallList.positionViewAtIndex(currentWallIndex(), ListView.Center);
                wallList.currentIndex = currentWallIndex();
                themeList.currentIndex = currentThemeIndex();
                themeList.positionViewAtIndex(themeList.currentIndex, ListView.Center);
            });
        }
    }
    onFilteredWallsChanged: if (wallList.currentIndex >= filteredWalls.length) wallList.currentIndex = Math.max(0, filteredWalls.length - 1)

    // ── scrim ──
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.45)
        MouseArea { anchors.fill: parent; onClicked: ShellState.closeWallpaperPicker() }
    }

    // ── panel ──
    Rectangle {
        id: panel
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.open ? 48 : 12
        Behavior on anchors.bottomMargin { NumberAnimation { duration: ThemeService.animMed; easing.type: Easing.OutCubic } }
        width: Math.min(parent.width - 80, 1180)
        height: 404
        radius: ThemeService.radiusLarge
        color: Qt.rgba(ThemeService.surface.r, ThemeService.surface.g, ThemeService.surface.b, 0.94)
        border.width: 1
        border.color: ThemeService.subtleBorder
        MouseArea { anchors.fill: parent }     // swallow clicks so the scrim doesn't close

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            // header: tabs · search · link · close
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Repeater {
                    model: [{ id: "wallpapers", label: "Wallpapers", icon: Icons.wallpaper },
                            { id: "themes", label: "Themes", icon: Icons.palette }]
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool on: (modelData.id === "themes") !== root.wallTab
                        Layout.preferredHeight: 32
                        Layout.preferredWidth: tabRow.implicitWidth + 24
                        radius: 16
                        color: on ? ThemeService.accent : (tabMa.containsMouse ? ThemeService.surfaceHover : ThemeService.cardBg)
                        Behavior on color { ColorAnimation { duration: ThemeService.animFast } }
                        Row {
                            id: tabRow
                            anchors.centerIn: parent
                            spacing: 6
                            Text { text: modelData.icon; font.family: ThemeService.iconFont; font.pixelSize: 15
                                   color: parent.parent.on ? ThemeService.accentText : ThemeService.text }
                            Text { text: modelData.label; font.family: ThemeService.uiFont; font.pixelSize: ThemeService.fontBase
                                   font.weight: Font.DemiBold; color: parent.parent.on ? ThemeService.accentText : ThemeService.text }
                        }
                        MouseArea { id: tabMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: { ShellState.pickerTab = modelData.id; searchInput.forceActiveFocus(); } }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    radius: 16
                    color: ThemeService.cardBg
                    border.width: searchInput.activeFocus ? 1 : 0
                    border.color: ThemeService.accent
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 8
                        Text { text: Icons.search; font.family: ThemeService.iconFont; font.pixelSize: 14; color: ThemeService.textSecondary }
                        TextInput {
                            id: searchInput
                            Layout.fillWidth: true
                            text: root.query
                            onTextChanged: root.query = text
                            color: ThemeService.text
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontBase
                            clip: true
                            selectByMouse: true
                            Text {
                                visible: parent.text.length === 0
                                text: root.wallTab ? "Search wallpapers…" : "Search themes…"
                                color: ThemeService.textSecondary
                                font: parent.font
                            }
                            Keys.onPressed: function(event) {
                                const list = root.activeList();
                                if (event.key === Qt.Key_Escape) {
                                    if (root.savePromptOpen) root.savePromptOpen = false;
                                    else if (text.length > 0) text = "";
                                    else ShellState.closeWallpaperPicker();
                                } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down) {
                                    list.incrementCurrentIndex();
                                } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Up) {
                                    list.decrementCurrentIndex();
                                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                    root.activate();
                                } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                                    ShellState.pickerTab = root.wallTab ? "themes" : "wallpapers";
                                } else {
                                    return;
                                }
                                event.accepted = true;
                            }
                        }
                    }
                }

                // link theme ↔ wallpaper
                Rectangle {
                    Layout.preferredHeight: 32
                    Layout.preferredWidth: linkRow.implicitWidth + 24
                    radius: 16
                    readonly property bool on: CatalogService.linkThemeWallpaper
                    color: on ? ThemeService.accentMuted : (linkMa.containsMouse ? ThemeService.surfaceHover : ThemeService.cardBg)
                    border.width: on ? 1 : 0
                    border.color: ThemeService.accent
                    Row {
                        id: linkRow
                        anchors.centerIn: parent
                        spacing: 6
                        Text { text: parent.parent.on ? Icons.link : Icons.linkOff; font.family: ThemeService.iconFont; font.pixelSize: 15
                               color: parent.parent.on ? ThemeService.accent : ThemeService.textSecondary }
                        Text { text: parent.parent.on ? "Linked" : "Independent"; font.family: ThemeService.uiFont
                               font.pixelSize: ThemeService.fontSmall; color: ThemeService.text }
                    }
                    MouseArea { id: linkMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: CatalogService.setLinkThemeWallpaper(!CatalogService.linkThemeWallpaper) }
                }

                Rectangle {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    radius: 16
                    color: closeMa.containsMouse ? ThemeService.surfaceHover : ThemeService.cardBg
                    Text { anchors.centerIn: parent; text: Icons.close; font.family: ThemeService.iconFont; font.pixelSize: 15; color: ThemeService.text }
                    MouseArea { id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: ShellState.closeWallpaperPicker() }
                }
            }

            // sub-header: colour filters + monitor target (wallpapers) / actions (themes)
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 26
                spacing: 6
                visible: root.wallTab

                Repeater {
                    model: root.presentFamilies
                    delegate: Rectangle {
                        required property string modelData
                        readonly property bool on: root.family === modelData
                        Layout.preferredHeight: 24
                        Layout.preferredWidth: modelData === "all" ? allTxt.implicitWidth + 20 : 24
                        radius: 12
                        color: modelData === "all" ? (on ? ThemeService.accent : ThemeService.cardBg) : root.familyColors[modelData]
                        border.width: on ? 2 : 1
                        border.color: on ? ThemeService.accent : Qt.rgba(1, 1, 1, 0.18)
                        scale: famMa.containsMouse ? 1.12 : 1
                        Behavior on scale { NumberAnimation { duration: ThemeService.animFast } }
                        Text { id: allTxt; visible: modelData === "all"; anchors.centerIn: parent; text: "All"
                               font.family: ThemeService.uiFont; font.pixelSize: ThemeService.fontTiny
                               color: parent.on ? ThemeService.accentText : ThemeService.text }
                        MouseArea { id: famMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: root.family = (root.family === modelData && modelData !== "all") ? "all" : modelData }
                    }
                }
                Item { Layout.fillWidth: true }

                // target monitor (only with more than one output)
                Text {
                    visible: root.outputs.length > 1
                    text: Icons.monitors
                    font.family: ThemeService.iconFont; font.pixelSize: 15; color: ThemeService.textSecondary
                }
                Repeater {
                    model: root.outputs.length > 1 ? [""].concat(root.outputs) : []
                    delegate: Rectangle {
                        required property string modelData
                        readonly property bool on: root.targetOutput === modelData
                        Layout.preferredHeight: 24
                        Layout.preferredWidth: outTxt.implicitWidth + 18
                        radius: 12
                        color: on ? ThemeService.accent : ThemeService.cardBg
                        Text { id: outTxt; anchors.centerIn: parent; text: modelData === "" ? "All monitors" : modelData
                               font.family: ThemeService.uiFont; font.pixelSize: ThemeService.fontTiny
                               color: parent.on ? ThemeService.accentText : ThemeService.text }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.targetOutput = modelData }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 26
                spacing: 8
                visible: !root.wallTab

                Text {
                    text: "Active: " + ThemeService.themeName
                    font.family: ThemeService.uiFont; font.pixelSize: ThemeService.fontSmall; color: ThemeService.textSecondary
                }
                Item { Layout.fillWidth: true }
                Rectangle {
                    visible: root.savePromptOpen
                    Layout.preferredWidth: 220
                    Layout.preferredHeight: 26
                    radius: 13
                    color: ThemeService.cardBg
                    border.width: 1
                    border.color: ThemeService.accent
                    TextInput {
                        id: saveInput
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: TextInput.AlignVCenter
                        color: ThemeService.text
                        font.family: ThemeService.uiFont
                        font.pixelSize: ThemeService.fontSmall
                        maximumLength: 48
                        clip: true
                        Text { visible: parent.text.length === 0; anchors.verticalCenter: parent.verticalCenter
                               text: "Palette name…"; color: ThemeService.textSecondary; font: parent.font }
                        Keys.onReturnPressed: { if (text.trim().length) { CatalogService.saveCurrentTheme(text.trim()); root.savePromptOpen = false; searchInput.forceActiveFocus(); } }
                        Keys.onEscapePressed: { root.savePromptOpen = false; searchInput.forceActiveFocus(); }
                    }
                }
                Rectangle {
                    Layout.preferredHeight: 26
                    Layout.preferredWidth: saveRow.implicitWidth + 20
                    radius: 13
                    color: saveMa.containsMouse ? ThemeService.surfaceHover : ThemeService.cardBg
                    Row {
                        id: saveRow
                        anchors.centerIn: parent
                        spacing: 6
                        Text { text: Icons.save; font.family: ThemeService.iconFont; font.pixelSize: 14; color: ThemeService.text }
                        Text { text: "Save current palette"; font.family: ThemeService.uiFont; font.pixelSize: ThemeService.fontSmall; color: ThemeService.text }
                    }
                    MouseArea {
                        id: saveMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.savePromptOpen && saveInput.text.trim().length) {
                                CatalogService.saveCurrentTheme(saveInput.text.trim());
                                root.savePromptOpen = false;
                            } else {
                                root.savePromptOpen = true;
                                saveInput.text = ThemeService.themeId === "dynamic" ? ThemeService.themeName.replace(/^Dynamic \((.*)\)$/, "$1") : "";
                                saveInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }

            // ── carousels ──
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                ListView {
                    id: wallList
                    anchors.fill: parent
                    visible: root.wallTab && count > 0
                    orientation: ListView.Horizontal
                    spacing: 14
                    model: root.open ? root.filteredWalls : []
                    highlightRangeMode: ListView.StrictlyEnforceRange
                    preferredHighlightBegin: width / 2 - 170
                    preferredHighlightEnd: width / 2 + 170
                    highlightMoveDuration: ThemeService.animMed
                    cacheBuffer: 700
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Item {
                        id: wd
                        required property var modelData
                        required property int index
                        readonly property bool isSel: ListView.isCurrentItem
                        readonly property bool isCur: CatalogService.currentWallpaper === modelData.name
                        width: 340
                        height: wallList.height
                        Component.onCompleted: CatalogService.ensureThumb(modelData.name)

                        Rectangle {
                            id: card
                            anchors.centerIn: parent
                            width: parent.width
                            height: 220
                            scale: wd.isSel ? 1.0 : 0.84
                            opacity: wd.isSel ? 1.0 : 0.62
                            Behavior on scale { NumberAnimation { duration: ThemeService.animMed; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: ThemeService.animMed } }
                            radius: ThemeService.radiusMedium
                            color: ThemeService.cardBg
                            border.width: wd.isSel ? 2 : 1
                            border.color: wd.isSel ? ThemeService.accent : (wd.isCur ? ThemeService.success : ThemeService.subtleBorder)

                            ClippingRectangle {
                                anchors.fill: parent
                                anchors.margins: 4
                                radius: ThemeService.radiusMedium - 3
                                color: wd.modelData.color || ThemeService.surface
                                Image {
                                    anchors.fill: parent
                                    asynchronous: true
                                    cache: true
                                    fillMode: Image.PreserveAspectCrop
                                    sourceSize: Qt.size(480, 270)
                                    source: wd.modelData.thumb ? "file://" + encodeURI(wd.modelData.thumb) : ""
                                    opacity: status === Image.Ready ? 1 : 0
                                    Behavior on opacity { NumberAnimation { duration: ThemeService.animMed } }
                                }
                            }
                            Rectangle {
                                visible: wd.modelData.animated === true
                                anchors.top: parent.top; anchors.left: parent.left; anchors.margins: 10
                                width: gifTxt.implicitWidth + 12; height: 18; radius: 9
                                color: Qt.rgba(0, 0, 0, 0.55)
                                Text { id: gifTxt; anchors.centerIn: parent; text: "GIF"; font.family: ThemeService.uiFont
                                       font.pixelSize: 10; font.weight: Font.Bold; color: "white" }
                            }
                            Rectangle {
                                visible: wd.isCur
                                anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 10
                                width: 22; height: 22; radius: 11
                                color: ThemeService.accent
                                Text { anchors.centerIn: parent; text: Icons.check; font.family: ThemeService.iconFont
                                       font.pixelSize: 13; color: ThemeService.accentText }
                            }
                        }
                        Text {
                            anchors.top: card.bottom
                            anchors.topMargin: 10
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: wd.modelData.label || wd.modelData.name
                            opacity: wd.isSel ? 1 : 0.55
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontBase
                            font.weight: wd.isSel ? Font.DemiBold : Font.Normal
                            color: ThemeService.text
                        }
                        MouseArea {
                            anchors.fill: card
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (wd.isSel) root.activate();
                                else wallList.currentIndex = wd.index;
                                searchInput.forceActiveFocus();
                            }
                        }
                    }
                    WheelHandler {
                        onWheel: function(event) {
                            const d = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                            if (d < 0) wallList.incrementCurrentIndex(); else if (d > 0) wallList.decrementCurrentIndex();
                        }
                    }
                }

                // empty / missing directory: informative, never broken
                Column {
                    anchors.centerIn: parent
                    visible: root.wallTab && wallList.count === 0
                    spacing: 8
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: Icons.wallpaper
                           font.family: ThemeService.iconFont; font.pixelSize: 36; color: ThemeService.textSecondary }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: CatalogService.wallpapers.length === 0
                            ? "No wallpapers found in ~/dotfiles/wallpapers (png, jpg, webp, gif)"
                            : "No wallpaper matches this search / colour"
                        font.family: ThemeService.uiFont; font.pixelSize: ThemeService.fontBase; color: ThemeService.textSecondary
                    }
                }

                ListView {
                    id: themeList
                    anchors.fill: parent
                    visible: !root.wallTab
                    orientation: ListView.Horizontal
                    spacing: 12
                    model: root.open ? root.filteredThemes : []
                    highlightRangeMode: ListView.StrictlyEnforceRange
                    preferredHighlightBegin: width / 2 - 120
                    preferredHighlightEnd: width / 2 + 120
                    highlightMoveDuration: ThemeService.animMed
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Item {
                        id: td
                        required property var modelData
                        required property int index
                        readonly property bool isSel: ListView.isCurrentItem
                        readonly property bool isActive: modelData.special ? ThemeService.themeId === "dynamic"
                                                                           : ThemeService.themeId === modelData.id
                        readonly property var c: modelData.colors || ({})
                        width: 240
                        height: themeList.height

                        Rectangle {
                            id: tcard
                            anchors.centerIn: parent
                            width: parent.width
                            height: 250
                            scale: td.isSel ? 1.0 : 0.88
                            opacity: td.isSel ? 1.0 : 0.7
                            Behavior on scale { NumberAnimation { duration: ThemeService.animMed; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: ThemeService.animMed } }
                            radius: ThemeService.radiusMedium
                            color: td.modelData.special ? ThemeService.cardBg : (td.c.bg || ThemeService.cardBg)
                            border.width: td.isSel || td.isActive ? 2 : 1
                            border.color: td.isSel ? ThemeService.accent : (td.isActive ? ThemeService.success : ThemeService.subtleBorder)

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 8

                                ClippingRectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 116
                                    radius: ThemeService.radiusSmall
                                    color: td.c.surface || ThemeService.surface
                                    Image {
                                        anchors.fill: parent
                                        visible: !td.modelData.special
                                        asynchronous: true
                                        fillMode: Image.PreserveAspectCrop
                                        sourceSize: Qt.size(320, 180)
                                        source: td.modelData.previewThumb ? "file://" + encodeURI(td.modelData.previewThumb) : ""
                                    }
                                    Text {
                                        visible: td.modelData.special === true
                                        anchors.centerIn: parent
                                        text: Icons.palette
                                        font.family: ThemeService.iconFont; font.pixelSize: 40; color: ThemeService.accent
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6
                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: td.modelData.name
                                        font.family: ThemeService.uiFont; font.pixelSize: ThemeService.fontMedium; font.weight: Font.DemiBold
                                        color: td.modelData.special ? ThemeService.text : (td.c.text || ThemeService.text)
                                    }
                                    Text {
                                        visible: td.isActive
                                        text: Icons.check
                                        font.family: ThemeService.iconFont; font.pixelSize: 14
                                        color: td.modelData.special ? ThemeService.accent : (td.c.accent || ThemeService.accent)
                                    }
                                }
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: td.modelData.subtitle || ""
                                    font.family: ThemeService.uiFont; font.pixelSize: ThemeService.fontTiny
                                    color: td.modelData.special ? ThemeService.textSecondary : (td.c.textSecondary || ThemeService.textSecondary)
                                }
                                RowLayout {
                                    spacing: 5
                                    Repeater {
                                        model: td.modelData.special ? [] : [td.c.surfaceAlt, td.c.accent, td.c.accentSecondary,
                                                                           td.c.success, td.c.warning, td.c.error]
                                        delegate: Rectangle {
                                            required property var modelData
                                            width: 18; height: 18; radius: 9
                                            color: modelData || "transparent"
                                            border.width: 1
                                            border.color: Qt.rgba(1, 1, 1, 0.2)
                                        }
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        visible: td.modelData.saved === true
                                        text: Icons.trash
                                        font.family: ThemeService.iconFont; font.pixelSize: 14
                                        color: delMa.containsMouse ? ThemeService.error : (td.c.textSecondary || ThemeService.textSecondary)
                                        MouseArea { id: delMa; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: CatalogService.deleteTheme(td.modelData.id) }
                                    }
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                z: -1
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (td.isSel) root.activate();
                                    else themeList.currentIndex = td.index;
                                    searchInput.forceActiveFocus();
                                }
                            }
                        }
                    }
                    WheelHandler {
                        onWheel: function(event) {
                            const d = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                            if (d < 0) themeList.incrementCurrentIndex(); else if (d > 0) themeList.decrementCurrentIndex();
                        }
                    }
                }
            }

            // footer hint + busy
            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: "←/→ navigate · Enter apply · Tab wallpapers/themes · Esc close"
                    font.family: ThemeService.uiFont; font.pixelSize: ThemeService.fontTiny; color: ThemeService.textSecondary
                }
                Text {
                    visible: CatalogService.busy
                    text: "Applying…"
                    font.family: ThemeService.uiFont; font.pixelSize: ThemeService.fontTiny; color: ThemeService.accent
                }
            }
        }
    }
}
