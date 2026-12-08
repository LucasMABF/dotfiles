import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import "../theme"
import "../state"
import "../services"

FocusScope {
    id: root

    required property int availWidth
    required property int availHeight

    readonly property bool isNotch: ThemeService.islandMode === "notch"
    readonly property string st: ShellState.current
    // Idle island tucked into Hyprland's outer gap (revealed by hover on the gap or Super+N)
    readonly property bool tucked: ShellState.tucked
    readonly property bool cavaMode: ShellState.isCollapsed && MediaService.isPlayingOrHeld && CavaService.available

    readonly property bool hasContextualActivity: MediaService.isPlayingOrHeld
        || AudioService.muted
        || ThemeService.dnd
        || (PowerBatteryService.hasBattery && PowerBatteryService.percentage <= 25 && !PowerBatteryService.charging)

    // Responsive target dimensions per state (all morphing smoothly within the single capsule)
    readonly property int targetWidth: {
        const maxW = Math.max(260, availWidth - 28);
        if (st === "collapsed") {
            if (cavaMode) return tucked ? 128 : Math.min(maxW, 184);
            if (tucked) return 64;
            if (hasContextualActivity) return Math.min(maxW, 168);
            return isNotch ? 138 : 122;
        }
        if (st === "osd")          return Math.min(maxW, 276);
        if (st === "notification") return Math.min(maxW, 404);
        if (st === "preview")      return Math.min(maxW, 356);
        if (st === "expanded")     return Math.min(maxW, 472);
        if (st === "home")         return Math.min(maxW, 700);
        if (st === "network")      return Math.min(maxW, 720);
        if (st === "activity")     return Math.min(maxW, 760);
        if (st === "display")      return Math.min(maxW, 760);
        if (st === "control")      return Math.min(maxW, 452);
        if (st === "launcher")     return Math.min(maxW, 564);
        if (st === "settings")     return Math.min(maxW, 468);
        return 122;
    }

    readonly property int targetHeight: {
        const maxH = Math.max(220, availHeight - 36);
        if (st === "collapsed")    return tucked ? Math.max(12, ThemeService.barHeight) : (isNotch ? 34 : 36);
        if (st === "osd")          return 44;
        if (st === "notification") {
            const hasActs = NotificationService.activeActions && NotificationService.activeActions.length > 0;
            const hasBody = NotificationService.activeBody && NotificationService.activeBody.length > 0;
            return hasActs ? 118 : (hasBody ? 94 : 76);
        }
        if (st === "preview")      return 82;
        if (st === "expanded")     return Math.min(maxH, Math.ceil(expandedView.contentHeight) + 64);
        if (st === "home")         return Math.min(maxH, Math.ceil(homeView.contentHeight) + 64);
        if (st === "network")      return Math.min(maxH, Math.ceil(networkView.contentHeight) + 64);
        if (st === "activity")     return Math.min(maxH, Math.ceil(activityView.contentHeight) + 64);
        if (st === "display")      return Math.min(maxH, Math.ceil(displayView.contentHeight) + 64);
        // Control Center hugs its content: header (42) + body margins (4 top, 14 bottom) + 16 breathing room
        if (st === "control")      return Math.min(maxH, Math.ceil(controlView.contentHeight) + 76);
        if (st === "launcher")     return Math.min(maxH, 476);
        if (st === "settings")     return Math.min(maxH, 492);
        return 36;
    }

    readonly property int topGap: tucked ? 0 : (isNotch ? 0 : 8)

    width: targetWidth
    height: targetHeight
    y: topGap

    Behavior on width {
        enabled: !ThemeService.reducedMotion
        SpringAnimation {
            spring: ThemeService.springVal
            damping: ThemeService.dampingVal
            epsilon: 0.25
        }
    }

    Behavior on height {
        enabled: !ThemeService.reducedMotion
        SpringAnimation {
            spring: ThemeService.springVal
            damping: ThemeService.dampingVal
            epsilon: 0.25
        }
    }

    Behavior on y {
        NumberAnimation { duration: ThemeService.animMed; easing.type: Easing.OutCubic }
    }

    SystemClock {
        id: sysClock
        precision: SystemClock.Minutes
    }

    readonly property string timeStr: Qt.formatTime(sysClock.date, "HH:mm")
    readonly property string dateStr: {
        const d = sysClock.date;
        const days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
        const months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
        return days[d.getDay()] + ", " + d.getDate() + " " + months[d.getMonth()];
    }

    // Control Center asked for a Wi-Fi password: continue in the Connectivity panel
    Connections {
        target: NetworkBluetoothService
        function onWifiPasswordForChanged() {
            if (NetworkBluetoothService.wifiPasswordFor.length > 0 && ShellState.current !== "network")
                ShellState.openState("network", "wifi");
        }
    }

    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape) {
            ShellState.handleEscape();
            event.accepted = true;
        }
    }

    // True shader-clipped rounded pill via Quickshell.Widgets.ClippingRectangle (HiDPI anti-aliased)
    ClippingRectangle {
        id: shellBody
        anchors.fill: parent
        antialiasing: true
        contentInsideBorder: true
        // While tucked only the clock text is visible: the capsule itself fades out
        color: root.tucked
            ? Qt.rgba(ThemeService.islandBg.r, ThemeService.islandBg.g, ThemeService.islandBg.b, 0.0)
            : ThemeService.islandBg
        border.pixelAligned: true
        border.width: 1
        border.color: {
            if (root.tucked) {
                return Qt.rgba(ThemeService.subtleBorder.r, ThemeService.subtleBorder.g, ThemeService.subtleBorder.b, 0.0);
            }
            if (ShellState.isNotifState) {
                return NotificationService.activeUrgency === 2
                    ? ThemeService.error
                    : Qt.rgba(ThemeService.accent.r, ThemeService.accent.g, ThemeService.accent.b, 0.72);
            }
            if (ShellState.isOsdState || ShellState.isInteractiveOpen) {
                return Qt.rgba(ThemeService.accent.r, ThemeService.accent.g, ThemeService.accent.b, 0.55);
            }
            return ThemeService.subtleBorder;
        }

        // Corner radius without lag: pill states use the LIVE height / 2 every frame (so the capsule
        // is always a perfect semicircle while the height springs, e.g. when revealing from the
        // tucked clock), and panel states use radiusLarge. Only the blend between the two styles
        // is animated, never the radius itself (animating it made the capsule look square-ish).
        readonly property bool pillStyle: ShellState.isCollapsed || ShellState.isOsdState

        property real panelness: pillStyle ? 0.0 : 1.0
        Behavior on panelness {
            enabled: !ThemeService.reducedMotion
            NumberAnimation { duration: ThemeService.animMed; easing.type: Easing.OutCubic }
        }

        readonly property real blendedRadius: (height / 2.0) * (1.0 - panelness) + ThemeService.radiusLarge * panelness
        readonly property real pillRadius: Math.max(0, Math.min(Math.min(width, height) / 2.0, blendedRadius))

        radius: pillRadius
        topLeftRadius: root.isNotch ? 0 : pillRadius
        topRightRadius: root.isNotch ? 0 : pillRadius
        bottomLeftRadius: pillRadius
        bottomRightRadius: pillRadius

        Behavior on color { ColorAnimation { duration: ThemeService.animMed } }

        // Non-stealing pointer hover sensor across the entire capsule (never blocks child buttons)
        HoverHandler {
            id: islandHover
            onHoveredChanged: ShellState.setPointerInside(hovered)
        }

        // Click / wheel handler for collapsed, preview & OSD capsule states
        MouseArea {
            id: capsuleSensor
            anchors.fill: parent
            enabled: ShellState.isCollapsed || ShellState.isPreview || ShellState.isOsdState
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            cursorShape: Qt.PointingHandCursor
            onClicked: function(mouse) {
                if (mouse.button === Qt.RightButton) {
                    ShellState.openState("control", "");
                } else if (mouse.button === Qt.MiddleButton) {
                    MediaService.togglePlaying();
                } else {
                    ShellState.openState("expanded", "");
                }
            }
            onWheel: function(wheel) {
                AudioService.stepVolume(wheel.angleDelta.y > 0 ? 5 : -5);
            }
        }

        // 0. CAVA AUDIO VISUALIZER (replaces all collapsed content while music is playing)
        Row {
            id: cavaVisualizer
            visible: root.cavaMode
            opacity: root.cavaMode ? 1.0 : 0.0
            anchors.centerIn: parent
            height: Math.max(12, parent.height - (root.tucked ? 6 : 12))
            spacing: 3

            Behavior on opacity { NumberAnimation { duration: ThemeService.animFast } }

            Repeater {
                model: CavaService.barCount
                delegate: Rectangle {
                    required property int index
                    readonly property real rawVal: (CavaService.values && index < CavaService.values.length)
                        ? CavaService.values[index] : 0
                    readonly property real norm: Math.max(0.10, Math.min(1.0, rawVal / 100.0))

                    anchors.verticalCenter: parent.verticalCenter
                    width: 4
                    height: Math.max(3, Math.round(cavaVisualizer.height * norm))
                    radius: 2
                    color: (index % 2 === 0) ? ThemeService.accent : ThemeService.accentSecondary

                    Behavior on height {
                        enabled: !ThemeService.reducedMotion
                        NumberAnimation { duration: 55; easing.type: Easing.OutQuad }
                    }
                }
            }
        }

        // 1. INTEGRATED OSD MORPH CONTENT (Volume & Brightness inside the pill)
        RowLayout {
            visible: ShellState.isOsdState
            opacity: ShellState.isOsdState ? 1.0 : 0.0
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            spacing: 10

            Behavior on opacity { NumberAnimation { duration: ThemeService.animFast } }

            Text {
                text: ShellState.osdKind === "brightness"
                    ? BrightnessService.iconGlyph
                    : AudioService.iconGlyph
                font.family: ThemeService.iconFont
                font.pixelSize: 18
                color: (ShellState.osdKind === "volume" && ShellState.osdMuted)
                    ? ThemeService.error
                    : ThemeService.accent
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: ShellState.osdKind === "brightness" ? "Brilho" : (ShellState.osdLabel || "Volume")
                        font.family: ThemeService.uiFont
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: ThemeService.textSecondary
                    }
                    Text {
                        text: (ShellState.osdKind === "volume" && ShellState.osdMuted)
                            ? "Muted"
                            : (ShellState.osdValue + "%")
                        font.family: ThemeService.monoFont
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: ThemeService.text
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 6
                    radius: 3
                    color: ThemeService.surfaceHover

                    Rectangle {
                        width: Math.max(0, Math.min(1, ShellState.osdValue / 100.0)) * parent.width
                        height: parent.height
                        radius: 3
                        color: (ShellState.osdKind === "volume" && ShellState.osdMuted)
                            ? ThemeService.textSecondary
                            : ThemeService.accent

                        Behavior on width { NumberAnimation { duration: ThemeService.animFast } }
                    }
                }
            }
        }

        // 2. TRUE DYNAMIC ISLAND NOTIFICATION MORPH CONTENT
        Item {
            id: notifMorphContainer
            visible: ShellState.isNotifState
            opacity: ShellState.isNotifState ? 1.0 : 0.0
            anchors.fill: parent

            Behavior on opacity { NumberAnimation { duration: ThemeService.animFast } }

            // Background click opens Control Center notification history
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: NotificationService.openActiveInCenter()
            }

            ColumnLayout {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: notifFuseTrack.top
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                anchors.topMargin: 10
                anchors.bottomMargin: 6
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    // Circular App / Urgency Badge
                    ClippingRectangle {
                        Layout.preferredWidth: 38
                        Layout.preferredHeight: 38
                        Layout.alignment: Qt.AlignTop
                        radius: 19
                        antialiasing: true
                        color: NotificationService.activeUrgency === 2
                            ? Qt.rgba(ThemeService.error.r, ThemeService.error.g, ThemeService.error.b, 0.22)
                            : ThemeService.accentMuted
                        border.width: 1
                        border.color: NotificationService.activeUrgency === 2 ? ThemeService.error : ThemeService.accent

                        Text {
                            anchors.centerIn: parent
                            text: NotificationService.activeUrgency === 2 ? "󰀦" : "󰂚"
                            font.family: ThemeService.iconFont
                            font.pixelSize: 18
                            color: NotificationService.activeUrgency === 2 ? ThemeService.error : ThemeService.accent
                        }
                    }

                    // Notification Header + Summary + Body
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                text: NotificationService.activeAppName || "Sistema"
                                font.family: ThemeService.uiFont
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                color: NotificationService.activeUrgency === 2 ? ThemeService.error : ThemeService.accent
                            }

                            Text {
                                text: "· " + NotificationService.activeTimestamp
                                font.family: ThemeService.monoFont
                                font.pixelSize: 10
                                color: ThemeService.textSecondary
                            }

                            Text {
                                visible: NotificationService.activePaused
                                text: "· pausado"
                                font.family: ThemeService.uiFont
                                font.pixelSize: 10
                                color: ThemeService.warning
                            }

                            Rectangle {
                                visible: NotificationService.unreadCount > 1
                                Layout.preferredHeight: 16
                                Layout.preferredWidth: extraCnt.implicitWidth + 10
                                radius: 8
                                color: ThemeService.surfaceHover

                                Text {
                                    id: extraCnt
                                    anchors.centerIn: parent
                                    text: "+" + (NotificationService.unreadCount - 1)
                                    font.family: ThemeService.monoFont
                                    font.pixelSize: 9
                                    color: ThemeService.text
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // Dismiss pill button
                            Rectangle {
                                Layout.preferredWidth: 22
                                Layout.preferredHeight: 22
                                radius: 11
                                color: dismissHover.containsMouse ? ThemeService.surfaceHover : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰅖"
                                    font.family: ThemeService.iconFont
                                    font.pixelSize: 12
                                    color: ThemeService.textSecondary
                                }

                                MouseArea {
                                    id: dismissHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: NotificationService.dismissActiveAlert()
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: NotificationService.activeSummary
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontBase
                            font.weight: Font.DemiBold
                            color: ThemeService.text
                        }

                        Text {
                            visible: NotificationService.activeBody.length > 0
                            Layout.fillWidth: true
                            maximumLineCount: 2
                            wrapMode: Text.Wrap
                            elide: Text.ElideRight
                            text: NotificationService.activeBody
                            font.family: ThemeService.uiFont
                            font.pixelSize: ThemeService.fontSmall
                            color: ThemeService.textSecondary
                        }
                    }
                }

                // Inline Notification Action Buttons (D-Bus actions)
                RowLayout {
                    visible: NotificationService.activeActions && NotificationService.activeActions.length > 0
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: NotificationService.activeActions
                        delegate: Rectangle {
                            required property var modelData
                            Layout.preferredHeight: 24
                            Layout.preferredWidth: Math.max(64, notifActLbl.implicitWidth + 18)
                            radius: 12
                            color: notifActMouse.containsMouse ? ThemeService.accent : ThemeService.surfaceHover
                            border.width: 1
                            border.color: notifActMouse.containsMouse ? ThemeService.accent : ThemeService.subtleBorder

                            Text {
                                id: notifActLbl
                                anchors.centerIn: parent
                                text: modelData.label
                                font.family: ThemeService.uiFont
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: notifActMouse.containsMouse ? ThemeService.accentText : ThemeService.text
                            }

                            MouseArea {
                                id: notifActMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: NotificationService.invokeAction(NotificationService.activeId, modelData.identifier)
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }
                }
            }

            // Smooth fuse countdown bar along bottom of rounded notification pill
            Rectangle {
                id: notifFuseTrack
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 3
                color: Qt.rgba(ThemeService.surfaceHover.r, ThemeService.surfaceHover.g, ThemeService.surfaceHover.b, 0.5)

                Rectangle {
                    width: parent.width * NotificationService.activeProgress
                    height: parent.height
                    radius: 1.5
                    color: NotificationService.activePaused
                        ? ThemeService.warning
                        : (NotificationService.activeUrgency === 2 ? ThemeService.error : ThemeService.accent)
                }
            }
        }

        // 3. PERSISTENT TOP HEADER BAR (Collapsed, Preview & Interactive Open states)
        Item {
            id: topHeader
            visible: !ShellState.isOsdState && !ShellState.isNotifState
            opacity: (visible && !root.cavaMode) ? 1.0 : 0.0
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            // Continuous height (no 36 → 42 jump) so the clock's vertical center never snaps
            height: Math.min(parent.height, 42)

            Behavior on opacity { NumberAnimation { duration: ThemeService.animFast } }

            // Persistent Clock Text. Positioning strategy (jitter-free):
            //  • font size is FIXED (fontMedium) → text width never changes mid-animation;
            //    visual size is driven by `scale` (distance-field text stays crisp).
            //  • x is a pure function of the live header width and an animated 0..1
            //    `leftness` factor, so while centered it tracks the morphing capsule
            //    exactly every frame instead of chasing it with a second spring.
            Text {
                id: clockIdentity
                text: root.timeStr
                font.family: ThemeService.monoFont
                font.pixelSize: ThemeService.fontMedium
                font.weight: Font.DemiBold
                transformOrigin: Item.Center
                // Accent tint while tucked signals unread notifications
                color: (root.tucked && (NotificationService.unreadCount > 0 || NotificationService.hasActiveAlert))
                    ? ThemeService.accent
                    : ThemeService.text
                style: root.tucked ? Text.Outline : Text.Normal
                styleColor: Qt.rgba(ThemeService.bg.r, ThemeService.bg.g, ThemeService.bg.b, 0.55)

                Behavior on color { ColorAnimation { duration: ThemeService.animMed } }

                // Visual size per state, expressed as a scale of the fixed font size
                readonly property real targetPx: root.tucked
                    ? Math.max(9, Math.min(ThemeService.fontSmall, ThemeService.barHeight - 4))
                    : (ShellState.isCollapsed ? ThemeService.fontBase : ThemeService.fontMedium)
                scale: targetPx / ThemeService.fontMedium
                Behavior on scale {
                    enabled: !ThemeService.reducedMotion
                    NumberAnimation { duration: ThemeService.animMed; easing.type: Easing.OutCubic }
                }

                // 0 = centered in the capsule, 1 = pinned to the left header slot
                property real leftness: (!ShellState.isCollapsed
                    || (root.hasContextualActivity && !root.tucked)) ? 1.0 : 0.0
                Behavior on leftness {
                    enabled: !ThemeService.reducedMotion
                    NumberAnimation { duration: ThemeService.animMed; easing.type: Easing.OutCubic }
                }

                // Extra offset so the *visual* (scaled) left edge lands on the 16px slot
                readonly property real scaleInset: width * (scale - 1.0) / 2.0
                readonly property real centeredX: (topHeader.width - width) / 2
                readonly property real leftX: 16 + scaleInset
                x: Math.round(centeredX + (leftX - centeredX) * leftness)
                y: Math.round((topHeader.height - height) / 2)
            }

            // Date label (visible in Preview & Interactive states)
            Text {
                visible: !ShellState.isCollapsed
                opacity: ShellState.isCollapsed ? 0.0 : 1.0
                anchors.left: clockIdentity.right
                anchors.leftMargin: 8 + clockIdentity.scaleInset
                anchors.verticalCenter: clockIdentity.verticalCenter
                text: root.dateStr
                font.family: ThemeService.uiFont
                font.pixelSize: ThemeService.fontSmall
                color: ThemeService.textSecondary

                Behavior on opacity { NumberAnimation { duration: ThemeService.animFast } }
            }

            // Contextual indicators on the right when Collapsed
            Row {
                visible: ShellState.isCollapsed && root.hasContextualActivity && !root.tucked
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Text {
                    visible: MediaService.isPlayingOrHeld
                    text: MediaService.isPlaying ? "󰎈" : "󰏤"
                    font.family: ThemeService.iconFont
                    font.pixelSize: 13
                    color: ThemeService.accent
                }

                Text {
                    visible: MediaService.isPlayingOrHeld
                    width: Math.min(76, implicitWidth)
                    elide: Text.ElideRight
                    text: MediaService.title
                    font.family: ThemeService.uiFont
                    font.pixelSize: 11
                    color: ThemeService.textSecondary
                }

                Text {
                    visible: AudioService.muted
                    text: "󰝟"
                    font.family: ThemeService.iconFont
                    font.pixelSize: 13
                    color: ThemeService.error
                }

                Text {
                    visible: ThemeService.dnd
                    text: "󰂛"
                    font.family: ThemeService.iconFont
                    font.pixelSize: 12
                    color: ThemeService.warning
                }

                Text {
                    visible: PowerBatteryService.hasBattery && PowerBatteryService.percentage <= 25 && !PowerBatteryService.charging
                    text: PowerBatteryService.batteryGlyph
                    font.family: ThemeService.iconFont
                    font.pixelSize: 13
                    color: ThemeService.error
                }
            }

            // Header navigation pills & Close button when Interactive Open
            RowLayout {
                visible: ShellState.isInteractiveOpen
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3

                Repeater {
                    model: [
                        { icon: Icons.home,      st: "home",     tab: "",           tip: "Home" },
                        { icon: Icons.dashboard, st: "expanded", tab: "",           tip: "Dashboard" },
                        { icon: Icons.wifi(100, false), st: "network", tab: "",     tip: "Connectivity" },
                        { icon: Icons.chart,     st: "activity", tab: "",           tip: "Activity" },
                        { icon: Icons.monitors,  st: "display",  tab: "",           tip: "Displays" },
                        { icon: "󰍉", st: "launcher", tab: "apps",       tip: "Apps" },
                        { icon: "󰏘", st: "launcher", tab: "themes",     tip: "Themes" },
                        { icon: "󰸉", st: "launcher", tab: "wallpapers", tip: "Wallpapers" },
                        { icon: "󰒓", st: "control",  tab: "",           tip: "Control" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool active: ShellState.current === modelData.st
                            && (!modelData.tab || ShellState.launcherTab === modelData.tab)
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        radius: 13
                        color: active ? ThemeService.accent : (hdrBtn.containsMouse ? ThemeService.surfaceHover : "transparent")

                        Text {
                            anchors.centerIn: parent
                            text: modelData.icon
                            font.family: ThemeService.iconFont
                            font.pixelSize: 13
                            color: parent.active ? ThemeService.accentText : ThemeService.textSecondary
                        }

                        MouseArea {
                            id: hdrBtn
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ShellState.openState(modelData.st, modelData.tab)
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 26
                    radius: 13
                    color: closeHover.containsMouse ? ThemeService.surfaceHover : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "󰅖"
                        font.family: ThemeService.iconFont
                        font.pixelSize: 13
                        color: ThemeService.textSecondary
                    }

                    MouseArea {
                        id: closeHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ShellState.closeAll()
                    }
                }
            }
        }

        // 4. HOVER PREVIEW CONTENT
        RowLayout {
            visible: ShellState.isPreview
            opacity: ShellState.isPreview ? 1.0 : 0.0
            anchors.top: topHeader.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            anchors.bottomMargin: 10
            spacing: 10

            Behavior on opacity { NumberAnimation { duration: ThemeService.animFast } }

            Text {
                visible: MediaService.isPlayingOrHeld
                text: MediaService.isPlaying ? "󰎈" : "󰏤"
                font.family: ThemeService.iconFont
                font.pixelSize: 15
                color: ThemeService.accent
            }

            // Validated macOS-style SF Wi-Fi icon (2 concentric rounded arcs + dot = 3 levels, or slash when disabled)
            Canvas {
                id: islandHoverWifiCanvas
                visible: !MediaService.isPlayingOrHeld
                Layout.preferredWidth: 16
                Layout.preferredHeight: 13
                Layout.alignment: Qt.AlignVCenter
                width: 16
                height: 13
                antialiasing: true

                readonly property bool enabledOn: NetworkBluetoothService.wifiAvailable && NetworkBluetoothService.wifiEnabled
                readonly property bool connected: NetworkBluetoothService.wifiConnected
                readonly property int signal: NetworkBluetoothService.wifiSignal
                readonly property color fg: ThemeService.accent
                readonly property color fgDim: Qt.rgba(ThemeService.textSecondary.r, ThemeService.textSecondary.g, ThemeService.textSecondary.b, 0.35)

                onEnabledOnChanged: requestPaint()
                onConnectedChanged: requestPaint()
                onSignalChanged: requestPaint()
                onFgChanged: requestPaint()
                onFgDimChanged: requestPaint()

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    const cx = width / 2;
                    const cy = height - 2.3;
                    const startA = -Math.PI * 0.76;
                    const endA   = -Math.PI * 0.24;

                    ctx.lineCap = "round";
                    ctx.lineWidth = 1.7;

                    const radii = [8.1, 4.6];
                    const thresholds = [65, 30];
                    for (let i = 0; i < 2; i++) {
                        const lit = enabledOn && connected && signal >= thresholds[i];
                        ctx.strokeStyle = lit ? fg : fgDim;
                        ctx.beginPath();
                        ctx.arc(cx, cy, radii[i], startA, endA);
                        ctx.stroke();
                    }

                    ctx.fillStyle = (enabledOn && connected) ? fg : fgDim;
                    ctx.beginPath();
                    ctx.arc(cx, cy - 0.35, 1.55, 0, Math.PI * 2);
                    ctx.fill();

                    if (!enabledOn) {
                        ctx.strokeStyle = ThemeService.textSecondary;
                        ctx.lineWidth = 1.55;
                        ctx.beginPath();
                        ctx.moveTo(2.8, 1.4);
                        ctx.lineTo(width - 2.8, height - 1.4);
                        ctx.stroke();
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: MediaService.isPlayingOrHeld
                    ? (MediaService.title + " — " + MediaService.artist)
                    : ((NetworkBluetoothService.wifiConnected ? NetworkBluetoothService.wifiSsid : "Offline")
                        + " · WS " + ((Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id) ? Hyprland.focusedWorkspace.id : 1)
                        + " · " + ThemeService.themeName)
                font.family: ThemeService.uiFont
                font.pixelSize: ThemeService.fontSmall
                color: ThemeService.text
            }

            Text {
                text: PowerBatteryService.hasBattery
                    ? (PowerBatteryService.batteryGlyph + " " + PowerBatteryService.percentage + "%")
                    : (AudioService.iconGlyph + " " + AudioService.volumePercent + "%")
                font.family: ThemeService.iconFont
                font.pixelSize: ThemeService.fontTiny
                color: ThemeService.textSecondary
            }
        }

        // 5. INTERACTIVE BODY CONTAINER
        Item {
            id: bodyContainer
            visible: ShellState.isInteractiveOpen
            opacity: ShellState.isInteractiveOpen ? 1.0 : 0.0
            anchors.top: topHeader.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            anchors.bottomMargin: 14
            anchors.topMargin: 4

            Behavior on opacity { NumberAnimation { duration: ThemeService.animFast } }

            DisplayView {
                id: displayView
                anchors.fill: parent
                visible: ShellState.current === "display"
            }

            ActivityView {
                id: activityView
                anchors.fill: parent
                visible: ShellState.current === "activity"
            }

            NetworkView {
                id: networkView
                anchors.fill: parent
                visible: ShellState.current === "network"
            }

            HomeView {
                id: homeView
                anchors.fill: parent
                visible: ShellState.current === "home"
            }

            ExpandedView {
                id: expandedView
                anchors.fill: parent
                visible: ShellState.current === "expanded"
            }

            ControlCenterView {
                id: controlView
                anchors.fill: parent
                visible: ShellState.current === "control"
            }

            LauncherRailView {
                anchors.fill: parent
                visible: ShellState.current === "launcher"
            }


        }
    }
}
