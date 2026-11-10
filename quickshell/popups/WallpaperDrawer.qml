pragma ComponentBehavior: Bound
// qmllint disable uncreatable-type
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import ".."
import "../components"
import "../services"
import "wallpaper"

// ============================================================
// Twili Shell - WallpaperDrawer (Brain_Shell Slanted Bottom Drawer)
// Seamlessly melts into the bottom screen border with PopupShape,
// 6-visible-item scrolling viewport, clean search, and instant apply.
// ============================================================

PanelWindow {
    id: root

    readonly property int fw: Theme.cornerRadius
    readonly property int fh: Theme.cornerRadius
    readonly property int popupWidth: 920
    readonly property int popupHeight: 440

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
    visible: root.isOpen || slide.windowVisible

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

    Shortcut {
        enabled: root.isOpen
        sequence: "Left"
        onActivated: {
            carouselList.contentX = Math.max(0, carouselList.contentX - 260);
        }
    }

    Shortcut {
        enabled: root.isOpen
        sequence: "Right"
        onActivated: {
            carouselList.contentX = Math.min(carouselList.contentWidth - carouselList.width, carouselList.contentX + 260);
        }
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

    // ── Sliding Layout (Brain_Shell Universal PopupSlide) ────
    PopupSlide {
        id: slide
        anchors.fill: parent
        edge: "bottom"
        open: root.isOpen
        onCloseRequested: root.close()

        Item {
            id: sizer
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            width: Math.min(parent.width - 48, root.popupWidth)
            height: root.popupHeight

            // Block clicks on the panel from falling through to backdrop
            MouseArea {
                anchors.fill: parent
                onClicked: {}
            }

            // ── Organic Melting Canvas (Melt into Screen Perimeter) ──
            PopupShape {
                id: bg
                anchors.fill: parent
                attachedEdge: "bottom"
                color: Qt.rgba(Theme.cardBackground.r, Theme.cardBackground.g, Theme.cardBackground.b, 0.94)
                borderColor: Theme.islandSurfaceBorder
                borderWidth: Theme.borderStroke
                radius: Theme.cornerRadius
                flareWidth: root.fw
                flareHeight: root.fh
            }

            Item {
                anchors {
                    fill: parent
                    topMargin: 16
                    bottomMargin: 14
                    leftMargin: root.fw + 16
                    rightMargin: root.fw + 16
                }

                ColumnLayout {
                    anchors.fill: parent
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

                        // Carousel Navigation Buttons (◀ / ▶)
                        RowLayout {
                            spacing: 6

                            Rectangle {
                                Layout.preferredWidth: 26
                                Layout.preferredHeight: 26
                                radius: 13
                                color: prevHover.hovered ? Qt.rgba(1.0, 1.0, 1.0, 0.14) : Qt.rgba(1.0, 1.0, 1.0, 0.05)
                                border.width: 1
                                border.color: Theme.islandSurfaceBorder

                                Text {
                                    anchors.centerIn: parent
                                    text: "◀"
                                    font.pixelSize: 10
                                    color: Theme.textPrimary
                                }

                                HoverHandler { id: prevHover }
                                TapHandler {
                                    onTapped: {
                                        carouselList.contentX = Math.max(0, carouselList.contentX - 260);
                                    }
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 26
                                Layout.preferredHeight: 26
                                radius: 13
                                color: nextHover.hovered ? Qt.rgba(1.0, 1.0, 1.0, 0.14) : Qt.rgba(1.0, 1.0, 1.0, 0.05)
                                border.width: 1
                                border.color: Theme.islandSurfaceBorder

                                Text {
                                    anchors.centerIn: parent
                                    text: "▶"
                                    font.pixelSize: 10
                                    color: Theme.textPrimary
                                }

                                HoverHandler { id: nextHover }
                                TapHandler {
                                    onTapped: {
                                        carouselList.contentX = Math.min(carouselList.contentWidth - carouselList.width, carouselList.contentX + 260);
                                    }
                                }
                            }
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

                    // ── Oblique 13° Carousel Area (6 visible at a time) ──
                    ListView {
                        id: carouselList
                        Layout.fillWidth: true
                        Layout.preferredHeight: 290
                        orientation: ListView.Horizontal
                        spacing: 14
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        flickableDirection: Flickable.HorizontalFlick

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

                        Behavior on contentX {
                            NumberAnimation {
                                duration: 220
                                easing.type: Easing.OutCubic
                            }
                        }

                        WheelHandler {
                            target: carouselList
                            onWheel: (event) => {
                                var delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                                carouselList.contentX = Math.max(0, Math.min(carouselList.contentWidth - carouselList.width, carouselList.contentX - delta * 2));
                            }
                        }
                    }

                    // ── Bottom Control Bar (Clean Search + Primary Apply) ────
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 14

                        // Search Input Box
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 40
                            radius: 10
                            color: Qt.rgba(1.0, 1.0, 1.0, 0.05)
                            border.width: 1
                            border.color: searchInput.activeFocus ? Theme.primary : Theme.islandSurfaceBorder

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 10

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
                                    font.pixelSize: 13
                                    clip: true

                                    onTextChanged: {
                                        root.searchQuery = text;
                                    }

                                    Text {
                                        anchors.fill: parent
                                        text: "Buscar fondo..."
                                        color: Theme.textMuted
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 13
                                        visible: searchInput.text.length === 0
                                    }
                                }
                            }
                        }

                        // Primary Apply Button
                        Rectangle {
                            Layout.preferredHeight: 40
                            Layout.preferredWidth: 120
                            radius: 10
                            color: applyHover.hovered ? Qt.lighter(Theme.primary, 1.1) : Theme.primary

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    text: "✔"
                                    font.pixelSize: 12
                                    color: Theme.textOnPrimary
                                }

                                Text {
                                    text: "Aplicar"
                                    color: Theme.textOnPrimary
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 13
                                    font.bold: true
                                }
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
    }
}
