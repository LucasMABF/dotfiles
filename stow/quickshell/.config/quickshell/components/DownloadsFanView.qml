import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "../theme"
import "../state"
import "../services"

FocusScope {
    id: root

    required property real anchorCenterX
    required property real dockTopY
    readonly property bool activeOpen: ShellState.downloadsFanOpen

    property int selectedIndex: 0

    // Build fan items bottom-to-top: [0 = newest file ... N-1 = oldest shown, N = "Open in Files" cap]
    readonly property var fanRows: {
        const rows = [];
        const list = DownloadsService.recentItems || [];
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            rows.push({
                isCap: false,
                name: String(it.name || "File"),
                path: String(it.path || ""),
                kind: String(it.kind || "file"),
                badge: String(it.badge || "FILE"),
                meta: String(it.relTime || "") + " · " + String(it.sizeStr || "")
            });
        }
        const total = DownloadsService.totalCount || 0;
        const capLabel = total === 0
            ? "Downloads is Empty · Open in Files ›"
            : (total > list.length ? ("Open in Files (" + total + ") ›") : "Open in Files ›");
        rows.push({
            isCap: true,
            name: capLabel,
            path: DownloadsService.downloadsDir,
            kind: "cap",
            badge: "",
            meta: ""
        });
        return rows;
    }

    onFanRowsChanged: {
        if (selectedIndex >= fanRows.length) {
            selectedIndex = Math.max(0, fanRows.length - 1);
        }
    }

    Connections {
        target: ShellState
        function onDownloadsFanOpenChanged() {
            if (ShellState.downloadsFanOpen) {
                root.selectedIndex = 0;
                keyFocusTimer.restart();
            }
        }
    }

    Timer {
        id: keyFocusTimer
        interval: 25
        repeat: false
        onTriggered: {
            if (ShellState.downloadsFanOpen) {
                keyCatcher.forceActiveFocus();
            }
        }
    }

    // Tight bounding box curving upward and to the RIGHT from anchorCenterX
    readonly property real boxWidth: 430
    readonly property real boxHeight: Math.max(120, fanRows.length * 54 + 48)

    x: Math.max(12, Math.min(parent.width - boxWidth - 12, Math.round(anchorCenterX - 26)))
    y: Math.max(32, Math.round(dockTopY - boxHeight))
    width: visible ? boxWidth : 0
    height: visible ? boxHeight : 0
    visible: activeOpen || fanOpacity > 0.01

    property real fanOpacity: activeOpen ? 1.0 : 0.0
    opacity: fanOpacity

    Behavior on fanOpacity {
        enabled: !ThemeService.reducedMotion
        NumberAnimation { duration: 170; easing.type: Easing.OutCubic }
    }

    function colorForKind(kind) {
        if (kind === "pdf")     return String(ThemeService.error);
        if (kind === "archive") return String(ThemeService.warning);
        if (kind === "image")   return String(ThemeService.success);
        if (kind === "video")   return "#b48ead";
        if (kind === "audio")   return String(ThemeService.accentSecondary);
        if (kind === "code")    return String(ThemeService.accent);
        if (kind === "folder")  return String(ThemeService.accent);
        return String(ThemeService.textSecondary);
    }

    function fileVectorSvg(kind, badge) {
        const c = colorForKind(kind);
        const fg = String(ThemeService.text);
        const bg = String(ThemeService.surfaceAlt);
        let glyph = "";

        if (kind === "folder") {
            glyph = `
              <path d="M10 18c0-2.8 2.2-5 5-5h11l4 4h19c2.8 0 5 2.2 5 5v22c0 2.8-2.2 5-5 5H15c-2.8 0-5-2.2-5-5V18z" fill="${c}" fill-opacity="0.28" stroke="${c}" stroke-width="2.8"/>
              <rect x="10" y="24" width="44" height="25" rx="5.5" fill="${c}"/>
            `;
        } else if (kind === "video") {
            glyph = `
              <rect x="10" y="13" width="44" height="38" rx="9" fill="${c}" fill-opacity="0.22" stroke="${c}" stroke-width="2.6"/>
              <path d="M27 23l14 9-14 9V23z" fill="${fg}"/>
            `;
        } else if (kind === "audio") {
            glyph = `
              <rect x="10" y="13" width="44" height="38" rx="9" fill="${c}" fill-opacity="0.22" stroke="${c}" stroke-width="2.6"/>
              <path d="M26 40V23l16-3v17" fill="none" stroke="${fg}" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
              <circle cx="23" cy="40" r="4" fill="${c}"/>
              <circle cx="39" cy="37" r="4" fill="${c}"/>
            `;
        } else if (kind === "archive") {
            glyph = `
              <rect x="12" y="10" width="40" height="44" rx="8" fill="${c}" fill-opacity="0.22" stroke="${c}" stroke-width="2.6"/>
              <line x1="32" y1="12" x2="32" y2="34" stroke="${c}" stroke-width="4" stroke-dasharray="3.5 3.5"/>
              <rect x="27" y="34" width="10" height="11" rx="2.5" fill="${fg}"/>
            `;
        } else {
            const safeBadge = String(badge || "FILE").replace(/[^A-Z0-9]/g, "").slice(0, 4);
            glyph = `
              <path d="M15 9h23l11 11v31c0 2.8-2.2 5-5 5H15c-2.8 0-5-2.2-5-5V14c0-2.8 2.2-5 5-5z" fill="${bg}" stroke="${c}" stroke-width="2.6"/>
              <path d="M38 9v11h11" fill="none" stroke="${c}" stroke-width="2.6" stroke-linejoin="round"/>
              <rect x="14" y="34" width="36" height="15" rx="4" fill="${c}"/>
              <text x="32" y="45" text-anchor="middle" font-family="monospace" font-weight="bold" font-size="10.5" fill="#181c24">${safeBadge}</text>
            `;
        }
        const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64">${glyph}</svg>`;
        return "data:image/svg+xml;utf8," + encodeURIComponent(svg);
    }

    function activateRow(idx, revealOnly) {
        if (idx < 0 || idx >= fanRows.length) return;
        const row = fanRows[idx];
        if (row.isCap) {
            DownloadsService.openFolder();
        } else if (revealOnly) {
            DownloadsService.revealInFiles(row.path);
        } else {
            DownloadsService.openFile(row.path);
        }
    }

    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true

        Keys.onPressed: function(event) {
            const n = root.fanRows.length;
            if (event.key === Qt.Key_Escape) {
                ShellState.closeDownloadsFan();
                ShellState.hideDockReveal();
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_Up || event.key === Qt.Key_Tab) {
                if (n > 0) root.selectedIndex = (root.selectedIndex + 1) % n;
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_Down || event.key === Qt.Key_Backtab) {
                if (n > 0) root.selectedIndex = (root.selectedIndex - 1 + n) % n;
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                root.activateRow(root.selectedIndex, Boolean(event.modifiers & Qt.ControlModifier));
                event.accepted = true;
                return;
            }
        }
    }

    Repeater {
        model: root.fanRows

        delegate: Item {
            id: fanSlot
            required property var modelData
            required property int index

            readonly property bool isCap: Boolean(modelData.isCap)
            readonly property bool isSelected: root.selectedIndex === index
            readonly property bool isHovered: rowMouse.containsMouse || revealBtnMouse.containsMouse

            // Right-curving parabolic fan trajectory out of the 5th Dock slot
            readonly property real targetBottom: 10 + index * 52
            readonly property real curveRightOffset: 4 + Math.round(Math.pow(index, 1.48) * 13)
            readonly property real targetTilt: -(1.2 + index * 1.8)

            property real animBottom: root.activeOpen ? targetBottom : -22
            property real animLeft: root.activeOpen ? curveRightOffset : 4
            property real animScale: root.activeOpen ? ((isHovered || isSelected) ? 1.045 : 1.0) : 0.32
            property real animTilt: root.activeOpen ? targetTilt : 0.0

            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.leftMargin: animLeft
            anchors.bottomMargin: animBottom

            width: fanRowContent.implicitWidth
            height: 46
            transformOrigin: Item.BottomLeft
            scale: animScale
            rotation: animTilt

            Behavior on animBottom {
                enabled: !ThemeService.reducedMotion
                SpringAnimation { spring: ThemeService.springVal; damping: ThemeService.dampingVal; epsilon: 0.25 }
            }
            Behavior on animLeft {
                enabled: !ThemeService.reducedMotion
                SpringAnimation { spring: ThemeService.springVal; damping: ThemeService.dampingVal; epsilon: 0.25 }
            }
            Behavior on animScale {
                enabled: !ThemeService.reducedMotion
                SpringAnimation { spring: ThemeService.springVal * 1.1; damping: ThemeService.dampingVal; epsilon: 0.01 }
            }
            Behavior on animTilt {
                enabled: !ThemeService.reducedMotion
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }

            Row {
                id: fanRowContent
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 9

                // 1. Left Thumbnail / File Icon Tile along the rightward-curving spine
                ClippingRectangle {
                    id: thumbTile
                    anchors.verticalCenter: parent.verticalCenter
                    width: fanSlot.isCap ? 38 : 44
                    height: fanSlot.isCap ? 38 : 44
                    radius: fanSlot.isCap ? 19 : 12
                    antialiasing: true
                    contentInsideBorder: true
                    color: (fanSlot.isCap && (fanSlot.isHovered || fanSlot.isSelected))
                        ? ThemeService.accent
                        : ThemeService.cardBg
                    border.pixelAligned: true
                    border.width: (fanSlot.isHovered || fanSlot.isSelected) ? 1.5 : 1
                    border.color: (fanSlot.isHovered || fanSlot.isSelected)
                        ? ThemeService.accent
                        : ThemeService.subtleBorder

                    // Real image thumbnail for downloaded images
                    Image {
                        id: imgThumb
                        visible: !fanSlot.isCap && fanSlot.modelData.kind === "image" && status === Image.Ready
                        anchors.fill: parent
                        source: (!fanSlot.isCap && fanSlot.modelData.kind === "image")
                            ? ("file://" + fanSlot.modelData.path)
                            : ""
                        sourceSize: Qt.size(96, 96)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                    }

                    // Vector file-type icon when not an image (or while image loads)
                    Image {
                        visible: !fanSlot.isCap && (fanSlot.modelData.kind !== "image" || imgThumb.status !== Image.Ready)
                        anchors.centerIn: parent
                        width: 32
                        height: 32
                        sourceSize: Qt.size(64, 64)
                        source: !fanSlot.isCap ? root.fileVectorSvg(fanSlot.modelData.kind, fanSlot.modelData.badge) : ""
                    }

                    // Folder arrow glyph on the top "Open in Files" cap button
                    Text {
                        visible: fanSlot.isCap
                        anchors.centerIn: parent
                        text: "󰁜"
                        font.family: ThemeService.iconFont
                        font.pixelSize: 16
                        color: (fanSlot.isHovered || fanSlot.isSelected) ? ThemeService.accentText : ThemeService.accent
                    }
                }

                // 2. Right Filename & Metadata Pill fanning outward to the right
                Rectangle {
                    id: labelPill
                    anchors.verticalCenter: parent.verticalCenter
                    height: fanSlot.isCap ? 30 : 34
                    width: pillInnerRow.implicitWidth + 20
                    radius: height / 2
                    color: (fanSlot.isHovered || fanSlot.isSelected)
                        ? (fanSlot.isCap ? ThemeService.accent : ThemeService.cardHoverBg)
                        : ThemeService.islandBg
                    border.width: 1
                    border.color: (fanSlot.isHovered || fanSlot.isSelected)
                        ? ThemeService.accent
                        : ThemeService.subtleBorder

                    Behavior on color { ColorAnimation { duration: ThemeService.animFast } }

                    Row {
                        id: pillInnerRow
                        anchors.centerIn: parent
                        spacing: 7

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(210, implicitWidth)
                            elide: Text.ElideMiddle
                            text: fanSlot.modelData.name
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontSmall
                            font.weight: fanSlot.isCap ? Font.DemiBold : Font.Medium
                            color: (fanSlot.isCap && (fanSlot.isHovered || fanSlot.isSelected))
                                ? ThemeService.accentText
                                : (fanSlot.isCap ? ThemeService.accent : ThemeService.text)
                        }

                        Text {
                            visible: !fanSlot.isCap && fanSlot.modelData.meta.length > 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: fanSlot.modelData.meta
                            font.family: ThemeService.monoFont
                            font.pixelSize: 10
                            color: ThemeService.textSecondary
                        }

                        // Quick "Show in Files" button on hover for file rows
                        Rectangle {
                            visible: !fanSlot.isCap && (fanSlot.isHovered || fanSlot.isSelected)
                            anchors.verticalCenter: parent.verticalCenter
                            width: 20
                            height: 20
                            radius: 10
                            color: revealBtnMouse.containsMouse ? ThemeService.accent : ThemeService.surfaceAlt

                            Text {
                                anchors.centerIn: parent
                                text: "󰉋"
                                font.family: ThemeService.iconFont
                                font.pixelSize: 11
                                color: revealBtnMouse.containsMouse ? ThemeService.accentText : ThemeService.accent
                            }

                            MouseArea {
                                id: revealBtnMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: DownloadsService.revealInFiles(fanSlot.modelData.path)
                            }
                        }
                    }
                }
            }

            MouseArea {
                id: rowMouse
                anchors.fill: fanRowContent
                z: -1
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onEntered: root.selectedIndex = fanSlot.index
                onClicked: function(mouse) {
                    root.activateRow(fanSlot.index, mouse.button === Qt.RightButton);
                }
            }
        }
    }
}
