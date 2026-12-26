import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../../../"

// ============================================================
// Twili Shell - StylePicker (Wallpaper-Derived Color Styles)
// 4 columns, primary/secondary/tertiary swatches on surface_container tile fill.
// Queries `twili theme styles --json` on show / wallpaper / mode change.
// ============================================================

Rectangle {
    id: root

    Layout.fillWidth: true
    implicitHeight: mainCol.implicitHeight + 24
    height: implicitHeight
    radius: Theme.cornerRadius
    color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04)
    border.width: 0

    property var sampleMap: ({})

    readonly property var styleDefs: [
        { id: "auto",       labelKey: "style_auto",       descKey: "style_auto_desc" },
        { id: "pastel",     labelKey: "style_pastel",     descKey: "style_pastel_desc" },
        { id: "vivid",      labelKey: "style_vivid",      descKey: "style_vivid_desc" },
        { id: "solid",      labelKey: "style_solid",      descKey: "style_solid_desc" },
        { id: "natural",    labelKey: "style_natural",    descKey: "style_natural_desc" },
        { id: "expressive", labelKey: "style_expressive", descKey: "style_expressive_desc" },
        { id: "fruit",      labelKey: "style_fruit",      descKey: "style_fruit_desc" },
        { id: "rainbow",    labelKey: "style_rainbow",    descKey: "style_rainbow_desc" },
        { id: "neutral",    labelKey: "style_neutral",    descKey: "style_neutral_desc" },
        { id: "mono",       labelKey: "style_mono",       descKey: "style_mono_desc" }
    ]

    function refreshSamples(): void {
        samplesProc.running = false;
        samplesProc.running = true;
    }

    function applyStyle(styleId: string): void {
        Quickshell.execDetached(["twili", "theme", "style", styleId]);
    }

    onVisibleChanged: {
        if (root.visible) root.refreshSamples();
    }

    Component.onCompleted: {
        if (root.visible) root.refreshSamples();
    }

    Connections {
        target: Theme
        function onWallpaperPathChanged() {
            if (root.visible) root.refreshSamples();
        }
        function onActiveModeChanged() {
            if (root.visible) root.refreshSamples();
        }
    }

    Process {
        id: samplesProc
        command: ["twili", "theme", "styles", "--json"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var raw = text.trim();
                if (!raw) return;
                try {
                    var arr = JSON.parse(raw);
                    if (!Array.isArray(arr)) return;
                    var map = {};
                    for (var i = 0; i < arr.length; i++) {
                        var s = arr[i];
                        if (s && s.name) map[s.name] = s;
                    }
                    root.sampleMap = map;
                } catch (e) {}
            }
        }
    }

    ColumnLayout {
        id: mainCol
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        Text {
            text: I18n.t("style_picker_title")
            font.family: Theme.fontDisplay
            font.pixelSize: 12
            font.bold: true
            color: Theme.accent
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 4
            rowSpacing: 8
            columnSpacing: 8

            Repeater {
                model: root.styleDefs

                delegate: Rectangle {
                    id: styleTile
                    required property var modelData
                    readonly property string styleId: modelData.id
                    readonly property string styleLabel: I18n.t(modelData.labelKey)
                    readonly property string styleDesc: I18n.t(modelData.descKey)
                    readonly property bool isSelected: Theme.activeStyle === styleId
                    readonly property var sample: root.sampleMap[styleId] || null

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 74
                    radius: 10
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: styleLabel + " — " + styleDesc

                    color: styleTile.sample ? styleTile.sample.surface_container : Theme.surfaceContainer
                    border.color: (isSelected || activeFocus) ? Theme.accent : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10)
                    border.width: (isSelected || activeFocus) ? 2 : 1

                    Keys.onReturnPressed: function(ev) { root.applyStyle(styleTile.styleId); ev.accepted = true; }
                    Keys.onEnterPressed: function(ev) { root.applyStyle(styleTile.styleId); ev.accepted = true; }
                    Keys.onSpacePressed: function(ev) { root.applyStyle(styleTile.styleId); ev.accepted = true; }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        Row {
                            spacing: 4
                            Rectangle {
                                width: 14; height: 14; radius: 7
                                color: styleTile.sample ? styleTile.sample.primary : Theme.accent
                            }
                            Rectangle {
                                width: 14; height: 14; radius: 7
                                color: styleTile.sample ? styleTile.sample.secondary : Theme.textSecondary
                            }
                            Rectangle {
                                width: 14; height: 14; radius: 7
                                color: styleTile.sample ? styleTile.sample.tertiary : Theme.textMuted
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                Layout.fillWidth: true
                                text: styleTile.styleLabel
                                font.family: Theme.fontDisplay
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: styleTile.styleDesc
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                color: Theme.textMuted
                                elide: Text.ElideRight
                            }
                        }
                    }

                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.applyStyle(styleTile.styleId)
                    }
                }
            }
        }
    }
}
