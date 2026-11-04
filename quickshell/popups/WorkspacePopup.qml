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

    function navigateToWorkspace(wsId) {
        if (Hyprland.usingLua) {
            Hyprland.dispatch('hl.dsp.focus({ workspace = "' + wsId + '" })');
        } else {
            Hyprland.dispatch("workspace " + wsId);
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
                    text: "Espacios de Trabajo"
                    font.family: Theme.fontDisplay
                    font.pixelSize: 13
                    font.bold: true
                    color: Theme.textPrimary
                }

                Item { Layout.fillWidth: true }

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
                    radius: 10
                    color: cardMouse.containsMouse
                           ? Theme.itemHover
                           : (isCurrent ? Theme.surfaceContainer : Qt.rgba(1.0, 1.0, 1.0, 0.03))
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
                                text: "Workspace " + wsCard.wsId
                                font.pixelSize: 11
                                font.bold: true
                                color: wsCard.isCurrent ? Theme.textPrimary : Theme.textSecondary
                            }

                            Rectangle {
                                visible: wsCard.isCurrent
                                implicitHeight: 14
                                implicitWidth: actTxt.implicitWidth + 8
                                radius: 4
                                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.2)

                                Text {
                                    id: actTxt
                                    anchors.centerIn: parent
                                    text: "Activo"
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: Theme.accent
                                }
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: wsCard.winList.length + (wsCard.winList.length === 1 ? " app" : " apps")
                                font.pixelSize: 10
                                color: Theme.textMuted
                            }
                        }

                        // App chips
                        RowLayout {
                            visible: wsCard.winList.length > 0
                            spacing: 6

                            Repeater {
                                model: wsCard.winList.slice(0, 4)

                                delegate: Rectangle {
                                    required property var modelData
                                    implicitHeight: 22
                                    implicitWidth: appRow.implicitWidth + 12
                                    radius: 6
                                    color: Qt.rgba(1.0, 1.0, 1.0, 0.05)
                                    border.color: Theme.outline
                                    border.width: 1

                                    RowLayout {
                                        id: appRow
                                        anchors.centerIn: parent
                                        spacing: 4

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
                                            font.pixelSize: 10
                                            color: Theme.textSecondary
                                            elide: Text.ElideRight
                                            Layout.maximumWidth: 100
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
