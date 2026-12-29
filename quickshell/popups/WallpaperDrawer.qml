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
    property string typeFilter: "live" // "live" | "static" | "wallhaven"
    property string whTab: "search"    // "search" | "downloaded"
    property string whQuery: ""
    property var whResults: []
    property bool whSearching: false
    property string whDownloadingId: ""
    property var selectedItem: null
    property string selectedPath: ""
    property string selectedMode: "auto"
    property string selectedScheme: "scheme-tonal-spot"

    readonly property var allWallpapers: WallpaperService.wallpapers
    readonly property var wallhavenDownloaded: {
        var list = root.allWallpapers || [];
        return list.filter(function(item) {
            if (!item) return false;
            var name = (item.name || "").toLowerCase();
            return name.startsWith("wallhaven_");
        });
    }
    readonly property var filteredWallpapers: {
        var list = root.allWallpapers || [];
        if (root.typeFilter === "wallhaven" && root.whTab === "downloaded") {
            return root.wallhavenDownloaded;
        }
        return list.filter(function(item) {
            if (!item) return false;
            var p = (item.path || "").toLowerCase();
            var isLive = item.type === "video" || p.endsWith(".mp4") || p.endsWith(".webm") || p.endsWith(".mkv") || p.endsWith(".gif");
            if (root.typeFilter === "live") return isLive;
            if (root.typeFilter === "static") return !isLive;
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
            Qt.lighter(c, 1.6),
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
                root.typeFilter = "wallhaven";
                root.whTab = "downloaded";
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
        var m = (ConfigService.themeMode === "dark" || ConfigService.themeMode === "light" || ConfigService.themeMode === "auto")
            ? ConfigService.themeMode
            : (item.suggestedMode || root.selectedMode);
        var s = item.suggestedScheme || root.selectedScheme;
        WallpaperService.applyWallpaper(item.path, m, s);
        root.close();
    }

    function selectCurrentWallpaper(): void {
        var list = root.filteredWallpapers || [];
        if (list.length === 0) return;
        var cur = Theme.wallpaperPath || "";
        var idx = 0;
        for (var i = 0; i < list.length; i++) {
            if (list[i] && list[i].path === cur) { idx = i; break; }
        }
        root.selectWallpaper(list[idx]);
        Qt.callLater(function() { carouselList.positionViewAtIndex(idx, ListView.Center); });
    }

    function moveSelection(delta: int): void {
        var list = root.filteredWallpapers || [];
        if (list.length === 0) return;
        var cur = -1;
        for (var i = 0; i < list.length; i++) {
            if (list[i] && list[i].path === root.selectedPath) { cur = i; break; }
        }
        var next = (cur < 0) ? 0 : Math.max(0, Math.min(list.length - 1, cur + delta));
        root.selectWallpaper(list[next]);
        carouselList.positionViewAtIndex(next, ListView.Contain);
    }

    onIsOpenChanged: {
        if (root.isOpen) {
            root.selectCurrentWallpaper();
        } else {
            root.selectedItem = null;
            root.selectedPath = "";
            root.typeFilter = "live";
            root.whTab = "search";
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
        enabled: root.isOpen && !whInput.activeFocus
        sequence: "Left"
        onActivated: root.moveSelection(-1)
    }

    Shortcut {
        enabled: root.isOpen && !whInput.activeFocus
        sequence: "Right"
        onActivated: root.moveSelection(1)
    }

    Shortcut {
        enabled: root.isOpen && !whInput.activeFocus
        sequence: "Return"
        onActivated: root.applySelected()
    }

    Shortcut {
        enabled: root.isOpen && !whInput.activeFocus
        sequence: "Enter"
        onActivated: root.applySelected()
    }

    property bool transitionActive: false
    property string transitionImage: ""

    function triggerTransition(prevImg: string): void {
        transitionAnim.stop();
        root.transitionImage = prevImg ? ("file://" + prevImg) : "";
        root.transitionActive = true;
        transitionAnim.restart();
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

        function transition(prevImg: string): bool {
            root.triggerTransition(prevImg);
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

    // ── Wallpaper Change Crossfade Overlay (WlrLayer.Background, below DesktopClock/Waves) ──
    property real _transitionOpacity: 1.0
    property real _transitionScale: 1.0

    SequentialAnimation {
        id: transitionAnim
        PropertyAction { target: root; property: "_transitionOpacity"; value: 1.0 }
        PropertyAction { target: root; property: "_transitionScale"; value: 1.0 }
        PauseAnimation { duration: Theme.animFast }
        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "_transitionOpacity"
                from: 1.0
                to: 0.0
                duration: Theme.animDurationSlow
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: root
                property: "_transitionScale"
                from: 1.0
                to: 1.035
                duration: Theme.animDurationSlow
                easing.type: Easing.OutCubic
            }
        }
        ScriptAction {
            script: {
                root.transitionActive = false;
                root.transitionImage = "";
            }
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            required property var modelData
            screen: modelData
            visible: root.transitionActive
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "twili:wallpaper-transition"
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region {}
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            Rectangle {
                anchors.fill: parent
                color: Theme.background
                opacity: root._transitionOpacity
                scale: root._transitionScale
                transformOrigin: Item.Center

                Image {
                    anchors.fill: parent
                    source: root.transitionImage
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: false
                    cache: false
                    visible: root.transitionImage !== ""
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
                    GradientStop { position: 0.5; color: Theme.cardBorder }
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
                                text: I18n.lang === "es" ? "Fondos" : "Wallpapers"
                                color: Theme.textPrimary
                                font.family: Theme.fontDisplay
                                font.pixelSize: Theme.fsTitle
                                font.bold: true
                            }
                        }

                        Rectangle {
                            height: 22
                            radius: height / 2
                            color: Theme.cardBackground
                            border.width: 0
                            border.color: Theme.islandSurfaceBorder
                            Layout.preferredWidth: countText.implicitWidth + 16

                            Text {
                                id: countText
                                anchors.centerIn: parent
                                text: root.filteredWallpapers.length + (I18n.lang === "es" ? " fondos" : " wallpapers")
                                color: Theme.textSecondary
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.fsCaption
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        // Close Button
                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            radius: height / 2
                            color: closeHover.hovered ? Theme.itemHover : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                color: Theme.textSecondary
                                font.pixelSize: Theme.fsLabel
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
                        readonly property var activeList: (root.typeFilter === "wallhaven" && root.whTab === "search") ? whList : carouselList
                        Layout.fillWidth: true
                        Layout.preferredHeight: 290
                        clip: true

                        // Wallhaven Mode (Search + Downloaded toggle)
                        ColumnLayout {
                            visible: root.typeFilter === "wallhaven"
                            anchors.fill: parent
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Repeater {
                                    model: [
                                        { id: "search",     label: I18n.lang === "es" ? "Buscar" : "Search" },
                                        { id: "downloaded", label: (I18n.lang === "es" ? "Descargados (" : "Downloaded (") + root.wallhavenDownloaded.length + ")" }
                                    ]
                                    delegate: Rectangle {
                                        id: whSubBtn
                                        required property var modelData
                                        readonly property bool sel: root.whTab === modelData.id
                                        Layout.preferredHeight: 34
                                        Layout.preferredWidth: whSubLbl.implicitWidth + 20
                                        radius: Theme.radiusM
                                        color: sel ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.22) : Theme.cardBackground
                                        border.width: 1
                                        border.color: sel ? Theme.primary : Theme.islandSurfaceBorder
                                        Text {
                                            id: whSubLbl
                                            anchors.centerIn: parent
                                            text: whSubBtn.modelData.label
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: Theme.fsLabel
                                            font.bold: whSubBtn.sel
                                            color: whSubBtn.sel ? Theme.primary : Theme.textSecondary
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.whTab = whSubBtn.modelData.id
                                        }
                                    }
                                }

                                Rectangle {
                                    visible: root.whTab === "search"
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 34
                                    radius: Theme.radiusM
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
                                        font.pixelSize: Theme.fsLabel
                                        color: Theme.textPrimary
                                        Accessible.role: Accessible.EditableText
                                        Accessible.name: I18n.lang === "es" ? "Buscar fondos" : "Search wallpapers"
                                        clip: true
                                        onAccepted: root.searchWallhaven(text)

                                        Text {
                                            anchors.fill: parent
                                            verticalAlignment: Text.AlignVCenter
                                            visible: !whInput.text && !whInput.activeFocus
                                            text: I18n.lang === "es"
                                                ? "Buscar en Wallhaven (ej. cyberpunk, minimal, anime)..."
                                                : "Search Wallhaven (e.g. cyberpunk, minimal, anime)..."
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: Theme.fsLabel
                                            color: Theme.textSecondary
                                        }
                                    }
                                }

                                Rectangle {
                                    visible: root.whTab === "search"
                                    Layout.preferredWidth: 96
                                    Layout.preferredHeight: 34
                                    radius: Theme.radiusM
                                    color: Theme.accent

                                    Text {
                                        anchors.centerIn: parent
                                        text: root.whSearching
                                            ? (I18n.lang === "es" ? "Buscando…" : "Searching…")
                                            : (I18n.lang === "es" ? "Buscar" : "Search")
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: Theme.fsLabel
                                        font.bold: true
                                        color: Theme.textOnPrimary
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.searchWallhaven(whInput.text)
                                    }
                                }

                                Item {
                                    visible: root.whTab !== "search"
                                    Layout.fillWidth: true
                                }
                            }

                            RowLayout {
                                visible: root.whTab === "search"
                                Layout.fillWidth: true
                                spacing: 6

                                Repeater {
                                    model: ["anime", "cyberpunk", "minimal", "landscape", "dark", "frieren"]
                                    delegate: Rectangle {
                                        id: tagChip
                                        required property string modelData
                                        Layout.preferredHeight: 24
                                        Layout.preferredWidth: tagTxt.implicitWidth + 16
                                        radius: Theme.radiusS
                                        color: tagArea.containsMouse ? Theme.itemHover : Theme.surfaceLow
                                        border.width: 0
                                        border.color: Theme.islandSurfaceBorder
                                        Text {
                                            id: tagTxt
                                            anchors.centerIn: parent
                                            text: "#" + tagChip.modelData
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: Theme.fsCaption
                                            color: Theme.textSecondary
                                        }
                                        MouseArea {
                                            id: tagArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                whInput.text = tagChip.modelData;
                                                root.searchWallhaven(tagChip.modelData);
                                            }
                                        }
                                    }
                                }

                                Item { Layout.fillWidth: true }
                            }

                            ListView {
                                id: whList
                                visible: root.whTab === "search"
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
                                        duration: Theme.animNormal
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
                                    radius: Theme.radiusM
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
                                                font.pixelSize: Theme.fsCaption
                                                color: Theme.textSecondary
                                                Layout.fillWidth: true
                                            }
                                            Text {
                                                text: root.whDownloadingId === whCard.modelData.id ? "Descargando..." : "Descargar"
                                                font.family: Theme.fontDisplay
                                                font.pixelSize: Theme.fsCaption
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
                            visible: root.typeFilter !== "wallhaven" || root.whTab === "downloaded"
                            anchors.fill: parent
                            anchors.topMargin: (root.typeFilter === "wallhaven" && root.whTab === "downloaded") ? 44 : 0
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
                                    duration: Theme.animNormal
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
                                Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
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
                                Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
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

                        // 1. Type Filter Pills (Live Wallpapers, Static Wallpapers, Wallhaven)
                        RowLayout {
                            spacing: 6

                            Repeater {
                                model: [
                                    { id: "live",      icon: "󰕧", label: I18n.lang === "es" ? "Animados" : "Animated" },
                                    { id: "static",    icon: "󰋩", label: I18n.lang === "es" ? "Fijos"    : "Static"   },
                                    { id: "wallhaven", icon: "󰖟", label: "Wallhaven"                                  }
                                ]

                                delegate: Rectangle {
                                    id: filterBtn
                                    required property var modelData
                                    Layout.preferredHeight: 36
                                    Layout.preferredWidth: filterRow.implicitWidth + 20
                                    radius: Theme.radiusM
                                    readonly property bool isSelected: root.typeFilter === modelData.id

                                    color: isSelected
                                        ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.22)
                                        : (filterHover.hovered ? Theme.itemHover : Theme.cardBackground)
                                    border.width: 1
                                    border.color: isSelected ? Theme.primary : Theme.islandSurfaceBorder

                                    Behavior on color { ColorAnimation { duration: Theme.animFast } }
                                    Behavior on border.color { ColorAnimation { duration: Theme.animFast } }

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
                                            font.pixelSize: Theme.fsLabel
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
                            radius: Theme.radiusM
                            color: Theme.cardBackground
                            border.width: 0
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
                                    font.pixelSize: Theme.fsCaption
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
                                            radius: height / 2
                                            color: swatchCircle.modelData
                                            border.width: 0
                                            border.color: Theme.cardBorder
                                        }
                                    }
                                }

                                Text {
                                    text: root.activePaletteLabel
                                    font.family: Theme.fontMono
                                    font.pixelSize: Theme.fsCaption
                                    color: Theme.textMuted
                                }
                            }
                        }

                        // 3. Use in SDDM Button
                        Rectangle {
                            visible: root.typeFilter !== "wallhaven" || root.whTab === "downloaded"
                            Layout.preferredHeight: 36
                            Layout.preferredWidth: sddmBtnTxt.implicitWidth + 20
                            radius: Theme.radiusM
                            color: sddmBtnHover.hovered ? Theme.surfaceHigh : Theme.cardBackground
                            border.width: 0
                            border.color: Theme.islandSurfaceBorder

                            Text {
                                id: sddmBtnTxt
                                anchors.centerIn: parent
                                text: I18n.lang === "es" ? "Usar en inicio" : "Use on login"
                                color: Theme.textPrimary
                                font.family: Theme.fontDisplay
                                font.pixelSize: Theme.fsCaption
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
                            radius: Theme.radiusM
                            color: applyHover.hovered ? Qt.lighter(Theme.primary, 1.1) : Theme.primary

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    text: "✔"
                                    font.pixelSize: Theme.fsCaption
                                    color: Theme.textOnPrimary
                                }

                                Text {
                                    text: I18n.lang === "es" ? "Aplicar" : "Apply"
                                    color: Theme.textOnPrimary
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: Theme.fsLabel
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
