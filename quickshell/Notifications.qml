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
// - Single-shot dismiss timer (auto-close after 5s), paused on hover.
// - Rich notification actions, app icons, and images support.
// - Quick copy body to clipboard (wl-copy) and manual dismiss.
// - History persisted to $XDG_STATE_HOME/twili/notifications.json
//   with debounced (2s) and atomic (.tmp -> rename) async write.
// - Icons using tokenized Symbols Nerd Font.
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
    property string toastAppIcon: ""
    property string toastImage: ""
    property string toastSummary: ""
    property string toastBody: ""
    property string toastUrgency: "normal"
    property var toastActions: []

    // ── Single-shot auto-dismiss timer (paused on hover) ──────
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

            var actionList = [];
            if (notif.actions) {
                for (var i = 0; i < notif.actions.length; i++) {
                    var a = notif.actions[i];
                    actionList.push({
                        "id": a.id || ("act_" + i),
                        "text": a.text || a.label || "Acción",
                        "actionRef": a
                    });
                }
            }

            var entry = {
                "id": uniqueId,
                "time": Date.now(),
                "appName": notif.appName || "Sistema",
                "appIcon": notif.appIcon || notif.icon || "",
                "image": notif.image || "",
                "summary": notif.summary || "",
                "body": notif.body || "",
                "urgency": notif.urgency ? notif.urgency.toString() : "normal",
                "actions": actionList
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
                root.toastAppIcon = entry.appIcon;
                root.toastImage = entry.image;
                root.toastSummary = entry.summary;
                root.toastBody = entry.body;
                root.toastUrgency = entry.urgency;
                root.toastActions = entry.actions;
                root.toastVisible = true;
                dismissTimer.interval = 5000;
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

        HoverHandler {
            id: toastHover
            onHoveredChanged: {
                if (hovered) {
                    dismissTimer.stop();
                } else {
                    dismissTimer.interval = 2500;
                    dismissTimer.restart();
                }
            }
        }

        RowLayout {
            id: cardContent
            anchors.fill: parent
            anchors.margins: 12
            spacing: 12
            alignment: Qt.AlignTop

            // Left Thumbnail / App Icon
            Rectangle {
                Layout.alignment: Qt.AlignTop
                implicitWidth: 36
                implicitHeight: 36
                radius: 18
                color: Theme.surfaceContainer
                clip: true

                Image {
                    anchors.fill: parent
                    source: root.toastAppIcon || root.toastImage
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    visible: status === Image.Ready && source.toString().length > 0
                }

                Text {
                    anchors.centerIn: parent
                    visible: !(root.toastAppIcon.length > 0 || root.toastImage.length > 0)
                    font.family: root.iconFont
                    font.pixelSize: 18
                    color: root.toastUrgency === "critical" ? Theme.error : Theme.primary
                    text: "󰂚"
                }
            }

            // Right Body Column
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                // Header Row (App Name, Actions)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: root.toastAppName
                        font.pixelSize: 11
                        font.bold: true
                        color: Theme.textOnSurfaceVariant
                        elide: Text.ElideRight
                    }

                    // Copy body button
                    MouseArea {
                        id: copyBtn
                        Layout.preferredWidth: 20
                        Layout.preferredHeight: 20
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Quickshell.execDetached(["wl-copy", root.toastBody || root.toastSummary]);
                        }

                        Text {
                            anchors.centerIn: parent
                            font.family: root.iconFont
                            font.pixelSize: 12
                            color: copyBtn.containsMouse ? Theme.primary : Theme.textOnSurfaceVariant
                            text: "󰅍"
                        }
                    }

                    // Close button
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

                // Action Buttons
                RowLayout {
                    Layout.fillWidth: true
                    visible: root.toastActions.length > 0
                    spacing: 6

                    Repeater {
                        model: root.toastActions
                        delegate: Rectangle {
                            implicitHeight: 24
                            implicitWidth: actText.implicitWidth + 16
                            radius: 6
                            color: actMouse.containsMouse ? Theme.primary : Theme.surfaceContainer
                            border.color: Theme.outlineVariant
                            border.width: 1

                            Text {
                                id: actText
                                anchors.centerIn: parent
                                text: modelData.text
                                font.pixelSize: 11
                                font.bold: true
                                color: actMouse.containsMouse ? Theme.textOnPrimary : Theme.textOnSurface
                            }

                            MouseArea {
                                id: actMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (modelData.actionRef && typeof modelData.actionRef.invoke === "function") {
                                        modelData.actionRef.invoke();
                                    }
                                    root.toastVisible = false;
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
