import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import ".."

// ============================================================
// Twili Shell - Modular Workspace Popup (Dynamic Island Morph)
// Connected reactively to Hyprland workspaces and toplevels.
// Width: 380px. In-place morphing from wsPill.
// No 'X' button: Dismissed via click outside, header click, or Esc.
// ============================================================

Rectangle {
    id: root

    property bool isOpen: false
    property var screen: null
    signal closeRequested()

    color: "transparent"

    readonly property int focusedWsId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1

    readonly property var activeWorkspaces: {
        var currentId = root.focusedWsId;
        var ids = new Set();
        ids.add(currentId);

        if (Hyprland.toplevels && Hyprland.toplevels.values) {
            for (var i = 0; i < Hyprland.toplevels.values.length; i++) {
                var w = Hyprland.toplevels.values[i];
                if (w && w.workspace && w.workspace.id > 0) {
                    ids.add(w.workspace.id);
                }
            }
        }
        return Array.from(ids).sort((a, b) => a - b);
    }

    readonly property int totalWindows: {
        if (!Hyprland.toplevels || !Hyprland.toplevels.values) return 0;
        var cnt = 0;
        for (var i = 0; i < Hyprland.toplevels.values.length; i++) {
            var w = Hyprland.toplevels.values[i];
            if (w && w.workspace && w.workspace.id > 0) cnt++;
        }
        return cnt;
    }

    function getWindowsForWorkspace(wsId) {
        if (!Hyprland.toplevels || !Hyprland.toplevels.values) return [];
        var res = [];
        for (var i = 0; i < Hyprland.toplevels.values.length; i++) {
            var top = Hyprland.toplevels.values[i];
            if (top && top.workspace && top.workspace.id === wsId) {
                res.push(top);
            }
        }
        return res;
    }

    function calculateWindowRect(win, contW, contH) {
        var monW = 1920;
        var monH = 1080;
        if (root.screen) {
            monW = root.screen.width || 1920;
            monH = root.screen.height || 1080;
        }

        var ipc = win.lastIpcObject || {};
        var at = ipc.at || [0, 0];
        var sz = ipc.size || [monW, monH];

        var relX = Math.max(0, (at[0] % monW) / monW);
        var relY = Math.max(0, (at[1] % monH) / monH);
        var relW = Math.max(0.1, Math.min(1.0, sz[0] / monW));
        var relH = Math.max(0.1, Math.min(1.0, sz[1] / monH));

        return {
            x: relX * contW,
            y: relY * contH,
            width: Math.max(20, relW * contW),
            height: Math.max(16, relH * contH)
        };
    }

    function navigateToWorkspace(wsId) {
        if (Hyprland.usingLua) {
            Hyprland.dispatch('hl.dsp.focus({ workspace = "' + wsId + '" })');
        } else {
            Hyprland.dispatch("workspace " + wsId);
        }
        root.closeRequested();
    }

    function focusWindow(win) {
        if (!win) return;
        if (win.address) {
            var addr = "0x" + win.address.toString().replace(/^0x/, '');
            if (Hyprland.usingLua) {
                Hyprland.dispatch('hl.dsp.focus({ window = "address:' + addr + '" })');
            } else {
                Hyprland.dispatch("focuswindow address:" + addr);
            }
        } else if (typeof win.activate === "function") {
            win.activate();
        }
        root.closeRequested();
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        // ── 1. Header (Click to collapse island) ──────────────
        Item {
            Layout.fillWidth: true
            implicitHeight: 24

            RowLayout {
                anchors.fill: parent
                spacing: 8

                Text {
                    font.family: Theme.iconFont
                    font.pixelSize: 15
                    color: Theme.accent
                    text: "󰕮"
                }

                Text {
                    text: I18n.lang === "es" ? "Espacios de trabajo" : "Workspaces"
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.fsBody
                    font.bold: true
                    color: Theme.textPrimary
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    implicitHeight: 20
                    implicitWidth: badgeText.implicitWidth + 12
                    radius: height / 2
                    color: Theme.surfaceContainer
                    border.color: Theme.islandSurfaceBorder
                    border.width: 1

                    Text {
                        id: badgeText
                        anchors.centerIn: parent
                        text: root.totalWindows + (I18n.lang === "es"
                            ? (root.totalWindows === 1 ? " ventana" : " ventanas")
                            : (root.totalWindows === 1 ? " window" : " windows"))
                        font.pixelSize: Theme.fsCaption
                        color: Theme.textSecondary
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.closeRequested()
            }
        }

        // Separator
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: Theme.islandSurfaceBorder
        }

        // ── 2. Workspaces List ────────────────────────────────
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            Repeater {
                model: root.activeWorkspaces

                delegate: Rectangle {
                    id: wsCard
                    required property var modelData
                    readonly property int wsId: (typeof modelData === "number") ? modelData : (modelData.id || 1)
                    readonly property bool isCurrent: wsId === root.focusedWsId
                    readonly property var winList: root.getWindowsForWorkspace(wsId)

                    Layout.fillWidth: true
                    implicitHeight: cardCol.implicitHeight + 16
                    radius: Theme.radiusM
                    color: cardMouse.containsMouse
                           ? Theme.itemHover
                           : (isCurrent ? Theme.surfaceContainer : Theme.itemHover)
                    border.color: isCurrent ? Theme.accent : Theme.islandSurfaceBorder
                    border.width: isCurrent ? 2 : 1

                    MouseArea {
                        id: cardMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.navigateToWorkspace(wsCard.wsId)
                    }

                    ColumnLayout {
                        id: cardCol
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 6

                        // Header
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                font.family: Theme.iconFont
                                font.pixelSize: 12
                                color: wsCard.isCurrent ? Theme.accent : Theme.textMuted
                                text: wsCard.isCurrent ? "󰄯" : "󰄰"
                            }

                            Text {
                                text: (I18n.lang === "es" ? "Espacio " : "Workspace ") + wsCard.wsId
                                font.pixelSize: Theme.fsCaption
                                font.bold: true
                                color: wsCard.isCurrent ? Theme.textPrimary : Theme.textSecondary
                            }

                            Rectangle {
                                visible: wsCard.isCurrent
                                implicitHeight: 18
                                implicitWidth: actTxt.implicitWidth + 10
                                radius: Theme.radiusS
                                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.2)

                                Text {
                                    id: actTxt
                                    anchors.centerIn: parent
                                    text: I18n.lang === "es" ? "Activo" : "Active"
                                    font.pixelSize: Theme.fsCaption
                                    font.bold: true
                                    color: Theme.accent
                                }
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: wsCard.winList.length + (wsCard.winList.length === 1 ? " app" : " apps")
                                font.pixelSize: Theme.fsCaption
                                color: Theme.textMuted
                            }
                        }

                        // Exposé-style Canvas Grid
                        Rectangle {
                            id: exposeCanvas
                            Layout.fillWidth: true
                            implicitHeight: 74
                            radius: Theme.radiusS
                            color: Qt.rgba(0.0, 0.0, 0.0, 0.25)
                            border.color: Theme.islandSurfaceBorder
                            border.width: 1
                            clip: true

                            // Empty workspace placeholder
                            RowLayout {
                                anchors.centerIn: parent
                                visible: wsCard.winList.length === 0
                                spacing: 6

                                Text {
                                    font.family: Theme.iconFont
                                    font.pixelSize: 12
                                    color: Theme.textMuted
                                    text: "󰄰"
                                }

                                Text {
                                    text: I18n.lang === "es" ? "Espacio disponible" : "Empty workspace"
                                    font.pixelSize: Theme.fsCaption
                                    color: Theme.textMuted
                                }
                            }

                            Repeater {
                                model: wsCard.winList

                                delegate: Rectangle {
                                    id: winBox
                                    required property var modelData

                                    readonly property var bounds: root.calculateWindowRect(modelData, exposeCanvas.width, exposeCanvas.height)
                                    x: bounds.x
                                    y: bounds.y
                                    width: bounds.width
                                    height: bounds.height
                                    radius: Theme.radiusS
                                    color: winMouse.containsMouse ? Theme.surfaceContainer : Theme.itemHover
                                    border.color: winMouse.containsMouse ? Theme.accent : Theme.islandSurfaceBorder
                                    border.width: 1

                                    RowLayout {
                                        anchors.centerIn: parent
                                        spacing: 3
                                        clip: true

                                        Text {
                                            font.family: Theme.iconFont
                                            font.pixelSize: 10
                                            color: Theme.accent
                                            text: "󰣆"
                                        }

                                        Text {
                                            text: {
                                                var c = modelData.lastIpcObject ? modelData.lastIpcObject.class : "";
                                                return Theme.cleanAppName(c, modelData.title, "");
                                            }
                                            font.pixelSize: Theme.fsCaption
                                            color: Theme.textPrimary
                                            elide: Text.ElideRight
                                            Layout.maximumWidth: Math.max(10, winBox.width - 24)
                                        }
                                    }

                                    MouseArea {
                                        id: winMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.focusWindow(modelData)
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
