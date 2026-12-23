import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import ".."

// ============================================================
// Twili Shell - SessionModal (Powermenu / Session Bento Modal)
// Features:
// - Bento Liquid Glass centered dialog (zero FBOs).
// - Zero-fork uptime telemetry via FileView on /proc/uptime.
// - 5 interactive action cards: Lock, Suspend, Logout, Reboot, Shutdown.
// - Anti-misclick confirmation for destructive actions.
// - Full keyboard navigation (Arrows, Tab, Enter, Direct keys, Esc).
// - IPC trigger via target: "session".
// ============================================================

PanelWindow {
    id: root

    property var quickSettingsRef: null
    property var dynamicIslandRef: null
    property var launcherRef: null
    property var workspaceOverviewRef: null
    property var settingsRef: null

    property bool sessionVisible: false
    property bool windowVisible: false
    property string pendingConfirmId: ""
    property int focusedIndex: 0
    property string uptimeString: "--"

    WlrLayershell.namespace: "twili:session"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: root.sessionVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: root.sessionVisible || root.windowVisible

    mask: Region {
        item: (root.sessionVisible || root.windowVisible) ? backdropArea : null
    }

    Timer {
        id: closeTimer
        interval: 180
        repeat: false
        onTriggered: {
            root.windowVisible = false;
        }
    }

    FileView {
        id: uptimeFile
        path: "/proc/uptime"
        watchChanges: false
    }

    Timer {
        id: confirmTimer
        interval: 4000
        repeat: false
        onTriggered: {
            root.pendingConfirmId = "";
        }
    }

    readonly property var actions: [
        { id: "lock",     label: I18n.t("session_lock"),     icon: "󰌾", key: "L", critical: false, command: ["sh", "-c", "quickshell ipc call lock lock || hyprlock"] },
        { id: "suspend",  label: I18n.t("session_suspend"),  icon: "󰤄", key: "S", critical: false, command: ["systemctl", "suspend"] },
        { id: "logout",   label: I18n.t("session_logout"),   icon: "󰍃", key: "E", critical: true,  command: ["hyprctl", "dispatch", "hl.dsp.exit()"] },
        { id: "reboot",   label: I18n.t("session_reboot"),   icon: "󰜉", key: "R", critical: true,  command: ["systemctl", "reboot"] },
        { id: "shutdown", label: I18n.t("session_shutdown"), icon: "󰐥", key: "P", critical: true,  command: ["systemctl", "poweroff"] }
    ]

    readonly property string userHost: (Quickshell.env("USER") || "usuario") + " @ " + (Quickshell.env("HOSTNAME") || "twili")

    function reloadUptime() {
        uptimeFile.reload();
        var raw = uptimeFile.text();
        if (!raw || raw.trim() === "") {
            root.uptimeString = "--";
            return;
        }
        var totalSecs = Math.floor(parseFloat(raw.trim().split(" ")[0]) || 0);
        var days = Math.floor(totalSecs / 86400);
        var hours = Math.floor((totalSecs % 86400) / 3600);
        var mins = Math.floor((totalSecs % 3600) / 60);

        if (days > 0) {
            root.uptimeString = days + "d " + hours + "h " + mins + "m";
        } else if (hours > 0) {
            root.uptimeString = hours + "h " + mins + "m";
        } else {
            root.uptimeString = mins + "m";
        }
    }

    function open() {
        if (root.quickSettingsRef && root.quickSettingsRef.quickSettingsVisible) {
            root.quickSettingsRef.close();
        }
        if (root.dynamicIslandRef && root.dynamicIslandRef.currentState !== "idle") {
            root.dynamicIslandRef.currentState = "idle";
        }
        if (root.launcherRef && root.launcherRef.launcherVisible) {
            root.launcherRef.close();
        }
        if (root.settingsRef && root.settingsRef.settingsVisible) {
            root.settingsRef.close();
        }
        closeTimer.stop();
        root.pendingConfirmId = "";
        root.focusedIndex = 0;
        root.reloadUptime();
        root.windowVisible = true;
        root.sessionVisible = true;
        cardBody.forceActiveFocus();
    }

    function close() {
        confirmTimer.stop();
        root.pendingConfirmId = "";
        root.sessionVisible = false;
        closeTimer.restart();
    }

    function toggle() {
        if (root.sessionVisible) {
            root.close();
        } else {
            root.open();
        }
    }

    function triggerAction(item) {
        if (!item) return;
        if (item.critical) {
            if (root.pendingConfirmId === item.id) {
                root.pendingConfirmId = "";
                root.close();
                Quickshell.execDetached(item.command);
            } else {
                root.pendingConfirmId = item.id;
                confirmTimer.restart();
            }
        } else {
            root.close();
            Quickshell.execDetached(item.command);
        }
    }

    IpcHandler {
        target: "session"
        function toggle() { root.toggle(); }
        function open() { root.open(); }
        function close() { root.close(); }
        function show() { root.open(); }
        function hide() { root.close(); }
    }

    // ── Full-Screen Backdrop Area ────────────────────────────
    MouseArea {
        id: backdropArea
        anchors.fill: parent
        onClicked: root.close()

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0.0, 0.0, 0.0, 0.55)
        }
    }

    // ── Centered Bento Liquid Glass Card ─────────────────────
    Rectangle {
        id: cardBody
        anchors.centerIn: parent
        width: 630
        height: cardCol.implicitHeight + 36
        radius: Theme.cornerRadius
        color: Qt.rgba(Theme.surfaceContainer.r, Theme.surfaceContainer.g, Theme.surfaceContainer.b, 0.94)
        border.width: 1
        border.color: Theme.cardBorder

        // 1px Specular Top Bevel Highlight
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1
            radius: Theme.cornerRadius
            color: Qt.rgba(1.0, 1.0, 1.0, 0.16)
        }

        scale: root.sessionVisible ? 1.0 : 0.95
        opacity: root.sessionVisible ? 1.0 : 0.0

        Behavior on scale {
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }

        Behavior on opacity {
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }

        focus: true
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                if (root.pendingConfirmId !== "") {
                    root.pendingConfirmId = "";
                    confirmTimer.stop();
                } else {
                    root.close();
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_Left) {
                root.focusedIndex = (root.focusedIndex + 4) % root.actions.length;
                root.pendingConfirmId = "";
                event.accepted = true;
            } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab) {
                root.focusedIndex = (root.focusedIndex + 1) % root.actions.length;
                root.pendingConfirmId = "";
                event.accepted = true;
            } else if (event.key === Qt.Key_Backtab) {
                root.focusedIndex = (root.focusedIndex + 4) % root.actions.length;
                root.pendingConfirmId = "";
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                root.triggerAction(root.actions[root.focusedIndex]);
                event.accepted = true;
            } else if (event.key === Qt.Key_L) {
                root.focusedIndex = 0;
                root.triggerAction(root.actions[0]);
                event.accepted = true;
            } else if (event.key === Qt.Key_S) {
                root.focusedIndex = 1;
                root.triggerAction(root.actions[1]);
                event.accepted = true;
            } else if (event.key === Qt.Key_E) {
                root.focusedIndex = 2;
                root.triggerAction(root.actions[2]);
                event.accepted = true;
            } else if (event.key === Qt.Key_R) {
                root.focusedIndex = 3;
                root.triggerAction(root.actions[3]);
                event.accepted = true;
            } else if (event.key === Qt.Key_P) {
                root.focusedIndex = 4;
                root.triggerAction(root.actions[4]);
                event.accepted = true;
            }
        }

        // Prevent mouse clicks on card from bubbling to backdrop
        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            id: cardCol
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 18
            spacing: 16

            // ── Header: Identity, Uptime & Close Button ──────
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "󰣇"
                    font.family: Theme.iconFont
                    font.pixelSize: 16
                    color: Theme.accent
                }

                Text {
                    text: root.userHost
                    font.family: Theme.fontDisplay
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: Theme.textPrimary
                }

                Text {
                    text: "•"
                    font.pixelSize: 12
                    color: Theme.textSecondary
                }

                Text {
                    text: I18n.t("session_uptime") + ": " + root.uptimeString
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    color: Theme.textSecondary
                }

                Item {
                    Layout.fillWidth: true
                }

                Rectangle {
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 26
                    radius: 13
                    color: closeHover.hovered ? Theme.itemHover : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 12
                        color: Theme.textSecondary
                    }

                    HoverHandler {
                        id: closeHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        onTapped: root.close()
                    }
                }
            }

            // Subtle divider
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Theme.cardBorder
            }

            // ── 5 Action Cards (Repeater) ────────────────────
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Repeater {
                    model: root.actions

                    delegate: Rectangle {
                        id: actionCard
                        required property var modelData
                        required property int index

                        readonly property bool isFocused: root.focusedIndex === actionCard.index
                        readonly property bool isPending: root.pendingConfirmId === actionCard.modelData.id

                        Layout.fillWidth: true
                        Layout.preferredHeight: 124
                        radius: 12

                        color: actionCard.isPending
                            ? Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, 0.22)
                            : (actionCard.isFocused || cardHover.hovered ? Theme.surfaceHigh : Theme.cardBackground)

                        border.width: (actionCard.isFocused || actionCard.isPending) ? 2 : 1
                        border.color: actionCard.isPending
                            ? Theme.error
                            : (actionCard.isFocused ? Theme.accent : Theme.cardBorder)

                        scale: cardHover.hovered ? 1.02 : 1.0

                        Behavior on color {
                            ColorAnimation { duration: 140 }
                        }
                        Behavior on border.color {
                            ColorAnimation { duration: 140 }
                        }
                        Behavior on scale {
                            NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 8

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: actionCard.modelData.icon
                                font.family: Theme.iconFont
                                font.pixelSize: 30
                                color: actionCard.isPending
                                    ? Theme.error
                                    : (actionCard.isFocused ? Theme.accent : Theme.textPrimary)
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: actionCard.modelData.label
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: actionCard.isPending ? Theme.error : Theme.textPrimary
                            }

                            // Physical Keycap Badge
                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredHeight: 20
                                Layout.preferredWidth: 32
                                radius: 5
                                color: actionCard.isPending
                                    ? Theme.error
                                    : (actionCard.isFocused ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : Theme.surfaceLow)
                                border.width: 1
                                border.color: actionCard.isPending ? Theme.error : Theme.cardBorder

                                Text {
                                    anchors.centerIn: parent
                                    text: actionCard.modelData.key
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                    color: actionCard.isPending
                                        ? Theme.textOnPrimary
                                        : (actionCard.isFocused ? Theme.accent : Theme.textSecondary)
                                }
                            }
                        }

                        HoverHandler {
                            id: cardHover
                            cursorShape: Qt.PointingHandCursor
                            onHoveredChanged: {
                                if (cardHover.hovered) {
                                    root.focusedIndex = actionCard.index;
                                }
                            }
                        }

                        TapHandler {
                            onTapped: root.triggerAction(actionCard.modelData)
                        }
                    }
                }
            }

            // ── Footer Hint / Confirmation Bar ───────────────
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 28
                radius: 6
                color: root.pendingConfirmId !== ""
                    ? Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, 0.16)
                    : "transparent"

                Behavior on color {
                    ColorAnimation { duration: 140 }
                }

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        visible: root.pendingConfirmId !== ""
                        text: "⚠"
                        font.family: Theme.iconFont
                        font.pixelSize: 12
                        color: Theme.error
                    }

                    Text {
                        text: root.pendingConfirmId !== ""
                            ? I18n.t("session_confirm")
                            : I18n.t("session_nav_hint")
                        font.family: Theme.fontDisplay
                        font.pixelSize: 11
                        font.weight: root.pendingConfirmId !== "" ? Font.Bold : Font.Normal
                        color: root.pendingConfirmId !== "" ? Theme.error : Theme.textSecondary
                    }
                }
            }
        }
    }
}
