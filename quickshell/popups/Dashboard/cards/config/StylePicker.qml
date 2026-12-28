import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../../../"
import "rows/ScrollHelper.js" as ScrollHelper

// ============================================================
// Twili Shell - StylePicker (Wallpaper Styles + Fixed Palettes)
// 4 columns, primary/secondary/tertiary swatches on surface_container tile fill.
// Only one tile is selected across both sections (Theme.activePreset vs Theme.activeStyle).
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
    property var paletteList: []

    readonly property bool usingFixedPalette: Theme.isFixedPaletteActive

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
        palettesProc.running = false;
        palettesProc.running = true;
    }

    function applyStyle(styleId: string): void {
        Quickshell.execDetached(["twili", "theme", "style", styleId]);
    }

    function applyPalette(paletteId: string): void {
        Quickshell.execDetached(["twili", "theme", "preset", paletteId]);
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

    Process {
        id: palettesProc
        command: ["twili", "theme", "palettes", "--json"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var raw = text.trim();
                if (!raw) return;
                try {
                    var arr = JSON.parse(raw);
                    if (!Array.isArray(arr)) return;
                    root.paletteList = arr;
                    Theme.updatePaletteModes(arr);
                } catch (e) {}
            }
        }
    }

    component ColorTile: Rectangle {
        id: tile
        required property string tileLabel
        required property string tileDesc
        required property bool isSelected
        required property color bgFill
        required property color swatch1
        required property color swatch2
        required property color swatch3
        signal activated()

        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.preferredHeight: 74
        radius: Theme.radiusM
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: tileDesc ? (tileLabel + " — " + tileDesc) : tileLabel

        onActiveFocusChanged: if (activeFocus) ScrollHelper.ensureVisible(tile)

        // Contrast-aware text against each tile's own surface_container fill (>= 4.5:1)
        readonly property real bgLuminance: {
            function lin(c) { return c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4); }
            return 0.2126 * lin(tile.bgFill.r) + 0.7152 * lin(tile.bgFill.g) + 0.0722 * lin(tile.bgFill.b);
        }
        readonly property bool isLightBg: bgLuminance > 0.179
        readonly property color tileTextPrimary: isLightBg ? "#111115" : "#f5f5f7"
        readonly property color tileTextMuted: isLightBg ? "#2c2c34" : "#d8dae0"

        color: tile.bgFill
        border.color: (tile.isSelected || tile.activeFocus)
            ? Theme.accent
            : Qt.rgba(tile.tileTextPrimary.r, tile.tileTextPrimary.g, tile.tileTextPrimary.b, 0.14)
        border.width: (tile.isSelected || tile.activeFocus) ? 2 : 1

        Keys.onReturnPressed: function(ev) { tile.activated(); ev.accepted = true; }
        Keys.onEnterPressed: function(ev) { tile.activated(); ev.accepted = true; }
        Keys.onSpacePressed: function(ev) { tile.activated(); ev.accepted = true; }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 6

            Row {
                spacing: 4
                Rectangle { width: 14; height: 14; radius: height / 2; color: tile.swatch1 }
                Rectangle { width: 14; height: 14; radius: height / 2; color: tile.swatch2 }
                Rectangle { width: 14; height: 14; radius: height / 2; color: tile.swatch3 }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    Layout.fillWidth: true
                    text: tile.tileLabel
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.fsLabel
                    font.bold: true
                    color: tile.tileTextPrimary
                    elide: Text.ElideRight
                }

                Text {
                    visible: tile.tileDesc !== ""
                    Layout.fillWidth: true
                    text: tile.tileDesc
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.fsCaption
                    color: tile.tileTextMuted
                    elide: Text.ElideRight
                }
            }
        }

        HoverHandler { cursorShape: Qt.PointingHandCursor }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: tile.activated()
        }
    }

    ColumnLayout {
        id: mainCol
        anchors.fill: parent
        anchors.margins: 12
        spacing: 12

        // ── Section 1: Wallpaper Colors (10 styles) ──────────────────
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: I18n.t("style_section_wallpaper")
                font.family: Theme.fontDisplay
                font.pixelSize: Theme.fsLabel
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

                    delegate: ColorTile {
                        required property var modelData
                        readonly property var sample: root.sampleMap[modelData.id] || null
                        tileLabel: I18n.t(modelData.labelKey)
                        tileDesc: I18n.t(modelData.descKey)
                        isSelected: !root.usingFixedPalette && Theme.activeStyle === modelData.id
                        bgFill: sample ? sample.surface_container : Theme.surfaceContainer
                        swatch1: sample ? sample.primary : Theme.accent
                        swatch2: sample ? sample.secondary : Theme.textSecondary
                        swatch3: sample ? sample.tertiary : Theme.textMuted
                        onActivated: root.applyStyle(modelData.id)
                    }
                }
            }
        }

        // ── Section 2: Fixed Palettes (24 palettes) ──────────────────
        ColumnLayout {
            visible: root.paletteList.length > 0
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: I18n.t("style_section_palettes")
                font.family: Theme.fontDisplay
                font.pixelSize: Theme.fsLabel
                font.bold: true
                color: Theme.accent
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 4
                rowSpacing: 8
                columnSpacing: 8

                Repeater {
                    model: root.paletteList

                    delegate: ColorTile {
                        required property var modelData
                        tileLabel: modelData.name || modelData.id
                        tileDesc: {
                            var m = modelData.modes;
                            if (m && m.length === 1) {
                                return m[0] === "dark"
                                    ? (I18n.lang === "es" ? "Solo oscuro" : "Dark only")
                                    : (I18n.lang === "es" ? "Solo claro" : "Light only");
                            }
                            return I18n.lang === "es" ? "Oscuro y claro" : "Dark & light";
                        }
                        isSelected: root.usingFixedPalette && Theme.activePreset === modelData.id
                        bgFill: modelData.surface_container || Theme.surfaceContainer
                        swatch1: modelData.primary || Theme.accent
                        swatch2: modelData.secondary || Theme.textSecondary
                        swatch3: modelData.tertiary || Theme.textMuted
                        onActivated: root.applyPalette(modelData.id)
                    }
                }
            }
        }
    }
}
