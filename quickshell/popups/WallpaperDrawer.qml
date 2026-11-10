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
    readonly property int popupWidth: 940
    readonly property int popupHeight: 460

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

    // ── Active Selection & Filter State ──────────────────────
    property string typeFilter: "all" // "all" | "image" | "video" | "gif"
    property var selectedItem: null
    property string selectedPath: ""
    property string selectedMode: "auto"
    property string selectedScheme: "scheme-tonal-spot"

    readonly property var allWallpapers: WallpaperService.wallpapers
    readonly property var filteredWallpapers: {
        var list = root.allWallpapers || [];
        if (root.typeFilter === "all") return list;
        return list.filter(function(item) {
            if (!item) return false;
            var p = (item.path || "").toLowerCase();
            if (root.typeFilter === "gif") return p.endsWith(".gif");
            if (root.typeFilter === "video") return item.type === "video" || p.endsWith(".mp4") || p.endsWith(".webm") || p.endsWith(".mkv");
            if (root.typeFilter === "image") return (item.type === "image" || p.endsWith(".png") || p.endsWith(".jpg") || p.endsWith(".jpeg") || p.endsWith(".webp")) && !p.endsWith(".gif");
            return true;
        });
    }

    // ── Matugen Color Palette Extraction ─────────────────────
    readonly property color activePaletteSeed: {
        if (root.selectedItem && root.selectedItem.dominantColor) {
            return root.selectedItem.dominantColor;
        }
        var list = root.filteredWallpapers;
        if (list && list.length > 0 && list[0] && list[0].dominantColor) {
            return list[0].dominantColor;
        }
        return Theme.primary;
    }

    readonly property var activePaletteColors: {
        var c = root.activePaletteSeed;
        return [
            c,
            Qt.lighter(c, 1.35),
            Qt.tint(c, Qt.rgba(1, 1, 1, 0.4)),
            Qt.darker(c, 1.3),
            Qt.darker(c, 2.2)
        ];
    }

    readonly property string activePaletteLabel: {
        var item = root.selectedItem;
        if (!item) {
            var list = root.filteredWallpapers;
            if (list && list.length > 0) item = list[0];
        }
        if (!item) return "auto";
        var scheme = (item.suggestedScheme || "tonal-spot").replace("scheme-", "");
        var mode = item.suggestedMode || "dark";
        return scheme + " • " + mode;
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
            root.typeFilter = "all";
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
                    bottomMargin: root.fh + 14
                    leftMargin: root.fw + 16
                    rightMargin: root.fw + 16
                }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 12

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

                    // ── Oblique 13° Carousel Area (Edge Auto-Scroll + Wheel) ──
                    Item {
                        id: carouselViewport
                        Layout.fillWidth: true
                        Layout.preferredHeight: 290
                        clip: true

                        ListView {
                            id: carouselList
                            anchors.fill: parent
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
                                enabled: !leftEdgeHover.hovered && !rightEdgeHover.hovered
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

                        // Left Edge Auto-Scroll Hover Zone
                        Item {
                            id: leftEdgeZone
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: 70
                            z: 20

                            HoverHandler {
                                id: leftEdgeHover
                            }

                            Timer {
                                id: leftEdgeTimer
                                interval: 16
                                repeat: true
                                running: leftEdgeHover.hovered && carouselList.contentX > 0
                                onTriggered: {
                                    carouselList.contentX = Math.max(0, carouselList.contentX - 10);
                                }
                            }
                        }

                        // Right Edge Auto-Scroll Hover Zone
                        Item {
                            id: rightEdgeZone
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: 70
                            z: 20

                            HoverHandler {
                                id: rightEdgeHover
                            }

                            Timer {
                                id: rightEdgeTimer
                                interval: 16
                                repeat: true
                                running: rightEdgeHover.hovered && carouselList.contentX < (carouselList.contentWidth - carouselList.width)
                                onTriggered: {
                                    carouselList.contentX = Math.min(carouselList.contentWidth - carouselList.width, carouselList.contentX + 10);
                                }
                            }
                        }
                    }

                    // ── Bottom Controls: Type Filter Tabs + Matugen Palette Preview + Apply ──
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        // 1. Type Filter Pills (Todos, Fotos, Videos, GIFs)
                        RowLayout {
                            spacing: 6

                            Repeater {
                                model: [
                                    { id: "all",   icon: "󰄲", label: "Todos"  },
                                    { id: "image", icon: "󰋩", label: "Fotos"  },
                                    { id: "video", icon: "󰕧", label: "Videos" },
                                    { id: "gif",   icon: "󰵸", label: "GIFs"   }
                                ]

                                delegate: Rectangle {
                                    id: filterBtn
                                    required property var modelData
                                    Layout.preferredHeight: 36
                                    Layout.preferredWidth: filterRow.implicitWidth + 20
                                    radius: 8
                                    readonly property bool isSelected: root.typeFilter === modelData.id

                                    color: isSelected
                                        ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.22)
                                        : (filterHover.hovered ? Qt.rgba(1.0, 1.0, 1.0, 0.08) : Qt.rgba(1.0, 1.0, 1.0, 0.04))
                                    border.width: 1
                                    border.color: isSelected ? Theme.primary : Theme.islandSurfaceBorder

                                    Behavior on color { ColorAnimation { duration: 140 } }
                                    Behavior on border.color { ColorAnimation { duration: 140 } }

                                    RowLayout {
                                        id: filterRow
                                        anchors.centerIn: parent
                                        spacing: 6

                                        Text {
                                            text: filterBtn.modelData.icon
                                            font.family: Theme.iconFont
                                            font.pixelSize: 13
                                            color: filterBtn.isSelected ? Theme.primary : Theme.textSecondary
                                        }

                                        Text {
                                            text: filterBtn.modelData.label
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 12
                                            font.bold: filterBtn.isSelected
                                            color: filterBtn.isSelected ? Theme.primary : Theme.textSecondary
                                        }
                                    }

                                    HoverHandler {
                                        id: filterHover
                                    }

                                    TapHandler {
                                        onTapped: {
                                            root.typeFilter = filterBtn.modelData.id;
                                            carouselList.contentX = 0;
                                        }
                                    }
                                }
                            }
                        }

                        // Spacer
                        Item {
                            Layout.fillWidth: true
                        }

                        // 2. Matugen Color Palette Swatch Strip
                        Rectangle {
                            Layout.preferredHeight: 36
                            Layout.preferredWidth: paletteContent.implicitWidth + 20
                            radius: 8
                            color: Qt.rgba(1.0, 1.0, 1.0, 0.04)
                            border.width: 1
                            border.color: Theme.islandSurfaceBorder

                            RowLayout {
                                id: paletteContent
                                anchors.centerIn: parent
                                spacing: 8

                                Text {
                                    text: "󰏘"
                                    font.family: Theme.iconFont
                                    font.pixelSize: 13
                                    color: root.activePaletteSeed
                                }

                                Text {
                                    text: "Matugen:"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.textSecondary
                                }

                                Row {
                                    spacing: 4
                                    Repeater {
                                        model: root.activePaletteColors

                                        delegate: Rectangle {
                                            id: swatchCircle
                                            required property color modelData
                                            width: 14
                                            height: 14
                                            radius: 7
                                            color: swatchCircle.modelData
                                            border.width: 1
                                            border.color: Qt.rgba(1.0, 1.0, 1.0, 0.25)
                                        }
                                    }
                                }

                                Text {
                                    text: root.activePaletteLabel
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    color: Theme.textMuted
                                }
                            }
                        }

                        // 3. Primary Apply Button
                        Rectangle {
                            Layout.preferredHeight: 36
                            Layout.preferredWidth: 115
                            radius: 8
                            color: applyHover.hovered ? Qt.lighter(Theme.primary, 1.1) : Theme.primary

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    text: "✔"
                                    font.pixelSize: 11
                                    color: Theme.textOnPrimary
                                }

                                Text {
                                    text: "Aplicar"
                                    color: Theme.textOnPrimary
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 12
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
