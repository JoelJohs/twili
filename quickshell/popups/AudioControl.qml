import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import "../components"
import ".."

// ============================================================
// Twili Shell - AudioControl (Brain_Shell Audio Drawer Engine)
// 3 Modular Pages: Output, Input, and App-by-App PipeWire Mixer.
// Integrated with AudioService, Pipewire, and Liquid Glass.
// ============================================================

Item {
    id: root

    property string currentPage: "output" // "output" | "input" | "mixer"

    signal closeRequested()

    function reset() {
        currentPage = "output";
        if (switcher) switcher.reset();
    }

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource

    PwObjectTracker {
        objects: Pipewire.nodes ? Pipewire.nodes.values : []
    }

    readonly property var sinkNodes: {
        if (!Pipewire.nodes) return [];
        var res = [];
        var nodes = Pipewire.nodes.values;
        for (var i = 0; i < nodes.length; i++) {
            var n = nodes[i];
            if (n.audio !== null && !n.isStream && n.isSink) {
                res.push(n);
            }
        }
        return res;
    }

    readonly property var sourceNodes: {
        if (!Pipewire.nodes) return [];
        var res = [];
        var nodes = Pipewire.nodes.values;
        for (var i = 0; i < nodes.length; i++) {
            var n = nodes[i];
            if (n.audio !== null && !n.isStream && !n.isSink) {
                res.push(n);
            }
        }
        return res;
    }

    function deviceName(node) {
        if (!node) return I18n.t("unknown");
        return node.nickname || node.description || node.name || I18n.t("unknown");
    }

    Row {
        anchors.fill: parent
        spacing: 8

        // ── Main Page Content ────────────────────────────────
        Item {
            id: pageContainer
            width: parent.width - switcher.width - parent.spacing - 1 - parent.spacing
            height: parent.height
            clip: true

            // Page 1: Output
            PopupPage {
                anchors.fill: parent
                visible: root.currentPage === "output"

                ChannelColumn {
                    width: parent.width
                    maxValue: 1.5
                    label: (root.sink && root.sink.ready) ? root.deviceName(root.sink) : I18n.t("output_device")
                    icon: {
                        if (!root.sink || !root.sink.ready) return "󰕾";
                        if (root.sink.audio.muted) return "󰖁";
                        if (root.sink.audio.volume > 0.6) return "󰕾";
                        if (root.sink.audio.volume > 0.2) return "󰖀";
                        return "󰕿";
                    }
                    value: (root.sink && root.sink.ready && root.sink.audio) ? root.sink.audio.volume : 0
                    muted: (root.sink && root.sink.ready && root.sink.audio) ? root.sink.audio.muted : false
                    active: Boolean(root.sink && root.sink.ready)

                    onVolumeChanged: v => {
                        if (root.sink && root.sink.ready && root.sink.audio) {
                            root.sink.audio.volume = v;
                        }
                    }
                    onMuteToggled: {
                        if (root.sink && root.sink.ready && root.sink.audio) {
                            root.sink.audio.muted = !root.sink.audio.muted;
                        }
                    }
                }

                Item { width: parent.width; height: 6 }

                SectionLabel { text: I18n.t("output_device") }

                Repeater {
                    model: root.sinkNodes
                    delegate: DeviceRow {
                        width: parent.width
                        label: root.deviceName(modelData)
                        isDefault: Boolean(root.sink && root.sink.ready && modelData.name === root.sink.name)
                        onClicked: {
                            if (AudioService.setDefaultSink) {
                                AudioService.setDefaultSink(modelData);
                            } else {
                                Pipewire.preferredDefaultAudioSink = modelData;
                            }
                        }
                    }
                }

                Text {
                    visible: root.sinkNodes.length === 0
                    text: I18n.t("no_media")
                    color: Theme.textMuted
                    font.family: Theme.fontDisplay
                    font.pixelSize: 11
                    leftPadding: 6
                }
            }

            // Page 2: Input
            PopupPage {
                anchors.fill: parent
                visible: root.currentPage === "input"

                ChannelColumn {
                    width: parent.width
                    label: (root.source && root.source.ready) ? root.deviceName(root.source) : "Entrada"
                    icon: (root.source && root.source.audio && root.source.audio.muted) ? "󰍭" : "󰍬"
                    value: (root.source && root.source.ready && root.source.audio) ? root.source.audio.volume : 0
                    muted: (root.source && root.source.ready && root.source.audio) ? root.source.audio.muted : false
                    active: Boolean(root.source && root.source.ready)

                    onVolumeChanged: v => {
                        if (root.source && root.source.ready && root.source.audio) {
                            root.source.audio.volume = v;
                        }
                    }
                    onMuteToggled: {
                        if (root.source && root.source.ready && root.source.audio) {
                            root.source.audio.muted = !root.source.audio.muted;
                        }
                    }
                }

                Item { width: parent.width; height: 6 }

                SectionLabel { text: "Dispositivos de Entrada" }

                Repeater {
                    model: root.sourceNodes
                    delegate: DeviceRow {
                        width: parent.width
                        label: root.deviceName(modelData)
                        isDefault: Boolean(root.source && root.source.ready && modelData.name === root.source.name)
                        onClicked: {
                            if (AudioService.setDefaultSource) {
                                AudioService.setDefaultSource(modelData);
                            } else {
                                Pipewire.preferredDefaultAudioSource = modelData;
                            }
                        }
                    }
                }

                Text {
                    visible: root.sourceNodes.length === 0
                    text: "No hay entradas de audio"
                    color: Theme.textMuted
                    font.family: Theme.fontDisplay
                    font.pixelSize: 11
                    leftPadding: 6
                }
            }

            // Page 3: Per-App Mixer
            PopupPage {
                anchors.fill: parent
                visible: root.currentPage === "mixer"

                SectionLabel { text: I18n.t("app_mixer") }

                Item { width: parent.width; height: 4 }

                Text {
                    visible: AudioService.appAudioStreams.length === 0
                    text: "Sin aplicaciones emitiendo audio"
                    color: Theme.textMuted
                    font.family: Theme.fontDisplay
                    font.pixelSize: 11
                    leftPadding: 6
                }

                Repeater {
                    model: AudioService.appAudioStreams
                    delegate: Rectangle {
                        id: appStreamCard
                        required property var modelData
                        width: parent.width
                        implicitHeight: 52
                        radius: Theme.cornerRadius - 4
                        color: Qt.rgba(Theme.islandSurfaceBorder.r, Theme.islandSurfaceBorder.g, Theme.islandSurfaceBorder.b, 0.08)
                        border.color: Theme.islandSurfaceBorder
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 6
                            spacing: 8

                            Text {
                                text: modelData.icon || "󰓃"
                                font.family: Theme.iconFont
                                font.pixelSize: 16
                                color: Theme.accent
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: modelData.name || "App"
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.textPrimary
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                    Text {
                                        text: Math.round((modelData.volume || 0) * 100) + "%"
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 10
                                        color: Theme.textMuted
                                    }
                                }

                                // Interactive mini slider
                                Rectangle {
                                    id: miniTrack
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 8
                                    radius: 4
                                    color: Qt.rgba(1, 1, 1, 0.12)

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        width: Math.max(parent.radius * 2, parent.width * (modelData.volume || 0))
                                        radius: parent.radius
                                        color: modelData.muted ? Theme.textMuted : Theme.accent
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: mouse => {
                                            var v = Math.max(0.0, Math.min(1.0, mouse.x / width));
                                            if (modelData.node && modelData.node.audio) {
                                                modelData.node.audio.volume = v;
                                            }
                                        }
                                    }
                                }
                            }

                            // Mute icon toggle
                            Rectangle {
                                Layout.preferredWidth: 26
                                Layout.preferredHeight: 26
                                radius: 13
                                color: modelData.muted ? Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, 0.2) : Theme.itemHover

                                Text {
                                    anchors.centerIn: parent
                                    font.family: Theme.iconFont
                                    font.pixelSize: 12
                                    color: modelData.muted ? Theme.error : Theme.textSecondary
                                    text: modelData.muted ? "󰖁" : "󰕾"
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (modelData.node && modelData.node.audio) {
                                            modelData.node.audio.muted = !modelData.node.audio.muted;
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Divider
        Rectangle {
            width: 1
            height: parent.height
            color: Theme.islandSurfaceBorder
        }

        // Tab Switcher (Right side)
        TabSwitcher {
            id: switcher
            width: 40
            orientation: "vertical"
            height: parent.height - 10
            anchors.verticalCenter: parent.verticalCenter
            model: [
                { key: "output", icon: "󰕾" },
                { key: "input",  icon: "󰍬" },
                { key: "mixer",  icon: "󰾝" }
            ]
            currentPage: root.currentPage
            onPageChanged: k => root.currentPage = k
        }
    }

    // ── Reusable ChannelColumn Component ─────────────────────
    component ChannelColumn: Item {
        id: col

        property string label: ""
        property string icon: ""
        property real value: 0.0
        property real maxValue: 1.0
        property bool muted: false
        property bool active: false

        readonly property int trackHeight: 150
        readonly property int barW: 24
        readonly property int thumbD: barW - 6

        signal volumeChanged(real value)
        signal muteToggled()

        implicitWidth: innerCol.implicitWidth
        implicitHeight: innerCol.implicitHeight

        readonly property string pctText: active ? Math.round(value * 100) + "%" : "--%"

        Column {
            id: innerCol
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: col.pctText
                color: col.muted ? Theme.textMuted : ((col.maxValue > 1.0 && col.value > 1.0) ? Theme.error : Theme.textPrimary)
                font.family: Theme.fontDisplay
                font.pixelSize: 13
                font.bold: true
                Behavior on color { ColorAnimation { duration: 150 } }
            }

            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: col.barW
                height: col.trackHeight

                Rectangle {
                    id: track
                    anchors.fill: parent
                    radius: width / 2
                    color: Qt.rgba(1, 1, 1, 0.10)
                    border.color: Theme.islandSurfaceBorder
                    border.width: 1

                    // Base fill bar (0 - 100%)
                    Rectangle {
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: {
                            if (col.value <= 0) return 0;
                            var ratio = (col.maxValue > 1.0) ? (Math.min(1.0, col.value) / col.maxValue) : Math.min(1.0, col.value);
                            return Math.max(parent.radius * 2, parent.height * ratio);
                        }
                        radius: parent.radius
                        color: col.muted ? Theme.textMuted : Theme.accent
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on height { NumberAnimation { duration: 80; easing.type: Easing.OutCubic } }
                    }

                    // Over-amplification boost fill (100% - 150%)
                    Rectangle {
                        visible: !col.muted && col.maxValue > 1.0 && col.value > 1.0
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Math.round(track.height * (1.0 / col.maxValue))
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: Math.max(0, track.height * Math.min((col.maxValue - 1.0) / col.maxValue, (col.value - 1.0) / col.maxValue))
                        radius: parent.radius
                        color: Theme.error
                        Behavior on height { NumberAnimation { duration: 80; easing.type: Easing.OutCubic } }
                    }

                    // 100% marker line
                    Rectangle {
                        visible: col.maxValue > 1.0
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Math.round(track.height * (1.0 / col.maxValue)) - 1
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 2
                        color: Qt.rgba(1, 1, 1, 0.45)
                    }

                    // Thumb
                    Rectangle {
                        id: thumb
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: col.thumbD
                        height: width
                        radius: width / 2
                        color: col.muted ? Theme.textMuted : ((col.maxValue > 1.0 && col.value > 1.0) ? Theme.error : "#ffffff")
                        y: {
                            var travel = track.height - height;
                            var frac = Math.max(0.0, Math.min(1.0, col.value / col.maxValue));
                            return Math.max(0, Math.min(travel, (1.0 - frac) * travel));
                        }
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.SizeVerCursor
                        function calc(my) {
                            var travel = track.height - thumb.height;
                            var frac = Math.max(0.0, Math.min(1.0, 1.0 - (my - thumb.height / 2) / travel));
                            return frac * col.maxValue;
                        }
                        onPressed: col.volumeChanged(calc(mouseY))
                        onPositionChanged: if (pressed) col.volumeChanged(calc(mouseY))
                    }

                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: event => {
                            var step = 0.05;
                            var delta = event.angleDelta.y > 0 ? step : -step;
                            col.volumeChanged(Math.max(0.0, Math.min(col.maxValue, col.value + delta)));
                        }
                    }
                }
            }

            // Mute Button
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: col.barW + 36
                height: 28
                radius: Theme.cornerRadius - 4
                color: col.muted
                       ? Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, 0.22)
                       : Qt.rgba(Theme.islandSurfaceBorder.r, Theme.islandSurfaceBorder.g, Theme.islandSurfaceBorder.b, 0.08)
                border.color: col.muted ? Theme.error : Theme.islandSurfaceBorder
                border.width: 1
                Behavior on color { ColorAnimation { duration: 150 } }

                Row {
                    anchors.centerIn: parent
                    spacing: 6
                    Text {
                        text: col.icon
                        font.family: Theme.iconFont
                        font.pixelSize: 13
                        color: col.muted ? Theme.error : Theme.textPrimary
                    }
                    Text {
                        text: col.muted ? "Muted" : "Mute"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 11
                        color: col.muted ? Theme.error : Theme.textSecondary
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: col.muteToggled()
                }
            }

            // Label
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: col.label
                color: Theme.textMuted
                font.family: Theme.fontDisplay
                font.pixelSize: 10
                font.capitalization: Font.AllUppercase
                font.letterSpacing: 0.8
                elide: Text.ElideRight
                width: col.barW + 60
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }

    // ── Helper Subcomponents ─────────────────────────────────
    component SectionLabel: Text {
        color: Theme.accent
        font.family: Theme.fontDisplay
        font.pixelSize: 10
        font.bold: true
        font.capitalization: Font.AllUppercase
        font.letterSpacing: 0.8
        leftPadding: 4
        topPadding: 2
    }

    component DeviceRow: Item {
        id: devRow
        implicitHeight: 28

        property string label: ""
        property bool isDefault: false
        signal clicked()

        Rectangle {
            anchors.fill: parent
            radius: Theme.cornerRadius - 6
            color: devRow.isDefault
                   ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
                   : (devMouse.containsMouse ? Theme.itemHover : "transparent")
            border.color: devRow.isDefault ? Theme.accent : "transparent"
            border.width: 1
            Behavior on color { ColorAnimation { duration: 120 } }
        }

        Row {
            anchors.left: parent.left
            anchors.leftMargin: 8
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            Rectangle {
                width: 6
                height: 6
                radius: 3
                anchors.verticalCenter: parent.verticalCenter
                color: devRow.isDefault ? Theme.accent : Theme.textMuted
                Behavior on color { ColorAnimation { duration: 150 } }
            }

            Text {
                text: devRow.label
                color: devRow.isDefault ? Theme.textPrimary : Theme.textSecondary
                font.family: Theme.fontDisplay
                font.pixelSize: 11
                elide: Text.ElideRight
                width: parent.width - 16
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        MouseArea {
            id: devMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: devRow.clicked()
        }
    }
}
