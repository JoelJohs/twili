import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Widgets
import Quickshell.Io
import "../../../"

// ============================================================
// Twili Shell - Bento AppsView (Advanced Asymmetric App Explorer)
// Dimensions: 900 x 520 px (Left Sidebar: 260 px, Right Pane: ~610 px)
// Features:
// - Left Categories Sidebar: Dynamic counts, Favorites ⭐, XDG categories
// - Right Content Pane: Instant search with autofocus, view switcher:
//   * [ Lista ] (compact horizontal rows with 32px icons)
//   * [ Bento 2C ] (2 columns informative cards with 40px icons)
//   * [ Bento 3C ] (3 columns compact cards with 32px icons)
// - Persistent Favorites & View Mode in ~/.local/state/twili/app_launcher.json
// - Native Quickshell DesktopEntries with zero external dependencies
// - Safe isolated launch via `uwsm app --` with automatic Dashboard collapse
// ============================================================

Item {
    id: root

    property bool active: false
    signal appLaunched(var app)

    // ── Persistent state ──────────────────────────────────────────────────────
    property var    favorites: ["kitty.desktop", "zen.desktop", "visual-studio-code.desktop"]
    property string viewMode:  "grid2" // "list" | "grid2" | "grid3"
    property string _filePath: ""
    property string searchQuery: ""
    property int    selectedCategoryIndex: 0 // Always default to "Favoritas"
    property int    selectedIndex: 0
    property bool   viewMenuOpen: false

    // ── Categories definition ─────────────────────────────────────────────────
    readonly property var categoriesList: [
        { id: "favorites", label: I18n.t("favorites"),    icon: "󰓎", match: null },
        { id: "all",       label: I18n.t("all_apps"),     icon: "󰄲", match: null },
        { id: "dev",       label: I18n.t("cat_dev"),      icon: "󰅩", match: ["development", "ide", "texteditor"] },
        { id: "internet",  label: I18n.t("cat_internet"), icon: "󰖟", match: ["network", "webbrowser"] },
        { id: "media",     label: I18n.t("cat_media"),    icon: "󰕼", match: ["audiovideo", "audio", "video", "player"] },
        { id: "graphics",  label: I18n.t("cat_graphics"), icon: "󰹑", match: ["graphics", "photography", "2dgraphics", "rastergraphics"] },
        { id: "office",    label: I18n.t("cat_office"),   icon: "󰏆", match: ["office", "wordprocessor", "spreadsheet"] },
        { id: "system",    label: I18n.t("cat_system"),   icon: "󰒓", match: ["system", "settings"] },
        { id: "utility",   label: I18n.t("cat_utility"),  icon: "󰆍", match: ["utility", "core"] },
        { id: "games",     label: I18n.t("cat_games"),    icon: "󰊴", match: ["game", "actiongame", "adventuregame", "arcadegame", "boardgame", "emulator", "simulation"] }
    ]

    // ── Filtered Applications ─────────────────────────────────────────────────
    property var validApps: []
    property var filteredApps: []

    function updateValidApps() {
        var all = DesktopEntries.applications.values || []
        var list = []
        for (var i = 0; i < all.length; i++) {
            var e = all[i]
            if (e.noDisplay) continue
            if (!e.name || e.name.trim() === "") continue
            list.push(e)
        }
        list.sort(function(a, b) {
            return (a.name || "").localeCompare(b.name || "")
        })
        root.validApps = list
        root.updateFilteredApps()
    }

    function isFavorite(app) {
        if (!app || !app.id) return false
        var id = app.id.endsWith(".desktop") ? app.id : (app.id + ".desktop")
        return root.favorites.indexOf(id) !== -1 || root.favorites.indexOf(app.id) !== -1
    }

    function toggleFavorite(app) {
        if (!app || !app.id) return
        var id = app.id.endsWith(".desktop") ? app.id : (app.id + ".desktop")
        var list = root.favorites.slice()
        var idx = list.indexOf(id)
        if (idx !== -1) {
            list.splice(idx, 1)
        } else {
            list.push(id)
        }
        root.favorites = list
        _saveState()
        root.updateFilteredApps()
    }

    function matchesCategory(app, catId) {
        if (catId === "all") return true
        if (catId === "favorites") return root.isFavorite(app)
        var catObj = root.categoriesList.find(function(c) { return c.id === catId })
        if (!catObj || !catObj.match) return true

        var cats = (app.categories || []).map(function(c) { return c.toLowerCase() })
        for (var i = 0; i < catObj.match.length; i++) {
            if (cats.indexOf(catObj.match[i]) !== -1) return true
        }
        return false
    }

    function countForCategory(catId) {
        var count = 0
        for (var i = 0; i < root.validApps.length; i++) {
            if (root.matchesCategory(root.validApps[i], catId)) count++
        }
        return count
    }

    function isSystemTool(app) {
        var cats = (app.categories || []).map(function(c) { return c.toLowerCase() })
        return cats.indexOf("system") !== -1 || cats.indexOf("settings") !== -1
    }

    function updateFilteredApps() {
        var q = root.searchQuery.trim().toLowerCase()
        var cat = root.categoriesList[root.selectedCategoryIndex]
        var catId = cat ? cat.id : "all"

        if (q === "") {
            var out = []
            for (var i = 0; i < root.validApps.length; i++) {
                if (root.matchesCategory(root.validApps[i], catId)) out.push(root.validApps[i])
            }
            root.filteredApps = out
        } else {
            var scored = []
            for (var j = 0; j < root.validApps.length; j++) {
                var a = root.validApps[j]
                var name = (a.name || "").toLowerCase()
                var generic = (a.genericName || "").toLowerCase()
                var id = (a.id || "").toLowerCase()
                var comment = (a.comment || "").toLowerCase()

                var score = -1
                if (name === q) {
                    score = 2000
                } else if (name.startsWith(q)) {
                    score = 1000 + (100 - name.length)
                } else if (name.indexOf(q) !== -1) {
                    score = 600 + (100 - name.indexOf(q))
                } else if (generic.startsWith(q)) {
                    score = 450
                } else if (generic.indexOf(q) !== -1) {
                    score = 350
                } else if (id.indexOf(q) !== -1) {
                    score = 250
                } else if (comment.indexOf(q) !== -1) {
                    score = 150
                } else {
                    var qi = 0
                    for (var ni = 0; ni < name.length && qi < q.length; ni++) {
                        if (name[ni] === q[qi]) qi++
                    }
                    if (qi === q.length) {
                        score = 80
                    } else if (generic.length > 0) {
                        var gi = 0
                        for (var gj = 0; gj < generic.length && gi < q.length; gj++) {
                            if (generic[gj] === q[gi]) gi++
                        }
                        if (gi === q.length) score = 40
                    }
                }

                if (score > 0) {
                    if (root.isFavorite(a)) score += 200
                    if (root.isSystemTool(a)) score -= 300
                    scored.push({ app: a, score: score })
                }
            }
            scored.sort(function(x, y) { return y.score - x.score })
            root.filteredApps = scored.map(function(s) { return s.app })
        }

        if (root.filteredApps.length === 0) {
            root.selectedIndex = 0
        } else if (root.selectedIndex >= root.filteredApps.length) {
            root.selectedIndex = root.filteredApps.length - 1
        }
    }

    function _gridColumns() {
        if (root.viewMode === "list") return 1
        return root.viewMode === "grid3" ? 3 : 2
    }

    function ensureSelectedVisible() {
        if (root.filteredApps.length === 0) return
        var cols = root._gridColumns()
        var row = Math.floor(root.selectedIndex / cols)
        var itemH = root.viewMode === "list" ? 44 : (root.viewMode === "grid3" ? 52 : 64)
        var sp = root.viewMode === "list" ? 6 : 8
        var yTop = row * (itemH + sp)
        var yBottom = yTop + itemH
        if (yTop < contentFlick.contentY) {
            contentFlick.contentY = yTop
        } else if (yBottom > contentFlick.contentY + contentFlick.height) {
            contentFlick.contentY = Math.max(0, yBottom - contentFlick.height)
        }
    }

    function moveSelection(delta) {
        if (root.filteredApps.length === 0) return
        var next = Math.max(0, Math.min(root.filteredApps.length - 1, root.selectedIndex + delta))
        root.selectedIndex = next
        root.ensureSelectedVisible()
    }

    Connections {
        target: DesktopEntries.applications
        function onValuesChanged() { root.updateValidApps() }
    }

    onSearchQueryChanged: {
        root.selectedIndex = 0
        updateFilteredApps()
        contentFlick.contentY = 0
    }
    onSelectedCategoryIndexChanged: {
        root.selectedIndex = 0
        updateFilteredApps()
        contentFlick.contentY = 0
    }
    onActiveChanged: {
        if (active) {
            root.selectedCategoryIndex = 0
            root.selectedIndex = 0
            root.viewMenuOpen = false
            if (root._filePath !== "") {
                loadProc.command = ["cat", root._filePath]
                loadProc.running = false
                loadProc.running = true
            }
            root.updateValidApps()
            searchTimer.restart()
        } else {
            searchTimer.stop()
            searchInput.text = ""
            root.searchQuery = ""
            root.selectedIndex = 0
        }
    }

    Timer {
        id: searchTimer
        interval: 60
        onTriggered: searchInput.forceActiveFocus()
    }

    // ── Boot & Persistence ────────────────────────────────────────────────────
    Process {
        command: ["bash", "-c", "echo $HOME"]
        running: true
        stdout: SplitParser {
            onRead: function(line) {
                var h = line.trim()
                if (h === "") return
                root._filePath = h + "/.local/state/twili/app_launcher.json"
                loadProc.command = ["cat", root._filePath]
                loadProc.running = false
                loadProc.running = true
            }
        }
    }

    Process {
        id: loadProc
        command: []
        running: false
        stdout: StdioCollector {
            id: loadBuf
            onStreamFinished: {
                try {
                    var obj = JSON.parse(loadBuf.text)
                    if (obj.favorites && Array.isArray(obj.favorites)) root.favorites = obj.favorites
                    if (obj.viewMode) root.viewMode = obj.viewMode
                } catch(e) {}
                root.updateValidApps()
            }
        }
    }

    function _saveState() {
        if (_filePath === "") return
        var s = JSON.stringify({ favorites: root.favorites, viewMode: root.viewMode }, null, 2)
        saveProc.command = [
            "bash", "-c",
            "mkdir -p \"$HOME/.local/state/twili\" && " +
            "printf '%s' '" + s.replace(/'/g, "'\\''") + "' > '" + _filePath + ".tmp' && mv -f '" + _filePath + ".tmp' '" + _filePath + "' && " +
            // Also keep legacy launcher_favorites.json synchronized
            "printf '%s' '" + JSON.stringify(root.favorites).replace(/'/g, "'\\''") + "' > \"$HOME/.local/state/twili/launcher_favorites.json\""
        ]
        saveProc.running = false
        saveProc.running = true
    }
    Process { id: saveProc; command: []; running: false }

    function launchApp(app) {
        if (!app) return
        var desktopId = app.id.endsWith(".desktop") ? app.id : (app.id + ".desktop")
        try {
            if (app.runInTerminal) {
                Quickshell.execDetached(["uwsm", "app", "-T", "--", desktopId])
            } else {
                Quickshell.execDetached(["uwsm", "app", "--", desktopId])
            }
        } catch (e) {
            app.execute()
        }
        root.appLaunched(app)
    }

    // ── Main Two-Column Layout ────────────────────────────────────────────────
    Row {
        anchors.fill: parent
        anchors.topMargin: 4
        spacing: 10

        // ══════════════════════════════════════════════════════════
        // COLUMNA IZQUIERDA: CategorySidebar (260 px)
        // ═══════════════════════════════════════════
        Rectangle {
            id: sidebarChassis
            width: 260
            height: parent.height
            radius: Theme.cornerRadius
            color: Theme.cardBackground
            border.color: Theme.islandSurfaceBorder
            border.width: 1

            Column {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 8

                // ── Top Item: ⭐ Favoritas ──────────────────────────────────
                Rectangle {
                    width: parent.width
                    height: 38
                    radius: 10
                    readonly property bool isSelected: root.selectedCategoryIndex === 0
                    color: isSelected
                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                        : (favH.hovered ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
                    border.color: isSelected
                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45)
                        : "transparent"
                    border.width: 1
                    Behavior on color { ColorAnimation { duration: 100 } }

                    Row {
                        anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                        spacing: 10

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "⭐"
                            font.pixelSize: 13
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: I18n.t("favorites")
                            color: parent.parent.isSelected ? Theme.accent : Theme.textPrimary
                            font.family: Theme.fontDisplay
                            font.pixelSize: 12
                            font.weight: parent.parent.isSelected ? Font.Bold : Font.DemiBold
                        }
                    }

                    // Count Badge
                    Rectangle {
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        width: favCnt.implicitWidth + 12
                        height: 18
                        radius: 9
                        color: parent.isSelected
                            ? Theme.accent
                            : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)

                        Text {
                            id: favCnt
                            anchors.centerIn: parent
                            text: root.countForCategory("favorites")
                            color: parent.parent.isSelected ? Theme.textOnPrimary : Theme.accent
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }
                    }

                    HoverHandler { id: favH; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.selectedCategoryIndex = 0
                    }
                }

                // Separador horizontal
                Rectangle {
                    width: parent.width
                    height: 1
                    color: Theme.islandSurfaceBorder
                }

                // ── Scrollable XDG Categories List ─────────────────────────
                Flickable {
                    width: parent.width
                    height: parent.height - 38 - 1 - parent.spacing * 2
                    contentWidth: width
                    contentHeight: catCol.implicitHeight + 6
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: catCol
                        width: parent.width
                        spacing: 4

                        Repeater {
                            model: root.categoriesList.slice(1) // Skip favorites (already on top)

                            delegate: Rectangle {
                                id: catTile
                                required property var modelData
                                required property int index
                                readonly property int actualIndex: index + 1
                                readonly property bool isSelected: root.selectedCategoryIndex === actualIndex

                                width: parent.width
                                height: 34
                                radius: 8
                                color: isSelected
                                    ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.20)
                                    : (catH.hovered ? Qt.rgba(1, 1, 1, 0.06) : "transparent")
                                border.color: isSelected
                                    ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.40)
                                    : "transparent"
                                border.width: 1
                                Behavior on color { ColorAnimation { duration: 100 } }

                                Row {
                                    anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                                    spacing: 10

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: catTile.modelData.icon
                                        font.family: "Symbols Nerd Font"
                                        font.pixelSize: 13
                                        color: catTile.isSelected ? Theme.accent : Theme.textSecondary
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: catTile.modelData.label
                                        color: catTile.isSelected ? Theme.accent : Theme.textPrimary
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 11
                                        font.weight: catTile.isSelected ? Font.Bold : Font.Normal
                                    }
                                }

                                // Count badge
                                Rectangle {
                                    anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                                    width: cCnt.implicitWidth + 10
                                    height: 18
                                    radius: 9
                                    color: catTile.isSelected
                                        ? Theme.accent
                                        : Qt.rgba(1, 1, 1, 0.06)

                                    Text {
                                        id: cCnt
                                        anchors.centerIn: parent
                                        text: root.countForCategory(catTile.modelData.id)
                                        color: catTile.isSelected ? Theme.textOnPrimary : Theme.textMuted
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                    }
                                }

                                HoverHandler { id: catH; cursorShape: Qt.PointingHandCursor }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: root.selectedCategoryIndex = catTile.actualIndex
                                }
                            }
                        }
                    }
                }
            }
        }

        // ══════════════════════════════════════════════════════════
        // COLUMNA DERECHA: AppContentPane (~610 px)
        // ═══════════════════════════════════════════
        Rectangle {
            id: contentChassis
            width: parent.width - sidebarChassis.width - parent.spacing
            height: parent.height
            radius: Theme.cornerRadius
            color: Theme.cardBackground
            border.color: Theme.islandSurfaceBorder
            border.width: 1

            Column {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                // ── Header: Buscador Superior + Botón Configuración de Vista (Gear) ──
                Row {
                    id: headerRow
                    width: parent.width
                    height: 36
                    spacing: 10

                    // Search input bar
                    Rectangle {
                        width: parent.width - gearBtn.width - parent.spacing
                        height: 36
                        radius: 10
                        color: Qt.rgba(1, 1, 1, 0.05)
                        border.color: searchInput.activeFocus
                            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.55)
                            : Qt.rgba(1, 1, 1, 0.10)
                        border.width: 1
                        Behavior on border.color { ColorAnimation { duration: 120 } }

                        Row {
                            anchors { fill: parent; leftMargin: 12; rightMargin: 10 }
                            spacing: 8

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "󰍉"
                                font.family: "Symbols Nerd Font"
                                font.pixelSize: 14
                                color: searchInput.activeFocus ? Theme.accent : Theme.textMuted
                                Behavior on color { ColorAnimation { duration: 100 } }
                            }

                            Item {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 24 - (clearSearchBtn.visible ? 24 : 0)
                                height: parent.height

                                Text {
                                    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                    visible: searchInput.text === ""
                                    text: I18n.t("search_apps")
                                    color: Theme.textMuted
                                    font.pixelSize: 11
                                }

                                TextInput {
                                    id: searchInput
                                    anchors { fill: parent; verticalCenter: parent.verticalCenter }
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: Theme.textPrimary
                                    font.pixelSize: 12
                                    clip: true
                                    selectionColor: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)

                                    onTextChanged: root.searchQuery = text

                                    // Override Dashboard's Escape Shortcut only when search text is non-empty
                                    Keys.onShortcutOverride: function(ev) {
                                        if (ev.key === Qt.Key_Escape && text !== "") {
                                            ev.accepted = true
                                        }
                                    }
                                    Keys.onReturnPressed: function(ev) {
                                        if (root.filteredApps.length > 0 && root.selectedIndex < root.filteredApps.length) {
                                            root.launchApp(root.filteredApps[root.selectedIndex])
                                            ev.accepted = true
                                        }
                                    }
                                    Keys.onEnterPressed: function(ev) {
                                        if (root.filteredApps.length > 0 && root.selectedIndex < root.filteredApps.length) {
                                            root.launchApp(root.filteredApps[root.selectedIndex])
                                            ev.accepted = true
                                        }
                                    }
                                    Keys.onEscapePressed: function(ev) {
                                        if (text !== "") {
                                            text = ""
                                            ev.accepted = true
                                        }
                                    }
                                    Keys.onUpPressed: function(ev) {
                                        root.moveSelection(-root._gridColumns())
                                        ev.accepted = true
                                    }
                                    Keys.onDownPressed: function(ev) {
                                        root.moveSelection(root._gridColumns())
                                        ev.accepted = true
                                    }
                                    Keys.onLeftPressed: function(ev) {
                                        if (text === "" && root._gridColumns() > 1) {
                                            root.moveSelection(-1)
                                            ev.accepted = true
                                        }
                                    }
                                    Keys.onRightPressed: function(ev) {
                                        if (text === "" && root._gridColumns() > 1) {
                                            root.moveSelection(1)
                                            ev.accepted = true
                                        }
                                    }
                                    Keys.onTabPressed: function(ev) {
                                        if (text === "") {
                                            root.selectedCategoryIndex = (root.selectedCategoryIndex + 1) % root.categoriesList.length
                                        }
                                        ev.accepted = true
                                    }
                                    Keys.onBacktabPressed: function(ev) {
                                        if (text === "") {
                                            root.selectedCategoryIndex = (root.selectedCategoryIndex - 1 + root.categoriesList.length) % root.categoriesList.length
                                        }
                                        ev.accepted = true
                                    }
                                    Keys.onPressed: function(ev) {
                                        if ((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_D) {
                                            if (root.filteredApps.length > 0 && root.selectedIndex < root.filteredApps.length) {
                                                root.toggleFavorite(root.filteredApps[root.selectedIndex])
                                            }
                                            ev.accepted = true
                                        }
                                    }
                                }
                            }

                            // Clear search button ✕
                            Rectangle {
                                id: clearSearchBtn
                                anchors.verticalCenter: parent.verticalCenter
                                visible: searchInput.text !== ""
                                width: 20
                                height: 20
                                radius: 10
                                color: clrSH.hovered ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(1, 1, 1, 0.06)
                                Behavior on color { ColorAnimation { duration: 80 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "✕"
                                    font.pixelSize: 9
                                    color: Theme.textSecondary
                                }

                                HoverHandler { id: clrSH; cursorShape: Qt.PointingHandCursor }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        searchInput.text = ""
                                        searchInput.forceActiveFocus()
                                    }
                                }
                            }
                        }
                    }

                    // Compact Gear Settings Button
                    Rectangle {
                        id: gearBtn
                        width: 36
                        height: 36
                        radius: 10
                        color: (gearH.hovered || root.viewMenuOpen)
                            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                            : Qt.rgba(1, 1, 1, 0.05)
                        border.color: (gearH.hovered || root.viewMenuOpen)
                            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45)
                            : Qt.rgba(1, 1, 1, 0.10)
                        border.width: 1
                        Behavior on color { ColorAnimation { duration: 100 } }

                        Text {
                            anchors.centerIn: parent
                            text: "󰒓"
                            font.family: "Symbols Nerd Font"
                            font.pixelSize: 15
                            color: (gearH.hovered || root.viewMenuOpen) ? Theme.accent : Theme.textSecondary
                        }

                        HoverHandler { id: gearH; cursorShape: Qt.PointingHandCursor }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.viewMenuOpen = !root.viewMenuOpen
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Theme.islandSurfaceBorder
                }

                // ── Apps List / Grid Content Area (with Dropdown Menu) ─────
                Item {
                    width: parent.width
                    height: parent.height - 36 - 1 - parent.spacing * 2

                    // Click-away backdrop to close view menu
                    MouseArea {
                        anchors.fill: parent
                        z: 25
                        visible: root.viewMenuOpen
                        onClicked: root.viewMenuOpen = false
                    }

                    // Dropdown menu for view options
                    Rectangle {
                        id: viewMenuPopup
                        z: 30
                        visible: root.viewMenuOpen
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.topMargin: 2
                        width: 170
                        height: menuCol.implicitHeight + 14
                        radius: 10
                        color: Theme.cardBackground
                        border.color: Theme.islandSurfaceBorder
                        border.width: 1

                        Column {
                            id: menuCol
                            anchors.fill: parent
                            anchors.margins: 7
                            spacing: 4

                            Repeater {
                                model: [
                                    { mode: "grid2", icon: "󰕰", label: "Bento 2C (Default)" },
                                    { mode: "grid3", icon: "󰕮", label: "Bento 3C" },
                                    { mode: "list",  icon: "󰒲", label: "Lista" }
                                ]

                                delegate: Rectangle {
                                    id: mItem
                                    required property var modelData
                                    readonly property bool isSelected: root.viewMode === modelData.mode

                                    width: parent.width
                                    height: 30
                                    radius: 6
                                    color: isSelected
                                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                                        : (mH.hovered ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
                                    border.color: isSelected
                                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.40)
                                        : "transparent"
                                    border.width: 1

                                    Row {
                                        anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                                        spacing: 8

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: mItem.modelData.icon
                                            font.family: "Symbols Nerd Font"
                                            font.pixelSize: 12
                                            color: mItem.isSelected ? Theme.accent : Theme.textMuted
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: mItem.modelData.label
                                            font.pixelSize: 10
                                            font.weight: mItem.isSelected ? Font.Bold : Font.Normal
                                            color: mItem.isSelected ? Theme.accent : Theme.textPrimary
                                        }
                                    }

                                    HoverHandler { id: mH; cursorShape: Qt.PointingHandCursor }
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: {
                                            root.viewMode = mItem.modelData.mode
                                            root._saveState()
                                            root.viewMenuOpen = false
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Empty state (no apps found)
                    Column {
                        anchors.centerIn: parent
                        visible: root.filteredApps.length === 0
                        spacing: 10

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "󰄱"
                            font.family: "Symbols Nerd Font"
                            font.pixelSize: 36
                            color: Theme.textMuted
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: I18n.t("no_apps_found")
                            color: Theme.textMuted
                            font.pixelSize: 12
                        }
                    }

                    Flickable {
                        id: contentFlick
                        anchors.fill: parent
                        visible: root.filteredApps.length > 0
                        contentWidth: width
                        contentHeight: {
                            if (root.viewMode === "list") return listCol.implicitHeight + 8
                            if (root.viewMode === "grid2") return grid2.implicitHeight + 8
                            return grid3.implicitHeight + 8
                        }
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        // ── Mode 1: Lista ──────────────────────────────────
                        Column {
                            id: listCol
                            visible: root.viewMode === "list"
                            width: parent.width
                            spacing: 6

                            Repeater {
                                model: root.viewMode === "list" ? root.filteredApps : []

                                delegate: Rectangle {
                                    id: listRow
                                    required property var modelData
                                    required property int index
                                    readonly property bool isSelected: index === root.selectedIndex
                                    width: parent.width
                                    height: 44
                                    radius: 8
                                    color: isSelected
                                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                                        : (rowH.hovered ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.03))
                                    border.color: isSelected
                                        ? Theme.accent
                                        : Qt.rgba(1, 1, 1, 0.06)
                                    border.width: isSelected ? 2 : 1
                                    Behavior on color { ColorAnimation { duration: 80 } }

                                    HoverHandler { id: rowH; cursorShape: Qt.PointingHandCursor }
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: root.launchApp(listRow.modelData)
                                    }

                                    Row {
                                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                        spacing: 12

                                        IconImage {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 30
                                            height: 30
                                            source: Quickshell.iconPath(listRow.modelData.icon || "", "application-x-executable")
                                        }

                                        Column {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width - 30 - 32 - parent.spacing * 2
                                            spacing: 2

                                            Text {
                                                width: parent.width
                                                text: listRow.modelData.name || ""
                                                color: Theme.textPrimary
                                                font.pixelSize: 12
                                                font.weight: Font.DemiBold
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                width: parent.width
                                                text: listRow.modelData.comment || listRow.modelData.id || ""
                                                color: Theme.textMuted
                                                font.pixelSize: 10
                                                elide: Text.ElideRight
                                            }
                                        }

                                        // Favorite toggle ⭐
                                        Rectangle {
                                            z: 5
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 26
                                            height: 26
                                            radius: 6
                                            color: starH.hovered ? Qt.rgba(1, 1, 1, 0.12) : "transparent"
                                            Text {
                                                anchors.centerIn: parent
                                                text: root.isFavorite(listRow.modelData) ? "⭐" : "󰓎"
                                                font.family: "Symbols Nerd Font"
                                                font.pixelSize: 12
                                                color: root.isFavorite(listRow.modelData) ? "#f9e2af" : Theme.textMuted
                                            }
                                            HoverHandler { id: starH; cursorShape: Qt.PointingHandCursor }
                                            MouseArea {
                                                anchors.fill: parent
                                                onClicked: root.toggleFavorite(listRow.modelData)
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ── Mode 2: Bento 2 Columns ────────────────────────
                        Grid {
                            id: grid2
                            visible: root.viewMode === "grid2"
                            width: parent.width
                            columns: 2
                            spacing: 8

                            readonly property real cellWidth: (width - spacing) / 2

                            Repeater {
                                model: root.viewMode === "grid2" ? root.filteredApps : []

                                delegate: Rectangle {
                                    id: card2
                                    required property var modelData
                                    required property int index
                                    readonly property bool isSelected: index === root.selectedIndex
                                    width: grid2.cellWidth
                                    height: 64
                                    radius: 10
                                    color: isSelected
                                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                                        : (c2H.hovered ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.04))
                                    border.color: isSelected ? Theme.accent : Qt.rgba(1, 1, 1, 0.07)
                                    border.width: isSelected ? 2 : 1
                                    Behavior on color { ColorAnimation { duration: 80 } }

                                    HoverHandler { id: c2H; cursorShape: Qt.PointingHandCursor }
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: root.launchApp(card2.modelData)
                                    }

                                    Row {
                                        anchors { fill: parent; leftMargin: 12; rightMargin: 10 }
                                        spacing: 12

                                        IconImage {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 38
                                            height: 38
                                            source: Quickshell.iconPath(card2.modelData.icon || "", "application-x-executable")
                                        }

                                        Column {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width - 38 - 28 - parent.spacing * 2
                                            spacing: 3

                                            Text {
                                                width: parent.width
                                                text: card2.modelData.name || ""
                                                color: Theme.textPrimary
                                                font.pixelSize: 12
                                                font.weight: Font.DemiBold
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                width: parent.width
                                                text: card2.modelData.comment || card2.modelData.id || ""
                                                color: Theme.textMuted
                                                font.pixelSize: 10
                                                elide: Text.ElideRight
                                                maximumLineCount: 2
                                                wrapMode: Text.WordWrap
                                            }
                                        }

                                        // Favorite toggle ⭐
                                        Rectangle {
                                            z: 5
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 24
                                            height: 24
                                            radius: 6
                                            color: s2H.hovered ? Qt.rgba(1, 1, 1, 0.12) : "transparent"
                                            Text {
                                                anchors.centerIn: parent
                                                text: root.isFavorite(card2.modelData) ? "⭐" : "󰓎"
                                                font.family: "Symbols Nerd Font"
                                                font.pixelSize: 12
                                                color: root.isFavorite(card2.modelData) ? "#f9e2af" : Theme.textMuted
                                            }
                                            HoverHandler { id: s2H; cursorShape: Qt.PointingHandCursor }
                                            MouseArea {
                                                anchors.fill: parent
                                                onClicked: root.toggleFavorite(card2.modelData)
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ── Mode 3: Bento 3 Columns ────────────────────────
                        Grid {
                            id: grid3
                            visible: root.viewMode === "grid3"
                            width: parent.width
                            columns: 3
                            spacing: 8

                            readonly property real cellWidth: (width - spacing * 2) / 3

                            Repeater {
                                model: root.viewMode === "grid3" ? root.filteredApps : []

                                delegate: Rectangle {
                                    id: card3
                                    required property var modelData
                                    required property int index
                                    readonly property bool isSelected: index === root.selectedIndex
                                    width: grid3.cellWidth
                                    height: 52
                                    radius: 8
                                    color: isSelected
                                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                                        : (c3H.hovered ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.04))
                                    border.color: isSelected ? Theme.accent : Qt.rgba(1, 1, 1, 0.07)
                                    border.width: isSelected ? 2 : 1
                                    Behavior on color { ColorAnimation { duration: 80 } }

                                    HoverHandler { id: c3H; cursorShape: Qt.PointingHandCursor }
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: root.launchApp(card3.modelData)
                                    }

                                    Row {
                                        anchors { fill: parent; leftMargin: 10; rightMargin: 8 }
                                        spacing: 8

                                        IconImage {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 32
                                            height: 32
                                            source: Quickshell.iconPath(card3.modelData.icon || "", "application-x-executable")
                                        }

                                        Item {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width - 32 - 24 - parent.spacing * 2
                                            height: parent.height

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: parent.width
                                                text: card3.modelData.name || ""
                                                color: Theme.textPrimary
                                                font.pixelSize: 11
                                                font.weight: Font.DemiBold
                                                elide: Text.ElideRight
                                            }
                                        }

                                        // Favorite toggle ⭐
                                        Rectangle {
                                            z: 5
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 22
                                            height: 22
                                            radius: 6
                                            color: s3H.hovered ? Qt.rgba(1, 1, 1, 0.12) : "transparent"
                                            Text {
                                                anchors.centerIn: parent
                                                text: root.isFavorite(card3.modelData) ? "⭐" : "󰓎"
                                                font.family: "Symbols Nerd Font"
                                                font.pixelSize: 11
                                                color: root.isFavorite(card3.modelData) ? "#f9e2af" : Theme.textMuted
                                            }
                                            HoverHandler { id: s3H; cursorShape: Qt.PointingHandCursor }
                                            MouseArea {
                                                anchors.fill: parent
                                                onClicked: root.toggleFavorite(card3.modelData)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
