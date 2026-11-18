import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../../"

// ============================================================
// Twili Shell - Bento ProfileCard
// Displays user avatar on the left, username, DE and uptime on right.
// Matches Brain_Shell layout reference.
// ============================================================

Rectangle {
    id: root

    radius: Theme.cornerRadius
    color: Theme.cardBackground
    border.color: Theme.cardBorder
    border.width: 1
    clip: true
    onVisibleChanged: if (visible) uptimeProc.running = true

    property string username: Quickshell.env("USER") || "user"
    property string hostname: "twili"
    property string uptimeStr: ""
    readonly property string facePath: (Quickshell.env("HOME") || "") + "/.face"

    Process {
        id: hostProc
        command: ["bash", "-c", "cat /etc/hostname 2>/dev/null || uname -n"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                var h = data.trim();
                if (h) root.hostname = h;
            }
        }
    }

    Process {
        id: uptimeProc
        command: ["cat", "/proc/uptime"]
        running: root.visible
        stdout: SplitParser {
            onRead: data => {
                var sec = parseFloat(data.trim().split(" ")[0]);
                if (!isNaN(sec) && sec >= 0) {
                    var d = Math.floor(sec / 86400);
                    var h = Math.floor((sec % 86400) / 3600);
                    var m = Math.floor((sec % 3600) / 60);
                    var parts = [];
                    if (d > 0) parts.push(d + "d");
                    if (h > 0 || d > 0) parts.push(h + "h");
                    parts.push(m + "m");
                    root.uptimeStr = parts.join(" ");
                }
            }
        }
    }

    Timer {
        interval: 60000
        repeat: true
        running: root.visible
        onTriggered: uptimeProc.running = true
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 12

        // Circular Avatar on the Left
        Rectangle {
            width: 52
            height: 52
            radius: 26
            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.15)
            border.color: Theme.accent
            border.width: 2
            clip: true

            Image {
                id: avatarImg
                anchors.fill: parent
                source: "file://" + root.facePath
                fillMode: Image.PreserveAspectCrop
                visible: status === Image.Ready
            }

            Text {
                anchors.centerIn: parent
                visible: avatarImg.status !== Image.Ready
                font.family: "Symbols Nerd Font"
                font.pixelSize: 26
                color: Theme.accent
                text: "󰄛"
            }
        }

        // Info Column on the Right
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3

            // Username
            Text {
                Layout.fillWidth: true
                text: root.username
                font.family: Theme.fontDisplay
                font.pixelSize: 14
                font.bold: true
                color: Theme.textPrimary
                elide: Text.ElideRight
            }

            // Desktop Environment / Distro
            RowLayout {
                spacing: 4
                Text {
                    font.family: "Symbols Nerd Font"
                    font.pixelSize: 11
                    color: Theme.textSecondary
                    text: "󰣇"
                }
                Text {
                    text: "Hyprland"
                    font.family: Theme.fontDisplay
                    font.pixelSize: 11
                    color: Theme.textSecondary
                }
            }

            // Uptime Pill
            RowLayout {
                visible: root.uptimeStr.length > 0
                spacing: 4

                Text {
                    font.family: "Symbols Nerd Font"
                    font.pixelSize: 11
                    color: Theme.accent
                    text: "󰔚"
                }

                Text {
                    text: root.uptimeStr
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    color: Theme.accent
                }
            }
        }
    }
}
