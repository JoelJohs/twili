import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import ".."
import "../services"

// ============================================================
// Twili Shell - DisplayModal (Selector Multi-Monitor)
// Reactive projection switcher (internal, mirror, extend, external)
// driven by Hyprland.monitors and hotplug rawEvents.
// ============================================================

PanelWindow {
    id: root

    WlrLayershell.namespace: "twili:display"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: root.isOpen

    mask: Region {
        item: root.isOpen ? backdropArea : null
    }

    property bool isOpen: false
    property int selectedIndex: 0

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
            hasExternal: externals.length > 0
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
            label: I18n.lang === "es" ? "Solo Externa" : "Second screen only",
            keyHint: "4",
            requiresExternal: true
        }
    ]

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (!event || !event.name) return;
            if (event.name === "monitoradded" || event.name === "monitoraddedv2") {
                var payload = String(event.data || "");
                if (payload.indexOf("eDP") !== 0 && !root.isOpen) {
                    root.open();
                }
            }
        }
    }

    function dispatchMonitorRule(rule: string): void {
        if (Hyprland.usingLua) {
            Hyprland.dispatch('hl.dsp.exec_raw("keyword monitor ' + rule + '")');
        } else {
            Hyprland.dispatch("keyword monitor " + rule);
        }
    }

    function applyTopology(modeId: string): void {
        var info = root.monitorInfo;
        if (modeId !== "internal" && !info.hasExternal) return;

        var rules = [];
        var intName = info.internalName;
        var exts = info.externals;

        if (modeId === "internal") {
            rules.push(intName + ",preferred,auto,1");
            for (var i = 0; i < exts.length; i++) {
                rules.push(exts[i].name + ",disable");
            }
        } else if (modeId === "mirror") {
            rules.push(intName + ",preferred,auto,1");
            for (var j = 0; j < exts.length; j++) {
                rules.push(exts[j].name + ",preferred,auto,1,mirror," + intName);
            }
        } else if (modeId === "extend") {
            rules.push(intName + ",preferred,auto,1");
            for (var k = 0; k < exts.length; k++) {
                rules.push(exts[k].name + ",preferred,auto-right,1");
            }
        } else if (modeId === "external") {
            if (exts.length > 0) {
                rules.push(exts[0].name + ",preferred,0x0,1");
                for (var m = 1; m < exts.length; m++) {
                    rules.push(exts[m].name + ",preferred,auto-right,1");
                }
                rules.push(intName + ",disable");
            }
        }

        for (var r = 0; r < rules.length; r++) {
            root.dispatchMonitorRule(rules[r]);
        }
        ConfigService.setDisplayTopology(modeId, rules);
        root.close();
    }

    function open(): void {
        var current = ConfigService.displayTopology || "internal";
        root.selectedIndex = 0;
        for (var i = 0; i < root.modeOptions.length; i++) {
            if (root.modeOptions[i].id === current) {
                root.selectedIndex = i;
                break;
            }
        }
        root.isOpen = true;
        Popups.displayOpen = true;
        modalCard.forceActiveFocus();
    }

    function close(): void {
        root.isOpen = false;
        Popups.displayOpen = false;
    }

    function toggle(): void {
        if (root.isOpen) root.close();
        else root.open();
    }

    function moveSelection(delta: int): void {
        var count = root.modeOptions.length;
        var next = (root.selectedIndex + delta) % count;
        if (next < 0) next += count;
        root.selectedIndex = next;
    }

    IpcHandler {
        target: "display"

        function toggle(): void {
            root.toggle();
        }

        function open(): void {
            root.open();
        }

        function close(): void {
            root.close();
        }
    }

    // ── Backdrop Scrim ────────────────────────────────────────
    MouseArea {
        id: backdropArea
        anchors.fill: parent
        onClicked: root.close()

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.45)
        }
    }

    // ── Bento Liquid Glass Card ───────────────────────────────
    Rectangle {
        id: modalCard
        anchors.centerIn: parent
        width: Math.min(parent.width - 48, modalLayout.implicitWidth + 32)
        height: modalLayout.implicitHeight + 32
        radius: Theme.cornerRadius
        color: Theme.surfaceContainer
        border.color: Theme.cardBorder
        border.width: 1
        focus: root.isOpen

        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        // 1px Specular Top Bevel
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Theme.cornerRadius
            anchors.rightMargin: Theme.cornerRadius
            height: 1
            color: Qt.rgba(1, 1, 1, 0.14)
        }

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                root.close();
                event.accepted = true;
            } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_4) {
                var idx = event.key - Qt.Key_1;
                root.selectedIndex = idx;
                root.applyTopology(root.modeOptions[idx].id);
                event.accepted = true;
            } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab) {
                root.moveSelection(1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab) {
                root.moveSelection(-1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                root.applyTopology(root.modeOptions[root.selectedIndex].id);
                event.accepted = true;
            }
        }

        ColumnLayout {
            id: modalLayout
            anchors.centerIn: parent
            spacing: 14

            // ── Header ────────────────────────────────────────
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "󰍹"
                    font.family: Theme.iconFont
                    font.pixelSize: 18
                    color: Theme.accent
                }

                Text {
                    text: I18n.lang === "es" ? "Proyección de Pantallas" : "Display Projection"
                    font.family: Theme.fontDisplay
                    font.pixelSize: 15
                    font.bold: true
                    color: Theme.textPrimary
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    Layout.preferredWidth: monBadgeTxt.implicitWidth + 14
                    Layout.preferredHeight: 22
                    radius: 11
                    color: Theme.surfaceLow
                    border.color: Theme.cardBorder
                    border.width: 1

                    Text {
                        id: monBadgeTxt
                        anchors.centerIn: parent
                        text: {
                            var base = root.monitorInfo.internalName + " • " + root.monitorInfo.internalRes;
                            if (root.monitorInfo.hasExternal) {
                                var ext = root.monitorInfo.externals[0];
                                return base + "  +  " + ext.name + (ext.res ? (" • " + ext.res) : "");
                            }
                            return base + "  •  " + (I18n.lang === "es" ? "Sin externa" : "No external");
                        }
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        color: root.monitorInfo.hasExternal ? Theme.accent : Theme.textSecondary
                    }
                }
            }

            // ── 4 Projection Cards ────────────────────────────
            RowLayout {
                spacing: 10

                Repeater {
                    model: root.modeOptions

                    delegate: Rectangle {
                        id: modeCard
                        required property var modelData
                        required property int index

                        readonly property bool isActive: ConfigService.displayTopology === modeCard.modelData.id
                        readonly property bool isSelected: root.selectedIndex === modeCard.index
                        readonly property bool isUnavailable: modeCard.modelData.requiresExternal && !root.monitorInfo.hasExternal

                        Layout.preferredWidth: 148
                        Layout.preferredHeight: 118
                        radius: 12
                        color: modeCard.isActive
                            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                            : (cardMouse.containsMouse && !modeCard.isUnavailable ? Theme.surfaceHigh : Theme.surfaceLow)
                        border.color: (modeCard.isActive || modeCard.isSelected)
                            ? Theme.accent
                            : Theme.cardBorder
                        border.width: (modeCard.isActive || modeCard.isSelected) ? 2 : 1
                        opacity: modeCard.isUnavailable ? 0.50 : 1.0

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true

                                Rectangle {
                                    Layout.preferredWidth: 22
                                    Layout.preferredHeight: 16
                                    radius: 5
                                    color: modeCard.isActive ? Theme.accent : Theme.surfaceContainer
                                    border.color: Theme.cardBorder
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: modeCard.modelData.keyHint
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: modeCard.isActive ? Theme.textOnPrimary : Theme.textSecondary
                                    }
                                }

                                Item { Layout.fillWidth: true }
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: modeCard.modelData.icon
                                font.family: Theme.iconFont
                                font.pixelSize: 28
                                color: modeCard.isActive ? Theme.accent : Theme.textPrimary
                            }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: modeCard.modelData.label
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                visible: modeCard.isUnavailable
                                text: I18n.lang === "es" ? "Sin pantalla externa" : "No external display"
                                font.family: Theme.fontDisplay
                                font.pixelSize: 9
                                color: Theme.textSecondary
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: cardMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !modeCard.isUnavailable
                            cursorShape: modeCard.isUnavailable ? Qt.ForbiddenCursor : Qt.PointingHandCursor
                            onClicked: {
                                root.selectedIndex = modeCard.index;
                                root.applyTopology(modeCard.modelData.id);
                            }
                        }
                    }
                }
            }
        }
    }
}
