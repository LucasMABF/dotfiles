import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "../theme"
import "../state"
import "../services"

FocusScope {
    id: root
    focus: true

    property int selectedIndex: 0

    readonly property var appResults: CatalogService.searchApps(ShellState.searchQuery)
    readonly property var filteredThemes: {
        const q = (ShellState.searchQuery || "").trim().toLowerCase();
        const all = CatalogService.themes || [];
        if (!q) return all;
        return all.filter(function(t) {
            return String(t.name || "").toLowerCase().indexOf(q) !== -1
                || String(t.subtitle || "").toLowerCase().indexOf(q) !== -1
                || String(t.id || "").toLowerCase().indexOf(q) !== -1;
        });
    }
    readonly property var filteredWallpapers: {
        const q = (ShellState.searchQuery || "").trim().toLowerCase();
        const all = CatalogService.wallpapers || [];
        if (!q) return all;
        return all.filter(function(w) {
            return String(w.label || "").toLowerCase().indexOf(q) !== -1
                || String(w.name || "").toLowerCase().indexOf(q) !== -1;
        });
    }

    readonly property int currentCount: {
        if (ShellState.launcherTab === "apps") return appResults.length;
        if (ShellState.launcherTab === "themes") return filteredThemes.length;
        return filteredWallpapers.length;
    }

    onCurrentCountChanged: {
        if (selectedIndex >= currentCount) {
            selectedIndex = Math.max(0, currentCount - 1);
        }
    }

    Connections {
        target: ShellState
        function onLauncherTabChanged() {
            root.selectedIndex = 0;
            searchInput.forceActiveFocus();
        }
        function onCurrentChanged() {
            if (ShellState.current === "launcher") {
                root.selectedIndex = 0;
                focusTimer.restart();
            }
        }
    }

    Component.onCompleted: focusTimer.restart()
    onVisibleChanged: if (visible) focusTimer.restart()

    Timer {
        id: focusTimer
        interval: 30
        repeat: false
        onTriggered: searchInput.forceActiveFocus()
    }

    function activateSelected() {
        if (currentCount <= 0) return;
        const idx = Math.max(0, Math.min(currentCount - 1, selectedIndex));
        if (ShellState.launcherTab === "apps") {
            CatalogService.launchApp(appResults[idx]);
        } else if (ShellState.launcherTab === "themes") {
            CatalogService.applyTheme(filteredThemes[idx].id);
        } else if (ShellState.launcherTab === "wallpapers") {
            CatalogService.applyWallpaper(filteredWallpapers[idx].name);
        }
    }

    function moveSelection(delta) {
        if (currentCount <= 0) return;
        selectedIndex = (selectedIndex + delta + currentCount) % currentCount;
        if (ShellState.launcherTab === "apps") {
            appsList.positionViewAtIndex(selectedIndex, ListView.Contain);
        } else if (ShellState.launcherTab === "themes") {
            themesList.positionViewAtIndex(selectedIndex, ListView.Contain);
        } else {
            wallGrid.positionViewAtIndex(selectedIndex, GridView.Contain);
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // Top Segmented Rail: Apps | Temas | Wallpapers (Tab to switch)
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: [
                    { id: "apps",       label: "Aplicativos", icon: "󰀻" },
                    { id: "themes",     label: "Themes",       icon: "󰏘" },
                    { id: "wallpapers", label: "Wallpapers",  icon: "󰸉" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool active: ShellState.launcherTab === modelData.id

                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    radius: ThemeService.radiusSmall
                    color: active ? ThemeService.accent : (tabMouse.containsMouse ? ThemeService.surfaceHover : ThemeService.cardBg)
                    border.width: 1
                    border.color: active ? ThemeService.accent : ThemeService.subtleBorder

                    Behavior on color { ColorAnimation { duration: ThemeService.animFast } }

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            text: modelData.icon
                            font.family: ThemeService.iconFont
                            font.pixelSize: 13
                            color: active ? ThemeService.accentText : ThemeService.textSecondary
                        }
                        Text {
                            text: modelData.label
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontSmall
                            font.weight: active ? Font.DemiBold : Font.Normal
                            color: active ? ThemeService.accentText : ThemeService.text
                        }
                    }

                    MouseArea {
                        id: tabMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ShellState.launcherTab = modelData.id
                    }
                }
            }
        }

        // Search Input Box
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 38
            radius: ThemeService.radiusMedium
            color: ThemeService.surface
            border.width: searchInput.activeFocus ? 2 : 1
            border.color: searchInput.activeFocus ? ThemeService.accent : ThemeService.subtleBorder

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 8

                Text {
                    text: "󰍉"
                    font.family: ThemeService.iconFont
                    font.pixelSize: 15
                    color: ThemeService.accent
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: searchInput.text.length === 0
                        text: ShellState.launcherTab === "apps"
                            ? "Buscar aplicativos… (Tab alterna abas)"
                            : (ShellState.launcherTab === "themes" ? "Filtrar paletas de tema…" : "Filtrar wallpapers…")
                        font.family: ThemeService.uiFont
                        font.pixelSize: ThemeService.fontBase
                        color: ThemeService.textSecondary
                    }

                    TextInput {
                        id: searchInput
                        anchors.fill: parent
                        verticalAlignment: TextInput.AlignVCenter
                        color: ThemeService.text
                        selectionColor: ThemeService.accent
                        selectedTextColor: ThemeService.accentText
                        font.family: ThemeService.uiFont
                        font.pixelSize: ThemeService.fontBase
                        clip: true
                        focus: true
                        text: ShellState.searchQuery
                        onTextChanged: {
                            if (ShellState.searchQuery !== text) {
                                ShellState.searchQuery = text;
                                root.selectedIndex = 0;
                            }
                        }

                        Keys.onPressed: function(event) {
                            if (event.key === Qt.Key_Escape) {
                                ShellState.handleEscape();
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Tab) {
                                ShellState.cycleLauncherTab(true);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Backtab) {
                                ShellState.cycleLauncherTab(false);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Down) {
                                root.moveSelection(ShellState.launcherTab === "wallpapers" ? 2 : 1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Up) {
                                root.moveSelection(ShellState.launcherTab === "wallpapers" ? -2 : -1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Right && ShellState.launcherTab === "wallpapers" && text.length === 0) {
                                root.moveSelection(1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Left && ShellState.launcherTab === "wallpapers" && text.length === 0) {
                                root.moveSelection(-1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                root.activateSelected();
                                event.accepted = true;
                            }
                        }
                    }
                }

                Text {
                    text: "⇥ Tab"
                    font.family: ThemeService.monoFont
                    font.pixelSize: 10
                    color: ThemeService.textSecondary
                }
            }
        }

        // 1. APPS LIST VIEW
        ListView {
            id: appsList
            visible: ShellState.launcherTab === "apps"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 5
            model: root.appResults
            currentIndex: root.selectedIndex
            boundsBehavior: Flickable.StopAtBounds

            delegate: Rectangle {
                required property var modelData
                required property int index
                readonly property bool isSel: index === root.selectedIndex
                readonly property string resolvedIcon: modelData.icon ? Quickshell.iconPath(modelData.icon, true) : ""

                width: appsList.width
                height: 46
                radius: ThemeService.radiusMedium
                color: isSel ? ThemeService.accentMuted : (appHover.containsMouse ? ThemeService.surfaceHover : ThemeService.cardBg)
                border.width: isSel ? 2 : 1
                border.color: isSel ? ThemeService.accent : ThemeService.subtleBorder

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10

                    Rectangle {
                        Layout.preferredWidth: 30
                        Layout.preferredHeight: 30
                        radius: ThemeService.radiusSmall
                        color: ThemeService.surface

                        Image {
                            id: appIconImg
                            anchors.fill: parent
                            anchors.margins: 3
                            source: {
                                const ic = resolvedIcon;
                                if (!ic) return "";
                                return ic.indexOf("://") !== -1 ? ic : ("file://" + ic);
                            }
                            visible: resolvedIcon.length > 0 && status === Image.Ready
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: resolvedIcon.length === 0 || appIconImg.status !== Image.Ready
                            text: "󰣆"
                            font.family: ThemeService.iconFont
                            font.pixelSize: 16
                            color: ThemeService.accent
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: modelData.name || ""
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontBase
                            font.weight: Font.Medium
                            color: ThemeService.text
                        }

                        Text {
                            visible: Boolean(modelData.comment || modelData.genericName)
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: modelData.comment || modelData.genericName || ""
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontTiny
                            color: ThemeService.textSecondary
                        }
                    }

                    Text {
                        visible: parent.parent.isSel
                        text: "↵"
                        font.family: ThemeService.monoFont
                        font.pixelSize: 13
                        color: ThemeService.accent
                    }
                }

                MouseArea {
                    id: appHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: root.selectedIndex = index
                    onClicked: CatalogService.launchApp(modelData)
                }
            }
        }

        // 2. THEMES SELECTOR VIEW (Name + Color Swatches + Wallpaper Preview)
        ListView {
            id: themesList
            visible: ShellState.launcherTab === "themes"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 8
            model: root.filteredThemes
            currentIndex: root.selectedIndex
            boundsBehavior: Flickable.StopAtBounds

            delegate: Rectangle {
                required property var modelData
                required property int index
                readonly property bool isSel: index === root.selectedIndex
                readonly property bool isActive: ThemeService.themeId === modelData.id

                width: themesList.width
                height: 82
                radius: ThemeService.radiusMedium
                color: isSel ? ThemeService.surfaceHover : ThemeService.cardBg
                border.width: isSel ? 2 : 1
                border.color: isSel ? ThemeService.accent : (isActive ? ThemeService.accentSecondary : ThemeService.subtleBorder)

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 12

                    // Wallpaper preview thumbnail
                    ClippingRectangle {
                        Layout.preferredWidth: 108
                        Layout.preferredHeight: 62
                        radius: ThemeService.radiusSmall
                        color: ThemeService.surface
                        antialiasing: true
                        contentInsideBorder: true

                        Image {
                            id: themeThumbImg
                            property bool useFallback: false
                            readonly property string thumbKey: modelData.previewThumb || ""
                            onThumbKeyChanged: useFallback = false

                            anchors.fill: parent
                            sourceSize: Qt.size(320, 180)
                            source: {
                                const p = (!useFallback && modelData.previewThumb)
                                    ? modelData.previewThumb
                                    : (modelData.wallpaperPath || "");
                                return p ? ("file://" + encodeURI(p)) : "";
                            }
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            onStatusChanged: {
                                if (status === Image.Error && !useFallback && modelData.wallpaperPath) {
                                    useFallback = true;
                                }
                            }
                        }
                    }

                    // Theme name, subtitle & color swatches
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 5

                        RowLayout {
                            spacing: 8
                            Text {
                                text: modelData.name
                                font.family: ThemeService.uiFont
                                font.pixelSize: ThemeService.fontMedium
                                font.weight: Font.DemiBold
                                color: ThemeService.text
                            }
                            Rectangle {
                                visible: isActive
                                Layout.preferredHeight: 18
                                Layout.preferredWidth: actBadge.implicitWidth + 12
                                radius: 9
                                color: ThemeService.accent

                                Text {
                                    id: actBadge
                                    anchors.centerIn: parent
                                    text: "Active"
                                    font.family: ThemeService.uiFont
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                    color: ThemeService.accentText
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: modelData.subtitle || ""
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontTiny
                            color: ThemeService.textSecondary
                        }

                        // Semantic color swatches
                        RowLayout {
                            spacing: 6
                            Repeater {
                                model: modelData.colors ? [
                                    modelData.colors.bg,
                                    modelData.colors.surfaceAlt,
                                    modelData.colors.accent,
                                    modelData.colors.success,
                                    modelData.colors.error,
                                    modelData.colors.text
                                ] : []
                                delegate: Rectangle {
                                    required property string modelData
                                    width: 16
                                    height: 16
                                    radius: 8
                                    color: modelData
                                    border.width: 1
                                    border.color: Qt.rgba(1, 1, 1, 0.22)
                                }
                            }
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: root.selectedIndex = index
                    onClicked: CatalogService.applyTheme(modelData.id)
                }
            }
        }

        // 3. WALLPAPER PICKER GRID (Thumbnails + Keyboard Navigation)
        GridView {
            id: wallGrid
            visible: ShellState.launcherTab === "wallpapers"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            cellWidth: Math.floor(width / 2)
            cellHeight: 122
            model: root.filteredWallpapers
            currentIndex: root.selectedIndex
            boundsBehavior: Flickable.StopAtBounds

            delegate: Item {
                required property var modelData
                required property int index
                readonly property bool isSel: index === root.selectedIndex
                readonly property bool isCur: CatalogService.currentWallpaper === modelData.name

                width: wallGrid.cellWidth
                height: wallGrid.cellHeight

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 5
                    radius: ThemeService.radiusMedium
                    color: ThemeService.cardBg
                    border.width: parent.isSel ? 2 : 1
                    border.color: parent.isSel ? ThemeService.accent : (parent.isCur ? ThemeService.success : ThemeService.subtleBorder)

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 5

                        ClippingRectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: ThemeService.radiusSmall
                            color: ThemeService.surface
                            antialiasing: true
                            contentInsideBorder: true

                            Image {
                                id: wallThumbImg
                                property bool useFallback: false
                                readonly property string thumbKey: modelData.thumb || ""
                                onThumbKeyChanged: useFallback = false

                                anchors.fill: parent
                                sourceSize: Qt.size(480, 270)
                                source: {
                                    const p = (!useFallback && modelData.thumb)
                                        ? modelData.thumb
                                        : (modelData.path || "");
                                    return p ? ("file://" + encodeURI(p)) : "";
                                }
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                onStatusChanged: {
                                    if (status === Image.Error && !useFallback && modelData.path && modelData.path !== modelData.thumb) {
                                        useFallback = true;
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: modelData.label || modelData.name
                                font.family: ThemeService.uiFont
                                font.pixelSize: ThemeService.fontSmall
                                color: ThemeService.text
                            }

                            Text {
                                visible: isCur
                                text: "󰄬"
                                font.family: ThemeService.iconFont
                                font.pixelSize: 13
                                color: ThemeService.accent
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.selectedIndex = index
                        onClicked: CatalogService.applyWallpaper(modelData.name)
                    }
                }
            }
        }
    }
}
