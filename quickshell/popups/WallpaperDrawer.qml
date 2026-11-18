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
    readonly property int popupWidth: 1080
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

    function open() {
        WallpaperService.open();
    }

    function close() {
        WallpaperService.close();
    }

    function toggle() {
        if (root.isOpen) {
            root.close();
        } else {
            root.open();
        }
    }

    // ── Active Selection & Filter State ──────────────────────
    property string typeFilter: "all" // "all" | "image" | "video" | "gif" | "wallhaven"
    property string whQuery: ""
    property var whResults: []
    property bool whSearching: false
    property string whDownloadingId: ""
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

    function selectWallpaper(item) {
        if (!item) return;
        root.selectedItem = item;
        root.selectedPath = item.path || "";
        if (item.suggestedMode) {
            root.selectedMode = item.suggestedMode;
        }
        if (item.suggestedScheme) {
            root.selectedScheme = item.suggestedScheme;
        }
    }

    function searchWallhaven(q) {
        var term = (q || "").trim();
        if (!term || root.whSearching) return;
        root.whSearching = true;
        whSearchProc.command = ["twili", "wallpaper", "search", "--query", term];
        whSearchProc.running = true;
    }

    Process {
        id: whSearchProc
        running: false
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    var parsed = JSON.parse(line.trim());
                    if (Array.isArray(parsed)) root.whResults = parsed;
                } catch (e) {}
            }
        }
        onExited: function() {
            root.whSearching = false;
        }
    }

    Process {
        id: whDownloadProc
        running: false
        onExited: function(code) {
            root.whDownloadingId = "";
            if (code === 0) {
                WallpaperService.refreshCatalog();
                root.typeFilter = "image";
            }
        }
    }

    function applySelected() {
        var item = root.selectedItem;
        if (!item) {
            var list = root.filteredWallpapers;
            if (list && list.length > 0) item = list[0];
        }
        if (!item || !item.path) return;
        var m = (ConfigService.themeMode === "dark" || ConfigService.themeMode === "light")
            ? ConfigService.themeMode
            : (item.suggestedMode || root.selectedMode);
        var s = item.suggestedScheme || root.selectedScheme;
        WallpaperService.applyWallpaper(item.path, m, s);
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

        function toggle(): bool {
            root.toggle();
            return true;
        }

        function open(): bool {
            root.open();
            return true;
        }

        function close(): bool {
            root.close();
            return true;
        }

        function select(targetName: string): bool {
            var list = root.allWallpapers || [];
            for (var i = 0; i < list.length; i++) {
                var p = list[i].path || "";
                var n = list[i].name || "";
                if (p === targetName || p.indexOf(targetName) !== -1 || n === targetName || targetName.indexOf(n) !== -1 || n.indexOf(targetName) !== -1) {
                    root.selectWallpaper(list[i]);
                    carouselList.positionViewAtIndex(i, ListView.Center);
                    return true;
                }
            }
            return false;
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
                color: Qt.rgba(Theme.cardBackground.r, Theme.cardBackground.g, Theme.cardBackground.b, 0.88)
                borderColor: Theme.islandSurfaceBorder
                borderWidth: Theme.borderStroke
                radius: Theme.cornerRadius
                flareWidth: root.fw
                flareHeight: root.fh
            }

            // ── Bisel especular superior (Crystal Edge) ──
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: root.fw
                anchors.rightMargin: root.fw
                height: 1
                z: 10
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.5; color: Qt.rgba(1.0, 1.0, 1.0, 0.25) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            Item {
                clip: true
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

                        RowLayout {
                            spacing: 8

                            Text {
                                text: "󰋩"
                                font.family: Theme.iconFont
                                font.pixelSize: 16
                                color: Theme.accent
                            }

                            Text {
                                text: "Wallpapers"
                                color: Theme.textPrimary
                                font.family: Theme.fontDisplay
                                font.pixelSize: 15
                                font.bold: true
                            }
                        }

                        Rectangle {
                            height: 22
                            radius: 11
                            color: Theme.cardBackground
                            border.width: 1
                            border.color: Theme.islandSurfaceBorder
                            Layout.preferredWidth: countText.implicitWidth + 16

                            Text {
                                id: countText
                                anchors.centerIn: parent
                                text: root.filteredWallpapers.length + " fondos"
                                color: Theme.textSecondary
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        // Close Button
                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            radius: 14
                            color: closeHover.hovered ? Theme.itemHover : "transparent"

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

                    // ── Oblique 13° Carousel Area OR Wallhaven Search ──
                    Item {
                        id: carouselViewport
                        readonly property var activeList: root.typeFilter === "wallhaven" ? whList : carouselList
                        Layout.fillWidth: true
                        Layout.preferredHeight: 290
                        clip: true

                        // Wallhaven Mode (On-demand API Search & 1-Click Download)
                        ColumnLayout {
                            visible: root.typeFilter === "wallhaven"
                            anchors.fill: parent
                            spacing: 10

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 34
                                    radius: 8
                                    color: Theme.surfaceLow
                                    border.color: whInput.activeFocus ? Theme.accent : Theme.cardBorder
                                    border.width: 1

                                    TextInput {
                                        id: whInput
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        verticalAlignment: TextInput.AlignVCenter
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 12
                                        color: Theme.textPrimary
                                        clip: true
                                        onAccepted: root.searchWallhaven(text)

                                        Text {
                                            anchors.fill: parent
                                            verticalAlignment: Text.AlignVCenter
                                            visible: !whInput.text && !whInput.activeFocus
                                            text: "Buscar en Wallhaven (ej. cyberpunk, minimal, anime)..."
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 12
                                            color: Theme.textSecondary
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.preferredWidth: 96
                                    Layout.preferredHeight: 34
                                    radius: 8
                                    color: Theme.accent

                                    Text {
                                        anchors.centerIn: parent
                                        text: root.whSearching ? "Buscando..." : "Buscar"
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: Theme.textOnPrimary
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.searchWallhaven(whInput.text)
                                    }
                                }
                            }

                            ListView {
                                id: whList
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                orientation: ListView.Horizontal
                                spacing: 12
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds
                                flickableDirection: Flickable.HorizontalFlick
                                model: root.whResults

                                Behavior on contentX {
                                    enabled: !leftHover.hovered && !rightHover.hovered
                                    NumberAnimation {
                                        duration: 220
                                        easing.type: Easing.OutCubic
                                    }
                                }

                                WheelHandler {
                                    target: whList
                                    onWheel: (event) => {
                                        var delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                                        whList.contentX = Math.max(0, Math.min(Math.max(0, whList.contentWidth - whList.width), whList.contentX - delta * 2));
                                    }
                                }

                                delegate: Rectangle {
                                    id: whCard
                                    required property var modelData
                                    required property int index
                                    width: 240
                                    height: 230
                                    radius: 10
                                    color: Theme.surfaceHigh
                                    border.color: whMouse.containsMouse ? Theme.accent : Theme.cardBorder
                                    border.width: 1
                                    clip: true

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 8
                                        spacing: 6

                                        Image {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            source: whCard.modelData.thumb_url || ""
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            sourceSize.width: 320
                                            sourceSize.height: 180
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            Text {
                                                text: whCard.modelData.resolution || ""
                                                font.family: Theme.fontMono
                                                font.pixelSize: 10
                                                color: Theme.textSecondary
                                                Layout.fillWidth: true
                                            }
                                            Text {
                                                text: root.whDownloadingId === whCard.modelData.id ? "Descargando..." : "Descargar"
                                                font.family: Theme.fontDisplay
                                                font.pixelSize: 10
                                                font.bold: true
                                                color: Theme.accent
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: whMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (root.whDownloadingId !== "") return;
                                            root.whDownloadingId = whCard.modelData.id;
                                            whDownloadProc.command = [
                                                "twili", "wallpaper", "download",
                                                "--url", whCard.modelData.full_url,
                                                "--id", whCard.modelData.id
                                            ];
                                            whDownloadProc.running = true;
                                        }
                                    }
                                }
                            }
                        }

                        ListView {
                            id: carouselList
                            visible: root.typeFilter !== "wallhaven"
                            anchors.fill: parent
                            orientation: ListView.Horizontal
                            spacing: 14
                            leftMargin: 68
                            rightMargin: 16
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            flickableDirection: Flickable.HorizontalFlick

                            model: root.filteredWallpapers

                            delegate: SliceItem {
                                id: sliceDelegate
                                isSelected: root.selectedPath !== "" && sliceDelegate.modelData && sliceDelegate.modelData.path === root.selectedPath

                                onClicked: {
                                    root.selectWallpaper(modelData);
                                }

                                onDoubleClicked: {
                                    root.selectWallpaper(modelData);
                                    root.applySelected();
                                }
                            }

                            Behavior on contentX {
                                enabled: !leftHover.hovered && !rightHover.hovered
                                NumberAnimation {
                                    duration: 220
                                    easing.type: Easing.OutCubic
                                }
                            }

                            WheelHandler {
                                target: carouselList
                                onWheel: (event) => {
                                    var delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                                    var minX = carouselList.originX;
                                    var maxX = Math.max(minX, carouselList.originX + carouselList.contentWidth - carouselList.width);
                                    carouselList.contentX = Math.max(minX, Math.min(maxX, carouselList.contentX - delta * 2));
                                }
                            }
                        }

                        // Left Edge Auto-Scroll Hover Zone (z: 99, 64px width, visual glow feedback)
                        Item {
                            id: leftEdgeZone
                            z: 99
                            width: 64
                            anchors {
                                left: parent.left
                                top: carouselViewport.top
                                bottom: carouselViewport.bottom
                            }

                            HoverHandler {
                                id: leftHover
                            }

                            Rectangle {
                                anchors.fill: parent
                                opacity: leftHover.hovered ? 0.35 : 0.0
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: Theme.accent }
                                    GradientStop { position: 1.0; color: "transparent" }
                                }
                                Behavior on opacity { NumberAnimation { duration: 150 } }
                            }

                            Timer {
                                id: leftScrollTimer
                                interval: 16
                                repeat: true
                                running: leftHover.hovered && carouselViewport.activeList.contentX > carouselViewport.activeList.originX
                                onTriggered: {
                                    var list = carouselViewport.activeList;
                                    list.contentX = Math.max(list.originX, list.contentX - 12);
                                }
                            }
                        }

                        // Right Edge Auto-Scroll Hover Zone (z: 99, 64px width, visual glow feedback)
                        Item {
                            id: rightEdgeZone
                            z: 99
                            width: 64
                            anchors {
                                right: parent.right
                                top: carouselViewport.top
                                bottom: carouselViewport.bottom
                            }

                            HoverHandler {
                                id: rightHover
                            }

                            Rectangle {
                                anchors.fill: parent
                                opacity: rightHover.hovered ? 0.35 : 0.0
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: "transparent" }
                                    GradientStop { position: 1.0; color: Theme.accent }
                                }
                                Behavior on opacity { NumberAnimation { duration: 150 } }
                            }

                            Timer {
                                id: rightScrollTimer
                                interval: 16
                                repeat: true
                                running: rightHover.hovered && carouselViewport.activeList.contentX < (carouselViewport.activeList.originX + carouselViewport.activeList.contentWidth - carouselViewport.activeList.width)
                                onTriggered: {
                                    var list = carouselViewport.activeList;
                                    var maxX = Math.max(list.originX, list.originX + list.contentWidth - list.width);
                                    list.contentX = Math.min(maxX, list.contentX + 12);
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
                                    { id: "all",       icon: "󰄲", label: "Todos"     },
                                    { id: "image",     icon: "󰋩", label: "Fotos"     },
                                    { id: "video",     icon: "󰕧", label: "Videos"    },
                                    { id: "gif",       icon: "󰵸", label: "GIFs"      },
                                    { id: "wallhaven", icon: "󰖟", label: "Wallhaven" }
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
                                        : (filterHover.hovered ? Theme.itemHover : Theme.cardBackground)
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
                                            carouselList.contentX = carouselList.originX;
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
                            color: Theme.cardBackground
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
                                            border.color: Theme.cardBorder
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

                        // 3. Use in SDDM Button
                        Rectangle {
                            visible: root.typeFilter !== "wallhaven"
                            Layout.preferredHeight: 36
                            Layout.preferredWidth: sddmBtnTxt.implicitWidth + 20
                            radius: 8
                            color: sddmBtnHover.hovered ? Theme.surfaceHigh : Theme.cardBackground
                            border.width: 1
                            border.color: Theme.islandSurfaceBorder

                            Text {
                                id: sddmBtnTxt
                                anchors.centerIn: parent
                                text: "Usar en SDDM"
                                color: Theme.textPrimary
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: true
                            }

                            HoverHandler { id: sddmBtnHover }
                            TapHandler {
                                onTapped: {
                                    var item = root.selectedItem || ((root.filteredWallpapers && root.filteredWallpapers.length > 0) ? root.filteredWallpapers[0] : null);
                                    if (item && item.path) ConfigService.setSddmWallpaper(item.path);
                                }
                            }
                        }

                        // 4. Primary Apply Button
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
