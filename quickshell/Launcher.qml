import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Io

// ============================================================
// Twili Shell Application Launcher (Dynamic Island Architecture)
// Features:
// - Wayland Overlay Layer: exclusionMode: ExclusionMode.Ignore
//   (strictly zero tiling resize on Hyprland open windows).
// - Strict XDG filtering: Excludes 'noDisplay === true' and orphan tools.
// - Categorized browsing: All, Favorites, Internet, Dev, Games, Media, Utility, System.
// - Persistent Favorites: Stored in $XDG_STATE_HOME/twili/launcher_favorites.json.
// - Multi-field scoring with user-app priority over internal system tools.
// - Physical Dynamic Island: Fluid morphing height (Behavior on height).
// - Semantic Contrast: WCAG AA/AAA (>4.5:1 / >7:1), zero cascade opacity.
// - Keyboard Navigation: Tab/Shift+Tab for categories, Arrows Up/Down,
//   Ctrl+D to toggle favorite, Enter to launch, Escape to close.
// - Strict Input Mask: Limited exclusively to visible islandContainer.
// ============================================================

PanelWindow {
    id: root

    readonly property string iconFont: "Symbols Nerd Font"
    readonly property string favoritesPath: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/twili/launcher_favorites.json"

    WlrLayershell.namespace: "twili:launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: root.launcherVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Shortcut {
        enabled: root.launcherVisible
        sequence: "Escape"
        onActivated: root.close()
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: root.launcherVisible

    mask: Region {
        item: root.launcherVisible ? backdropArea : null
    }

    // ── Favorites Management & Persistence ───────────────────
    property var favorites: []
    property string pendingFavJson: ""

    FileView {
        id: favLoader
        path: root.favoritesPath
        printErrors: false
        onLoaded: {
            try {
                var parsed = JSON.parse(text());
                if (Array.isArray(parsed)) {
                    root.favorites = parsed;
                }
            } catch (e) {
                root.favorites = [];
            }
        }
    }

    Process {
        id: saveFavProcess
        command: [
            "sh", "-c",
            "mkdir -p \"$(dirname \"$1\")\" && cat > \"$1.tmp\" && mv -f \"$1.tmp\" \"$1\"",
            "--",
            root.favoritesPath
        ]
        stdinEnabled: true
        running: false

        onRunningChanged: {
            if (running) {
                write(root.pendingFavJson);
                stdinEnabled = false;
            }
        }
    }

    function flushFavoritesToDisk() {
        root.pendingFavJson = JSON.stringify(root.favorites, null, 2);
        saveFavProcess.running = false;
        saveFavProcess.stdinEnabled = true;
        saveFavProcess.running = true;
    }

    function isFavorite(app) {
        if (!app || !app.id) return false;
        return root.favorites.indexOf(app.id) !== -1;
    }

    function toggleFavorite(app) {
        if (!app || !app.id) return;
        var id = app.id;
        var idx = root.favorites.indexOf(id);
        var updated = root.favorites.slice(0);
        if (idx !== -1) {
            updated.splice(idx, 1);
        } else {
            updated.push(id);
        }
        root.favorites = updated;
        root.flushFavoritesToDisk();
        root.updateResults();
    }

    // ── Categories Definition ─────────────────────────────────
    readonly property var categoriesList: [
        { id: "all", label: "Todas", icon: "󰄲" },
        { id: "favorites", label: "Favoritos", icon: "󰓎", match: null },
        { id: "internet", label: "Internet", icon: "󰖟", match: ["network", "webbrowser"] },
        { id: "dev", label: "Desarrollo", icon: "󰅩", match: ["development", "ide", "texteditor"] },
        { id: "games", label: "Juegos", icon: "󰊴", match: ["game", "actiongame", "adventuregame", "arcadegame", "boardgame", "emulator", "simulation"] },
        { id: "media", label: "Multimedia", icon: "󰕼", match: ["audiovideo", "audio", "video", "graphics"] },
        { id: "utility", label: "Utilidades", icon: "󰆍", match: ["utility"] },
        { id: "system", label: "Sistema", icon: "󰒓", match: ["system", "settings"] }
    ]

    property int selectedCategoryIndex: 0

    // ── Launcher State ────────────────────────────────────────
    property bool launcherVisible: false
    property var dynamicIslandRef: null
    property var quickSettingsRef: null
    property var settingsRef: null
    property var workspaceOverviewRef: null
    property string searchQuery: ""
    property int selectedIndex: 0
    property var filteredApps: []

    readonly property int headerHeight: 56
    readonly property int chipsHeight: 38
    readonly property int paddingY: 28
    readonly property int itemHeight: 54
    readonly property int maxVisibleResults: 6

    readonly property int targetHeight: {
        var base = root.headerHeight + root.chipsHeight + root.paddingY;
        if (!root.launcherVisible) return base;
        if (root.filteredApps.length === 0) {
            return base + 44;
        }
        var count = Math.min(root.filteredApps.length, root.maxVisibleResults);
        var spacingTotal = (count > 1) ? (count - 1) * 4 : 0;
        return base + count * root.itemHeight + spacingTotal;
    }

    function open() {
        if (root.workspaceOverviewRef && root.workspaceOverviewRef.overviewVisible) {
            root.workspaceOverviewRef.close();
        }
        if (root.dynamicIslandRef && root.dynamicIslandRef.currentState === "expanded") {
            root.dynamicIslandRef.collapseToIdle();
        }
        if (root.quickSettingsRef && root.quickSettingsRef.quickSettingsVisible) {
            root.quickSettingsRef.close();
        }
        if (root.settingsRef && root.settingsRef.settingsVisible) {
            root.settingsRef.close();
        }
        root.searchQuery = "";
        root.selectedIndex = 0;
        root.selectedCategoryIndex = 0;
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

    function isSystemTool(app) {
        var cats = (app.categories || []).map(c => c.toLowerCase());
        return cats.indexOf("system") !== -1 || cats.indexOf("settings") !== -1;
    }

    function matchesCategory(app, catId) {
        if (catId === "all") return true;
        if (catId === "favorites") return root.isFavorite(app);
        var catObj = root.categoriesList.find(c => c.id === catId);
        if (!catObj || !catObj.match) return true;

        var cats = (app.categories || []).map(c => c.toLowerCase());
        for (var i = 0; i < catObj.match.length; i++) {
            if (cats.indexOf(catObj.match[i]) !== -1) return true;
        }
        return false;
    }

    function updateResults() {
        var all = DesktopEntries.applications.values;
        if (!all || all.length === 0) {
            root.filteredApps = [];
            return;
        }

        // 1. Strict XDG exclusion (noDisplay, invalid names)
        var valid = [];
        for (var i = 0; i < all.length; i++) {
            var entry = all[i];
            if (entry.noDisplay) continue;
            if (!entry.name || entry.name.trim() === "") continue;
            valid.push(entry);
        }

        var activeCat = root.categoriesList[root.selectedCategoryIndex].id;
        var q = root.searchQuery.trim().toLowerCase();

        // 2. Initial state: Browsing by Category without search query
        if (q === "") {
            var pool = valid.filter(app => {
                if (activeCat === "favorites") {
                    return root.isFavorite(app);
                }
                if (activeCat === "all") {
                    return !root.isSystemTool(app);
                }
                return root.matchesCategory(app, activeCat);
            });

            pool.sort((a, b) => a.name.localeCompare(b.name));
            root.filteredApps = pool.slice(0, 15);
            return;
        }

        // 3. Search query active: Search across scope, prioritize user apps
        var scored = [];
        for (var j = 0; j < valid.length; j++) {
            var a = valid[j];
            var name = (a.name || "").toLowerCase();
            var generic = (a.genericName || "").toLowerCase();
            var id = (a.id || "").toLowerCase();
            var comment = (a.comment || "").toLowerCase();

            // If user explicitly picked a non-All category tab, enforce category constraint
            if (activeCat !== "all" && !root.matchesCategory(a, activeCat)) {
                continue;
            }

            var score = -1;

            if (name === q) {
                score = 2000;
            } else if (name.startsWith(q)) {
                score = 1000 + (100 - name.length);
            } else if (name.indexOf(q) !== -1) {
                score = 600 + (100 - name.indexOf(q));
            } else if (generic.startsWith(q)) {
                score = 450;
            } else if (generic.indexOf(q) !== -1) {
                score = 350;
            } else if (id.indexOf(q) !== -1) {
                score = 250;
            } else if (comment.indexOf(q) !== -1) {
                score = 150;
            } else {
                // Character-by-character fuzzy match
                var qi = 0;
                for (var ni = 0; ni < name.length && qi < q.length; ni++) {
                    if (name[ni] === q[qi]) qi++;
                }
                if (qi === q.length) {
                    score = 80;
                } else if (generic.length > 0) {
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
                // Boost favorites slightly in search
                if (root.isFavorite(a)) {
                    score += 200;
                }
                // Demote system tools so user applications rank higher
                if (root.isSystemTool(a)) {
                    score -= 300;
                }
                scored.push({ app: a, score: score });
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
            Quickshell.execDetached(["quickshell", "ipc", "call", "dashboard", "openAppsLauncher"]);
        }

        function show() {
            Quickshell.execDetached(["quickshell", "ipc", "call", "dashboard", "openAppsLauncher"]);
        }

        function hide() {
            Quickshell.execDetached(["quickshell", "ipc", "call", "dashboard", "hide"]);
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

    // ── Full-Screen Backdrop Area for Outside Clicks ─────────
    MouseArea {
        id: backdropArea
        anchors.fill: parent
        onClicked: root.close()
    }

    // ── Physical Dynamic Island Card ──────────────────────────
    Rectangle {
        id: islandContainer
        anchors.top: parent.top
        anchors.topMargin: 80
        anchors.horizontalCenter: parent.horizontalCenter

        // Absorbs inner clicks so they don't propagate to backdropArea
        MouseArea {
            anchors.fill: parent
        }
        width: 820
        height: root.targetHeight
        radius: 18
        clip: true

        // Solid background with alpha; text/icons retain solid 1.0 opacity
        color: Theme.islandSurface
        border.color: Theme.islandSurfaceBorder
        border.width: 1

        y: root.launcherVisible ? 0 : -16
        opacity: root.launcherVisible ? 1.0 : 0.0

        Behavior on y {
            NumberAnimation {
                duration: Theme.animDurationNormal
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.launcherVisible ? Theme.curveFastSpatial : Theme.curveAccel
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.animDurationFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.curveEffects
            }
        }

        Behavior on height {
            NumberAnimation {
                duration: Theme.animDurationNormal
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.curveDefaultSpatial
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            // Search Header Pill
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 50
                radius: 10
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
                        font.pixelSize: 18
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
                            text: "Buscar aplicación o categoría... (Ctrl+D para fijar favorito)"
                            color: Theme.textSecondary
                            font.pixelSize: 13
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

                        Keys.onTabPressed: event => {
                            root.selectedCategoryIndex = (root.selectedCategoryIndex + 1) % root.categoriesList.length;
                            root.selectedIndex = 0;
                            root.updateResults();
                            event.accepted = true;
                        }

                        Keys.onBacktabPressed: event => {
                            root.selectedCategoryIndex = (root.selectedCategoryIndex - 1 + root.categoriesList.length) % root.categoriesList.length;
                            root.selectedIndex = 0;
                            root.updateResults();
                            event.accepted = true;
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

                        Keys.onPressed: event => {
                            // Ctrl + D or Ctrl + S toggles favorite of selected application
                            if ((event.modifiers & Qt.ControlModifier) && (event.key === Qt.Key_D || event.key === Qt.Key_S)) {
                                if (root.filteredApps.length > 0 && root.selectedIndex >= 0 && root.selectedIndex < root.filteredApps.length) {
                                    root.toggleFavorite(root.filteredApps[root.selectedIndex]);
                                    event.accepted = true;
                                }
                            }
                        }
                    }
                }
            }

            // Category Chips Bar
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: root.categoriesList

                    delegate: Rectangle {
                        id: chipBtn
                        required property var modelData
                        required property int index

                        implicitHeight: 32
                        Layout.fillWidth: true
                        radius: 10
                        scale: chipArea.pressed ? 0.95 : (chipHover.hovered ? 1.02 : 1.0)
                        Behavior on scale { NumberAnimation { duration: Theme.animDurationFast; easing.type: Easing.OutCubic } }
                        color: index === root.selectedCategoryIndex ? Theme.itemSelected : (chipHover.hovered ? Theme.itemHover : "transparent")
                        border.color: index === root.selectedCategoryIndex ? Theme.accent : Theme.islandSurfaceBorder
                        border.width: 1

                        HoverHandler {
                            id: chipHover
                        }

                        MouseArea {
                            id: chipArea
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.selectedCategoryIndex = index;
                                root.selectedIndex = 0;
                                root.updateResults();
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 4

                            Text {
                                font.family: root.iconFont
                                font.pixelSize: 12
                                color: index === root.selectedCategoryIndex ? Theme.accent : Theme.textSecondary
                                text: modelData.icon
                            }

                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                horizontalAlignment: Text.AlignHCenter
                                font.pixelSize: 11
                                font.bold: index === root.selectedCategoryIndex
                                color: index === root.selectedCategoryIndex ? Theme.textPrimary : Theme.textSecondary
                                text: modelData.label
                                elide: Text.ElideRight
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
                spacing: 6
                model: root.filteredApps
                visible: root.filteredApps.length > 0

                delegate: Rectangle {
                    id: itemCard
                    required property var modelData
                    required property int index

                    width: appList.width
                    implicitHeight: 52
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
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 14

                        IconImage {
                            id: appIcon
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32
                            source: Quickshell.iconPath(modelData.icon, "application-x-executable")
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: modelData.name || ""
                                color: Theme.textPrimary
                                font.pixelSize: 13
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: modelData.genericName || modelData.comment || modelData.id || ""
                                color: Theme.textSecondary
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                visible: text.length > 0
                            }
                        }

                        // Favorite star toggle button
                        MouseArea {
                            id: favBtn
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            cursorShape: Qt.PointingHandCursor
                            hoverEnabled: true

                            onClicked: {
                                root.toggleFavorite(modelData);
                            }

                            Text {
                                anchors.centerIn: parent
                                font.family: root.iconFont
                                font.pixelSize: 15
                                color: root.isFavorite(modelData) ? Theme.accent : (favBtn.containsMouse ? Theme.textPrimary : Theme.textSecondary)
                                text: root.isFavorite(modelData) ? "󰓎" : "󰓒"
                                visible: root.isFavorite(modelData) || itemHover.hovered || favBtn.containsMouse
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
                visible: root.filteredApps.length === 0

                Text {
                    anchors.centerIn: parent
                    color: Theme.textSecondary
                    font.pixelSize: 12
                    font.italic: true
                    text: {
                        var activeCat = root.categoriesList[root.selectedCategoryIndex].id;
                        if (activeCat === "favorites" && root.searchQuery.length === 0) {
                            return "Sin aplicaciones favoritas. Pulsa Ctrl+D o la estrella para fijar una";
                        }
                        return "No se encontraron aplicaciones en esta categoría";
                    }
                }
            }
        }
    }
}
