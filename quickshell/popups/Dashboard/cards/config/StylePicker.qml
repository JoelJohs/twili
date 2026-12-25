import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../../../"

// ============================================================
// Twili Shell - StylePicker (Wallpaper-Derived Color Styles)
// Queries `twili theme styles --json` on show / wallpaper / mode change.
// Applies via `twili theme style <name>`; active state comes from Theme.activeStyle.
// ============================================================

Rectangle {
    id: root

    implicitHeight: mainCol.implicitHeight + 28
    height: implicitHeight
    radius: 12
    color: Theme.cardBackground
    border.color: Theme.islandSurfaceBorder
    border.width: 1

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

    Column {
        id: mainCol
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        Column {
            width: parent.width
            spacing: 2

            Text {
                text: I18n.t("style_picker_title")
                font.family: Theme.fontDisplay
                font.pixelSize: 12
                font.bold: true
                color: Theme.textPrimary
            }

            Text {
                text: I18n.t("style_picker_desc")
                font.family: Theme.fontDisplay
                font.pixelSize: 11
                color: Theme.textMuted
            }
        }

        GridLayout {
            width: parent.width
            columns: 3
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
                    Layout.preferredHeight: 58
                    radius: 10
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: styleLabel + " — " + styleDesc

                    color: isSelected
                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.20)
                        : (tileHover.hovered ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08) : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04))
                    border.color: (isSelected || activeFocus) ? Theme.accent : Theme.outlineVariant
                    border.width: (isSelected || activeFocus) ? 2 : 1
                    Behavior on color { ColorAnimation { duration: 100 } }

                    Keys.onReturnPressed: function(ev) {
                        root.applyStyle(styleTile.styleId);
                        ev.accepted = true;
                    }
                    Keys.onEnterPressed: function(ev) {
                        root.applyStyle(styleTile.styleId);
                        ev.accepted = true;
                    }
                    Keys.onSpacePressed: function(ev) {
                        root.applyStyle(styleTile.styleId);
                        ev.accepted = true;
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 10

                        // Three swatches (surface_container, primary, secondary)
                        Row {
                            spacing: -4
                            Rectangle {
                                width: 16; height: 16; radius: 8
                                color: styleTile.sample ? styleTile.sample.surface_container : Theme.surfaceContainer
                                border.color: Theme.outlineVariant
                                border.width: 1
                            }
                            Rectangle {
                                width: 16; height: 16; radius: 8
                                color: styleTile.sample ? styleTile.sample.primary : Theme.accent
                                border.color: Theme.outlineVariant
                                border.width: 1
                            }
                            Rectangle {
                                width: 16; height: 16; radius: 8
                                color: styleTile.sample ? styleTile.sample.secondary : Theme.textSecondary
                                border.color: Theme.outlineVariant
                                border.width: 1
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                text: styleTile.styleLabel
                                font.family: Theme.fontDisplay
                                font.pixelSize: 12
                                font.bold: true
                                color: styleTile.isSelected ? Theme.accent : Theme.textPrimary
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

                    HoverHandler { id: tileHover; cursorShape: Qt.PointingHandCursor }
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
