import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Io

// ============================================================
// Twili Shell Application Launcher (Version 1: Standalone)
// Features:
// - Triggered via SUPER+Space (hyprland bind -> quickshell ipc call launcher toggle).
// - Zero polling: Event-driven through Quickshell DesktopEntries.
// - Fuzzy / prefix search across name, id and comment.
// - Keyboard navigation: Arrow Up/Down, Enter to launch, Escape to close.
// - Keyboard focus: Exclusive strictly while open; released immediately on close.
// - Input mask: Restricted strictly to the visible launcherCard.
// - Application launching: Integrated with 'uwsm app --' for systemd scope isolation.
// - M3 theming aligned with Twili active colors.
// ============================================================

PanelWindow {
    id: root

    readonly property string iconFont: "Symbols Nerd Font"

    WlrLayershell.namespace: "twili:launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.launcherVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Center in screen without pinning to borders
    anchors {
        top: false
        bottom: false
        left: false
        right: false
    }

    implicitWidth: 540
    implicitHeight: 460
    color: "transparent"
    visible: root.launcherVisible

    mask: Region {
        item: root.launcherVisible ? launcherCard : null
    }

    // ── Launcher State ────────────────────────────────────────
    property bool launcherVisible: false
    property string searchQuery: ""
    property int selectedIndex: 0
    property var filteredApps: []

    function open() {
        root.searchQuery = "";
        root.selectedIndex = 0;
        root.updateResults();
        root.launcherVisible = true;
        searchField.forceActiveFocus();
    }

    function close() {
        root.launcherVisible = false;
        root.searchQuery = "";
        searchField.text = "";
    }

    function toggle() {
        if (root.launcherVisible) {
            root.close();
        } else {
            root.open();
        }
    }

    function launchApp(app) {
        if (!app) return;
        root.close();
        try {
            var desktopId = app.id.endsWith(".desktop") ? app.id : (app.id + ".desktop");
            if (app.runInTerminal) {
                Quickshell.execDetached(["uwsm", "app", "-T", "--", desktopId]);
            } else {
                Quickshell.execDetached(["uwsm", "app", "--", desktopId]);
            }
        } catch (e) {
            // Fallback native execution
            app.execute();
        }
    }

    function updateResults() {
        var all = DesktopEntries.applications.values;
        if (!all || all.length === 0) {
            root.filteredApps = [];
            return;
        }

        var q = root.searchQuery.trim().toLowerCase();
        if (q === "") {
            var sorted = all.slice(0).sort((a, b) => a.name.localeCompare(b.name));
            root.filteredApps = sorted.slice(0, 15);
            return;
        }

        var scored = [];
        for (var i = 0; i < all.length; i++) {
            var app = all[i];
            var name = (app.name || "").toLowerCase();
            var id = (app.id || "").toLowerCase();
            var comment = (app.comment || "").toLowerCase();

            var score = -1;
            if (name === q) {
                score = 1000;
            } else if (name.startsWith(q)) {
                score = 500 + (100 - name.length);
            } else if (name.indexOf(q) !== -1) {
                score = 200 + (100 - name.indexOf(q));
            } else if (id.indexOf(q) !== -1) {
                score = 100;
            } else if (comment.indexOf(q) !== -1) {
                score = 50;
            } else {
                // Character-by-character fuzzy match
                var qi = 0;
                for (var ni = 0; ni < name.length && qi < q.length; ni++) {
                    if (name[ni] === q[qi]) qi++;
                }
                if (qi === q.length) {
                    score = 20;
                }
            }

            if (score > 0) {
                scored.push({ app: app, score: score });
            }
        }

        scored.sort((a, b) => b.score - a.score);
        root.filteredApps = scored.slice(0, 15).map(s => s.app);
        if (root.selectedIndex >= root.filteredApps.length) {
            root.selectedIndex = 0;
        }
    }

    // ── IPC Handler ───────────────────────────────────────────
    IpcHandler {
        target: "launcher"

        function toggle(): void {
            root.toggle();
        }

        function show(): void {
            root.open();
        }

        function hide(): void {
            root.close();
        }
    }

    // React to asynchronous discovery of desktop entries
    Connections {
        target: DesktopEntries.applications
        function onValuesChanged() {
            if (root.launcherVisible) {
                root.updateResults();
            }
        }
    }

    // ── UI Card ───────────────────────────────────────────────
    Rectangle {
        id: launcherCard
        anchors.fill: parent
        radius: 16
        color: Theme.surface
        border.color: Theme.outlineVariant
        border.width: 1

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            // Search Header
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 46
                radius: 12
                color: Theme.surfaceContainer
                border.color: searchField.activeFocus ? Theme.primary : "transparent"
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 10

                    Text {
                        font.family: root.iconFont
                        font.pixelSize: 16
                        color: Theme.primary
                        text: "󰍉"
                    }

                    TextInput {
                        id: searchField
                        Layout.fillWidth: true
                        color: Theme.textOnSurface
                        font.pixelSize: 14
                        clip: true
                        selectByMouse: true

                        Text {
                            visible: searchField.text.length === 0
                            text: "Buscar aplicaciones..."
                            color: Theme.textOnSurfaceVariant
                            font.pixelSize: 14
                            font.italic: true
                        }

                        onTextChanged: {
                            root.searchQuery = text;
                            root.selectedIndex = 0;
                            root.updateResults();
                        }

                        Keys.onEscapePressed: {
                            root.close();
                        }

                        Keys.onDownPressed: {
                            if (root.filteredApps.length > 0) {
                                root.selectedIndex = (root.selectedIndex + 1) % root.filteredApps.length;
                                appList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
                            }
                        }

                        Keys.onUpPressed: {
                            if (root.filteredApps.length > 0) {
                                root.selectedIndex = (root.selectedIndex - 1 + root.filteredApps.length) % root.filteredApps.length;
                                appList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
                            }
                        }

                        Keys.onReturnPressed: {
                            if (root.filteredApps.length > 0 && root.selectedIndex >= 0) {
                                root.launchApp(root.filteredApps[root.selectedIndex]);
                            }
                        }
                    }
                }
            }

            // Results List
            ListView {
                id: appList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                model: root.filteredApps

                delegate: Rectangle {
                    id: itemCard
                    required property var modelData
                    required property int index

                    width: appList.width
                    implicitHeight: 48
                    radius: 10
                    color: index === root.selectedIndex ? Theme.surfaceContainerHighest : (itemHover.hovered ? Theme.surfaceContainer : "transparent")

                    HoverHandler {
                        id: itemHover
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.launchApp(modelData);
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 12

                        IconImage {
                            id: appIcon
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            source: Quickshell.iconPath(modelData.icon, "application-x-executable")
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                Layout.fillWidth: true
                                text: modelData.name || ""
                                color: Theme.textOnSurface
                                font.pixelSize: 13
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.comment || modelData.id || ""
                                color: Theme.textOnSurfaceVariant
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                visible: text.length > 0
                            }
                        }
                    }
                }
            }
        }
    }
}
