import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../components"
import ".."

// ============================================================
// Twili Shell - ClipboardPopup (Muesca Derecha)
// Lateral slide-out drawer for cliphist clipboard history.
// Features text snippets, image thumbnails, real-time search,
// quick delete and mass wipe.
// Seamlessly melts into the screen perimeter with concave flares.
// ============================================================

PanelWindow {
    id: root

    readonly property int fw: Theme.cornerRadius
    readonly property int fh: Theme.cornerRadius + 8
    readonly property int popupWidth: 380
    readonly property int popupHeight: 580

    property bool isOpen: Popups.clipboardOpen
    property bool windowVisible: false
    property var quickControlRef: null
    property string searchText: ""
    property string filterMode: "all" // "all" | "images"

    WlrLayershell.namespace: "twili:clipboard"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    Shortcut {
        enabled: root.isOpen
        sequence: "Escape"
        onActivated: root.close()
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: true

    readonly property bool isShellFullscreen: {
        if (Hyprland.focusedWorkspace?.hasFullscreen) return true;
        if (Hyprland.activeToplevel?.fullscreen) return true;
        if (Hyprland.activeToplevel?.lastIpcObject?.fullscreen > 0) return true;
        return false;
    }

    mask: Region {
        item: root.isOpen ? backdropArea : (root.isShellFullscreen ? null : cornerTrigger)
    }

    // ── Bottom-Right Corner Trigger Hotspot (2000ms Dwell Guard, Disabled in Fullscreen) ──
    Timer {
        id: hoverDwellTimer
        interval: 2000
        repeat: false
        onTriggered: {
            if (cornerHover.hovered && !root.isShellFullscreen) {
                root.open();
            }
        }
    }

    Item {
        id: cornerTrigger
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: 18
        height: 18

        HoverHandler {
            id: cornerHover
            enabled: !root.isShellFullscreen
            onHoveredChanged: {
                if (hovered) {
                    hoverDwellTimer.restart();
                } else {
                    hoverDwellTimer.stop();
                }
            }
        }
    }

    Timer {
        id: hoverCloseTimer
        interval: 650
        repeat: false
        onTriggered: {
            if (!sizerHover.hovered && !cornerHover.hovered) {
                root.close();
            }
        }
    }

    function toggle() {
        if (root.isOpen) root.close();
        else root.open();
    }

    function open() {
        if (root.quickControlRef) root.quickControlRef.isOpen = false;
        closeTimer.stop();
        hoverCloseTimer.stop();
        hoverDwellTimer.stop();
        Popups.clipboardOpen = true;
        root.windowVisible = true;
        root.isOpen = true;
        ClipboardService.refresh();
    }

    function close() {
        root.isOpen = false;
        Popups.clipboardOpen = false;
        hoverDwellTimer.stop();
        closeTimer.restart();
    }

    Connections {
        target: Popups
        function onClipboardOpenChanged() {
            if (Popups.clipboardOpen) {
                if (!root.isOpen) root.open();
            } else if (!Popups.clipboardOpen && root.isOpen) {
                root.close();
            }
        }
    }

    Timer {
        id: closeTimer
        interval: 220
        repeat: false
        onTriggered: {
            root.windowVisible = false;
            root.searchText = "";
        }
    }

    // ── Fullscreen Backdrop (Click outside to close) ─────────
    MouseArea {
        id: backdropArea
        anchors.fill: parent
        onClicked: root.close()
    }

    // ── IPC Handler ───────────────────────────────────────────
    IpcHandler {
        target: "clipboard"

        function toggle(): void {
            root.toggle();
        }

        function show(): void {
            root.open();
        }

        function hide(): void {
            root.close();
        }

        function wipe(): void {
            ClipboardService.wipe();
        }
    }

    // ── Sliding Drawer on Bottom-Right Corner (Brain_Shell Image Melting into Frame) ─────
    Item {
        id: sizer
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 0
        anchors.rightMargin: root.isOpen ? 0 : -width
        clip: true

        width: root.popupWidth
        height: root.popupHeight

        Behavior on anchors.rightMargin { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

        HoverHandler {
            id: sizerHover
            onHoveredChanged: {
                if (!hovered && root.isOpen) {
                    hoverCloseTimer.restart();
                } else {
                    hoverCloseTimer.stop();
                }
            }
        }

        // Block clicks from hitting backdropArea
        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        Keys.onEscapePressed: root.close()

        PopupShape {
            id: bg
            anchors.fill: parent
            attachedEdge: "bottom-right"
            color: Theme.islandSurface
            borderColor: Theme.islandSurfaceBorder
            borderWidth: Theme.borderStroke
            radius: Theme.cornerRadius
            flareWidth: root.fw
            flareHeight: root.fh
        }

        Item {
            id: contentArea
            anchors {
                fill: parent
                topMargin: root.fh + 10
                bottomMargin: 10
                leftMargin: root.fw + 10
                rightMargin: 12
            }

            ColumnLayout {
                anchors.fill: parent
                spacing: 10

                // ── Header Row ─────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "󰅍"
                        font.family: Theme.iconFont
                        font.pixelSize: 18
                        color: Theme.accent
                    }

                    Text {
                        text: "Portapapeles"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 15
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    // Count Badge
                    Rectangle {
                        visible: ClipboardService.items.length > 0
                        implicitWidth: countText.implicitWidth + 12
                        implicitHeight: 20
                        radius: 10
                        color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
                        border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.40)
                        border.width: 1

                        Text {
                            id: countText
                            anchors.centerIn: parent
                            text: ClipboardService.items.length.toString()
                            font.family: Theme.fontDisplay
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.accent
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Wipe All Button
                    Rectangle {
                        visible: ClipboardService.items.length > 0
                        implicitWidth: wipeRow.implicitWidth + 14
                        implicitHeight: 26
                        radius: 13
                        color: wipeMouse.containsMouse ? Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, 0.22) : Qt.rgba(1, 1, 1, 0.06)
                        border.color: wipeMouse.containsMouse ? Theme.error : Theme.islandSurfaceBorder
                        border.width: 1

                        Behavior on color { ColorAnimation { duration: 120 } }

                        RowLayout {
                            id: wipeRow
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                text: "󰆴"
                                font.family: Theme.iconFont
                                font.pixelSize: 12
                                color: wipeMouse.containsMouse ? Theme.error : Theme.textMuted
                            }

                            Text {
                                text: "Limpiar"
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: true
                                color: wipeMouse.containsMouse ? Theme.error : Theme.textSecondary
                            }
                        }

                        MouseArea {
                            id: wipeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ClipboardService.wipe()
                        }
                    }
                }

                // ── Search Bar ─────────────────────────────────
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    radius: 8
                    color: Qt.rgba(Theme.islandSurfaceBorder.r, Theme.islandSurfaceBorder.g, Theme.islandSurfaceBorder.b, 0.08)
                    border.color: searchInput.activeFocus ? Theme.accent : Theme.islandSurfaceBorder
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 8
                        spacing: 6

                        Text {
                            text: "󰍉"
                            font.family: Theme.iconFont
                            font.pixelSize: 14
                            color: searchInput.activeFocus ? Theme.accent : Theme.textMuted
                        }

                        TextInput {
                            id: searchInput
                            Layout.fillWidth: true
                            font.family: Theme.fontDisplay
                            font.pixelSize: 12
                            color: Theme.textPrimary
                            clip: true
                            selectByMouse: true
                            text: root.searchText
                            onTextChanged: root.searchText = text
                            Keys.onReturnPressed: {
                                if (clipList.count > 0 && clipList.model && clipList.model[0]) {
                                    ClipboardService.copyItem(clipList.model[0].raw);
                                    root.close();
                                }
                            }
                            Keys.onEnterPressed: {
                                if (clipList.count > 0 && clipList.model && clipList.model[0]) {
                                    ClipboardService.copyItem(clipList.model[0].raw);
                                    root.close();
                                }
                            }

                            Text {
                                anchors.fill: parent
                                text: "Buscar en el historial..."
                                font: parent.font
                                color: Theme.textMuted
                                visible: !parent.text && !parent.activeFocus
                            }
                        }

                        // Clear search button
                        Text {
                            visible: root.searchText.length > 0
                            text: "✕"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 11
                            color: clearSearchMouse.containsMouse ? Theme.textPrimary : Theme.textMuted

                            MouseArea {
                                id: clearSearchMouse
                                anchors.fill: parent
                                anchors.margins: -4
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.searchText = "";
                                    searchInput.text = "";
                                }
                            }
                        }
                    }
                }

                // ── Filter Tabs (Todos / Imágenes) ─────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: [
                            { key: "all", label: "Todos" },
                            { key: "images", label: "󰋩 Imágenes" }
                        ]

                        delegate: Rectangle {
                            id: filterTab
                            required property var modelData
                            required property int index
                            readonly property bool active: root.filterMode === filterTab.modelData.key
                            Layout.preferredWidth: filterLbl.implicitWidth + 18
                            Layout.preferredHeight: 24
                            radius: 12
                            color: active
                                   ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.20)
                                   : Theme.surfaceLow
                            border.color: active ? Theme.accent : Theme.cardBorder
                            border.width: 1

                            Text {
                                id: filterLbl
                                anchors.centerIn: parent
                                text: filterTab.modelData.label
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: filterTab.active
                                color: filterTab.active ? Theme.accent : Theme.textSecondary
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.filterMode = filterTab.modelData.key
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }
                }

                // ── Items List ─────────────────────────────────
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    ListView {
                        id: clipList
                        anchors.fill: parent
                        clip: true
                        spacing: 8
                        boundsBehavior: Flickable.StopAtBounds

                        model: {
                            var all = ClipboardService.items;
                            var onlyImages = root.filterMode === "images";
                            var q = (root.searchText || "").trim().toLowerCase();
                            if (!onlyImages && q === "") return all;
                            var res = [];
                            for (var i = 0; i < all.length; i++) {
                                var entry = all[i];
                                if (onlyImages && !entry.isImage) continue;
                                if (q !== "" && entry.text.toLowerCase().indexOf(q) === -1 && (!entry.imageBadge || entry.imageBadge.toLowerCase().indexOf(q) === -1)) {
                                    continue;
                                }
                                res.push(entry);
                            }
                            return res;
                        }

                        delegate: Rectangle {
                            id: card
                            required property var modelData
                            required property int index
                            width: clipList.width
                            implicitHeight: col.implicitHeight + 16
                            radius: 10
                            color: itemMouse.containsMouse
                                   ? Theme.surfaceHigh
                                   : Theme.surfaceContainer
                            border.color: itemMouse.containsMouse
                                          ? Theme.accent
                                          : Theme.cardBorder
                            border.width: 1

                            Behavior on color { ColorAnimation { duration: 120 } }
                            Behavior on border.color { ColorAnimation { duration: 120 } }

                            ColumnLayout {
                                id: col
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 6

                                // Top row: Icon / Type, Metadata Badge & Delete Button
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Text {
                                        text: card.modelData.isImage ? "󰋩 Imagen" : "󰅍 Texto"
                                        font.family: Theme.iconFont
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: card.modelData.isImage ? Theme.accent : Theme.textSecondary
                                    }

                                    Rectangle {
                                        visible: card.modelData.isImage && Boolean(card.modelData.imageBadge)
                                        Layout.preferredWidth: metaText.implicitWidth + 10
                                        Layout.preferredHeight: 16
                                        radius: 6
                                        color: Theme.surfaceLow
                                        border.color: Theme.cardBorder
                                        border.width: 1

                                        Text {
                                            id: metaText
                                            anchors.centerIn: parent
                                            text: card.modelData.imageBadge || ""
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            color: Theme.textSecondary
                                        }
                                    }

                                    Item { Layout.fillWidth: true }

                                    // Quick Delete Single Item
                                    Rectangle {
                                        Layout.preferredWidth: 20
                                        Layout.preferredHeight: 20
                                        radius: 10
                                        visible: itemMouse.containsMouse
                                        color: delMouse.containsMouse ? Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, 0.25) : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            text: "✕"
                                            font.pixelSize: 10
                                            color: delMouse.containsMouse ? Theme.error : Theme.textMuted
                                        }

                                        MouseArea {
                                            id: delMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: ClipboardService.deleteItem(card.modelData.raw)
                                        }
                                    }
                                }

                                // Content preview: Image thumbnail or Text snippet
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: card.modelData.isImage ? 108 : 0
                                    visible: card.modelData.isImage
                                    radius: 8
                                    color: Theme.surfaceLow
                                    border.color: Theme.cardBorder
                                    border.width: 1
                                    clip: true

                                    Image {
                                        anchors.fill: parent
                                        source: card.modelData.thumbUrl || ""
                                        fillMode: Image.PreserveAspectCrop
                                        smooth: true
                                        asynchronous: true
                                        cache: true
                                        sourceSize.width: 360
                                        sourceSize.height: 160
                                    }
                                }

                                Text {
                                    visible: !card.modelData.isImage
                                    Layout.fillWidth: true
                                    text: card.modelData.text
                                    color: Theme.textPrimary
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 12
                                    maximumLineCount: 3
                                    wrapMode: Text.WrapAnywhere
                                    elide: Text.ElideRight
                                    lineHeight: 1.15
                                }
                            }

                            MouseArea {
                                id: itemMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    ClipboardService.copyItem(card.modelData.raw);
                                    root.close();
                                }
                            }
                        }
                    }

                    // Empty State Illustration
                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 12
                        visible: clipList.count === 0

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "󰅍"
                            font.family: Theme.iconFont
                            font.pixelSize: 42
                            color: Qt.rgba(Theme.textMuted.r, Theme.textMuted.g, Theme.textMuted.b, 0.35)
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: root.searchText ? "Sin resultados para tu búsqueda" : "Historial de portapapeles vacío"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 13
                            font.bold: true
                            color: Theme.textMuted
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            visible: !root.searchText
                            text: "Copia texto o capturas con wl-copy o Ctrl+C"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 11
                            color: Qt.rgba(Theme.textMuted.r, Theme.textMuted.g, Theme.textMuted.b, 0.6)
                        }
                    }
                }
            }
        }
    }
}
