import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."

// ============================================================
// Twili Shell - SessionModal (In-Notch Left Island Session Panel)
// Born directly from leftNotch via Bar.qml (no separate window/card).
// - 5 actions in a row: Lock, Suspend, Logout, Reboot, Shutdown.
// - User & uptime in one header line.
// - Destructive actions require a 2nd press within 4 s ("Pulsa otra vez").
// - Ignores key auto-repeat so holding the open shortcut never fires anything.
// ============================================================

Item {
    id: root
    objectName: "session_panel"

    property bool active: false
    property string pendingConfirmId: ""
    property int focusedIndex: 0
    property string uptimeString: "--"

    focus: true

    onActiveChanged: {
        if (root.active) {
            root.pendingConfirmId = "";
            root.focusedIndex = 0;
            root.reloadUptime();
            Qt.callLater(function() {
                if (root.active) root.forceActiveFocus();
            });
        } else {
            confirmTimer.stop();
            root.pendingConfirmId = "";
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
        onTriggered: root.pendingConfirmId = ""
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

    function close() {
        Popups.close("session");
    }

    function triggerAction(item) {
        if (!item) return;
        if (item.critical) {
            if (root.pendingConfirmId === item.id) {
                root.pendingConfirmId = "";
                confirmTimer.stop();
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

    Keys.onPressed: event => {
        if (!root.active) return;
        // Ignore held keys (e.g. holding the shortcut that opened the panel)
        if (event.isAutoRepeat) {
            event.accepted = true;
            return;
        }
        if (event.modifiers & Qt.MetaModifier) return;

        if (event.key === Qt.Key_Escape) {
            if (root.pendingConfirmId !== "") {
                root.pendingConfirmId = "";
                confirmTimer.stop();
            } else {
                root.close();
            }
            event.accepted = true;
        } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab) {
            root.focusedIndex = (root.focusedIndex + root.actions.length - 1) % root.actions.length;
            root.pendingConfirmId = "";
            confirmTimer.stop();
            event.accepted = true;
        } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab) {
            root.focusedIndex = (root.focusedIndex + 1) % root.actions.length;
            root.pendingConfirmId = "";
            confirmTimer.stop();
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

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        anchors.topMargin: 12
        anchors.bottomMargin: 14
        spacing: 12

        // Single-line header: icon, user@host, uptime
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: "󰣇"
                font.family: Theme.iconFont
                font.pixelSize: 15
                color: Theme.accent
            }

            Text {
                text: root.userHost
                font.family: Theme.fontDisplay
                font.pixelSize: Theme.fsBody
                font.weight: Font.DemiBold
                color: Theme.textPrimary
                elide: Text.ElideRight
            }

            Text {
                text: "·"
                font.pixelSize: Theme.fsLabel
                color: Theme.textMuted
            }

            Text {
                Layout.fillWidth: true
                text: I18n.t("session_uptime") + ": " + root.uptimeString
                font.family: Theme.fontMono
                font.pixelSize: Theme.fsLabel
                color: Theme.textSecondary
                elide: Text.ElideRight
            }
        }

        // 5 actions in a row
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8

            Repeater {
                model: root.actions

                delegate: Rectangle {
                    id: actionCard
                    required property var modelData
                    required property int index

                    readonly property bool isFocused: root.focusedIndex === actionCard.index
                    readonly property bool isPending: root.pendingConfirmId === actionCard.modelData.id

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: Theme.radiusL
                    Accessible.role: Accessible.Button
                    Accessible.name: actionCard.isPending
                        ? (I18n.lang === "es" ? "Pulsa otra vez" : "Press again")
                        : actionCard.modelData.label

                    color: actionCard.isPending
                        ? Theme.error
                        : (actionCard.isFocused || cardHover.hovered ? Theme.surfaceHigh : Theme.cardBackground)

                    border.width: (actionCard.isFocused && !actionCard.isPending) ? 2 : 0
                    border.color: Theme.accent

                    Behavior on color { ColorAnimation { duration: Theme.animFast } }

                    ColumnLayout {
                        anchors.centerIn: parent
                        width: parent.width - 10
                        spacing: 6

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: actionCard.modelData.icon
                            font.family: Theme.iconFont
                            font.pixelSize: 28
                            color: actionCard.isPending
                                ? Theme.textOnPrimary
                                : (actionCard.isFocused ? Theme.accent : Theme.textPrimary)
                        }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: actionCard.isPending
                                ? (I18n.lang === "es" ? "Pulsa otra vez" : "Press again")
                                : actionCard.modelData.label
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsCaption
                            font.weight: Font.DemiBold
                            color: actionCard.isPending ? Theme.textOnPrimary : Theme.textPrimary
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            implicitHeight: 20
                            implicitWidth: 28
                            radius: Theme.radiusS
                            color: actionCard.isPending
                                ? Qt.rgba(Theme.textOnPrimary.r, Theme.textOnPrimary.g, Theme.textOnPrimary.b, 0.20)
                                : (actionCard.isFocused ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : Theme.itemHover)

                            Text {
                                anchors.centerIn: parent
                                text: actionCard.modelData.key
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.fsCaption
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
                            if (cardHover.hovered) root.focusedIndex = actionCard.index;
                        }
                    }

                    TapHandler {
                        onTapped: root.triggerAction(actionCard.modelData)
                    }
                }
            }
        }
    }
}
