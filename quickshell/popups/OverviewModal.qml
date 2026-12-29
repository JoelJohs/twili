import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import ".."

// ============================================================
// Twili Shell - OverviewModal (In-Notch Center Island Window Overview)
// Born directly from centerNotch via Bar.qml (no separate window/card).
// - Dynamically scales workspace cells to fit available width without
//   overlapping leftNotch or rightNotch (1920px -> ~1250 max, 1366px -> ~700 max).
// - Keys: 1..9 jump workspace, Arrows/Tab select window, Enter focus, Esc close.
// - Mouse: left-click focuses window/workspace, middle-click closes window.
// ============================================================

Item {
    id: root
    objectName: "overview_panel"

    property bool active: false
    property int maxSafeWidth: 900
    property int selectedIndex: 0

    focus: true

    onActiveChanged: {
        if (root.active) {
            root.selectedIndex = 0;
            var flat = root.exposeData.flatWindows;
            for (var i = 0; i < flat.length; i++) {
                if (flat[i].isActive) {
                    root.selectedIndex = i;
                    break;
                }
            }
            Qt.callLater(function() {
                if (root.active) root.forceActiveFocus();
            });
        }
    }

    readonly property int wsCount: Math.max(1, root.exposeData.workspaces.length)
    readonly property int gridCols: Math.min(3, root.wsCount)
    readonly property int gridRows: Math.ceil(root.wsCount / root.gridCols)

    // Fit cells cleanly inside maxSafeWidth without ever overlapping side islands
    readonly property int cellWidth: {
        var avail = Math.max(360, root.maxSafeWidth - 32);
        var perCol = Math.floor((avail - (root.gridCols - 1) * 10) / root.gridCols) - 16;
        return Math.max(168, Math.min(300, perCol));
    }
    readonly property int cellHeight: Math.round(root.cellWidth * 9 / 16)

    readonly property int preferredWidth: Math.min(
        root.maxSafeWidth,
        root.gridCols * (root.cellWidth + 16) + (root.gridCols - 1) * 10 + 32
    )
    readonly property int preferredHeight: Math.min(
        620,
        56 + root.gridRows * (root.cellHeight + 36) + (root.gridRows - 1) * 10 + 24
    )

    readonly property int activeWsId: (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id > 0)
        ? Hyprland.focusedWorkspace.id
        : 1

    readonly property var monitorBounds: {
        var mon = Hyprland.focusedMonitor;
        var ipc = mon ? mon.lastIpcObject : null;
        return {
            x: (ipc && ipc.x !== undefined) ? ipc.x : 0,
            y: (ipc && ipc.y !== undefined) ? ipc.y : 0,
            w: (ipc && ipc.width > 0) ? ipc.width : 1920,
            h: (ipc && ipc.height > 0) ? ipc.height : 1080
        };
    }

    readonly property string activeAddr: {
        var top = Hyprland.activeToplevel;
        if (!top) return "";
        return root.normalizeAddr(top.address || (top.lastIpcObject ? top.lastIpcObject.address : ""));
    }

    function normalizeAddr(raw): string {
        if (raw === null || raw === undefined) return "";
        if (typeof raw === "number") return "0x" + raw.toString(16);
        var s = String(raw);
        if (!s) return "";
        return s.startsWith("0x") ? s : ("0x" + s);
    }

    function resolveIconName(appClass: string): string {
        if (!appClass) return "";
        var entry = DesktopEntries.heuristicLookup(appClass) || DesktopEntries.byId(appClass) || DesktopEntries.byId(appClass.toLowerCase());
        if (entry && entry.icon) {
            var p = Quickshell.iconPath(entry.icon, true);
            if (p) return p;
        }
        return Quickshell.iconPath(appClass.toLowerCase(), true);
    }

    readonly property var exposeData: {
        var wsList = Hyprland.workspaces ? Hyprland.workspaces.values : [];
        var topList = Hyprland.toplevels ? Hyprland.toplevels.values : [];
        var bounds = root.monitorBounds;
        var scaleX = root.cellWidth / Math.max(1, bounds.w);
        var scaleY = root.cellHeight / Math.max(1, bounds.h);

        var occupiedMap = {};
        var wsNameMap = {};
        for (var i = 0; i < wsList.length; i++) {
            var w = wsList[i];
            if (w && w.id > 0) {
                occupiedMap[w.id] = true;
                wsNameMap[w.id] = w.name || String(w.id);
            }
        }

        var windowsByWs = {};
        for (var j = 0; j < topList.length; j++) {
            var top = topList[j];
            if (!top) continue;
            var ipc = top.lastIpcObject || {};
            var wsObj = top.workspace || ipc.workspace;
            var wsId = (wsObj && wsObj.id !== undefined) ? wsObj.id : 0;
            if (wsId <= 0) continue;

            occupiedMap[wsId] = true;
            if (!windowsByWs[wsId]) windowsByWs[wsId] = [];

            var addr = root.normalizeAddr(top.address || ipc.address);
            var at = ipc.at || [bounds.x + 40, bounds.y + 40];
            var sz = ipc.size || [Math.round(bounds.w * 0.5), Math.round(bounds.h * 0.5)];

            var rawX = (at[0] - bounds.x) * scaleX;
            var rawY = (at[1] - bounds.y) * scaleY;
            var rawW = sz[0] * scaleX;
            var rawH = sz[1] * scaleY;

            var px = Math.max(2, Math.min(root.cellWidth - 36, Math.round(rawX)));
            var py = Math.max(2, Math.min(root.cellHeight - 28, Math.round(rawY)));
            var pw = Math.max(36, Math.min(root.cellWidth - px - 2, Math.round(rawW)));
            var ph = Math.max(26, Math.min(root.cellHeight - py - 2, Math.round(rawH)));

            var cls = ipc["class"] || ipc.initialClass || top.title || "App";
            windowsByWs[wsId].push({
                addr: addr,
                title: top.title || cls,
                appClass: cls,
                iconName: root.resolveIconName(cls),
                wsId: wsId,
                x: px,
                y: py,
                w: pw,
                h: ph,
                isFloating: Boolean(ipc.floating),
                isMinimized: Boolean(ipc.hidden),
                isActive: addr !== "" && addr === root.activeAddr
            });
        }

        occupiedMap[root.activeWsId] = true;

        var ids = [];
        for (var k in occupiedMap) {
            if (occupiedMap.hasOwnProperty(k)) {
                var num = parseInt(k, 10);
                if (!isNaN(num) && num > 0) ids.push(num);
            }
        }
        ids.sort(function(a, b) { return a - b; });

        var nextEmpty = 1;
        while (occupiedMap[nextEmpty]) {
            nextEmpty++;
        }
        ids.push(nextEmpty);
        ids.sort(function(a, b) { return a - b; });

        var workspaces = [];
        var flat = [];
        for (var m = 0; m < ids.length; m++) {
            var id = ids[m];
            var wins = windowsByWs[id] || [];
            for (var n = 0; n < wins.length; n++) {
                wins[n].flatIndex = flat.length;
                flat.push(wins[n]);
            }
            workspaces.push({
                wsId: id,
                name: wsNameMap[id] || String(id),
                isActive: id === root.activeWsId,
                isEmpty: wins.length === 0,
                windows: wins
            });
        }

        return {
            workspaces: workspaces,
            flatWindows: flat
        };
    }

    function close(): void {
        Popups.close("overview");
    }

    function focusWorkspace(wsId: int): void {
        if (Hyprland.usingLua) {
            Hyprland.dispatch('hl.dsp.focus({ workspace = "' + wsId + '" })');
        } else {
            Hyprland.dispatch("workspace " + wsId);
        }
    }

    function focusWindow(addr: string): void {
        if (!addr) return;
        if (Hyprland.usingLua) {
            Hyprland.dispatch('hl.dsp.focus({ window = "address:' + addr + '" })');
        } else {
            Hyprland.dispatch("focuswindow address:" + addr);
        }
    }

    function closeWindow(addr: string): void {
        if (!addr) return;
        if (Hyprland.usingLua) {
            Hyprland.dispatch('hl.dsp.window.close({ window = "address:' + addr + '" })');
        } else {
            Hyprland.dispatch("closewindow address:" + addr);
        }
    }

    function moveSelection(delta: int): void {
        var count = root.exposeData.flatWindows.length;
        if (count <= 0) return;
        var next = (root.selectedIndex + delta) % count;
        if (next < 0) next += count;
        root.selectedIndex = next;
    }

    Keys.onPressed: event => {
        if (!root.active) return;
        if (event.isAutoRepeat) {
            event.accepted = true;
            return;
        }
        if (event.modifiers & Qt.MetaModifier) return;

        if (event.key === Qt.Key_Escape) {
            root.close();
            event.accepted = true;
        } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
            root.focusWorkspace(event.key - Qt.Key_0);
            root.close();
            event.accepted = true;
        } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down || event.key === Qt.Key_Tab) {
            root.moveSelection(1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) {
            root.moveSelection(-1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            var flat = root.exposeData.flatWindows;
            if (flat.length > 0) {
                var idx = Math.max(0, Math.min(flat.length - 1, root.selectedIndex));
                root.focusWindow(flat[idx].addr);
                root.close();
            }
            event.accepted = true;
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        anchors.topMargin: 12
        anchors.bottomMargin: 14
        spacing: 10

        // Header
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: "󰕰"
                font.family: Theme.iconFont
                font.pixelSize: 16
                color: Theme.accent
            }

            Text {
                text: I18n.lang === "es" ? "Vista de ventanas" : "Window overview"
                font.family: Theme.fontDisplay
                font.pixelSize: Theme.fsTitle
                font.bold: true
                color: Theme.textPrimary
            }

            Item { Layout.fillWidth: true }
        }

        // Spatial Workspace Grid
        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: wsGrid.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            GridLayout {
                id: wsGrid
                anchors.horizontalCenter: parent.horizontalCenter
                columns: root.gridCols
                columnSpacing: 10
                rowSpacing: 10

                Repeater {
                    model: root.exposeData.workspaces

                    delegate: Rectangle {
                        id: wsCell
                        required property var modelData
                        required property int index

                        Layout.preferredWidth: root.cellWidth + 16
                        Layout.preferredHeight: root.cellHeight + 36
                        radius: Theme.radiusL
                        color: Theme.cardBackground
                        border.color: Theme.accent
                        border.width: wsCell.modelData.isActive ? 2 : 0

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.focusWorkspace(wsCell.modelData.wsId);
                                root.close();
                            }
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 6

                            // Workspace Card Header
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Rectangle {
                                    Layout.preferredWidth: wsBadgeTxt.implicitWidth + 12
                                    Layout.preferredHeight: 18
                                    radius: height / 2
                                    color: wsCell.modelData.isActive ? Theme.accent : Theme.surfaceHigh

                                    Text {
                                        id: wsBadgeTxt
                                        anchors.centerIn: parent
                                        text: (I18n.lang === "es" ? "Espacio " : "Workspace ") + wsCell.modelData.wsId
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: Theme.fsCaption
                                        font.bold: true
                                        color: wsCell.modelData.isActive ? Theme.textOnPrimary : Theme.textPrimary
                                    }
                                }

                                Text {
                                    text: wsCell.modelData.isEmpty
                                        ? (I18n.lang === "es" ? "Vacío" : "Empty")
                                        : (wsCell.modelData.windows.length + (I18n.lang === "es"
                                            ? (wsCell.modelData.windows.length === 1 ? " ventana" : " ventanas")
                                            : (wsCell.modelData.windows.length === 1 ? " window" : " windows")))
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: Theme.fsCaption
                                    color: Theme.textSecondary
                                }

                                Item { Layout.fillWidth: true }
                            }

                            // Proportional Workspace Canvas
                            Item {
                                Layout.preferredWidth: root.cellWidth
                                Layout.preferredHeight: root.cellHeight
                                clip: true

                                Text {
                                    anchors.centerIn: parent
                                    visible: wsCell.modelData.isEmpty
                                    text: "+"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: Theme.fsHeading
                                    color: Theme.textSecondary
                                    opacity: 0.45
                                }

                                Repeater {
                                    model: wsCell.modelData.windows

                                    delegate: Rectangle {
                                        id: winCard
                                        required property var modelData
                                        required property int index

                                        readonly property bool isSelected: root.selectedIndex === winCard.modelData.flatIndex
                                        readonly property bool isHovered: winMouse.containsMouse

                                        x: winCard.modelData.x
                                        y: winCard.modelData.y
                                        width: winCard.modelData.w
                                        height: winCard.modelData.h
                                        radius: Theme.radiusM
                                        color: Theme.surfaceHigh
                                        border.color: Theme.accent
                                        border.width: (winCard.isSelected || winCard.modelData.isActive) ? 2 : (winCard.isHovered ? 1 : 0)
                                        clip: true

                                        ColumnLayout {
                                            anchors.centerIn: parent
                                            width: Math.max(20, parent.width - 10)
                                            spacing: 3

                                            Item {
                                                Layout.alignment: Qt.AlignHCenter
                                                Layout.preferredWidth: winCard.height >= 64 ? 22 : 16
                                                Layout.preferredHeight: winCard.height >= 64 ? 22 : 16

                                                IconImage {
                                                    anchors.fill: parent
                                                    visible: winCard.modelData.iconName !== ""
                                                    source: winCard.modelData.iconName
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    visible: winCard.modelData.iconName === ""
                                                    text: "󰣆"
                                                    font.family: Theme.iconFont
                                                    font.pixelSize: winCard.height >= 64 ? 16 : 12
                                                    color: Theme.accent
                                                }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                horizontalAlignment: Text.AlignHCenter
                                                text: winCard.modelData.appClass
                                                font.family: Theme.fontDisplay
                                                font.weight: Font.DemiBold
                                                font.pixelSize: Theme.fsCaption
                                                color: Theme.textPrimary
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                visible: winCard.height >= 58
                                                horizontalAlignment: Text.AlignHCenter
                                                text: winCard.modelData.title
                                                font.family: Theme.fontDisplay
                                                font.pixelSize: Theme.fsCaption
                                                color: Theme.textSecondary
                                                elide: Text.ElideRight
                                            }
                                        }

                                        Rectangle {
                                            visible: winCard.modelData.isFloating || winCard.modelData.isMinimized
                                            anchors.top: parent.top
                                            anchors.right: parent.right
                                            anchors.margins: 4
                                            width: stateTxt.implicitWidth + 6
                                            height: 16
                                            radius: Theme.radiusS
                                            color: Theme.surfaceContainer

                                            Text {
                                                id: stateTxt
                                                anchors.centerIn: parent
                                                text: winCard.modelData.isMinimized ? "MIN" : "FLT"
                                                font.family: Theme.fontMono
                                                font.pixelSize: Theme.fsCaption
                                                color: Theme.accent
                                            }
                                        }

                                        MouseArea {
                                            id: winMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: mouse => {
                                                if (mouse.button === Qt.MiddleButton) {
                                                    root.closeWindow(winCard.modelData.addr);
                                                } else {
                                                    root.focusWindow(winCard.modelData.addr);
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
