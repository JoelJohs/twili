import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Io

// ============================================================
// Twili Shell Application Launcher (Dynamic Island Architecture)
// Features:
// - Physical Dynamic Island: Fluid morphing height (Behavior on height).
// - Strict Semantic Contrast: WCAG AA/AAA (>4.5:1 / >7:1), zero cascade opacity.
// - Enriched Multi-field Scoring: name > genericName > id > comment.
// - Layer-shell: Fixed bounding box overlay with strict input mask on visible card.
// - Keyboard Navigation: Arrows Up/Down, Enter to launch, Escape to dismiss.
// - Keyboard focus: Exclusive strictly while open; released immediately on close.
// - Process isolation: App execution delegated to 'uwsm app --'.
// ============================================================

PanelWindow {
    id: root

    readonly property string iconFont: "Symbols Nerd Font"

    WlrLayershell.namespace: "twili:launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.launcherVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Fixed bounding-box anchored to upper-center
    anchors {
        top: true
    }
    margins {
        top: 100
    }

    implicitWidth: 560
    implicitHeight: 480
    color: "transparent"
    visible: root.launcherVisible

    mask: Region {
        item: root.launcherVisible ? islandContainer : null
    }

    // ── Launcher State ────────────────────────────────────────
    property bool launcherVisible: false
    property string searchQuery: ""
    property int selectedIndex: 0
    property var filteredApps: []

    readonly property int headerHeight: 52
    readonly property int paddingY: 16
    readonly property int itemHeight: 50
    readonly property int maxVisibleResults: 6

    readonly property int targetHeight: {
        if (!root.launcherVisible) return root.headerHeight + root.paddingY;
        if (root.filteredApps.length === 0) {
            return (root.searchQuery.length > 0) ? (root.headerHeight + root.paddingY + 44) : (root.headerHeight + root.paddingY);
        }
        var count = Math.min(root.filteredApps.length, root.maxVisibleResults);
        var spacingTotal = (count > 1) ? (count - 1) * 4 : 0;
        return root.headerHeight + root.paddingY + count * root.itemHeight + spacingTotal;
    }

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
            var generic = (app.genericName || "").toLowerCase();
            var id = (app.id || "").toLowerCase();
            var comment = (app.comment || "").toLowerCase();

            var score = -1;

            // 1. Exact match on name
            if (name === q) {
                score = 2000;
            }
            // 2. Prefix match on name
            else if (name.startsWith(q)) {
                score = 1000 + (100 - name.length);
            }
            // 3. Substring match on name
            else if (name.indexOf(q) !== -1) {
                score = 600 + (100 - name.indexOf(q));
            }
            // 4. Prefix match on genericName (e.g. "Web Browser", "Terminal")
            else if (generic.startsWith(q)) {
                score = 450;
            }
            // 5. Substring match on genericName
            else if (generic.indexOf(q) !== -1) {
                score = 350;
            }
            // 6. Match on application binary or id
            else if (id.indexOf(q) !== -1) {
                score = 250;
            }
            // 7. Substring match on comment description
            else if (comment.indexOf(q) !== -1) {
                score = 150;
            }
            // 8. Fuzzy sequential match on name
            else {
                var qi = 0;
                for (var ni = 0; ni < name.length && qi < q.length; ni++) {
                    if (name[ni] === q[qi]) qi++;
                }
                if (qi === q.length) {
                    score = 80;
                } else if (generic.length > 0) {
                    // 9. Fuzzy match on genericName
                    var gi = 0;
                    for (var gj = 0; gj < generic.length && gi < q.length; gj++) {
                        if (generic[gj] === q[gi]) gi++;
                    }
                    if (gi === q.length) {
                        score = 40;
                    }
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

    // ── Physical Dynamic Island Card ──────────────────────────
    Rectangle {
        id: islandContainer
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: 560
        height: root.targetHeight
        radius: 18
        clip: true

        // Solid background with alpha channel; text remains solid 1.0 opacity
        color: Theme.islandSurface
        border.color: Theme.islandSurfaceBorder
        border.width: 1

        y: root.launcherVisible ? 0 : -12

        Behavior on y {
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }

        Behavior on height {
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 8

            // Search Header Pill
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 46
                radius: 12
                color: Theme.isDark ? Qt.rgba(1.0, 1.0, 1.0, 0.06) : Qt.rgba(0.0, 0.0, 0.0, 0.05)
                border.color: searchField.activeFocus ? Theme.accent : "transparent"
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 10

                    Text {
                        font.family: root.iconFont
                        font.pixelSize: 16
                        color: Theme.accent
                        text: "󰍉"
                    }

                    TextInput {
                        id: searchField
                        Layout.fillWidth: true
                        color: Theme.textPrimary
                        font.pixelSize: 14
                        clip: true
                        selectByMouse: true

                        Text {
                            visible: searchField.text.length === 0
                            text: "Buscar aplicación o categoría..."
                            color: Theme.textSecondary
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
                visible: root.filteredApps.length > 0

                delegate: Rectangle {
                    id: itemCard
                    required property var modelData
                    required property int index

                    width: appList.width
                    implicitHeight: 46
                    radius: 10
                    color: index === root.selectedIndex ? Theme.itemSelected : (itemHover.hovered ? Theme.itemHover : "transparent")
                    border.color: index === root.selectedIndex ? Theme.islandSurfaceBorder : "transparent"
                    border.width: 1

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
                                color: Theme.textPrimary
                                font.pixelSize: 13
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.genericName || modelData.comment || modelData.id || ""
                                color: Theme.textSecondary
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                visible: text.length > 0
                            }
                        }

                        Text {
                            visible: index === root.selectedIndex
                            text: "↵"
                            color: Theme.textSecondary
                            font.pixelSize: 13
                            font.bold: true
                            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        }
                    }
                }
            }

            // Empty state feedback
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 36
                color: "transparent"
                visible: root.filteredApps.length === 0 && root.searchQuery.length > 0

                Text {
                    anchors.centerIn: parent
                    text: "No se encontraron aplicaciones"
                    color: Theme.textSecondary
                    font.pixelSize: 12
                    font.italic: true
                }
            }
        }
    }
}
