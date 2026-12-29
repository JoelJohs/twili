import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Widgets
import Quickshell.Io
import "../../../"
import "../../../services"
import "../../"
import "../../../Calc.js" as Calc

// ============================================================
// Twili Shell - AppsView (Two-View App Explorer)
// - Idle (no query): 170px categories column + 5-column icon grid (64px icons)
// - Searching: hidden categories + centered ~640px results list with Enter badge
// - Full keyboard nav: arrows, Tab/Shift+Tab, Ctrl+D, Enter, Esc
// - Persistent Favorites in ~/.local/state/twili/app_launcher.json
// ============================================================

Item {
    id: root

    property bool active: false
    signal appLaunched(var app)

    // ── State ─────────────────────────────────────────────────────────────────
    property var    favorites: ["kitty.desktop", "zen.desktop", "visual-studio-code.desktop"]
    property var    usage: ({}) // { "app.desktop": { count: N, lastUsed: epochMs } }
    property string _stateDir: ""
    property string _filePath: ""
    property string searchQuery: ""
    property int    selectedCategoryIndex: 0
    property int    selectedIndex: 0

    readonly property bool isActionMode: root.searchQuery.trim().startsWith(">")
    readonly property bool isSearching: root.searchQuery.trim() !== ""
    readonly property string activeCategoryId: {
        var c = root.categoriesList[root.selectedCategoryIndex]
        return c ? c.id : "all"
    }

    // ── Quick Actions (>command) — closed dispatch, never interpolates user input ──
    readonly property var quickActions: [
        {
            isAction: true,
            id: "light",
            iconGlyph: "󰖙",
            aliases: ["claro", "light"],
            name: I18n.lang === "es" ? "Tema claro" : "Light theme",
            comment: ">claro · >light"
        },
        {
            isAction: true,
            id: "dark",
            iconGlyph: "󰖔",
            aliases: ["oscuro", "dark"],
            name: I18n.lang === "es" ? "Tema oscuro" : "Dark theme",
            comment: ">oscuro · >dark"
        },
        {
            isAction: true,
            id: "wallpaper",
            iconGlyph: "󰸉",
            aliases: ["fondo", "wallpaper"],
            name: I18n.lang === "es" ? "Cambiar fondo" : "Change wallpaper",
            comment: ">fondo · >wallpaper"
        },
        {
            isAction: true,
            id: "screenshot",
            iconGlyph: "󰄀",
            aliases: ["captura", "screenshot"],
            name: I18n.lang === "es" ? "Capturar pantalla" : "Take screenshot",
            comment: ">captura · >screenshot"
        },
        {
            isAction: true,
            id: "settings",
            iconGlyph: "󰒓",
            aliases: ["ajustes", "settings"],
            name: I18n.lang === "es" ? "Abrir ajustes" : "Open settings",
            comment: ">ajustes · >settings"
        },
        {
            isAction: true,
            id: "lock",
            iconGlyph: "󰌾",
            aliases: ["bloquear", "lock"],
            name: I18n.lang === "es" ? "Bloquear pantalla" : "Lock screen",
            comment: ">bloquear · >lock"
        }
    ]

    // ── Categories definition ─────────────────────────────────────────────────
    readonly property var categoriesList: [
        { id: "favorites", label: I18n.t("favorites"),    match: null },
        { id: "all",       label: I18n.t("all_apps"),     match: null },
        { id: "dev",       label: I18n.t("cat_dev"),      match: ["development", "ide", "texteditor"] },
        { id: "internet",  label: I18n.t("cat_internet"), match: ["network", "webbrowser"] },
        { id: "media",     label: I18n.t("cat_media"),    match: ["audiovideo", "audio", "video", "player"] },
        { id: "graphics",  label: I18n.t("cat_graphics"), match: ["graphics", "photography", "2dgraphics", "rastergraphics"] },
        { id: "office",    label: I18n.t("cat_office"),   match: ["office", "wordprocessor", "spreadsheet"] },
        { id: "system",    label: I18n.t("cat_system"),   match: ["system", "settings"] },
        { id: "utility",   label: I18n.t("cat_utility"),  match: ["utility", "core"] },
        { id: "games",     label: I18n.t("cat_games"),    match: ["game", "actiongame", "adventuregame", "arcadegame", "boardgame", "emulator", "simulation"] }
    ]

    // ── Applications & Scoring ────────────────────────────────────────────────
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

    function _desktopId(app) {
        if (!app || !app.id) return ""
        return app.id.endsWith(".desktop") ? app.id : (app.id + ".desktop")
    }

    function usageStats(app) {
        if (!app || !app.id || !root.usage) return { count: 0, lastUsed: 0 }
        var id = root._desktopId(app)
        var rec = root.usage[id] || root.usage[app.id]
        if (!rec || typeof rec !== "object") return { count: 0, lastUsed: 0 }
        return {
            count: (typeof rec.count === "number" && rec.count > 0) ? rec.count : 0,
            lastUsed: (typeof rec.lastUsed === "number" && rec.lastUsed > 0) ? rec.lastUsed : 0
        }
    }

    function compareUsage(a, b) {
        var ua = root.usageStats(a)
        var ub = root.usageStats(b)
        if (ub.count !== ua.count) return ub.count - ua.count
        if (ub.lastUsed !== ua.lastUsed) return ub.lastUsed - ua.lastUsed
        return (a.name || "").localeCompare(b.name || "")
    }

    function recordUsage(app) {
        var id = root._desktopId(app)
        if (id === "") return
        var next = {}
        var cur = root.usage || {}
        for (var k in cur) next[k] = cur[k]
        var prev = next[id]
        var prevCount = (prev && typeof prev.count === "number" && prev.count > 0) ? prev.count : 0
        next[id] = { count: prevCount + 1, lastUsed: Date.now() }
        root.usage = next
        root._saveState()
        root.updateFilteredApps()
    }

    function isFavorite(app) {
        if (!app || !app.id || app.isAction) return false
        var id = root._desktopId(app)
        return root.favorites.indexOf(id) !== -1 || root.favorites.indexOf(app.id) !== -1
    }

    function toggleFavorite(app) {
        if (!app || !app.id || app.isAction) return
        var targetId = app.id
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
        if (root.isSearching) {
            for (var i = 0; i < root.filteredApps.length; i++) {
                if (root.filteredApps[i].id === targetId) {
                    root.selectedIndex = i
                    root.ensureSelectedVisible()
                    break
                }
            }
        }
    }

    function isSystemTool(app) {
        var cats = (app.categories || []).map(function(c) { return c.toLowerCase() })
        return cats.indexOf("system") !== -1 || cats.indexOf("settings") !== -1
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

    function updateFilteredApps() {
        var rawQ = root.searchQuery.trim()
        var q = rawQ.toLowerCase()

        if (rawQ.startsWith(">")) {
            var aq = rawQ.slice(1).trim().toLowerCase()
            var matchedActions = []
            for (var ai = 0; ai < root.quickActions.length; ai++) {
                var act = root.quickActions[ai]
                if (aq === "") {
                    matchedActions.push({ act: act, rank: 100 - ai })
                    continue
                }
                var best = -1
                for (var ki = 0; ki < act.aliases.length; ki++) {
                    var al = act.aliases[ki]
                    if (al === aq) best = Math.max(best, 300)
                    else if (al.startsWith(aq)) best = Math.max(best, 200)
                    else if (al.indexOf(aq) !== -1) best = Math.max(best, 100)
                }
                var nm = (act.name || "").toLowerCase()
                if (nm.indexOf(aq) !== -1) best = Math.max(best, 80)
                if (best > 0) matchedActions.push({ act: act, rank: best })
            }
            matchedActions.sort(function(x, y) { return y.rank - x.rank })
            root.filteredApps = matchedActions.map(function(m) { return m.act })
        } else if (q === "") {
            var cat = root.categoriesList[root.selectedCategoryIndex]
            var catId = cat ? cat.id : "all"
            var out = []
            for (var i = 0; i < root.validApps.length; i++) {
                if (root.matchesCategory(root.validApps[i], catId)) {
                    out.push(root.validApps[i])
                }
            }
            out.sort(root.compareUsage)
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
            scored.sort(function(x, y) {
                if (y.score !== x.score) return y.score - x.score
                return root.compareUsage(x.app, y.app)
            })
            var result = Calc.evaluate(rawQ)
            var calcRow = result === null ? [] : [{
                isAction: true,
                id: "calc",
                iconGlyph: "󰃬",
                name: "= " + result,
                comment: I18n.lang === "es" ? "Enter para copiar el resultado" : "Enter to copy the result",
                result: result
            }]
            root.filteredApps = calcRow.concat(scored.map(function(s) { return s.app }))
        }

        if (root.filteredApps.length === 0) {
            root.selectedIndex = 0
        } else if (root.selectedIndex >= root.filteredApps.length) {
            root.selectedIndex = root.filteredApps.length - 1
        }
    }

    function _gridColumns() {
        return root.isSearching ? 1 : 5
    }

    function ensureSelectedVisible() {
        if (root.filteredApps.length === 0) return
        var cols = root._gridColumns()
        var row = Math.floor(root.selectedIndex / cols)
        var itemH = root.isSearching ? 52 : 124
        var sp = root.isSearching ? 4 : 10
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
        root.selectedIndex = Math.max(0, Math.min(root.filteredApps.length - 1, root.selectedIndex + delta))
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
            if (root._filePath !== "") {
                loadProc.command = ["cat", root._filePath]
                loadProc.running = false
                loadProc.running = true
            }
            root.updateValidApps()
            root.selectedCategoryIndex = root.countForCategory("favorites") > 0 ? 0 : 1
            root.selectedIndex = 0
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
    Component.onCompleted: {
        var xdgState = Quickshell.env("XDG_STATE_HOME") || ""
        var home = Quickshell.env("HOME") || ""
        var base = xdgState !== "" ? xdgState : (home !== "" ? (home + "/.local/state") : "")
        if (base !== "") {
            root._stateDir = base + "/twili"
            root._filePath = root._stateDir + "/app_launcher.json"
            loadProc.command = ["cat", root._filePath]
            loadProc.running = false
            loadProc.running = true
        }
        root.updateValidApps()
    }

    function _parseLauncherState(rawText) {
        if (!rawText || rawText.trim() === "") return
        try {
            var obj = JSON.parse(rawText)
            if (Array.isArray(obj)) {
                root.favorites = obj.filter(function(x) { return typeof x === "string" })
                return
            }
            if (!obj || typeof obj !== "object") return
            if (obj.favorites && Array.isArray(obj.favorites)) {
                root.favorites = obj.favorites.filter(function(x) { return typeof x === "string" })
            }
            if (obj.usage && typeof obj.usage === "object" && !Array.isArray(obj.usage)) {
                var cleanUsage = {}
                for (var k in obj.usage) {
                    var rec = obj.usage[k]
                    if (rec && typeof rec === "object") {
                        var c = (typeof rec.count === "number" && isFinite(rec.count) && rec.count > 0) ? Math.floor(rec.count) : 0
                        var t = (typeof rec.lastUsed === "number" && isFinite(rec.lastUsed) && rec.lastUsed > 0) ? rec.lastUsed : 0
                        if (c > 0) cleanUsage[k] = { count: c, lastUsed: t }
                    }
                }
                root.usage = cleanUsage
            }
        } catch(e) {}
    }

    Process {
        id: loadProc
        command: []
        running: false
        stdout: StdioCollector {
            id: loadBuf
            onStreamFinished: {
                root._parseLauncherState(loadBuf.text)
                root.updateValidApps()
                if (root.active && root.selectedCategoryIndex === 0 && root.countForCategory("favorites") === 0) {
                    root.selectedCategoryIndex = 1
                }
            }
        }
    }

    function _saveState() {
        if (root._filePath === "" || root._stateDir === "") return
        var payload = JSON.stringify({ favorites: root.favorites, usage: root.usage }, null, 2)
        var favPayload = JSON.stringify(root.favorites)
        saveProc.command = [
            "bash", "-c",
            "mkdir -p \"$1\" && printf '%s' \"$2\" > \"$3.tmp\" && mv -f \"$3.tmp\" \"$3\" && printf '%s' \"$4\" > \"$1/launcher_favorites.json\"",
            "_", root._stateDir, payload, root._filePath, favPayload
        ]
        saveProc.running = false
        saveProc.running = true
    }
    Process { id: saveProc; command: []; running: false }

    function executeAction(action) {
        if (!action || !action.isAction) return
        switch (action.id) {
        case "calc":
            Quickshell.execDetached(["wl-copy", "--", action.result])
            Popups.close("dashboard")
            break
        case "light":
            ConfigService.setColorScheme("light")
            Popups.close("dashboard")
            break
        case "dark":
            ConfigService.setColorScheme("dark")
            Popups.close("dashboard")
            break
        case "wallpaper":
            Popups.close("dashboard")
            WallpaperService.open()
            break
        case "screenshot":
            Popups.open("capture")
            break
        case "settings":
            Popups.openDashboard("config", false)
            break
        case "lock":
            Popups.close("dashboard")
            Quickshell.execDetached(["quickshell", "ipc", "call", "lock", "lock"])
            break
        default:
            return
        }
    }

    function launchApp(app) {
        if (!app) return
        if (app.isAction) {
            root.executeAction(app)
            return
        }
        var desktopId = root._desktopId(app)
        root.recordUsage(app)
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

    // ── Main Layout ───────────────────────────────────────────────────────────
    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // ── Wallpaper Header (104px) + Centered Search Pill ──────────────────
        ClippingRectangle {
            id: headerBanner
            Layout.fillWidth: true
            Layout.preferredHeight: 104
            radius: Theme.cornerRadius
            color: Theme.cardBackground
            border.width: 0

            Image {
                anchors.fill: parent
                asynchronous: true
                cache: false
                fillMode: Image.PreserveAspectCrop
                source: Theme.sharpWallpaperSource
                sourceSize: Qt.size(Math.max(1, Math.round(headerBanner.width)), Math.max(1, Math.round(headerBanner.height)))
                visible: status === Image.Ready
            }

            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.36) }
                    GradientStop { position: 0.55; color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.58) }
                    GradientStop { position: 1.0; color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.86) }
                }
            }

            Rectangle {
                anchors.centerIn: parent
                width: Math.min(parent.width - 48, 520)
                height: 44
                radius: height / 2
                color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.90)

                RowLayout {
                    anchors { fill: parent; leftMargin: 16; rightMargin: 12 }
                    spacing: 10

                    Text {
                        text: "󰍉"
                        font.family: Theme.iconFont
                        font.pixelSize: 15
                        color: searchInput.activeFocus ? Theme.accent : Theme.textMuted
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Text {
                            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                            visible: searchInput.text === ""
                            text: I18n.t("apps_search_placeholder")
                            color: Theme.textMuted
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsBody
                        }

                        TextInput {
                            id: searchInput
                            anchors.fill: parent
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.textPrimary
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsBody
                            clip: true
                            selectionColor: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
                            Accessible.role: Accessible.EditableText
                            Accessible.name: I18n.t("search_apps")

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
                                } else {
                                    ev.accepted = false
                                }
                            }
                            Keys.onRightPressed: function(ev) {
                                if (text === "" && root._gridColumns() > 1) {
                                    root.moveSelection(1)
                                    ev.accepted = true
                                } else {
                                    ev.accepted = false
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

                    Rectangle {
                        visible: searchInput.text !== ""
                        implicitWidth: 22
                        implicitHeight: 22
                        radius: height / 2
                        color: clrSH.hovered ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14) : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsCaption
                            color: Theme.textSecondary
                        }

                        HoverHandler { id: clrSH; cursorShape: Qt.PointingHandCursor }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                searchInput.text = ""
                                searchInput.forceActiveFocus()
                            }
                        }
                    }
                }
            }
        }

        // ── Body: Categories (170px) + 5-Col Grid OR Centered 640px List ─────
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 12

            // Categories Column (hidden when searching)
            Flickable {
                visible: !root.isSearching
                Layout.preferredWidth: 170
                Layout.minimumWidth: 170
                Layout.maximumWidth: 170
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: catCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: catCol
                    width: parent.width
                    spacing: 2

                    Repeater {
                        model: root.categoriesList

                        delegate: Rectangle {
                            id: catRow
                            required property var modelData
                            required property int index
                            readonly property bool isSelected: root.selectedCategoryIndex === index

                            width: parent.width
                            height: 30
                            radius: Theme.radiusM
                            Accessible.role: Accessible.ListItem
                            Accessible.name: modelData.label
                            color: isSelected
                                ? Theme.accent
                                : (catH.hovered ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.06) : "transparent")
                            Behavior on color { ColorAnimation { duration: Theme.animFast } }

                            RowLayout {
                                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                                spacing: 8

                                Text {
                                    Layout.fillWidth: true
                                    text: catRow.modelData.label
                                    color: catRow.isSelected ? Theme.textOnPrimary : Theme.textPrimary
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: Theme.fsLabel
                                    font.weight: catRow.isSelected ? Font.Bold : Font.Normal
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: root.countForCategory(catRow.modelData.id)
                                    color: catRow.isSelected ? Theme.textOnPrimary : Theme.textMuted
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: Theme.fsCaption
                                }
                            }

                            HoverHandler { id: catH; cursorShape: Qt.PointingHandCursor }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.selectedCategoryIndex = catRow.index
                                    searchInput.forceActiveFocus()
                                }
                            }
                        }
                    }
                }
            }

            // Apps Content Area
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                // Empty state
                Text {
                    anchors.centerIn: parent
                    visible: root.filteredApps.length === 0
                    text: root.isSearching
                        ? I18n.t("apps_no_match").replace("%1", root.searchQuery.trim())
                        : I18n.t("no_apps_found")
                    color: Theme.textMuted
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.fsBody
                }

                Flickable {
                    id: contentFlick
                    anchors.fill: parent
                    visible: root.filteredApps.length > 0
                    contentWidth: width
                    contentHeight: root.isSearching ? (searchList.implicitHeight + 8) : (appGrid.implicitHeight + 8)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    // ── View 1: 5-Column Icon Grid (No Search) ───────────────
                    Grid {
                        id: appGrid
                        visible: !root.isSearching
                        width: contentFlick.width
                        columns: 5
                        spacing: 10

                        readonly property real cellWidth: (width - spacing * 4) / 5

                        Repeater {
                            model: !root.isSearching ? root.filteredApps : []

                            delegate: Rectangle {
                                id: gridTile
                                required property var modelData
                                required property int index
                                readonly property bool isSelected: index === root.selectedIndex
                                readonly property bool showFavStar: root.activeCategoryId !== "favorites" && root.isFavorite(modelData)

                                width: appGrid.cellWidth
                                height: 124
                                radius: Theme.radiusL
                                Accessible.role: Accessible.Button
                                Accessible.name: modelData.name || ""
                                color: isSelected
                                    ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08)
                                    : (tileH.hovered ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.05) : "transparent")
                                border.color: isSelected ? Theme.accent : "transparent"
                                border.width: isSelected ? 2 : 0
                                Behavior on color { ColorAnimation { duration: Theme.animFast } }

                                Text {
                                    visible: gridTile.showFavStar
                                    anchors { top: parent.top; right: parent.right; topMargin: 8; rightMargin: 8 }
                                    text: "󰓎"
                                    font.family: Theme.iconFont
                                    font.pixelSize: 11
                                    color: Theme.accent
                                }

                                Column {
                                    anchors.centerIn: parent
                                    width: parent.width - 16
                                    spacing: 8

                                    IconImage {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: 64
                                        height: 64
                                        source: Quickshell.iconPath(gridTile.modelData.icon || "", "application-x-executable")
                                    }

                                    Text {
                                        width: parent.width
                                        horizontalAlignment: Text.AlignHCenter
                                        text: gridTile.modelData.name || ""
                                        color: Theme.textPrimary
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: Theme.fsLabel
                                        maximumLineCount: 1
                                        elide: Text.ElideRight
                                    }
                                }

                                HoverHandler { id: tileH; cursorShape: Qt.PointingHandCursor }
                                MouseArea {
                                    anchors.fill: parent
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: function(mouse) {
                                        if (mouse.button === Qt.RightButton) {
                                            root.toggleFavorite(gridTile.modelData)
                                        } else {
                                            root.launchApp(gridTile.modelData)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ── View 2: Centered 640px Results List (Searching) ──────
                    Column {
                        id: searchList
                        visible: root.isSearching
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(contentFlick.width, 640)
                        spacing: 4

                        Repeater {
                            model: root.isSearching ? root.filteredApps : []

                            delegate: Rectangle {
                                id: listRow
                                required property var modelData
                                required property int index
                                readonly property bool isSelected: index === root.selectedIndex
                                readonly property string descText: modelData.comment || modelData.genericName || ""

                                width: searchList.width
                                height: 52
                                radius: Theme.radiusL
                                Accessible.role: Accessible.Button
                                Accessible.name: modelData.name || ""
                                color: isSelected
                                    ? Theme.accent
                                    : (rowH.hovered ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.06) : "transparent")
                                Behavior on color { ColorAnimation { duration: Theme.animFast } }

                                RowLayout {
                                    anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                                    spacing: 12

                                    Rectangle {
                                        visible: Boolean(listRow.modelData.isAction)
                                        Layout.preferredWidth: 34
                                        Layout.preferredHeight: 34
                                        radius: Theme.radiusM
                                        color: listRow.isSelected
                                            ? Qt.rgba(Theme.textOnPrimary.r, Theme.textOnPrimary.g, Theme.textOnPrimary.b, 0.18)
                                            : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)

                                        Text {
                                            anchors.centerIn: parent
                                            text: listRow.modelData.iconGlyph || ">"
                                            font.family: Theme.iconFont
                                            font.pixelSize: 16
                                            color: listRow.isSelected ? Theme.textOnPrimary : Theme.accent
                                        }
                                    }

                                    IconImage {
                                        visible: !Boolean(listRow.modelData.isAction)
                                        Layout.preferredWidth: 34
                                        Layout.preferredHeight: 34
                                        source: Quickshell.iconPath(listRow.modelData.icon || "", "application-x-executable")
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        Text {
                                            Layout.fillWidth: true
                                            text: listRow.modelData.name || ""
                                            color: listRow.isSelected ? Theme.textOnPrimary : Theme.textPrimary
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: Theme.fsBody
                                            font.weight: Font.Bold
                                            maximumLineCount: 1
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            visible: listRow.descText !== ""
                                            Layout.fillWidth: true
                                            text: listRow.descText
                                            color: listRow.isSelected
                                                ? Qt.rgba(Theme.textOnPrimary.r, Theme.textOnPrimary.g, Theme.textOnPrimary.b, 0.80)
                                                : Theme.textSecondary
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: Theme.fsCaption
                                            maximumLineCount: 1
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Text {
                                        visible: root.isFavorite(listRow.modelData)
                                        text: "󰓎"
                                        font.family: Theme.iconFont
                                        font.pixelSize: 12
                                        color: listRow.isSelected ? Theme.textOnPrimary : Theme.accent
                                    }

                                    Rectangle {
                                        visible: listRow.isSelected
                                        implicitWidth: enterHint.implicitWidth + 12
                                        implicitHeight: 22
                                        radius: Theme.radiusS
                                        color: Qt.rgba(Theme.textOnPrimary.r, Theme.textOnPrimary.g, Theme.textOnPrimary.b, 0.14)

                                        Text {
                                            id: enterHint
                                            anchors.centerIn: parent
                                            text: "Enter ↵"
                                            color: Theme.textOnPrimary
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: Theme.fsCaption
                                            font.weight: Font.Medium
                                        }
                                    }
                                }

                                HoverHandler { id: rowH; cursorShape: Qt.PointingHandCursor }
                                MouseArea {
                                    anchors.fill: parent
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: function(mouse) {
                                        if (mouse.button === Qt.RightButton) {
                                            root.toggleFavorite(listRow.modelData)
                                        } else {
                                            root.launchApp(listRow.modelData)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // ── Keyboard Hints Footer ────────────────────────────────────────────
        Row {
            Layout.alignment: Qt.AlignHCenter
            spacing: 16

            component KeyHint: Row {
                required property string keyText
                required property string labelText
                spacing: 6

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: kTxt.implicitWidth + 10
                    height: 20
                    radius: Theme.radiusS
                    color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08)

                    Text {
                        id: kTxt
                        anchors.centerIn: parent
                        text: keyText
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsCaption
                        color: Theme.textSecondary
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: labelText
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.fsCaption
                    color: Theme.textMuted
                }
            }

            KeyHint { keyText: root.isSearching ? "↑ ↓" : "← ↑ ↓ →"; labelText: I18n.t("apps_hint_move") }
            KeyHint { keyText: "Enter"; labelText: I18n.t("apps_hint_open") }
            KeyHint { keyText: "Ctrl D"; labelText: I18n.t("apps_hint_favorite") }
            KeyHint {
                keyText: root.isSearching ? "Esc" : "Tab"
                labelText: root.isSearching ? I18n.t("apps_hint_clear") : I18n.t("apps_hint_category")
            }
        }
    }
}
