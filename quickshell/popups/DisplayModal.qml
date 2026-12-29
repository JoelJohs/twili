import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import ".."
import "../services"

// ============================================================
// Twili Shell - DisplayModal (In-Notch Right Island Display Panel)
// Born directly from rightNotch via Bar.qml (width 470, no separate window/card).
// - With external display: 2x2 grid with keys 1..4 + arrows/Tab/Enter/Esc.
// - Without external display: shows only "Solo PC" + helper line.
// ============================================================

Item {
    id: root
    objectName: "display_panel"

    property bool active: false
    property int selectedIndex: 0
    property bool _forceHasExternal: false // internal override only if needed

    readonly property int preferredHeight: root.monitorInfo.hasExternal ? 256 : 168

    focus: true

    onActiveChanged: {
        if (root.active) {
            var current = ConfigService.displayTopology || "internal";
            root.selectedIndex = 0;
            if (root.monitorInfo.hasExternal) {
                for (var i = 0; i < root.modeOptions.length; i++) {
                    if (root.modeOptions[i].id === current) {
                        root.selectedIndex = i;
                        break;
                    }
                }
            }
            Qt.callLater(function() {
                if (root.active) root.forceActiveFocus();
            });
        }
    }

    readonly property var monitorInfo: {
        var mons = Hyprland.monitors ? Hyprland.monitors.values : [];
        var internalName = "eDP-1";
        var internalRes = "1920×1080";
        var externals = [];

        for (var i = 0; i < mons.length; i++) {
            var m = mons[i];
            if (!m || !m.name) continue;
            var ipc = m.lastIpcObject || {};
            var w = ipc.width || m.width || 0;
            var h = ipc.height || m.height || 0;
            var res = (w > 0 && h > 0) ? (w + "×" + h) : "";

            if (m.name.indexOf("eDP") === 0) {
                internalName = m.name;
                if (res) internalRes = res;
            } else {
                externals.push({ name: m.name, res: res });
            }
        }

        return {
            internalName: internalName,
            internalRes: internalRes,
            externals: externals,
            hasExternal: root._forceHasExternal || externals.length > 0
        };
    }

    readonly property var modeOptions: [
        {
            id: "internal",
            icon: "󰌢",
            label: I18n.lang === "es" ? "Solo PC" : "PC screen only",
            keyHint: "1",
            requiresExternal: false
        },
        {
            id: "mirror",
            icon: "󰍺",
            label: I18n.lang === "es" ? "Duplicar" : "Duplicate",
            keyHint: "2",
            requiresExternal: true
        },
        {
            id: "extend",
            icon: "󰍹",
            label: I18n.lang === "es" ? "Extender" : "Extend",
            keyHint: "3",
            requiresExternal: true
        },
        {
            id: "external",
            icon: "󰶐",
            label: I18n.lang === "es" ? "Solo externa" : "Second screen only",
            keyHint: "4",
            requiresExternal: true
        }
    ]

    readonly property var visibleOptions: root.monitorInfo.hasExternal
        ? root.modeOptions
        : [root.modeOptions[0]]

    function applyTopology(modeId: string): void {
        if (modeId !== "internal" && !root.monitorInfo.hasExternal) return;
        if (ConfigService.applyDisplayTopology(modeId)) {
            Popups.close("display");
        }
    }

    function moveSelection(delta: int): void {
        var count = root.visibleOptions.length;
        if (count <= 1) {
            root.selectedIndex = 0;
            return;
        }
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
            Popups.close("display");
            event.accepted = true;
        } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_4) {
            var idx = event.key - Qt.Key_1;
            if (idx < root.visibleOptions.length) {
                root.selectedIndex = idx;
                root.applyTopology(root.visibleOptions[idx].id);
            }
            event.accepted = true;
        } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab) {
            root.moveSelection(1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab) {
            root.moveSelection(-1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Down) {
            root.moveSelection(2);
            event.accepted = true;
        } else if (event.key === Qt.Key_Up) {
            root.moveSelection(-2);
            event.accepted = true;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (root.selectedIndex < root.visibleOptions.length) {
                root.applyTopology(root.visibleOptions[root.selectedIndex].id);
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
        spacing: 12

        // Header
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: "󰍹"
                font.family: Theme.iconFont
                font.pixelSize: 16
                color: Theme.accent
            }

            Text {
                text: I18n.lang === "es" ? "Proyección de pantallas" : "Display projection"
                font.family: Theme.fontDisplay
                font.pixelSize: Theme.fsTitle
                font.bold: true
                color: Theme.textPrimary
                elide: Text.ElideRight
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                Layout.preferredWidth: monBadgeTxt.implicitWidth + 14
                Layout.preferredHeight: 22
                radius: height / 2
                color: Theme.cardBackground

                Text {
                    id: monBadgeTxt
                    anchors.centerIn: parent
                    text: {
                        var base = root.monitorInfo.internalName + " · " + root.monitorInfo.internalRes;
                        if (root.monitorInfo.hasExternal) {
                            var ext = root.monitorInfo.externals[0];
                            return ext.name + (ext.res ? (" · " + ext.res) : "");
                        }
                        return base;
                    }
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fsCaption
                    color: root.monitorInfo.hasExternal ? Theme.accent : Theme.textSecondary
                }
            }
        }

        // 2x2 Grid when external display is connected; single "Solo PC" card otherwise
        GridLayout {
            Layout.fillWidth: true
            columns: root.monitorInfo.hasExternal ? 2 : 1
            columnSpacing: 10
            rowSpacing: 10

            Repeater {
                model: root.visibleOptions

                delegate: Rectangle {
                    id: modeCard
                    required property var modelData
                    required property int index

                    readonly property bool isActive: ConfigService.displayTopology === modeCard.modelData.id
                    readonly property bool isSelected: root.selectedIndex === modeCard.index

                    Layout.fillWidth: true
                    Layout.preferredHeight: root.monitorInfo.hasExternal ? 86 : 64
                    radius: Theme.radiusL
                    Accessible.role: Accessible.Button
                    Accessible.name: modeCard.modelData.label

                    color: modeCard.isActive
                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                        : (cardMouse.containsMouse ? Theme.surfaceHigh : Theme.cardBackground)
                    border.color: Theme.accent
                    border.width: (modeCard.isActive || modeCard.isSelected) ? 2 : 0

                    Behavior on color { ColorAnimation { duration: Theme.animFast } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 12
                        spacing: 12

                        Text {
                            text: modeCard.modelData.icon
                            font.family: Theme.iconFont
                            font.pixelSize: 26
                            color: modeCard.isActive ? Theme.accent : Theme.textPrimary
                        }

                        Text {
                            Layout.fillWidth: true
                            text: modeCard.modelData.label
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsBody
                            font.weight: Font.DemiBold
                            color: Theme.textPrimary
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 20
                            radius: Theme.radiusS
                            color: modeCard.isActive ? Theme.accent : Theme.itemHover

                            Text {
                                anchors.centerIn: parent
                                text: modeCard.modelData.keyHint
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.fsCaption
                                font.bold: true
                                color: modeCard.isActive ? Theme.textOnPrimary : Theme.textSecondary
                            }
                        }
                    }

                    MouseArea {
                        id: cardMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.selectedIndex = modeCard.index
                        onClicked: {
                            root.selectedIndex = modeCard.index;
                            root.applyTopology(modeCard.modelData.id);
                        }
                    }
                }
            }
        }

        // Helper line when no external display is connected
        Text {
            visible: !root.monitorInfo.hasExternal
            Layout.fillWidth: true
            text: I18n.lang === "es"
                ? "Conecta una pantalla para duplicar o extender"
                : "Connect a display to duplicate or extend"
            font.family: Theme.fontDisplay
            font.pixelSize: Theme.fsCaption
            color: Theme.textSecondary
            wrapMode: Text.WordWrap
        }
    }
}
