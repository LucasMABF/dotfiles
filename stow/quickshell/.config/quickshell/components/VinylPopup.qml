import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "../theme"
import "../state"
import "../services"

// Vinyl "now playing" popover shown on hover of the menubar audio module.
// Behaviour reference: ilyamiro/serpantinum media/MusicCover.qml (frame-time driven rotation,
// staged cover → text → controls entry). Written from scratch for Dynamite, no spectrum / EQ.
FocusScope {
    id: root

    // Horizontal anchor (left edge of the menubar media pill) and top edge in window coordinates
    property real anchorX: 0
    property real topY: 30
    property real screenWidth: 1920

    readonly property bool shown: ShellState.mediaPopupOpen && MediaService.isMusic
    readonly property Item hitItem: hitArea

    width: 372
    height: 162
    x: Math.max(10, Math.min(screenWidth - width - 10, anchorX - 18))
    y: topY

    focus: ShellState.mediaPopupPinned && shown
    onFocusChanged: if (focus) forceActiveFocus()

    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape) {
            ShellState.closeMediaPopup();
        } else if (event.key === Qt.Key_Space || event.key === Qt.Key_K) {
            MediaService.togglePlaying();
        } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
            MediaService.next();
        } else if (event.key === Qt.Key_Left || event.key === Qt.Key_J) {
            MediaService.previous();
        } else {
            return;
        }
        event.accepted = true;
    }

    component CtrlButton: Rectangle {
        id: btn
        property string glyph: ""
        property bool primary: false
        property bool available: true
        property string accessibleName: ""
        signal activated()

        Layout.preferredWidth: primary ? 38 : 32
        Layout.preferredHeight: primary ? 38 : 32
        radius: height / 2
        activeFocusOnTab: available
        opacity: available ? 1.0 : 0.35
        color: primary
            ? (btnMouse.containsMouse || activeFocus ? ThemeService.accentSecondary : ThemeService.accent)
            : (btnMouse.containsMouse || activeFocus ? ThemeService.surfaceHover : "transparent")
        border.width: activeFocus ? 2 : 0
        border.color: ThemeService.text
        Accessible.role: Accessible.Button
        Accessible.name: accessibleName

        Behavior on color { ColorAnimation { duration: ThemeService.animFast } }

        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                if (btn.available) btn.activated();
                event.accepted = true;
            }
        }

        Text {
            anchors.centerIn: parent
            text: btn.glyph
            font.family: ThemeService.iconFont
            font.pixelSize: btn.primary ? 18 : 16
            color: btn.primary ? ThemeService.accentText : ThemeService.text
        }

        MouseArea {
            id: btnMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: btn.available
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.activated()
        }
    }

    // ── Staged entry / exit (card → disc → text → controls) ──
    property real cardIn: 0
    property real discIn: 0
    property real textIn: 0
    property real ctrlIn: 0
    readonly property int stage: ThemeService.reducedMotion ? 0 : 1

    onShownChanged: {
        if (shown) { exitAnim.stop(); enterAnim.restart(); }
        else { enterAnim.stop(); exitAnim.restart(); }
    }
    Component.onCompleted: if (shown) { cardIn = discIn = textIn = ctrlIn = 1; }

    ParallelAnimation {
        id: enterAnim
        NumberAnimation { target: root; property: "cardIn"; to: 1; duration: ThemeService.animMed * root.stage; easing.type: Easing.OutCubic }
        SequentialAnimation {
            PauseAnimation { duration: 40 * root.stage }
            NumberAnimation { target: root; property: "discIn"; to: 1; duration: 420 * root.stage; easing.type: Easing.OutBack; easing.overshoot: 1.15 }
        }
        SequentialAnimation {
            PauseAnimation { duration: 110 * root.stage }
            NumberAnimation { target: root; property: "textIn"; to: 1; duration: ThemeService.animMed * root.stage; easing.type: Easing.OutCubic }
        }
        SequentialAnimation {
            PauseAnimation { duration: 170 * root.stage }
            NumberAnimation { target: root; property: "ctrlIn"; to: 1; duration: ThemeService.animMed * root.stage; easing.type: Easing.OutCubic }
        }
    }
    ParallelAnimation {
        id: exitAnim
        NumberAnimation { target: root; property: "ctrlIn"; to: 0; duration: ThemeService.animFast * root.stage; easing.type: Easing.InCubic }
        NumberAnimation { target: root; property: "textIn"; to: 0; duration: ThemeService.animFast * root.stage; easing.type: Easing.InCubic }
        NumberAnimation { target: root; property: "discIn"; to: 0; duration: ThemeService.animMed * root.stage; easing.type: Easing.InCubic }
        SequentialAnimation {
            PauseAnimation { duration: 60 * root.stage }
            NumberAnimation { target: root; property: "cardIn"; to: 0; duration: ThemeService.animMed * root.stage; easing.type: Easing.InCubic }
        }
    }

    // Input / mask region: 0×0 when hidden so the island window never eats clicks.
    // It starts a few px above the card to bridge the gap from the menubar pill.
    Item {
        id: hitArea
        x: 0
        y: -6
        width: (root.shown || root.cardIn > 0.01) ? root.width : 0
        height: (root.shown || root.cardIn > 0.01) ? root.height + 6 : 0

        HoverHandler {
            id: popupHover
            onHoveredChanged: ShellState.mediaPopupHovered = hovered
        }
    }

    ClippingRectangle {
        id: card
        anchors.fill: parent
        visible: root.cardIn > 0.01
        opacity: root.cardIn
        scale: 0.94 + 0.06 * root.cardIn
        transformOrigin: Item.TopLeft
        radius: ThemeService.radiusLarge
        antialiasing: true
        contentInsideBorder: true
        color: ThemeService.islandBg
        border.pixelAligned: true
        border.width: 1
        border.color: Qt.rgba(ThemeService.accent.r, ThemeService.accent.g, ThemeService.accent.b, 0.55)

        // Soft wash of the accent behind the disc
        Rectangle {
            width: 220; height: 220; radius: 110
            x: -70; y: -40
            color: Qt.rgba(ThemeService.accent.r, ThemeService.accent.g, ThemeService.accent.b, 0.10)
        }

        // Clicks inside the card never reach the dismissal backdrop
        MouseArea { anchors.fill: parent }

        // ── Vinyl disc ──
        Item {
            id: discSlot
            width: 128
            height: 128
            x: 16 - 34 * (1 - root.discIn)
            anchors.verticalCenter: parent.verticalCenter
            opacity: root.discIn
            scale: 0.82 + 0.18 * root.discIn

            Item {
                id: disc
                anchors.fill: parent
                rotation: MediaService.vinylAngle + (1 - root.discIn) * -40

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: Qt.darker(ThemeService.bg, 1.6)
                    border.width: 1
                    border.color: Qt.rgba(ThemeService.text.r, ThemeService.text.g, ThemeService.text.b, 0.10)
                }

                // Grooves
                Repeater {
                    model: 9
                    delegate: Rectangle {
                        required property int index
                        readonly property real d: disc.width - 10 - index * 7.5
                        width: d; height: d; radius: d / 2
                        anchors.centerIn: parent
                        color: "transparent"
                        border.width: 1
                        border.color: Qt.rgba(ThemeService.text.r, ThemeService.text.g, ThemeService.text.b,
                            index % 3 === 0 ? 0.075 : 0.035)
                    }
                }

                // Off-centre marker so the rotation is visible even on a cover-less label
                Rectangle {
                    width: 3; height: 12; radius: 1.5
                    x: disc.width / 2 - 1.5
                    y: 10
                    color: Qt.rgba(ThemeService.text.r, ThemeService.text.g, ThemeService.text.b, 0.12)
                }

                // Centre label: album / track cover when available
                ClippingRectangle {
                    id: label
                    width: 56; height: 56; radius: 28
                    anchors.centerIn: parent
                    antialiasing: true
                    color: ThemeService.accentMuted
                    border.width: 1
                    border.color: Qt.rgba(ThemeService.accent.r, ThemeService.accent.g, ThemeService.accent.b, 0.6)

                    Image {
                        id: coverImg
                        anchors.fill: parent
                        source: MediaService.artUrl
                        sourceSize: Qt.size(128, 128)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                        opacity: status === Image.Ready ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: ThemeService.animMed } }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: coverImg.status !== Image.Ready
                        text: Icons.musicNote
                        font.family: ThemeService.iconFont
                        font.pixelSize: 20
                        color: ThemeService.accent
                    }
                }

                // Spindle hole
                Rectangle {
                    width: 7; height: 7; radius: 3.5
                    anchors.centerIn: parent
                    color: ThemeService.bg
                    border.width: 1
                    border.color: Qt.rgba(ThemeService.text.r, ThemeService.text.g, ThemeService.text.b, 0.25)
                }
            }

            // Static light reflection (does not rotate with the disc)
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                rotation: -35
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.07) }
                    GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.0) }
                    GradientStop { position: 0.55; color: Qt.rgba(1, 1, 1, 0.0) }
                    GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.05) }
                }
            }

            // Rotation: advances by frame time only while visible AND playing; pausing freezes the
            // angle and resuming continues from it (angle lives in MediaService).
            FrameAnimation {
                running: root.shown && MediaService.isPlaying && !ThemeService.reducedMotion
                onTriggered: MediaService.vinylAngle = (MediaService.vinylAngle + Math.min(frameTime, 0.1) * (360.0 / 20.0)) % 360.0
            }
        }

        // ── Track text + controls ──
        ColumnLayout {
            anchors.left: discSlot.right
            anchors.leftMargin: 16
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                opacity: root.textIn
                transform: Translate { x: 14 * (1 - root.textIn) }

                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: MediaService.title
                    font.family: ThemeService.uiFont
                    font.pixelSize: ThemeService.fontMedium
                    font.weight: Font.DemiBold
                    color: ThemeService.text
                }
                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: MediaService.hasTrackArtist ? MediaService.artist : "Artista desconhecido"
                    font.family: ThemeService.uiFont
                    font.pixelSize: ThemeService.fontSmall
                    color: ThemeService.accent
                }
                Text {
                    Layout.fillWidth: true
                    visible: MediaService.album.length > 0
                    elide: Text.ElideRight
                    text: MediaService.album
                    font.family: ThemeService.uiFont
                    font.pixelSize: ThemeService.fontTiny
                    color: ThemeService.textSecondary
                }
            }

            // Progress (only when the player reports a length)
            ColumnLayout {
                Layout.fillWidth: true
                Layout.topMargin: 2
                visible: MediaService.lengthSec > 0
                spacing: 2
                opacity: root.textIn

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 4
                    radius: 2
                    color: ThemeService.surfaceHover
                    Rectangle {
                        width: parent.width * MediaService.progress
                        height: parent.height
                        radius: 2
                        color: ThemeService.accent
                        Behavior on width { NumberAnimation { duration: 900; easing.type: Easing.Linear } }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: MediaService.formatTime(MediaService.positionSec)
                        font.family: ThemeService.monoFont
                        font.pixelSize: 10
                        color: ThemeService.textSecondary
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: MediaService.formatTime(MediaService.lengthSec)
                        font.family: ThemeService.monoFont
                        font.pixelSize: 10
                        color: ThemeService.textSecondary
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 2
                spacing: 8
                opacity: root.ctrlIn
                transform: Translate { y: 10 * (1 - root.ctrlIn) }

                CtrlButton {
                    glyph: Icons.previous
                    accessibleName: "Anterior"
                    available: MediaService.canGoPrevious
                    onActivated: MediaService.previous()
                }
                CtrlButton {
                    glyph: MediaService.isPlaying ? Icons.pause : Icons.play
                    primary: true
                    accessibleName: MediaService.isPlaying ? "Pausar" : "Reproduzir"
                    available: MediaService.canToggle
                    onActivated: MediaService.togglePlaying()
                }
                CtrlButton {
                    glyph: Icons.next
                    accessibleName: "Próxima"
                    available: MediaService.canGoNext
                    onActivated: MediaService.next()
                }

                Item { Layout.fillWidth: true }

                // Source chip: player name; click cycles between players when there are several
                Rectangle {
                    Layout.preferredHeight: 20
                    Layout.preferredWidth: Math.min(92, srcTxt.implicitWidth + 14)
                    radius: 10
                    color: srcMouse.containsMouse ? ThemeService.surfaceHover : ThemeService.surface
                    Text {
                        id: srcTxt
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, parent.width - 10)
                        elide: Text.ElideRight
                        text: MediaService.playerName + (MediaService.playerCount > 1 ? " ⇄" : "")
                        font.family: ThemeService.uiFont
                        font.pixelSize: 10
                        color: ThemeService.textSecondary
                    }
                    MouseArea {
                        id: srcMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: MediaService.playerCount > 1
                        cursorShape: Qt.PointingHandCursor
                        onClicked: MediaService.cyclePlayer()
                    }
                }
            }
        }
    }
}
