import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

// ============================================================
// Twili Shell Workspace Overview (Dynamic Island Expansion)
// Features:
// - Expands smoothly from the Left Island under [ Workspace X | app ].
// - Zero polling timers: reads Quickshell.Hyprland.workspaces & toplevels.
// - Full-screen backdrop catcher for outside clicks & Escape key dismiss.
// - Strict mutual exclusion with DynamicIsland, QuickSettings & Launcher.
// - Displays all active workspaces and their open windows.
// - One-click jump to workspace or focus directly to a specific window.
// ============================================================

PanelWindow {
    id: root

    readonly property string iconFont: "Symbols Nerd Font"

    WlrLayershell.namespace: "twili:workspaceoverview"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: root.isExpanded ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: root.isExpanded

    mask: Region {
        item: root.isExpanded ? backdropArea : null
    }

    // ── Panel State & Mutual Exclusion ────────────────────────
    property bool isExpanded: false
    readonly property bool overviewVisible: isExpanded
    property var dynamicIslandRef: null
    property var quickSettingsRef: null
    property var launcherRef: null
    property var settingsRef: null

    function open(): void {
        if (root.dynamicIslandRef && root.dynamicIslandRef.currentState === "expanded") {
            root.dynamicIslandRef.collapseToIdle();
        }
        if (root.quickSettingsRef && root.quickSettingsRef.quickSettingsVisible) {
            root.quickSettingsRef.close();
        }
        if (root.launcherRef && root.launcherRef.launcherVisible) {
            root.launcherRef.close();
        }
        if (root.settingsRef && root.settingsRef.settingsVisible) {
            root.settingsRef.close();
        }
        root.isExpanded = true;
        panelCard.forceActiveFocus();
    }

    function close(): void {
        root.isExpanded = false;
    }

    function toggle(): void {
        if (root.isExpanded) {
            root.close();
        } else {
            root.open();
        }
    }

    // ── Dispatch & Focus Helpers (Lua & Conf Hyprland Support) ─
    function navigateToWorkspace(wsId): void {
        var targetId = String(typeof wsId === "object" && wsId !== null ? (wsId.id || 1) : wsId);
        var numId = parseInt(targetId, 10);
        var windows = root.getWindowsForWorkspace(isNaN(numId) ? wsId : numId);

        // 1. Si el workspace de destino tiene ventanas, enfocar la primera ventana directamente
        // Esto conmuta el workspace en Hyprland de forma atómica y ancla el foco en destino
        var targetAddr = "";
        if (windows.length > 0) {
            var w = windows[0];
            if (w.address) {
                targetAddr = (typeof w.address === "number") ? ("0x" + w.address.toString(16)) : (w.address.toString().startsWith("0x") ? w.address : "0x" + w.address);
            } else if (w.lastIpcObject && w.lastIpcObject.address) {
                targetAddr = w.lastIpcObject.address;
            }
        }

        if (targetAddr.length > 0) {
            if (Hyprland.usingLua) {
                Hyprland.dispatch('hl.dsp.focus({ window = "address:' + targetAddr + '" })');
            } else {
                Hyprland.dispatch("focuswindow address:" + targetAddr);
            }
        } else {
            // 2. Si está vacío, despachar el salto de workspace explícito
            if (Hyprland.usingLua) {
                Hyprland.dispatch('hl.dsp.focus({ workspace = "' + targetId + '" })');
            } else {
                Hyprland.dispatch("workspace " + targetId);
            }
        }

        // 3. Contracción suave del panel
        root.isExpanded = false;
    }

    function changeWorkspace(wsId): void {
        root.navigateToWorkspace(wsId);
    }

    function focusWindow(win): void {
        if (!win) return;
        var targetWs = 1;
        if (win.workspace) {
            targetWs = (typeof win.workspace === "object") ? (win.workspace.id || 1) : win.workspace;
        } else if (win.lastIpcObject && win.lastIpcObject.workspace) {
            targetWs = win.lastIpcObject.workspace.id || win.lastIpcObject.workspace;
        }
        root.changeWorkspace(targetWs);

        if (win.wayland && typeof win.wayland.activate === "function") {
            win.wayland.activate();
        }
        if (typeof win.activate === "function") {
            win.activate();
        }

        var hexAddr = "";
        if (win.address) {
            var raw = win.address;
            if (typeof raw === "number") {
                hexAddr = "0x" + raw.toString(16);
            } else {
                hexAddr = "0x" + raw.toString().replace(/^0x/, '');
            }
        } else if (win.lastIpcObject && win.lastIpcObject.address) {
            hexAddr = win.lastIpcObject.address;
        }

        if (hexAddr.length > 0) {
            if (Hyprland.usingLua) {
                Hyprland.dispatch('hl.dsp.focus({ window = "address:' + hexAddr + '" })');
            } else {
                Hyprland.dispatch('hl.dsp.focus({ window = "address:' + hexAddr + '" })');
                Hyprland.dispatch("focuswindow address:" + hexAddr);
            }
        }
    }

    // ── Reactive Workspaces & Toplevels Data ──────────────────
    readonly property int focusedWsId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
    readonly property int activeWsWindowCount: {
        if (!Hyprland.toplevels || !Hyprland.toplevels.values) return 0;
        var cnt = 0;
        for (var i = 0; i < Hyprland.toplevels.values.length; i++) {
            var top = Hyprland.toplevels.values[i];
            if (top && top.workspace && top.workspace.id === root.focusedWsId) {
                cnt++;
            }
        }
        return cnt;
    }

    readonly property string activeAppName: {
        if (activeWsWindowCount === 0) return "desktop";

        var hyprTop = Hyprland.activeToplevel;
        if (hyprTop) {
            if (hyprTop.workspace && hyprTop.workspace.id !== root.focusedWsId) {
                return "desktop";
            }
            var cls = hyprTop.lastIpcObject ? hyprTop.lastIpcObject.class : "";
            return Theme.cleanAppName(cls, hyprTop.title, "");
        }
        var waylandTop = ToplevelManager.activeToplevel;
        if (waylandTop && waylandTop.activated) {
            return Theme.cleanAppName("", waylandTop.title, waylandTop.appId);
        }
        return "desktop";
    }

    readonly property var activeWorkspaces: {
        var currentId = root.focusedWsId;
        var ids = new Set();
        ids.add(currentId);

        if (Hyprland.toplevels && Hyprland.toplevels.values) {
            for (var i = 0; i < Hyprland.toplevels.values.length; i++) {
                var w = Hyprland.toplevels.values[i];
                if (w && w.workspace && w.workspace.id) {
                    ids.add(w.workspace.id);
                }
            }
        }
        return Array.from(ids).sort((a, b) => a - b);
    }

    readonly property int totalWindows: {
        if (!Hyprland.toplevels || !Hyprland.toplevels.values) return 0;
        return Hyprland.toplevels.values.length;
    }

    // ── Scratchpad (special:scratchpad) Tracking ──────────────
    readonly property int scratchpadWindows: {
        if (!Hyprland.toplevels || !Hyprland.toplevels.values) return 0;
        var count = 0;
        for (var i = 0; i < Hyprland.toplevels.values.length; i++) {
            var top = Hyprland.toplevels.values[i];
            if (top && top.workspace && top.workspace.name === "special") {
                count++;
            }
        }
        return count;
    }
    readonly property bool hasScratchpadWindows: scratchpadWindows > 0
    readonly property bool isScratchpadActive: {
        if (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.name === "special") return true;
        if (Hyprland.activeToplevel && Hyprland.activeToplevel.workspace && Hyprland.activeToplevel.workspace.name === "special") return true;
        return false;
    }

    function getWindowsForWorkspace(wsId) {
        if (!Hyprland.toplevels || !Hyprland.toplevels.values) return [];
        return Hyprland.toplevels.values.filter(w => w && w.workspace && (w.workspace.id === wsId));
    }

    function windowsForWorkspace(wsId) {
        return root.getWindowsForWorkspace(wsId);
    }

    // ── IPC Handler ───────────────────────────────────────────
    IpcHandler {
        target: "workspaceoverview"
        function toggle(): void { root.toggle(); }
        function show(): void { root.open(); }
        function hide(): void { root.close(); }
        function switchWorkspace(wsId: int): void { root.changeWorkspace(wsId); }
    }

    // ── Full-Screen Backdrop Area for Outside Clicks ──────────
    MouseArea {
        id: backdropArea
        anchors.fill: parent
        enabled: root.isExpanded
        onClicked: root.close()
    }

    // ── Main Physical Dynamic Island Card ─────────────────
    Rectangle {
        id: panelCard
        anchors.top: parent.top
        anchors.topMargin: 6
        anchors.left: parent.left
        anchors.leftMargin: 12
        width: root.isExpanded ? 380 : (restingPillRow.implicitWidth + 20)
        height: root.isExpanded ? (cardContent.implicitHeight + 28) : 32
        implicitHeight: cardContent.implicitHeight + 28
        radius: root.isExpanded ? 18 : 16
        clip: true

        color: Theme.islandSurface
        border.color: Theme.islandSurfaceBorder
        border.width: 1

        transformOrigin: Item.TopLeft

        Behavior on width {
            NumberAnimation {
                duration: root.isExpanded ? Theme.animDurationSpatial : Theme.animDurationNormal
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.isExpanded ? Theme.curveFastSpatial : Theme.curveAccel
            }
        }
        Behavior on height {
            NumberAnimation {
                duration: root.isExpanded ? Theme.animDurationSpatial : Theme.animDurationNormal
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.isExpanded ? Theme.curveFastSpatial : Theme.curveAccel
            }
        }
        Behavior on implicitHeight {
            NumberAnimation {
                duration: root.isExpanded ? Theme.animDurationSpatial : Theme.animDurationNormal
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.isExpanded ? Theme.curveFastSpatial : Theme.curveAccel
            }
        }
        Behavior on radius {
            NumberAnimation {
                duration: Theme.animDurationNormal
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.curveEffects
            }
        }

        focus: true
        Keys.onEscapePressed: root.close()

        // Absorbs inner clicks so clicking panel doesn't trigger backdropArea
        MouseArea {
            anchors.fill: parent
        }

            // Resting pill row when collapsed / expanding
            // Resting left capsule row (purged in favor of clean bar leftIsland)
            RowLayout {
                id: restingPillRow
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: 10
                visible: false
                spacing: 8

                // 1. App Launcher Button
                Rectangle {
                    implicitWidth: 24
                    implicitHeight: 24
                    radius: 8
                    color: launcherBtnArea.containsMouse ? Theme.itemHover : "transparent"

                    Text {
                        anchors.centerIn: parent
                        font.family: root.iconFont
                        font.pixelSize: 14
                        color: Theme.accent
                        text: "󰀻"
                    }

                    MouseArea {
                        id: launcherBtnArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.launcherRef) root.launcherRef.toggle();
                            else Quickshell.execDetached(["quickshell", "ipc", "call", "launcher", "toggle"]);
                        }
                    }
                }

                // Separator
                Rectangle {
                    implicitWidth: 1
                    implicitHeight: 14
                    color: Theme.islandSurfaceBorder
                }

                // 2. Active Workspace & Window Info Pill ("Workspace 1 | {app}")
                Item {
                    implicitWidth: wsContent.implicitWidth
                    implicitHeight: wsContent.implicitHeight

                    RowLayout {
                        id: wsContent
                        anchors.fill: parent
                        spacing: 6

                        Text {
                            text: "Workspace " + root.focusedWsId
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.accent
                        }

                        Text {
                            text: "|"
                            font.pixelSize: 11
                            color: Theme.textMuted
                        }

                        Text {
                            text: root.activeAppName
                            font.pixelSize: 11
                            font.bold: false
                            color: Theme.textPrimary
                            elide: Text.ElideRight
                            Layout.maximumWidth: 150
                        }
                    }

                    // Click & Scroll area for Workspace Pill in resting state
                    MouseArea {
                        id: wsRestingClickArea
                        anchors.fill: parent
                        enabled: !root.isExpanded
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.open()
                        onWheel: wheel => {
                            if (wheel.angleDelta.y < 0) {
                                if (Hyprland.usingLua) {
                                    Hyprland.dispatch('hl.dsp.focus({ workspace = "r+1" })');
                                } else {
                                    Hyprland.dispatch('hl.dsp.focus({ workspace = "r+1" })');
                                    Hyprland.dispatch("workspace +1");
                                }
                            } else if (wheel.angleDelta.y > 0) {
                                if (Hyprland.usingLua) {
                                    Hyprland.dispatch('hl.dsp.focus({ workspace = "r-1" })');
                                } else {
                                    Hyprland.dispatch('hl.dsp.focus({ workspace = "r-1" })');
                                    Hyprland.dispatch("workspace -1");
                                }
                            }
                        }
                    }
                }

                // 3. Scratchpad Indicator Pill (special:scratchpad)
                Rectangle {
                    id: scratchpadPill
                    visible: root.hasScratchpadWindows
                    implicitHeight: 24
                    implicitWidth: root.hasScratchpadWindows ? (scratchpadRow.implicitWidth + (root.isScratchpadActive ? 14 : 10)) : 0
                    radius: 8
                    scale: scratchpadMouse.pressed ? 0.96 : 1.0

                    color: root.isScratchpadActive ? Theme.accent : (scratchpadMouse.containsMouse ? Theme.itemHover : Theme.islandSurface)
                    border.color: root.isScratchpadActive ? Theme.accent : Theme.islandSurfaceBorder
                    border.width: 1

                    Behavior on implicitWidth {
                        NumberAnimation {
                            duration: Theme.animDurationNormal
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.curveFastSpatial
                        }
                    }
                    Behavior on color {
                        ColorAnimation {
                            duration: Theme.animDurationNormal
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.curveFastSpatial
                        }
                    }
                    Behavior on scale {
                        NumberAnimation {
                            duration: 100
                            easing.type: Easing.OutCubic
                        }
                    }

                    RowLayout {
                        id: scratchpadRow
                        anchors.centerIn: parent
                        spacing: 5

                        Text {
                            font.family: root.iconFont
                            font.pixelSize: 13
                            text: "󰖯"
                            color: root.isScratchpadActive ? Theme.buttonActiveText : Theme.accent
                        }

                        Text {
                            visible: root.isScratchpadActive
                            text: "Scratchpad"
                            font.pixelSize: 11
                            font.bold: true
                            color: root.isScratchpadActive ? Theme.buttonActiveText : Theme.textPrimary
                        }
                    }

                    MouseArea {
                        id: scratchpadMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (Hyprland.usingLua) {
                                Hyprland.dispatch('hl.dsp.workspace.toggle_special()');
                            } else {
                                Hyprland.dispatch("togglespecialworkspace");
                            }
                        }
                    }
                }
            }


            ColumnLayout {
                id: cardContent
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 14
                spacing: 12
                visible: root.isExpanded

                // ── 1. Header Row ─────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        font.family: root.iconFont
                        font.pixelSize: 15
                        color: Theme.accent
                        text: "󰕮"
                    }

                    Text {
                        text: "Espacios de Trabajo"
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    Item { Layout.fillWidth: true }

                    // Total windows badge
                    Rectangle {
                        implicitHeight: 20
                        implicitWidth: badgeText.implicitWidth + 12
                        radius: 10
                        color: Theme.surfaceContainer
                        border.color: Theme.islandSurfaceBorder
                        border.width: 1

                        Text {
                            id: badgeText
                            anchors.centerIn: parent
                            text: root.totalWindows + (root.totalWindows === 1 ? " ventana" : " ventanas")
                            font.pixelSize: 10
                            color: Theme.textSecondary
                        }
                    }

                    // Close button
                    MouseArea {
                        id: closeBtn
                        implicitWidth: 20
                        implicitHeight: 20
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.close()

                        Text {
                            anchors.centerIn: parent
                            font.family: root.iconFont
                            font.pixelSize: 13
                            color: closeBtn.containsMouse ? Theme.error : Theme.textMuted
                            text: "󰅖"
                        }
                    }
                }

                // Separator
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Theme.islandSurfaceBorder
                }

                // ── 2. Workspaces List ────────────────────────
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Repeater {
                        model: root.activeWorkspaces

                        delegate: Rectangle {
                            id: wsCard
                            required property var modelData
                            readonly property int wsId: (typeof modelData === "number") ? modelData : (modelData.id || 1)
                            readonly property bool isCurrent: wsId === root.focusedWsId
                            readonly property var winList: root.getWindowsForWorkspace(wsId)

                            Layout.fillWidth: true
                            implicitHeight: wsCardLayout.implicitHeight + 16
                            radius: 10
                            color: wsCardMouse.containsMouse
                                ? Theme.itemHover
                                : (isCurrent ? Theme.surfaceContainer : "transparent")
                            border.color: isCurrent ? Theme.accent : Theme.islandSurfaceBorder
                            border.width: isCurrent ? 2 : 1

                            // Clic en la tarjeta de workspace cambia inmediatamente a él
                            MouseArea {
                                id: wsCardMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mouse => {
                                    mouse.accepted = true;
                                    root.navigateToWorkspace(wsCard.wsId);
                                }
                            }

                            ColumnLayout {
                                id: wsCardLayout
                                z: 1
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 8

                                // Workspace Card Header
                                Item {
                                    id: wsHeaderItem
                                    Layout.fillWidth: true
                                    implicitHeight: wsHeaderRow.implicitHeight

                                    MouseArea {
                                        id: headerClickArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: mouse => {
                                            mouse.accepted = true;
                                            root.navigateToWorkspace(wsCard.wsId);
                                        }
                                    }

                                    RowLayout {
                                        id: wsHeaderRow
                                        anchors.fill: parent
                                        spacing: 6

                                        Text {
                                            font.family: root.iconFont
                                            font.pixelSize: 13
                                            color: isCurrent ? Theme.accent : Theme.textMuted
                                            text: isCurrent ? "󰄯" : "󰄰"
                                        }

                                        Text {
                                            text: "Workspace " + wsCard.wsId
                                            font.pixelSize: 12
                                            font.bold: true
                                            color: isCurrent ? Theme.textPrimary : Theme.textSecondary
                                        }

                                        // Badge "Activo"
                                        Rectangle {
                                            visible: wsCard.isCurrent
                                            implicitHeight: 16
                                            implicitWidth: actBadgeText.implicitWidth + 8
                                            radius: 4
                                            color: Theme.accent

                                            Text {
                                                id: actBadgeText
                                                anchors.centerIn: parent
                                                text: "Activo"
                                                font.pixelSize: 9
                                                font.bold: true
                                                color: Theme.textOnPrimary
                                            }
                                        }

                                        Item { Layout.fillWidth: true }

                                        Text {
                                            text: wsCard.winList.length + (wsCard.winList.length === 1 ? " app" : " apps")
                                            font.pixelSize: 10
                                            color: Theme.textMuted
                                        }
                                    }
                                }

                                // Windows Container: Exposé Canvas Preview
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 4

                                    // Empty state canvas
                                    Rectangle {
                                        id: exposeEmptyCanvas
                                        visible: wsCard.winList.length === 0
                                        Layout.fillWidth: true
                                        implicitHeight: 44
                                        radius: 8
                                        color: Theme.isDark ? Qt.rgba(1, 1, 1, 0.02) : Qt.rgba(0, 0, 0, 0.02)
                                        border.color: Theme.islandSurfaceBorder
                                        border.width: 1

                                        Text {
                                            anchors.centerIn: parent
                                            text: "Escritorio vacío"
                                            font.pixelSize: 11
                                            font.italic: true
                                            color: Theme.textMuted
                                        }
                                    }

                                    // Exposé Grid Canvas
                                    Rectangle {
                                        id: exposeCanvas
                                        visible: wsCard.winList.length > 0
                                        Layout.fillWidth: true
                                        implicitHeight: 74
                                        radius: 8
                                        color: Theme.isDark ? Qt.rgba(0, 0, 0, 0.25) : Qt.rgba(1, 1, 1, 0.35)
                                        border.color: wsCard.isCurrent ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3) : Theme.islandSurfaceBorder
                                        border.width: 1
                                        clip: true

                                        GridLayout {
                                            id: exposeGrid
                                            anchors.fill: parent
                                            anchors.margins: 4
                                            columns: wsCard.winList.length <= 1 ? 1 : (wsCard.winList.length <= 4 ? 2 : 3)
                                            rows: wsCard.winList.length <= 2 ? 1 : 2
                                            columnSpacing: 4
                                            rowSpacing: 4

                                            Repeater {
                                                model: wsCard.winList

                                                delegate: Rectangle {
                                                    id: winTile
                                                    required property var modelData
                                                    readonly property bool isWinActive: {
                                                        var top = Hyprland.activeToplevel;
                                                        if (!top) return false;
                                                        if (top.address && modelData.address) {
                                                            return top.address === modelData.address;
                                                        }
                                                        return top === modelData;
                                                    }

                                                    readonly property string winApp: {
                                                        var cls = (modelData.lastIpcObject && modelData.lastIpcObject.class) ? modelData.lastIpcObject.class : "";
                                                        return Theme.cleanAppName(cls, modelData.title, modelData.appId);
                                                    }

                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true
                                                    radius: 6
                                                    color: winTileMouse.containsMouse
                                                        ? Theme.itemHover
                                                        : (isWinActive ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18) : Theme.surfaceContainer)
                                                    border.color: isWinActive ? Theme.accent : Theme.islandSurfaceBorder
                                                    border.width: isWinActive ? 2 : 1

                                                    RowLayout {
                                                        anchors.centerIn: parent
                                                        anchors.fill: parent
                                                        anchors.margins: 4
                                                        spacing: 4

                                                        Text {
                                                            font.family: root.iconFont
                                                            font.pixelSize: 13
                                                            color: winTile.isWinActive ? Theme.accent : Theme.textPrimary
                                                            text: "󰣆"
                                                        }

                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: winTile.winApp
                                                            font.pixelSize: 10
                                                            font.bold: winTile.isWinActive
                                                            color: winTile.isWinActive ? Theme.accent : Theme.textPrimary
                                                            elide: Text.ElideRight
                                                            maximumLineCount: 1
                                                        }
                                                    }

                                                    MouseArea {
                                                        id: winTileMouse
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: mouse => {
                                                            mouse.accepted = true;
                                                            root.focusWindow(winTile.modelData);
                                                            root.close();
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
        }
}
