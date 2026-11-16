import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../../"

// ============================================================
// Twili Shell - Bento Kanban TasksView (Brain_Shell Architecture)
// Three-column Kanban task board with local atomic JSON persistence
// Path: $HOME/.local/state/twili/tasks.json
// Features:
// - 3 Columns (To Do, Ongoing, Done) with task counters
// - Inline task creation with autofocus, Enter commit and Esc cancel
// - Task cards with editable title, priority pills (High, Med, Low),
//   reactive urgency border glow, relative due dates
// - Drag swipe with 3D tilt, lift physics and elastic snap
// - Column transfer buttons (← / →) with rubber-band entry overshoot
// - Inline delete confirmation modal (Enter confirm, Esc cancel)
// - Column clear button (🗑) with safe confirmation
// - Date and Time Picker popup with 42-day calendar and time steppers
// ============================================================

Item {
    id: root
    focus: true

    // ── Persistent state ──────────────────────────────────────────────────────
    property var    _tasks:    []
    property int    _nextId:   0
    property string _filePath: ""
    property bool   _ignoreNextFileChange: false
    readonly property bool _hasPendingReminders: {
        for (let i = 0; i < root._tasks.length; i++) {
            const t = root._tasks[i];
            if (t && t.column !== 2 && (t.dueDate || "") !== "" && !t.notified) return true;
        }
        return false;
    }

    // ── Animation tracking ────────────────────────────────────────────────────
    property var _newCardIds:      ({})   // id → true (y slide-in on creation)
    property var _entryDirections: ({})   // id → dir  (x spring on column move)

    // ── Confirmation overlays ─────────────────────────────────────────────────
    property int delConfirmId:        -1  // task id with delete overlay open, -1 = none
    property int clearColConfirmIdx:  -1  // column index with clear confirmation open, -1 = none

    // ── Due date picker state ─────────────────────────────────────────────────
    property int    pickerTaskId:  -1
    property int    pickerYear:    0
    property int    pickerMonth:   0
    property int    pickerDay:     0     // 0 = date not selected
    property bool   pickerHasTime: false
    property int    pickerTimeH:   12
    property int    pickerTimeM:   0
    property var    pickerDays:    []

    readonly property var _monthNames: [
        "Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio",
        "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"
    ]
    readonly property var _dowNames: ["Do", "Lu", "Ma", "Mi", "Ju", "Vi", "Sá"]

    // ── Boot: resolve $HOME → create state dir & default file if missing → load ─
    Process {
        command: ["bash", "-c", "echo $HOME"]
        running: true
        stdout: SplitParser {
            onRead: function(line) {
                var h = line.trim()
                if (h === "") return
                root._filePath = h + "/.local/state/twili/tasks.json"
                var defaultJson = JSON.stringify({
                    tasks: [
                        { id: 1, title: "Portar tablero Kanban interactivo de Brain_Shell", column: 1, urgency: "high", dueDate: "" },
                        { id: 2, title: "Configurar lanzador de aplicaciones y atajos", column: 0, urgency: "medium", dueDate: "" },
                        { id: 3, title: "Completar la transición de la barra y el dashboard Bento", column: 2, urgency: "low", dueDate: "" },
                        { id: 4, title: "Validar soporte de cuidado de batería Asus al 80%", column: 2, urgency: "low", dueDate: "" }
                    ],
                    nextId: 5
                })
                mkProc.command = [
                    "bash", "-c",
                    "mkdir -p \"$HOME/.local/state/twili\" && " +
                    "[ -f '" + root._filePath + "' ] || printf '%s' '" + defaultJson.replace(/'/g, "'\\''") + "' > '" + root._filePath + "'"
                ]
                mkProc.running = false
                mkProc.running = true
            }
        }
    }

    Process {
        id: mkProc
        command: []
        running: false
        onRunningChanged: {
            if (!running && root._filePath !== "") {
                tasksFile.reload()
            }
        }
    }

    FileView {
        id: tasksFile
        path: root._filePath
        watchChanges: root._filePath !== ""
        onFileChanged: {
            if (root._ignoreNextFileChange) {
                root._ignoreNextFileChange = false
                return
            }
            tasksFile.reload()
        }
        onLoaded: {
            try {
                const o = JSON.parse(tasksFile.text())
                root._tasks  = o.tasks  || []
                root._nextId = o.nextId || 0
            } catch(e) {
                root._tasks = []
                root._nextId = 0
            }
        }
    }

    function _parseDueTimestamp(s) {
        if (!s || s.length < 10) return NaN
        const dp = s.substring(0, 10).split("-")
        if (dp.length !== 3) return NaN
        let hh = 9, mm = 0
        if (s.length >= 16) {
            const tp = s.substring(11, 16).split(":")
            hh = parseInt(tp[0]) || 0
            mm = parseInt(tp[1]) || 0
        }
        return new Date(parseInt(dp[0]), parseInt(dp[1]) - 1, parseInt(dp[2]), hh, mm, 0).getTime()
    }

    Timer {
        id: reminderTimer
        interval: 30000
        repeat: true
        running: root._hasPendingReminders
        onTriggered: {
            const nowMs = Date.now()
            let changed = false
            const list = root._tasks.slice()
            for (let i = 0; i < list.length; i++) {
                const t = list[i]
                if (!t || t.column === 2 || t.notified || !(t.dueDate || "")) continue
                const dueMs = root._parseDueTimestamp(t.dueDate)
                if (!isNaN(dueMs) && dueMs <= nowMs) {
                    Quickshell.execDetached([
                        "notify-send", "-a", "Twili Tasks", "-u", "normal",
                        "Recordatorio de tarea", t.title || "Tarea vencida"
                    ])
                    const copy = Object.assign({}, t, { notified: true })
                    list[i] = copy
                    changed = true
                }
            }
            if (changed) {
                root._tasks = list
                root._save()
            }
        }
    }

    // ── Save (Atomic write via .tmp file and mv) ──────────────────────────────
    function _save() {
        if (_filePath === "") return
        root._ignoreNextFileChange = true
        var s = JSON.stringify({ tasks: _tasks, nextId: _nextId })
        wrProc.command = [
            "bash", "-c",
            "printf '%s' '" + s.replace(/'/g, "'\\''") + "' > '" + _filePath + ".tmp' && mv -f '" + _filePath + ".tmp' '" + _filePath + "'"
        ]
        wrProc.running = false
        wrProc.running = true
    }
    Process { id: wrProc; command: []; running: false }

    // ── Reset overlays when view becomes invisible ────────────────────────────
    onVisibleChanged: {
        if (!visible) {
            root.delConfirmId = -1
            root.clearColConfirmIdx = -1
            root.pickerTaskId = -1
        }
    }

    // ── Mutations ─────────────────────────────────────────────────────────────
    function _addTask(col, title) {
        var id   = root._nextId++
        var list = root._tasks.slice()
        list.unshift({ id: id, title: title, column: col, urgency: "", dueDate: "" })
        root._newCardIds = Object.assign({}, root._newCardIds, { [id]: true })
        root._tasks = list
        _save()
    }

    function _moveTask(id, dir) {
        var list = root._tasks.slice()
        for (var i = 0; i < list.length; i++) {
            if (list[i].id !== id) continue
            var nc = list[i].column + dir
            if (nc < 0 || nc > 2) return
            root._entryDirections = Object.assign({}, root._entryDirections, { [id]: dir })
            list[i] = Object.assign({}, list[i], { column: nc })
            break
        }
        root._tasks = list
        _save()
    }

    function _removeTask(id) {
        root._tasks = root._tasks.filter(function(t) { return t.id !== id })
        if (root.delConfirmId === id) root.delConfirmId = -1
        _save()
    }

    function _clearColumn(colIdx) {
        root._tasks = root._tasks.filter(function(t) { return t.column !== colIdx })
        root.clearColConfirmIdx = -1
        _save()
    }

    function _patchTask(id, key, val) {
        var list = root._tasks.slice()
        for (var i = 0; i < list.length; i++) {
            if (list[i].id !== id) continue
            var t = Object.assign({}, list[i])
            t[key] = val
            list[i] = t
            break
        }
        root._tasks = list
        _save()
    }

    // ── Urgency helpers ───────────────────────────────────────────────────────
    function _urgColor(u) {
        if (u === "high")   return "#f38ba8"
        if (u === "medium") return "#f9e2af"
        if (u === "low")    return "#a6e3a1"
        return "transparent"
    }

    function _urgLabel(u) {
        if (u === "high")   return I18n.t("high")
        if (u === "medium") return I18n.t("med")
        if (u === "low")    return I18n.t("low")
        return ""
    }

    // ── Due date helpers ──────────────────────────────────────────────────────
    function _zp2(n) { return n < 10 ? "0" + n : "" + n }

    function _formatDue(s) {
        if (!s || s === "") return ""
        var months = [
            "Ene", "Feb", "Mar", "Abr", "May", "Jun",
            "Jul", "Ago", "Sep", "Oct", "Nov", "Dic"
        ]
        var now = new Date()
        var todayStr = now.getFullYear() + "-" + _zp2(now.getMonth()+1) + "-" + _zp2(now.getDate())
        var datePart = s.length >= 10 ? s.substring(0, 10) : ""
        var timePart = s.length >= 16 ? s.substring(11, 16) : ""
        var dateLabel = ""
        if (datePart !== "") {
            if (datePart === todayStr) {
                dateLabel = I18n.t("today")
            } else {
                var dp = datePart.split("-")
                var mIdx = parseInt(dp[1]) - 1
                dateLabel = (months[mIdx] || "") + " " + parseInt(dp[2])
            }
        }
        if (dateLabel !== "" && timePart !== "") return dateLabel + " " + timePart
        if (dateLabel !== "") return dateLabel
        if (timePart !== "") return I18n.t("today") + " " + timePart
        return ""
    }

    // ── Picker helpers ────────────────────────────────────────────────────────
    function _openPicker(taskId) {
        root.pickerTaskId  = taskId
        var now = new Date()
        root.pickerYear    = now.getFullYear()
        root.pickerMonth   = now.getMonth()
        root.pickerDay     = 0
        root.pickerHasTime = false
        root.pickerTimeH   = 12
        root.pickerTimeM   = 0

        for (var i = 0; i < root._tasks.length; i++) {
            if (root._tasks[i].id !== taskId) continue
            var s = root._tasks[i].dueDate || ""
            if (s === "") break
            var dp2 = s.length >= 10 ? s.substring(0, 10) : ""
            var tp  = s.length >= 16 ? s.substring(11, 16) : ""
            if (dp2 !== "") {
                var p = dp2.split("-")
                root.pickerYear  = parseInt(p[0])
                root.pickerMonth = parseInt(p[1]) - 1
                root.pickerDay   = parseInt(p[2])
            }
            if (tp !== "") {
                var tParts = tp.split(":")
                root.pickerTimeH   = parseInt(tParts[0]) || 0
                root.pickerTimeM   = parseInt(tParts[1]) || 0
                root.pickerHasTime = true
            }
            break
        }
        _rebuildPickerDays()
    }

    function _rebuildPickerDays() {
        var firstDow   = new Date(root.pickerYear, root.pickerMonth, 1).getDay()
        var daysInMon  = new Date(root.pickerYear, root.pickerMonth + 1, 0).getDate()
        var daysInPrev = new Date(root.pickerYear, root.pickerMonth, 0).getDate()
        var days = []
        for (var p = firstDow - 1; p >= 0; p--) {
            days.push({ n: daysInPrev - p, cur: false })
        }
        for (var d = 1; d <= daysInMon; d++) {
            days.push({ n: d, cur: true })
        }
        var tail = 42 - days.length
        for (var t = 1; t <= tail; t++) {
            days.push({ n: t, cur: false })
        }
        root.pickerDays = days
    }

    onPickerYearChanged:  _rebuildPickerDays()
    onPickerMonthChanged: _rebuildPickerDays()

    function _commitPicker() {
        if (root.pickerTaskId < 0) return
        var datePart = "", timePart = ""
        if (root.pickerDay > 0) {
            var m = root.pickerMonth + 1
            datePart = root.pickerYear + "-" + _zp2(m) + "-" + _zp2(root.pickerDay)
        }
        if (root.pickerHasTime) {
            timePart = _zp2(root.pickerTimeH) + ":" + _zp2(root.pickerTimeM)
        }

        var result = ""
        if (datePart !== "" && timePart !== "") {
            result = datePart + " " + timePart
        } else if (datePart !== "") {
            result = datePart
        } else if (timePart !== "") {
            var now = new Date()
            result = now.getFullYear() + "-" + _zp2(now.getMonth()+1) + "-" + _zp2(now.getDate()) + " " + timePart
        }
        _patchTask(root.pickerTaskId, "dueDate", result)
        _patchTask(root.pickerTaskId, "notified", false)
        root.pickerTaskId = -1
    }

    // ── Delete / Clear keyboard handler ───────────────────────────────────────
    Item {
        id: deleteKeyHandler
        Keys.onReturnPressed: function(ev) {
            if (root.delConfirmId >= 0) {
                root._removeTask(root.delConfirmId)
                ev.accepted = true
            } else if (root.clearColConfirmIdx >= 0) {
                root._clearColumn(root.clearColConfirmIdx)
                ev.accepted = true
            }
        }
        Keys.onEscapePressed: function(ev) {
            if (root.delConfirmId >= 0) {
                root.delConfirmId = -1
                ev.accepted = true
            } else if (root.clearColConfirmIdx >= 0) {
                root.clearColConfirmIdx = -1
                ev.accepted = true
            }
        }
    }

    onDelConfirmIdChanged: {
        if (delConfirmId >= 0) deleteKeyHandler.forceActiveFocus()
    }
    onClearColConfirmIdxChanged: {
        if (clearColConfirmIdx >= 0) deleteKeyHandler.forceActiveFocus()
    }

    // ── Column defs ───────────────────────────────────────────────────────────
    readonly property var colDefs: [
        { idx: 0, label: I18n.t("kanban_todo") },
        { idx: 1, label: I18n.t("kanban_ongoing") },
        { idx: 2, label: I18n.t("kanban_done") }
    ]

    // ── Column layout ─────────────────────────────────────────────────────────
    Row {
        id: mainRow
        anchors.fill: parent
        anchors.topMargin: 4
        spacing: 10

        Repeater {
            model: root.colDefs

            delegate: Item {
                id: colItem
                required property var modelData

                readonly property int    cIdx:   modelData.idx
                readonly property string cLabel: modelData.label
                readonly property var    cTasks: {
                    var ci = cIdx
                    return root._tasks.filter(function(t) { return t.column === ci })
                }

                property bool draftOpen: false

                width:  (mainRow.width - mainRow.spacing * 2) / 3
                height: parent.height

                // Bento column chassis with Liquid Glass styling
                Rectangle {
                    anchors.fill: parent
                    radius: Theme.cornerRadius
                    color: Theme.cardBackground
                    border.color: Theme.islandSurfaceBorder
                    border.width: 1
                }

                Column {
                    anchors { fill: parent; margins: 12 }
                    spacing: 8

                    // Column Header
                    Item {
                        width: parent.width
                        height: 28

                        // Column Title & Count Badge
                        Row {
                            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                            spacing: 8

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: colItem.cLabel
                                color: Theme.textPrimary
                                font.family: Theme.fontDisplay
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                            }

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: cntT.implicitWidth + 12
                                height: 18
                                radius: 9
                                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)

                                Text {
                                    id: cntT
                                    anchors.centerIn: parent
                                    text: colItem.cTasks.length
                                    color: Theme.accent
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                }
                            }
                        }

                        // Right header actions (Trash 🗑 & Add +)
                        Row {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            spacing: 6

                            // Clear column button (🗑)
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 24
                                height: 24
                                radius: 6
                                visible: colItem.cTasks.length > 0
                                color: trashH.hovered
                                    ? Qt.rgba(248/255, 113/255, 113/255, 0.20)
                                    : Qt.rgba(1, 1, 1, 0.05)
                                border.color: trashH.hovered
                                    ? Qt.rgba(248/255, 113/255, 113/255, 0.35)
                                    : Qt.rgba(1, 1, 1, 0.08)
                                border.width: 1
                                Behavior on color { ColorAnimation { duration: 100 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰩹"
                                    font.family: "Symbols Nerd Font"
                                    font.pixelSize: 12
                                    color: trashH.hovered ? "#f87171" : Theme.textMuted
                                    Behavior on color { ColorAnimation { duration: 100 } }
                                }

                                HoverHandler { id: trashH; cursorShape: Qt.PointingHandCursor }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: root.clearColConfirmIdx = colItem.cIdx
                                }
                            }

                            // Add (+) button
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 24
                                height: 24
                                radius: 6
                                color: addH.hovered
                                    ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                                    : Qt.rgba(1, 1, 1, 0.06)
                                border.color: addH.hovered
                                    ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.40)
                                    : Qt.rgba(1, 1, 1, 0.10)
                                border.width: 1
                                Behavior on color { ColorAnimation { duration: 100 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "+"
                                    color: addH.hovered ? Theme.accent : Theme.textPrimary
                                    font.pixelSize: 15
                                    font.weight: Font.DemiBold
                                }

                                HoverHandler { id: addH; cursorShape: Qt.PointingHandCursor }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        colItem.draftOpen = true
                                        draftTimer.restart()
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 1
                        color: Theme.islandSurfaceBorder
                    }

                    Timer {
                        id: draftTimer
                        interval: 50
                        onTriggered: {
                            if (colItem.draftOpen) draftInput.forceActiveFocus()
                        }
                    }

                    // Content Area with Draft Composer + Scrollable Cards
                    Item {
                        width:  parent.width
                        height: parent.height - 28 - 1 - parent.spacing * 2

                        // Draft inline card — slides down from header
                        Item {
                            id: draftWrap
                            z: 2
                            width: parent.width
                            height: colItem.draftOpen ? draftRect.implicitHeight + 6 : 0
                            clip: true
                            Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                            Rectangle {
                                id: draftRect
                                anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 3 }
                                radius: 8
                                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.08)
                                border.color: draftInput.activeFocus
                                    ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.55)
                                    : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25)
                                border.width: 1
                                implicitHeight: draftInput.contentHeight + 24
                                Behavior on border.color { ColorAnimation { duration: 100 } }

                                Text {
                                    anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                                    visible: draftInput.text === ""
                                    text: I18n.t("task_title_placeholder")
                                    color: Qt.rgba(1, 1, 1, 0.30)
                                    font.pixelSize: 12
                                }

                                TextInput {
                                    id: draftInput
                                    anchors { left: parent.left; right: parent.right; leftMargin: 10; rightMargin: 10; verticalCenter: parent.verticalCenter }
                                    color: Theme.textPrimary
                                    font.pixelSize: 12
                                    wrapMode: TextInput.WordWrap
                                    selectionColor: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)

                                    function commit() {
                                        var t = text.trim()
                                        if (t !== "") root._addTask(colItem.cIdx, t)
                                        colItem.draftOpen = false
                                        text = ""
                                        root.forceActiveFocus()
                                    }

                                    Keys.onReturnPressed: function(ev) {
                                        commit()
                                        ev.accepted = true
                                    }
                                    Keys.onEscapePressed: function(ev) {
                                        colItem.draftOpen = false
                                        text = ""
                                        ev.accepted = true
                                        root.forceActiveFocus()
                                    }
                                    onActiveFocusChanged: {
                                        if (!activeFocus && colItem.draftOpen) commit()
                                    }
                                }
                            }
                        }

                        // Task cards list with smooth scroll
                        Flickable {
                            anchors.top:       draftWrap.bottom
                            anchors.left:      parent.left
                            anchors.right:     parent.right
                            anchors.topMargin: colItem.draftOpen ? 6 : 0
                            height:            parent.height - draftWrap.height - (colItem.draftOpen ? 6 : 0)
                            contentWidth:      width
                            contentHeight:     taskCol.implicitHeight + 6
                            clip:              true
                            boundsBehavior:    Flickable.StopAtBounds

                            Column {
                                id: taskCol
                                width: parent.width
                                spacing: 8

                                Repeater {
                                    model: colItem.cTasks
                                    delegate: TaskCard {
                                        required property var modelData
                                        width:    parent.width
                                        taskData: modelData
                                        colIdx:   colItem.cIdx
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Picker dim overlay ────────────────────────────────────────────────────
    Rectangle {
        anchors.fill: parent
        z: 29
        visible: root.pickerTaskId >= 0
        color: Qt.rgba(0, 0, 0, 0.45)
        MouseArea {
            anchors.fill: parent
            onClicked: root.pickerTaskId = -1
        }
    }

    // ── Clear column confirmation overlay ─────────────────────────────────────
    Rectangle {
        anchors.fill: parent
        z: 32
        visible: root.clearColConfirmIdx >= 0
        color: Qt.rgba(0, 0, 0, 0.45)

        MouseArea {
            anchors.fill: parent
            onClicked: root.clearColConfirmIdx = -1
        }

        Rectangle {
            anchors.centerIn: parent
            width: 280
            height: clearColBox.implicitHeight + 28
            radius: Theme.cornerRadius
            color: Theme.cardBackground
            border.color: Theme.islandSurfaceBorder
            border.width: 1

            MouseArea { anchors.fill: parent; onClicked: {} }

            Column {
                id: clearColBox
                anchors.centerIn: parent
                spacing: 12

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: I18n.t("clear_column_confirm")
                    color: Theme.textPrimary
                    font.family: Theme.fontDisplay
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 10

                    Rectangle {
                        width: 80; height: 26; radius: 6
                        color: clrColCancelH.hovered ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06)
                        border.color: Qt.rgba(1, 1, 1, 0.12); border.width: 1
                        Behavior on color { ColorAnimation { duration: 80 } }
                        Text { anchors.centerIn: parent; text: I18n.t("cancel"); font.pixelSize: 11; color: Theme.textSecondary }
                        HoverHandler { id: clrColCancelH; cursorShape: Qt.PointingHandCursor }
                        MouseArea { anchors.fill: parent; onClicked: root.clearColConfirmIdx = -1 }
                    }

                    Rectangle {
                        width: 80; height: 26; radius: 6
                        color: clrColConfirmH.hovered ? "#dc2626" : "#b91c1c"
                        Behavior on color { ColorAnimation { duration: 80 } }
                        Text { anchors.centerIn: parent; text: I18n.t("confirm"); font.pixelSize: 11; font.weight: Font.Bold; color: "white" }
                        HoverHandler { id: clrColConfirmH; cursorShape: Qt.PointingHandCursor }
                        MouseArea { anchors.fill: parent; onClicked: root._clearColumn(root.clearColConfirmIdx) }
                    }
                }
            }
        }
    }

    // ── Date / time picker popup ──────────────────────────────────────────────
    Rectangle {
        id: datePicker
        z: 30
        anchors.centerIn: parent
        visible: root.pickerTaskId >= 0

        width:  240
        height: pickerCol.implicitHeight + 24
        radius: Theme.cornerRadius
        color: Theme.cardBackground
        border.color: Theme.islandSurfaceBorder
        border.width: 1

        MouseArea { anchors.fill: parent; onClicked: {} }

        Column {
            id: pickerCol
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
            spacing: 8

            // Month navigation
            Item {
                width: parent.width; height: 22
                Text {
                    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                    text: "‹"; font.pixelSize: 18
                    color: pmH.hovered ? Theme.textPrimary : Theme.textMuted
                    Behavior on color { ColorAnimation { duration: 80 } }
                    HoverHandler { id: pmH; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (root.pickerMonth === 0) {
                                root.pickerMonth = 11
                                root.pickerYear--
                            } else {
                                root.pickerMonth--
                            }
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    text: root._monthNames[root.pickerMonth] + "  " + root.pickerYear
                    color: Theme.textPrimary
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }

                Text {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    text: "›"; font.pixelSize: 18
                    color: nmH.hovered ? Theme.textPrimary : Theme.textMuted
                    Behavior on color { ColorAnimation { duration: 80 } }
                    HoverHandler { id: nmH; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (root.pickerMonth === 11) {
                                root.pickerMonth = 0
                                root.pickerYear++
                            } else {
                                root.pickerMonth++
                            }
                        }
                    }
                }
            }

            // Day-of-week headers
            Item {
                width: parent.width; height: 14
                Row {
                    anchors.fill: parent
                    Repeater {
                        model: root._dowNames
                        delegate: Text {
                            width: Math.floor(parent.parent.width / 7)
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            color: Theme.textMuted
                        }
                    }
                }
            }

            // Day grid (42 days)
            Grid {
                id: dayGrid
                width: parent.width; columns: 7; rows: 6
                readonly property real cW: width / 7
                readonly property real cH: 24

                Repeater {
                    model: root.pickerDays
                    delegate: Item {
                        required property var modelData
                        required property int index
                        width: dayGrid.cW; height: dayGrid.cH

                        readonly property bool isSel: modelData.cur && modelData.n === root.pickerDay
                        readonly property bool isNow: {
                            var n = new Date()
                            return modelData.cur &&
                                   modelData.n === n.getDate() &&
                                   root.pickerMonth === n.getMonth() &&
                                   root.pickerYear === n.getFullYear()
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.min(dayGrid.cW, dayGrid.cH) - 2
                            height: width
                            radius: width / 2
                            color: isSel
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.85)
                                : isNow ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.15)
                                        : dayH.hovered && modelData.cur ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
                            border.color: isNow && !isSel ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.40) : "transparent"
                            border.width: 1
                            Behavior on color { ColorAnimation { duration: 80 } }

                            Text {
                                anchors.centerIn: parent
                                text: modelData.n
                                font.pixelSize: 9
                                font.weight: isSel ? Font.Bold : Font.Normal
                                color: isSel ? Theme.textOnPrimary
                                    : modelData.cur ? Theme.textPrimary : Qt.rgba(1, 1, 1, 0.15)
                            }
                        }
                        HoverHandler { id: dayH; enabled: modelData.cur; cursorShape: Qt.PointingHandCursor }
                        TapHandler  { enabled: modelData.cur; onTapped: root.pickerDay = modelData.n }
                    }
                }
            }

            Rectangle { width: parent.width; height: 1; color: Theme.islandSurfaceBorder }

            // Time Row
            Item {
                width: parent.width; height: timeInner.implicitHeight

                Row {
                    id: timeInner
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 10

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󰥔"
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: 13
                        color: Theme.accent
                    }

                    // Controls when time is active
                    Row {
                        spacing: 4
                        visible: root.pickerHasTime
                        anchors.verticalCenter: parent.verticalCenter

                        // Hour column
                        Column {
                            spacing: 2; anchors.verticalCenter: parent.verticalCenter
                            Rectangle {
                                width: 26; height: 18; radius: 4
                                color: hUpH.hovered ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05)
                                border.color: Qt.rgba(1, 1, 1, 0.10); border.width: 1
                                Behavior on color { ColorAnimation { duration: 80 } }
                                Text { anchors.centerIn: parent; text: "▲"; font.pixelSize: 7; color: Theme.textSecondary }
                                HoverHandler { id: hUpH; cursorShape: Qt.PointingHandCursor }
                                MouseArea { anchors.fill: parent; onClicked: root.pickerTimeH = (root.pickerTimeH + 1) % 24 }
                            }
                            Rectangle {
                                width: 26; height: 24; radius: 4
                                color: Qt.rgba(1, 1, 1, 0.07); border.color: Qt.rgba(1, 1, 1, 0.10); border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: root._zp2(root.pickerTimeH)
                                    font.pixelSize: 13; font.family: "JetBrains Mono"; font.weight: Font.Bold
                                    color: Theme.accent
                                }
                            }
                            Rectangle {
                                width: 26; height: 18; radius: 4
                                color: hDnH.hovered ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05)
                                border.color: Qt.rgba(1, 1, 1, 0.10); border.width: 1
                                Behavior on color { ColorAnimation { duration: 80 } }
                                Text { anchors.centerIn: parent; text: "▼"; font.pixelSize: 7; color: Theme.textSecondary }
                                HoverHandler { id: hDnH; cursorShape: Qt.PointingHandCursor }
                                MouseArea { anchors.fill: parent; onClicked: root.pickerTimeH = (root.pickerTimeH + 23) % 24 }
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: ":"
                            font.pixelSize: 15
                            font.weight: Font.Bold
                            color: Theme.textPrimary
                        }

                        // Minute column
                        Column {
                            spacing: 2; anchors.verticalCenter: parent.verticalCenter
                            Rectangle {
                                width: 26; height: 18; radius: 4
                                color: mUpH.hovered ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05)
                                border.color: Qt.rgba(1, 1, 1, 0.10); border.width: 1
                                Behavior on color { ColorAnimation { duration: 80 } }
                                Text { anchors.centerIn: parent; text: "▲"; font.pixelSize: 7; color: Theme.textSecondary }
                                HoverHandler { id: mUpH; cursorShape: Qt.PointingHandCursor }
                                MouseArea { anchors.fill: parent; onClicked: root.pickerTimeM = (root.pickerTimeM + 5) % 60 }
                            }
                            Rectangle {
                                width: 26; height: 24; radius: 4
                                color: Qt.rgba(1, 1, 1, 0.07); border.color: Qt.rgba(1, 1, 1, 0.10); border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: root._zp2(root.pickerTimeM)
                                    font.pixelSize: 13; font.family: "JetBrains Mono"; font.weight: Font.Bold
                                    color: Theme.accent
                                }
                            }
                            Rectangle {
                                width: 26; height: 18; radius: 4
                                color: mDnH.hovered ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05)
                                border.color: Qt.rgba(1, 1, 1, 0.10); border.width: 1
                                Behavior on color { ColorAnimation { duration: 80 } }
                                Text { anchors.centerIn: parent; text: "▼"; font.pixelSize: 7; color: Theme.textSecondary }
                                HoverHandler { id: mDnH; cursorShape: Qt.PointingHandCursor }
                                MouseArea { anchors.fill: parent; onClicked: root.pickerTimeM = (root.pickerTimeM + 55) % 60 }
                            }
                        }

                        // Clear time ✕
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 18; height: 18; radius: 9
                            color: clrTH.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.05)
                            Behavior on color { ColorAnimation { duration: 80 } }
                            Text { anchors.centerIn: parent; text: "✕"; font.pixelSize: 8; color: Theme.textMuted }
                            HoverHandler { id: clrTH; cursorShape: Qt.PointingHandCursor }
                            MouseArea { anchors.fill: parent; onClicked: root.pickerHasTime = false }
                        }
                    }

                    // "Add time" pill (when no time set)
                    Rectangle {
                        visible: !root.pickerHasTime
                        anchors.verticalCenter: parent.verticalCenter
                        width: addTL.implicitWidth + 18; height: 24; radius: 12
                        color: addTH.hovered
                            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                            : Qt.rgba(1, 1, 1, 0.06)
                        border.color: Qt.rgba(1, 1, 1, 0.10); border.width: 1
                        Behavior on color { ColorAnimation { duration: 80 } }
                        Text {
                            id: addTL; anchors.centerIn: parent
                            text: I18n.t("set_due_date"); font.pixelSize: 10
                            color: addTH.hovered ? Theme.accent : Theme.textSecondary
                            Behavior on color { ColorAnimation { duration: 80 } }
                        }
                        HoverHandler { id: addTH; cursorShape: Qt.PointingHandCursor }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: { root.pickerHasTime = true; root.pickerTimeH = 12; root.pickerTimeM = 0 }
                        }
                    }
                }
            }

            Rectangle { width: parent.width; height: 1; color: Theme.islandSurfaceBorder }

            // Clear / Done Buttons
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 10

                Rectangle {
                    width: 90; height: 28; radius: 8
                    color: clrH.hovered ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.05)
                    border.color: Qt.rgba(1, 1, 1, 0.10); border.width: 1
                    Behavior on color { ColorAnimation { duration: 80 } }
                    Text { anchors.centerIn: parent; text: I18n.t("clear"); font.pixelSize: 11; color: Theme.textSecondary }
                    HoverHandler { id: clrH; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            root._patchTask(root.pickerTaskId, "dueDate", "")
                            root.pickerTaskId = -1
                        }
                    }
                }

                Rectangle {
                    width: 90; height: 28; radius: 8
                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, doneH.hovered ? 0.30 : 0.18)
                    border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.40); border.width: 1
                    Behavior on color { ColorAnimation { duration: 80 } }
                    Text {
                        anchors.centerIn: parent
                        text: I18n.t("done")
                        font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.accent
                    }
                    HoverHandler { id: doneH; cursorShape: Qt.PointingHandCursor }
                    MouseArea { anchors.fill: parent; onClicked: root._commitPicker() }
                }
            }
        }
    }

    // ── TaskCard Component ────────────────────────────────────────────────────
    component TaskCard: Item {
        id: card

        property var taskData
        property int colIdx

        property bool showExtra: false
        property real xEntry:    0
        property real dragX:     0

        readonly property bool isDelConfirm: root.delConfirmId === taskData.id

        height: cardBg.implicitHeight + 2

        transform: [
            Translate { x: card.dragX + card.xEntry },
            Rotation {
                origin.x: card.width / 2; origin.y: card.height / 2
                axis { x: 0; y: 1; z: 0 }
                angle: (card.dragX / 65.0) * -12
                Behavior on angle { SpringAnimation { spring: 2.5; damping: 0.3 } }
            }
        ]

        scale: dragHandler.active ? 0.94 : 1.0
        Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutBack; easing.overshoot: 1.5 } }

        Behavior on x { SpringAnimation { spring: 2.0; damping: 0.25 } }
        Behavior on y { SpringAnimation { spring: 2.0; damping: 0.25 } }

        Component.onCompleted: {
            var id = card.taskData.id
            if (root._newCardIds[id]) {
                delete root._newCardIds[id]
            } else if (root._entryDirections[id] !== undefined) {
                var dir = root._entryDirections[id]
                delete root._entryDirections[id]
                card.xEntry = dir * 36
                xSpringAnim.restart()
            }
        }

        NumberAnimation {
            id: xSpringAnim
            target: card; property: "xEntry"; to: 0
            duration: 400
            easing.type: Easing.OutBack
            easing.overshoot: 1.6
        }

        // Swipe / Drag to move
        DragHandler {
            id: dragHandler
            target: null
            xAxis.enabled: true; yAxis.enabled: false; dragThreshold: 12

            onActiveChanged: {
                if (!active) {
                    var d = card.dragX
                    snapAnim.start()
                    var dir = d > 0 ? 1 : -1
                    if (Math.abs(d) > 50 && card.colIdx + dir >= 0 && card.colIdx + dir <= 2) {
                        root._moveTask(card.taskData.id, dir)
                    }
                }
            }
            onTranslationChanged: {
                if (active) card.dragX = Math.max(-65, Math.min(65, translation.x))
            }
        }

        NumberAnimation {
            id: snapAnim; target: card; property: "dragX"; to: 0
            duration: 600
            easing.type: Easing.OutElastic
            easing.amplitude: 1.2
            easing.period: 0.6
        }

        readonly property real dragAmt: Math.abs(dragX) / 65.0
        readonly property color dragTint: {
            if (dragX >  2) return Qt.rgba(166/255, 227/255, 161/255, dragAmt * 0.35)
            if (dragX < -2) return Qt.rgba(243/255, 139/255, 168/255, dragAmt * 0.35)
            return "transparent"
        }

        // Card body
        Rectangle {
            id: cardBg
            width: parent.width; radius: 8
            color: Qt.rgba(1, 1, 1, 0.05)
            border.color: {
                var u = card.taskData.urgency
                if (u === "high")   return Qt.rgba(243/255, 139/255, 168/255, 0.55)
                if (u === "medium") return Qt.rgba(249/255, 226/255, 175/255, 0.40)
                if (u === "low")    return Qt.rgba(166/255, 227/255, 161/255, 0.40)
                return Qt.rgba(1, 1, 1, 0.10)
            }
            border.width: 1
            Behavior on border.color { ColorAnimation { duration: 150 } }
            implicitHeight: body.implicitHeight + 18

            Rectangle {
                anchors.fill: parent; radius: parent.radius; color: card.dragTint
                Behavior on color { ColorAnimation { duration: 60 } }
            }

            Column {
                id: body
                anchors { left: parent.left; right: parent.right; leftMargin: 10; rightMargin: 10; top: parent.top; topMargin: 9 }
                spacing: 6

                // Editable Title
                TextInput {
                    width: parent.width
                    text: card.taskData.title
                    color: Theme.textPrimary
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    wrapMode: TextInput.WordWrap
                    selectionColor: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
                    onEditingFinished: {
                        var t = text.trim()
                        if (t !== "") root._patchTask(card.taskData.id, "title", t)
                    }
                }

                // Badges row (Urgency pill + Due date badge)
                Row {
                    visible: card.taskData.urgency !== "" || (card.taskData.dueDate || "") !== ""
                    spacing: 6

                    Rectangle {
                        visible: card.taskData.urgency !== ""
                        anchors.verticalCenter: parent.verticalCenter
                        width: urgL.implicitWidth + 12; height: 16; radius: 8
                        color: root._urgColor(card.taskData.urgency); opacity: 0.88

                        Text {
                            id: urgL
                            anchors.centerIn: parent
                            text: root._urgLabel(card.taskData.urgency)
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            color: Theme.textOnPrimary
                        }
                    }

                    Row {
                        visible: (card.taskData.dueDate || "") !== ""
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        Text {
                            text: "󰃭"
                            font.family: "Symbols Nerd Font"
                            font.pixelSize: 10
                            color: Theme.accent
                        }

                        Text {
                            text: root._formatDue(card.taskData.dueDate || "")
                            font.pixelSize: 9
                            color: Theme.textSecondary
                        }
                    }
                }

                // Expandable extra drawer
                Column {
                    visible: card.showExtra; width: parent.width; spacing: 6

                    // Urgency picker
                    Row {
                        spacing: 5
                        Text { anchors.verticalCenter: parent.verticalCenter; text: I18n.t("urgency"); font.pixelSize: 9; color: Theme.textMuted }
                        Repeater {
                            model: ["", "low", "medium", "high"]
                            delegate: Rectangle {
                                required property string modelData
                                property bool sel: card.taskData.urgency === modelData
                                width: uT.implicitWidth + 12; height: 17; radius: 9
                                color: sel ? (modelData === "" ? Qt.rgba(1, 1, 1, 0.15) : root._urgColor(modelData))
                                           : (uH.hovered ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.05))
                                border.color: Qt.rgba(1, 1, 1, sel ? 0.20 : 0.08); border.width: 1
                                Behavior on color { ColorAnimation { duration: 100 } }

                                Text {
                                    id: uT; anchors.centerIn: parent; font.pixelSize: 9
                                    text: modelData === "" ? I18n.t("none") : (modelData === "low" ? I18n.t("low") : (modelData === "medium" ? I18n.t("med") : I18n.t("high")))
                                    color: (sel && modelData !== "") ? Theme.textOnPrimary : Theme.textSecondary
                                }
                                HoverHandler { id: uH; cursorShape: Qt.PointingHandCursor }
                                MouseArea { anchors.fill: parent; onClicked: root._patchTask(card.taskData.id, "urgency", modelData) }
                            }
                        }
                    }

                    // Due date row
                    Row {
                        spacing: 6
                        Text { anchors.verticalCenter: parent.verticalCenter; text: I18n.t("due_date"); font.pixelSize: 9; color: Theme.textMuted }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: dueLbl.implicitWidth + 20; height: 20; radius: 10
                            color: dueBH.hovered
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                                : Qt.rgba(1, 1, 1, 0.07)
                            border.color: Qt.rgba(1, 1, 1, 0.12); border.width: 1
                            Behavior on color { ColorAnimation { duration: 80 } }

                            Text {
                                id: dueLbl; anchors.centerIn: parent; font.pixelSize: 9
                                text: (card.taskData.dueDate || "") !== "" ? root._formatDue(card.taskData.dueDate) : I18n.t("set_due_date")
                                color: (card.taskData.dueDate || "") !== "" ? Theme.accent : Theme.textMuted
                                Behavior on color { ColorAnimation { duration: 80 } }
                            }
                            HoverHandler { id: dueBH; cursorShape: Qt.PointingHandCursor }
                            MouseArea { anchors.fill: parent; onClicked: root._openPicker(card.taskData.id) }
                        }

                        // Clear ✕
                        Rectangle {
                            visible: (card.taskData.dueDate || "") !== ""
                            anchors.verticalCenter: parent.verticalCenter
                            width: 16; height: 16; radius: 8
                            color: clrDH.hovered ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05)
                            Behavior on color { ColorAnimation { duration: 80 } }
                            Text { anchors.centerIn: parent; text: "✕"; font.pixelSize: 8; color: Theme.textMuted }
                            HoverHandler { id: clrDH; cursorShape: Qt.PointingHandCursor }
                            MouseArea { anchors.fill: parent; onClicked: root._patchTask(card.taskData.id, "dueDate", "") }
                        }
                    }
                }

                // Action Bar
                Item {
                    width: parent.width; height: 22

                    // Toggle extra drawer ▾ / ▴
                    Rectangle {
                        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                        width: 20; height: 20; radius: 5
                        color: optH.hovered ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
                        border.color: Qt.rgba(1, 1, 1, 0.10); border.width: 1
                        Behavior on color { ColorAnimation { duration: 80 } }
                        Text {
                            anchors.centerIn: parent
                            text: card.showExtra ? "▴" : "▾"
                            font.pixelSize: 10
                            color: optH.hovered ? Theme.textPrimary : Theme.textSecondary
                        }
                        HoverHandler { id: optH; cursorShape: Qt.PointingHandCursor }
                        MouseArea { anchors.fill: parent; onClicked: card.showExtra = !card.showExtra }
                    }

                    Row {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: 4

                        // Move left ←
                        Rectangle {
                            visible: card.colIdx > 0
                            width: 20; height: 20; radius: 5
                            color: lH.hovered ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : Qt.rgba(1, 1, 1, 0.08)
                            border.color: Qt.rgba(1, 1, 1, 0.10); border.width: 1
                            Behavior on color { ColorAnimation { duration: 80 } }
                            Text {
                                anchors.centerIn: parent
                                text: "←"
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: lH.hovered ? Theme.accent : Theme.textSecondary
                            }
                            HoverHandler { id: lH; cursorShape: Qt.PointingHandCursor }
                            MouseArea { anchors.fill: parent; onClicked: root._moveTask(card.taskData.id, -1) }
                        }

                        // Move right →
                        Rectangle {
                            visible: card.colIdx < 2
                            width: 20; height: 20; radius: 5
                            color: rH.hovered ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : Qt.rgba(1, 1, 1, 0.08)
                            border.color: Qt.rgba(1, 1, 1, 0.10); border.width: 1
                            Behavior on color { ColorAnimation { duration: 80 } }
                            Text {
                                anchors.centerIn: parent
                                text: "→"
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: rH.hovered ? Theme.accent : Theme.textSecondary
                            }
                            HoverHandler { id: rH; cursorShape: Qt.PointingHandCursor }
                            MouseArea { anchors.fill: parent; onClicked: root._moveTask(card.taskData.id, 1) }
                        }

                        // Delete ✕
                        Rectangle {
                            width: 20; height: 20; radius: 5
                            color: dH.hovered ? Qt.rgba(248/255, 113/255, 113/255, 0.25) : Qt.rgba(1, 1, 1, 0.08)
                            border.color: dH.hovered ? Qt.rgba(248/255, 113/255, 113/255, 0.40) : Qt.rgba(1, 1, 1, 0.10)
                            border.width: 1
                            Behavior on color { ColorAnimation { duration: 80 } }
                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                color: dH.hovered ? "#f87171" : Qt.rgba(248/255, 113/255, 113/255, 0.70)
                                Behavior on color { ColorAnimation { duration: 80 } }
                            }
                            HoverHandler { id: dH; cursorShape: Qt.PointingHandCursor }
                            MouseArea { anchors.fill: parent; onClicked: root.delConfirmId = card.taskData.id }
                        }
                    }
                }
            }

            // Delete confirmation overlay inside card
            Rectangle {
                anchors.fill: parent; radius: parent.radius
                visible: card.isDelConfirm
                color: Theme.cardBackground

                Column {
                    anchors.centerIn: parent; spacing: 8

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: I18n.t("delete_task_confirm")
                        color: Theme.textPrimary
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 8

                        Rectangle {
                            width: 60; height: 24; radius: 6
                            color: cnH.hovered ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05)
                            border.color: Qt.rgba(1, 1, 1, 0.10); border.width: 1
                            Behavior on color { ColorAnimation { duration: 80 } }
                            Text { anchors.centerIn: parent; text: I18n.t("cancel"); font.pixelSize: 10; color: Theme.textSecondary }
                            HoverHandler { id: cnH; cursorShape: Qt.PointingHandCursor }
                            MouseArea { anchors.fill: parent; onClicked: root.delConfirmId = -1 }
                        }

                        Rectangle {
                            width: 60; height: 24; radius: 6
                            color: cfH.hovered ? "#dc2626" : "#b91c1c"
                            Behavior on color { ColorAnimation { duration: 80 } }
                            Text { anchors.centerIn: parent; text: I18n.t("confirm"); font.pixelSize: 10; font.weight: Font.Bold; color: "white" }
                            HoverHandler { id: cfH; cursorShape: Qt.PointingHandCursor }
                            MouseArea { anchors.fill: parent; onClicked: root._removeTask(card.taskData.id) }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "↵ confirm · ⎋ cancel"
                        font.pixelSize: 8
                        color: Theme.textMuted
                    }
                }
            }
        }
    }
}
