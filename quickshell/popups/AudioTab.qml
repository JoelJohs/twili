import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import "../"
import "../services"

// ============================================================
// Twili Shell - AudioTab (Unified Audio & Brightness in Control Center)
// Order: Volume + collapsible outputs, Microphone + collapsible inputs,
// Per-app volume (all streams per app), Brightness.
// ============================================================

Item {
    id: root

    implicitHeight: audioCol.implicitHeight + 8

    property bool sinksExpanded: false
    property bool sourcesExpanded: false

    // Track non-default PipeWire nodes only while this tab is visible
    PwObjectTracker {
        objects: (root.visible && Pipewire.nodes) ? Pipewire.nodes.values : []
    }

    property var activeSink: Pipewire.defaultAudioSink
    property var activeSource: Pipewire.defaultAudioSource

    property var sinkNodes: {
        if (!Pipewire.nodes) return [];
        var res = [];
        var nodes = Pipewire.nodes.values;
        for (var i = 0; i < nodes.length; i++) {
            var n = nodes[i];
            if (n.audio !== null && !n.isStream && n.isSink) res.push(n);
        }
        return res;
    }

    property var sourceNodes: {
        if (!Pipewire.nodes) return [];
        var res = [];
        var nodes = Pipewire.nodes.values;
        for (var i = 0; i < nodes.length; i++) {
            var n = nodes[i];
            if (n.audio !== null && !n.isStream && !n.isSink) res.push(n);
        }
        return res;
    }

    property var appStreams: AudioService.appAudioStreams

    readonly property real sinkVol: (root.activeSink && root.activeSink.audio) ? root.activeSink.audio.volume : AudioService.volume
    readonly property bool sinkMuted: (root.activeSink && root.activeSink.audio) ? Boolean(root.activeSink.audio.muted) : AudioService.muted
    readonly property int volPct: Math.round(root.sinkVol * 100)

    readonly property bool hasMic: Boolean(root.activeSource || (root.sourceNodes && root.sourceNodes.length > 0))
    readonly property real micVol: (root.activeSource && root.activeSource.audio) ? root.activeSource.audio.volume : 0.0
    readonly property bool micMuted: (root.activeSource && root.activeSource.audio) ? Boolean(root.activeSource.audio.muted) : false
    readonly property int micPct: Math.round(root.micVol * 100)

    readonly property int brightPct: BrightnessService.brightnessPercent

    function deviceLabel(node, fallback): string {
        if (!node) return fallback;
        return node.nickname || node.description || node.name || fallback;
    }

    component AudioSlider: Item {
        id: sld
        property real value: 0.0
        property real minValue: 0.0
        property real maxValue: 1.0
        property real stepSize: 0.05
        property bool muted: false
        property bool warnOverOne: false
        property string accessibleLabel: ""
        signal moved(real newValue)

        Layout.fillWidth: true
        Layout.preferredHeight: 16
        activeFocusOnTab: true
        Accessible.role: Accessible.Slider
        Accessible.name: accessibleLabel

        function applyRatio(rx: real): void {
            var frac = Math.max(0.0, Math.min(1.0, rx / Math.max(1, width)));
            var v = minValue + frac * (maxValue - minValue);
            sld.moved(Math.max(minValue, Math.min(maxValue, v)));
        }

        Keys.onLeftPressed: function(ev) {
            sld.moved(Math.max(sld.minValue, sld.value - sld.stepSize));
            ev.accepted = true;
        }
        Keys.onRightPressed: function(ev) {
            sld.moved(Math.min(sld.maxValue, sld.value + sld.stepSize));
            ev.accepted = true;
        }

        Rectangle {
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
            height: 10
            radius: height / 2
            color: Theme.surfaceLow
            border.color: sld.activeFocus ? Theme.accent : Theme.cardBorder
            border.width: sld.activeFocus ? 2 : 1

            Rectangle {
                height: parent.height
                width: {
                    var span = Math.max(0.0001, sld.maxValue - sld.minValue);
                    var frac = Math.max(0.0, Math.min(1.0, (sld.value - sld.minValue) / span));
                    return Math.round(frac * parent.width);
                }
                radius: Theme.radiusS
                color: sld.muted
                    ? Theme.textMuted
                    : ((sld.warnOverOne && sld.value > 1.0) ? Theme.error : Theme.accent)
            }
        }

        MouseArea {
            anchors.fill: parent
            anchors.topMargin: -4
            anchors.bottomMargin: -4
            preventStealing: true
            cursorShape: Qt.PointingHandCursor
            onPressed: function(mouse) {
                sld.forceActiveFocus();
                sld.applyRatio(mouse.x);
            }
            onPositionChanged: function(mouse) {
                if (pressed) sld.applyRatio(mouse.x);
            }
        }
    }

    component DevicePickerRow: Rectangle {
        id: dpr
        property string icon: "󰕾"
        property string label: ""
        property bool active: false
        signal clicked()

        Layout.fillWidth: true
        Layout.preferredHeight: 30
        radius: Theme.radiusM
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: label
        color: active
            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
            : (dprHov.hovered ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08) : "transparent")
        border.color: (active || activeFocus) ? Theme.accent : "transparent"
        border.width: (active || activeFocus) ? 1 : 0

        Keys.onReturnPressed: function(ev) { dpr.clicked(); ev.accepted = true; }
        Keys.onEnterPressed: function(ev) { dpr.clicked(); ev.accepted = true; }
        Keys.onSpacePressed: function(ev) { dpr.clicked(); ev.accepted = true; }

        RowLayout {
            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
            spacing: 8

            Text {
                text: dpr.icon
                font.family: Theme.iconFont
                font.pixelSize: 13
                color: dpr.active ? Theme.accent : Theme.textSecondary
            }

            Text {
                Layout.fillWidth: true
                text: dpr.label
                font.family: Theme.fontDisplay
                font.pixelSize: Theme.fsCaption
                font.bold: dpr.active
                color: dpr.active ? Theme.textPrimary : Theme.textSecondary
                elide: Text.ElideRight
            }

            Text {
                visible: dpr.active
                text: "󰄬"
                font.family: Theme.iconFont
                font.pixelSize: 13
                color: Theme.accent
            }
        }

        HoverHandler { id: dprHov; cursorShape: Qt.PointingHandCursor }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: dpr.clicked()
        }
    }

    Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: audioCol.implicitHeight + 8
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: audioCol
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 4 }
            spacing: 10

            // ── 1. Volumen + Salida plegable ──────────────────────────
            Rectangle {
                width: parent.width
                height: volCol.implicitHeight + 24
                radius: Theme.cornerRadius
                color: Theme.itemHover
                border.color: Theme.cardBorder
                border.width: 1

                ColumnLayout {
                    id: volCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32
                            radius: Theme.radiusM
                            activeFocusOnTab: true
                            Accessible.role: Accessible.Button
                            Accessible.name: I18n.t("audio_mute_toggle") + " " + I18n.t("audio_volume")
                            color: root.sinkMuted
                                ? Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, 0.18)
                                : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                            border.color: root.sinkMuted ? Theme.error : Theme.accent
                            border.width: activeFocus ? 2 : 1

                            Keys.onReturnPressed: function(ev) { AudioService.toggleMute(); ev.accepted = true; }
                            Keys.onSpacePressed: function(ev) { AudioService.toggleMute(); ev.accepted = true; }

                            Text {
                                anchors.centerIn: parent
                                text: root.sinkMuted ? "󰝟" : (root.volPct > 50 ? "󰕾" : (root.volPct > 0 ? "󰖀" : "󰕿"))
                                font.family: Theme.iconFont
                                font.pixelSize: 15
                                color: root.sinkMuted ? Theme.error : Theme.accent
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: AudioService.toggleMute()
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                Layout.fillWidth: true
                                text: I18n.t("audio_volume")
                                font.family: Theme.fontDisplay
                                font.pixelSize: Theme.fsBody
                                font.bold: true
                                color: Theme.textPrimary
                            }

                            // Current output button (toggles collapsible list)
                            Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 18
                                activeFocusOnTab: root.sinkNodes.length > 0
                                Accessible.role: Accessible.Button
                                Accessible.name: I18n.t("audio_select_output") + ": " + root.deviceLabel(root.activeSink, I18n.t("audio_no_output"))

                                Keys.onReturnPressed: function(ev) { if (root.sinkNodes.length > 0) root.sinksExpanded = !root.sinksExpanded; ev.accepted = true; }
                                Keys.onSpacePressed: function(ev) { if (root.sinkNodes.length > 0) root.sinksExpanded = !root.sinksExpanded; ev.accepted = true; }

                                RowLayout {
                                    anchors.fill: parent
                                    spacing: 4

                                    Text {
                                        Layout.fillWidth: true
                                        text: root.deviceLabel(root.activeSink, I18n.t("audio_no_output"))
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: Theme.fsCaption
                                        color: sinkToggleHov.hovered ? Theme.accent : Theme.textSecondary
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        visible: root.sinkNodes.length > 0
                                        text: root.sinksExpanded ? "󰅃" : "󰅀"
                                        font.family: Theme.iconFont
                                        font.pixelSize: 12
                                        color: Theme.textMuted
                                    }
                                }

                                HoverHandler { id: sinkToggleHov; cursorShape: root.sinkNodes.length > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor }
                                MouseArea {
                                    anchors.fill: parent
                                    enabled: root.sinkNodes.length > 0
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.sinksExpanded = !root.sinksExpanded
                                }
                            }
                        }

                        Text {
                            text: root.sinkMuted ? I18n.t("audio_muted") : (root.volPct + "%")
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsBody
                            font.bold: true
                            color: root.sinkMuted ? Theme.error : (root.volPct > 100 ? Theme.error : Theme.accent)
                        }
                    }

                    AudioSlider {
                        value: root.sinkVol
                        minValue: 0.0
                        maxValue: 1.5
                        stepSize: 0.05
                        muted: root.sinkMuted
                        warnOverOne: true
                        accessibleLabel: I18n.t("audio_volume")
                        onMoved: function(v) {
                            if (root.activeSink && root.activeSink.audio) {
                                root.activeSink.audio.muted = false;
                                root.activeSink.audio.volume = v;
                            } else {
                                AudioService.setVolume(v);
                            }
                        }
                    }

                    // Collapsible output device list
                    ColumnLayout {
                        visible: root.sinksExpanded && root.sinkNodes.length > 0
                        Layout.fillWidth: true
                        Layout.topMargin: 2
                        spacing: 4

                        Repeater {
                            model: root.sinkNodes
                            delegate: DevicePickerRow {
                                required property var modelData
                                icon: AudioService.getSinkIcon(modelData)
                                label: root.deviceLabel(modelData, I18n.t("audio_no_output"))
                                active: Boolean(root.activeSink && modelData && modelData.name === root.activeSink.name)
                                onClicked: {
                                    AudioService.selectSink(modelData);
                                    root.sinksExpanded = false;
                                }
                            }
                        }
                    }
                }
            }

            // ── 2. Micrófono (o línea discreta si no hay) ─────────────
            Text {
                visible: !root.hasMic
                width: parent.width
                leftPadding: 8
                text: "󰍭  " + I18n.t("audio_no_mic")
                font.family: Theme.fontDisplay
                font.pixelSize: Theme.fsCaption
                color: Theme.textMuted
            }

            Rectangle {
                visible: root.hasMic
                width: parent.width
                height: micCol.implicitHeight + 24
                radius: Theme.cornerRadius
                color: Theme.itemHover
                border.color: Theme.cardBorder
                border.width: 1

                ColumnLayout {
                    id: micCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32
                            radius: Theme.radiusM
                            activeFocusOnTab: true
                            Accessible.role: Accessible.Button
                            Accessible.name: I18n.t("audio_mute_toggle") + " " + I18n.t("audio_mic")
                            color: root.micMuted
                                ? Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, 0.18)
                                : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                            border.color: root.micMuted ? Theme.error : Theme.accent
                            border.width: activeFocus ? 2 : 1

                            Keys.onReturnPressed: function(ev) { AudioService.toggleSourceMute(root.activeSource); ev.accepted = true; }
                            Keys.onSpacePressed: function(ev) { AudioService.toggleSourceMute(root.activeSource); ev.accepted = true; }

                            Text {
                                anchors.centerIn: parent
                                text: root.micMuted ? "󰍭" : "󰍬"
                                font.family: Theme.iconFont
                                font.pixelSize: 15
                                color: root.micMuted ? Theme.error : Theme.accent
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: AudioService.toggleSourceMute(root.activeSource)
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                Layout.fillWidth: true
                                text: I18n.t("audio_mic")
                                font.family: Theme.fontDisplay
                                font.pixelSize: Theme.fsBody
                                font.bold: true
                                color: Theme.textPrimary
                            }

                            Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 18
                                activeFocusOnTab: root.sourceNodes.length > 0
                                Accessible.role: Accessible.Button
                                Accessible.name: I18n.t("audio_select_input") + ": " + root.deviceLabel(root.activeSource, I18n.t("audio_no_mic"))

                                Keys.onReturnPressed: function(ev) { if (root.sourceNodes.length > 0) root.sourcesExpanded = !root.sourcesExpanded; ev.accepted = true; }
                                Keys.onSpacePressed: function(ev) { if (root.sourceNodes.length > 0) root.sourcesExpanded = !root.sourcesExpanded; ev.accepted = true; }

                                RowLayout {
                                    anchors.fill: parent
                                    spacing: 4

                                    Text {
                                        Layout.fillWidth: true
                                        text: root.deviceLabel(root.activeSource, I18n.t("audio_no_mic"))
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: Theme.fsCaption
                                        color: micToggleHov.hovered ? Theme.accent : Theme.textSecondary
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        visible: root.sourceNodes.length > 0
                                        text: root.sourcesExpanded ? "󰅃" : "󰅀"
                                        font.family: Theme.iconFont
                                        font.pixelSize: 12
                                        color: Theme.textMuted
                                    }
                                }

                                HoverHandler { id: micToggleHov; cursorShape: root.sourceNodes.length > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor }
                                MouseArea {
                                    anchors.fill: parent
                                    enabled: root.sourceNodes.length > 0
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.sourcesExpanded = !root.sourcesExpanded
                                }
                            }
                        }

                        Text {
                            text: root.micMuted ? I18n.t("audio_muted") : (root.micPct + "%")
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsBody
                            font.bold: true
                            color: root.micMuted ? Theme.error : Theme.accent
                        }
                    }

                    AudioSlider {
                        value: root.micVol
                        minValue: 0.0
                        maxValue: 1.0
                        stepSize: 0.05
                        muted: root.micMuted
                        accessibleLabel: I18n.t("audio_mic")
                        onMoved: function(v) { AudioService.setSourceVolume(root.activeSource, v); }
                    }

                    // Collapsible input device list
                    ColumnLayout {
                        visible: root.sourcesExpanded && root.sourceNodes.length > 0
                        Layout.fillWidth: true
                        Layout.topMargin: 2
                        spacing: 4

                        Repeater {
                            model: root.sourceNodes
                            delegate: DevicePickerRow {
                                required property var modelData
                                icon: "󰍬"
                                label: root.deviceLabel(modelData, I18n.t("audio_no_mic"))
                                active: Boolean(root.activeSource && modelData && modelData.name === root.activeSource.name)
                                onClicked: {
                                    AudioService.selectSource(modelData);
                                    root.sourcesExpanded = false;
                                }
                            }
                        }
                    }
                }
            }

            // ── 3. Volumen por aplicación (o línea discreta si no hay) ─
            Text {
                visible: !root.appStreams || root.appStreams.length === 0
                width: parent.width
                leftPadding: 8
                text: "󰾝  " + I18n.t("audio_no_apps")
                font.family: Theme.fontDisplay
                font.pixelSize: Theme.fsCaption
                color: Theme.textMuted
            }

            Rectangle {
                visible: Boolean(root.appStreams && root.appStreams.length > 0)
                width: parent.width
                height: appsCol.implicitHeight + 24
                radius: Theme.cornerRadius
                color: Theme.itemHover
                border.color: Theme.cardBorder
                border.width: 1

                ColumnLayout {
                    id: appsCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                    spacing: 10

                    Text {
                        text: I18n.t("audio_apps")
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsLabel
                        font.bold: true
                        color: Theme.accent
                    }

                    Repeater {
                        model: root.appStreams
                        delegate: ColumnLayout {
                            id: appItem
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 6

                            readonly property real appVol: (modelData.node && modelData.node.audio)
                                ? modelData.node.audio.volume
                                : (modelData.volume !== undefined ? modelData.volume : 1.0)
                            readonly property bool appMuted: (modelData.node && modelData.node.audio)
                                ? Boolean(modelData.node.audio.muted)
                                : Boolean(modelData.muted)

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Rectangle {
                                    Layout.preferredWidth: 26
                                    Layout.preferredHeight: 26
                                    radius: Theme.radiusM
                                    activeFocusOnTab: true
                                    Accessible.role: Accessible.Button
                                    Accessible.name: I18n.t("audio_mute_toggle") + " " + (appItem.modelData.name || "App")
                                    color: appItem.appMuted
                                        ? Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, 0.18)
                                        : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
                                    border.color: appItem.appMuted ? Theme.error : (activeFocus ? Theme.accent : "transparent")
                                    border.width: (appItem.appMuted || activeFocus) ? 1 : 0

                                    Keys.onReturnPressed: function(ev) { AudioService.toggleAppMute(appItem.modelData); ev.accepted = true; }
                                    Keys.onSpacePressed: function(ev) { AudioService.toggleAppMute(appItem.modelData); ev.accepted = true; }

                                    Text {
                                        anchors.centerIn: parent
                                        text: appItem.appMuted ? "󰝟" : (appItem.modelData.icon || "󰓃")
                                        font.family: Theme.iconFont
                                        font.pixelSize: 13
                                        color: appItem.appMuted ? Theme.error : Theme.accent
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: AudioService.toggleAppMute(appItem.modelData)
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: appItem.modelData.name || "App"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: Theme.fsLabel
                                    font.bold: true
                                    color: Theme.textPrimary
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: appItem.appMuted ? I18n.t("audio_muted") : (Math.round(appItem.appVol * 100) + "%")
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: Theme.fsCaption
                                    font.bold: true
                                    color: appItem.appMuted ? Theme.error : Theme.textSecondary
                                }
                            }

                            AudioSlider {
                                value: appItem.appVol
                                minValue: 0.0
                                maxValue: 1.0
                                stepSize: 0.05
                                muted: appItem.appMuted
                                accessibleLabel: (appItem.modelData.name || "App") + " " + I18n.t("audio_volume")
                                onMoved: function(v) { AudioService.setAppVolume(appItem.modelData, v); }
                            }
                        }
                    }
                }
            }

            // ── 4. Brillo ─────────────────────────────────────────────
            Rectangle {
                width: parent.width
                height: brightCol.implicitHeight + 24
                radius: Theme.cornerRadius
                color: Theme.itemHover
                border.color: Theme.cardBorder
                border.width: 1

                ColumnLayout {
                    id: brightCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32
                            radius: Theme.radiusM
                            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                            border.color: Theme.accent
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: BrightnessService.icon
                                font.family: Theme.iconFont
                                font.pixelSize: 15
                                color: Theme.accent
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: I18n.t("brightness")
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsBody
                            font.bold: true
                            color: Theme.textPrimary
                        }

                        Text {
                            text: root.brightPct + "%"
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsBody
                            font.bold: true
                            color: Theme.accent
                        }
                    }

                    AudioSlider {
                        value: BrightnessService.brightness
                        minValue: 0.01
                        maxValue: 1.0
                        stepSize: 0.05
                        accessibleLabel: I18n.t("brightness")
                        onMoved: function(v) {
                            BrightnessService.setBrightness(Math.max(1, Math.min(100, Math.round(v * 100))));
                        }
                    }
                }
            }
        }
    }
}
