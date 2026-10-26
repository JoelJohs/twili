import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Notifications

// ============================================================
// Twili Shell Notifications Server & Toast Overlay
// Features:
// - Implements native FreeDesktop NotificationServer in Quickshell.
// - Fixed-size overlay layer at top-right.
// - Input mask restricted strictly to the visible notification card.
// - Single-shot dismiss timer (auto-close after 5s).
// - History persisted to $XDG_STATE_HOME/twili/notifications.json
//   with debounced (2s) and atomic (.tmp -> rename) async write.
// - Bell and close icons using tokenized Symbols Nerd Font.
// ============================================================

PanelWindow {
    id: root

    readonly property string iconFont: "Symbols Nerd Font"
    readonly property string historyPath: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/twili/notifications.json"

    WlrLayershell.namespace: "twili:notifications"
    WlrLayershell.layer: WlrLayer.Overlay

    anchors {
        top: true
        right: true
    }
    margins {
        top: 48
        right: 16
    }

    implicitWidth: 360
    implicitHeight: 400
    color: "transparent"
    visible: toastVisible

    mask: Region {
        item: root.toastVisible ? toastCard : null
    }

    // ── Toast State ───────────────────────────────────────────
    property bool dnd: false
    property bool toastVisible: false
    property string toastAppName: ""
    property string toastSummary: ""
    property string toastBody: ""
    property string toastUrgency: "normal"

    // ── Single-shot auto-dismiss timer ────────────────────────
    Timer {
        id: dismissTimer
        interval: 5000
        repeat: false
        running: false
        onTriggered: {
            root.toastVisible = false;
        }
    }

    // ── History & Persistence ─────────────────────────────────
    property var history: []
    property string pendingJson: ""
    property int notifCounter: 0

    Timer {
        id: saveDebounceTimer
        interval: 2000
        repeat: false
        running: false
        onTriggered: {
            root.flushHistoryToDisk();
        }
    }

    Process {
        id: saveProcess
        command: [
            "sh", "-c",
            "mkdir -p \"$(dirname \"$1\")\" && cat > \"$1.tmp\" && mv -f \"$1.tmp\" \"$1\"",
            "--",
            root.historyPath
        ]
        stdinEnabled: true
        running: false

        onRunningChanged: {
            if (running) {
                write(root.pendingJson);
                stdinEnabled = false;
            }
        }
    }

    function flushHistoryToDisk() {
        root.pendingJson = JSON.stringify(root.history, null, 2);
        saveProcess.running = false;
        saveProcess.stdinEnabled = true;
        saveProcess.running = true;
    }

    // Load existing history on startup
    FileView {
        id: historyLoader
        path: root.historyPath
        printErrors: false
        onLoaded: {
            try {
                var parsed = JSON.parse(text());
                if (Array.isArray(parsed)) {
                    root.history = parsed;
                }
            } catch (e) {
                root.history = [];
            }
        }
    }

    // ── FreeDesktop Notification Server ───────────────────────
    NotificationServer {
        id: server

        keepOnReload: false
        actionsSupported: true
        bodyHyperlinksSupported: true
        bodyImagesSupported: true
        bodyMarkupSupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: notif => {
            notif.tracked = true;

            root.notifCounter++;
            var uniqueId = Date.now() * 1000 + (root.notifCounter % 1000);

            var entry = {
                "id": uniqueId,
                "time": Date.now(),
                "appName": notif.appName || "Sistema",
                "summary": notif.summary || "",
                "body": notif.body || "",
                "urgency": notif.urgency ? notif.urgency.toString() : "normal"
            };

            // Keep up to 100 notifications in history
            var updated = [entry].concat(root.history);
            if (updated.length > 100) {
                updated = updated.slice(0, 100);
            }
            root.history = updated;
            saveDebounceTimer.restart();

            // Display toast if Do Not Disturb is inactive
            if (!root.dnd) {
                root.toastAppName = entry.appName;
                root.toastSummary = entry.summary;
                root.toastBody = entry.body;
                root.toastUrgency = entry.urgency;
                root.toastVisible = true;
                dismissTimer.restart();
            }
        }
    }

    // ── UI Card ───────────────────────────────────────────────
    Rectangle {
        id: toastCard
        anchors.top: parent.top
        anchors.right: parent.right
        width: 360
        implicitHeight: cardContent.implicitHeight + 24
        radius: 12
        color: Theme.surface
        border.color: root.toastUrgency === "critical" ? Theme.error : Theme.outlineVariant
        border.width: root.toastUrgency === "critical" ? 2 : 1

        ColumnLayout {
            id: cardContent
            anchors.fill: parent
            anchors.margins: 12
            spacing: 6

            // Header (Bell Icon, App Name, Close Button)
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    font.family: root.iconFont
                    font.pixelSize: 14
                    color: root.toastUrgency === "critical" ? Theme.error : Theme.primary
                    text: "󰂚"
                }

                Text {
                    Layout.fillWidth: true
                    text: root.toastAppName
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.textOnSurfaceVariant
                    elide: Text.ElideRight
                }

                MouseArea {
                    id: closeBtn
                    Layout.preferredWidth: 20
                    Layout.preferredHeight: 20
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.toastVisible = false;
                    }

                    Text {
                        anchors.centerIn: parent
                        font.family: root.iconFont
                        font.pixelSize: 13
                        color: closeBtn.containsMouse ? Theme.error : Theme.textOnSurfaceVariant
                        text: "󰅖"
                    }
                }
            }

            // Summary (Title)
            Text {
                Layout.fillWidth: true
                text: root.toastSummary
                font.pixelSize: 13
                font.bold: true
                color: Theme.textOnSurface
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                visible: text.length > 0
            }

            // Body
            Text {
                Layout.fillWidth: true
                text: root.toastBody
                font.pixelSize: 12
                color: Theme.textOnSurfaceVariant
                wrapMode: Text.Wrap
                maximumLineCount: 4
                elide: Text.ElideRight
                visible: text.length > 0
            }
        }
    }
}
