pragma ComponentBehavior: Bound
// qmllint disable uncreatable-type
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../services"
import "wallpaper"

// ============================================================
// Twili Shell - WallpaperDrawer (Brain_Shell Slanted Bottom Drawer)
// Displays an oblique 13° accordion carousel with zero-FBO rendering,
// real-time search, Material You scheme selector, and instant apply.
// ============================================================

PanelWindow {
    id: root

    WlrLayershell.namespace: "twili:wallpaper-drawer"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: root.isOpen || popupCard.opacity > 0.01

    property bool isOpen: WallpaperService.isOpen

    function open(): void {
        WallpaperService.open();
        searchInput.forceActiveFocus();
    }

    function close(): void {
        WallpaperService.close();
    }

    function toggle(): void {
        if (root.isOpen) {
            root.close();
        } else {
            root.open();
        }
    }

    // ── Active Selection State ───────────────────────────────
    property string searchQuery: ""
    property var selectedItem: null
    property string selectedPath: ""
    property string selectedMode: "auto"
    property string selectedScheme: "scheme-tonal-spot"

    readonly property var allWallpapers: WallpaperService.wallpapers
    readonly property var filteredWallpapers: {
        var list = root.allWallpapers || [];
        var q = root.searchQuery.trim().toLowerCase();
        if (q === "") return list;
        return list.filter(function(item) {
            return item && item.name && item.name.toLowerCase().indexOf(q) !== -1;
        });
    }

    function selectWallpaper(item: var): void {
        if (!item) return;
        root.selectedItem = item;
        root.selectedPath = item.path || "";
        if (root.selectedMode === "auto" && item.suggestedMode) {
            // Keep auto but use suggestion
        }
        if (item.suggestedScheme) {
            root.selectedScheme = item.suggestedScheme;
        }
    }

    function applySelected(): void {
        if (!root.selectedPath || root.selectedPath === "") return;
        WallpaperService.applyWallpaper(root.selectedPath, root.selectedMode, root.selectedScheme);
        root.close();
    }

    onIsOpenChanged: {
        if (!root.isOpen) {
            root.selectedItem = null;
            root.selectedPath = "";
            root.searchQuery = "";
        }
    }

    // ── Fullscreen Backdrop (Click outside to dismiss) ──────
    MouseArea {
        id: backdropArea
        anchors.fill: parent
        onClicked: root.close()
    }

    Shortcut {
        enabled: root.isOpen
        sequence: "Escape"
        onActivated: root.close()
    }

    // ── IPC Handler (Target: wallpapers) ─────────────────────
    IpcHandler {
        target: "wallpapers"

        function toggle(): void {
            root.toggle();
        }

        function open(): void {
            root.open();
        }

        function close(): void {
            root.close();
        }

        function select(targetName: string): void {
            var list = root.allWallpapers || [];
            for (var i = 0; i < list.length; i++) {
                if (list[i].path === targetName || list[i].name.indexOf(targetName) !== -1) {
                    root.selectWallpaper(list[i]);
                    break;
                }
            }
        }
    }

    // ── Sliding Drawer Chassis (Anchored to Bottom Edge) ─────
    Rectangle {
        id: popupCard
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.isOpen ? 16 : -480

        width: Math.min(parent.width - 48, 1140)
        height: 440
        radius: 16
        color: Theme.cardBackground
        border.width: 1
        border.color: Theme.cardBorder

        opacity: root.isOpen ? 1.0 : 0.0

        Behavior on anchors.bottomMargin {
            NumberAnimation {
                duration: 240
                easing.type: Easing.OutCubic
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: 240
                easing.type: Easing.OutCubic
            }
        }

        // Prevent clicks on drawer card from propagating to backdrop
        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 14

            // ── Top Header Strip ─────────────────────────────
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Text {
                    text: "WALLPAPERS"
                    color: Theme.textPrimary
                    font.family: Theme.fontDisplay
                    font.pixelSize: 14
                    font.bold: true
                }

                Text {
                    text: "(" + root.filteredWallpapers.length + " fondos)"
                    color: Theme.textSecondary
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                }

                Item {
                    Layout.fillWidth: true
                }

                // Close Button
                Rectangle {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    radius: 14
                    color: closeHover.hovered ? Qt.rgba(1.0, 1.0, 1.0, 0.12) : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        color: Theme.textSecondary
                        font.pixelSize: 12
                    }

                    HoverHandler {
                        id: closeHover
                    }

                    TapHandler {
                        onTapped: root.close()
                    }
                }
            }

            // ── Oblique 13° Carousel Area ────────────────────
            ListView {
                id: carouselList
                Layout.fillWidth: true
                Layout.preferredHeight: 290
                orientation: ListView.Horizontal
                spacing: 16
                clip: true

                model: root.filteredWallpapers

                delegate: SliceItem {
                    isSelected: root.selectedPath === (modelData ? modelData.path : "")

                    onClicked: {
                        root.selectWallpaper(modelData);
                    }

                    onDoubleClicked: {
                        root.selectWallpaper(modelData);
                        root.applySelected();
                    }
                }
            }

            // ── Bottom Control Bar ───────────────────────────
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                // Search Input Box
                Rectangle {
                    Layout.preferredWidth: 260
                    Layout.preferredHeight: 36
                    radius: 8
                    color: Theme.surfaceContainer
                    border.width: 1
                    border.color: searchInput.activeFocus ? Theme.primary : Theme.islandSurfaceBorder

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Text {
                            text: "🔍"
                            font.pixelSize: 12
                            color: Theme.textSecondary
                        }

                        TextInput {
                            id: searchInput
                            Layout.fillWidth: true
                            text: root.searchQuery
                            color: Theme.textPrimary
                            font.family: Theme.fontDisplay
                            font.pixelSize: 12
                            clip: true

                            onTextChanged: {
                                root.searchQuery = text;
                            }

                            Text {
                                anchors.fill: parent
                                text: "Search wallpapers..."
                                color: Theme.textMuted
                                font.family: Theme.fontDisplay
                                font.pixelSize: 12
                                visible: searchInput.text.length === 0
                            }
                        }
                    }
                }

                // Scheme Chips
                RowLayout {
                    spacing: 6

                    Repeater {
                        model: ["tonal-spot", "content", "neutral", "fidelity"]

                        delegate: Rectangle {
                            id: schemeChip
                            required property string modelData
                            Layout.preferredHeight: 32
                            Layout.preferredWidth: schemeLabel.implicitWidth + 18
                            radius: 16
                            color: (root.selectedScheme === ("scheme-" + schemeChip.modelData))
                                ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.24)
                                : Qt.rgba(1.0, 1.0, 1.0, 0.05)
                            border.width: 1
                            border.color: (root.selectedScheme === ("scheme-" + schemeChip.modelData))
                                ? Theme.primary
                                : Theme.islandSurfaceBorder

                            Text {
                                id: schemeLabel
                                anchors.centerIn: parent
                                text: schemeChip.modelData
                                color: (root.selectedScheme === ("scheme-" + schemeChip.modelData)) ? Theme.primary : Theme.textSecondary
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                            }

                            TapHandler {
                                onTapped: {
                                    root.selectedScheme = "scheme-" + schemeChip.modelData;
                                }
                            }
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true
                }

                // Mode Selector (Auto / Dark / Light)
                RowLayout {
                    spacing: 4

                    Repeater {
                        model: ["auto", "dark", "light"]

                        delegate: Rectangle {
                            id: modeChip
                            required property string modelData
                            Layout.preferredHeight: 32
                            Layout.preferredWidth: modeLabel.implicitWidth + 16
                            radius: 8
                            color: root.selectedMode === modeChip.modelData
                                ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.24)
                                : Qt.rgba(1.0, 1.0, 1.0, 0.04)
                            border.width: 1
                            border.color: root.selectedMode === modeChip.modelData ? Theme.primary : "transparent"

                            Text {
                                id: modeLabel
                                anchors.centerIn: parent
                                text: modeChip.modelData.toUpperCase()
                                color: root.selectedMode === modeChip.modelData ? Theme.primary : Theme.textSecondary
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: root.selectedMode === modeChip.modelData
                            }

                            TapHandler {
                                onTapped: {
                                    root.selectedMode = modeChip.modelData;
                                }
                            }
                        }
                    }
                }

                // Apply Button
                Rectangle {
                    Layout.preferredHeight: 36
                    Layout.preferredWidth: 90
                    radius: 8
                    color: applyHover.hovered ? Qt.lighter(Theme.primary, 1.1) : Theme.primary

                    Text {
                        anchors.centerIn: parent
                        text: "Apply"
                        color: Theme.textOnPrimary
                        font.family: Theme.fontDisplay
                        font.pixelSize: 12
                        font.bold: true
                    }

                    HoverHandler {
                        id: applyHover
                    }

                    TapHandler {
                        onTapped: root.applySelected()
                    }
                }
            }
        }
    }
}
