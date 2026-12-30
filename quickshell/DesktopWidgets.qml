// qmllint disable uncreatable-type
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Mpris
import "."
import "services"
import "components"

// ============================================================
// Twili Shell - DesktopWidgets
// Note, music & system cards at the bottom-right of an empty workspace.
// The window is destroyed (and telemetry released) as soon as the
// workspace has a window, the screen locks or gamer mode starts.
// ============================================================

Item {
    id: root
    objectName: "desktop_widgets_host"

    property ShellScreen screen: null

    EmptyWorkspace { id: ws; screen: root.screen }

    component DraggableCard: Rectangle {
        id: card
        property string widgetId: ""
        property string label: ""
        property string monitorName: ""
        property Item surfaceItem: null
        property real screenW: 1920
        property real screenH: 1080
        property real defaultX: 0
        property real defaultY: 0

        property bool dragging: false
        property real dragX: 0
        property real dragY: 0

        width: 300
        radius: Theme.cornerRadius
        color: Theme.islandSurface
        border.width: ConfigService.desktopEditMode ? (dragging ? 2 : 1.5) : Theme.glassBorderWidth
        border.color: ConfigService.desktopEditMode
            ? (dragging ? Theme.accent : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.7))
            : Theme.islandSurfaceBorder

        readonly property var resolvedPos: ConfigService.resolveWidgetPos(
            ConfigService.desktopWidgetPositions,
            monitorName,
            widgetId,
            screenW,
            screenH,
            width,
            height,
            defaultX,
            defaultY
        )

        x: dragging ? dragX : resolvedPos.x
        y: dragging ? dragY : resolvedPos.y
        z: dragging ? 50 : 1

        // Edit-mode drag overlay: captures pointer only while editing so note/buttons work normally at rest
        Rectangle {
            anchors.fill: parent
            z: 100
            visible: ConfigService.desktopEditMode
            radius: card.radius
            color: card.dragging
                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                : (cardDragArea.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.08) : "transparent")

            Rectangle {
                anchors { top: parent.top; right: parent.right; margins: 8 }
                implicitWidth: tagRow.implicitWidth + 14
                implicitHeight: 24
                radius: height / 2
                color: Theme.accent

                Row {
                    id: tagRow
                    anchors.centerIn: parent
                    spacing: 5
                    Text {
                        text: "󰆾"
                        font.family: Theme.fontIcons
                        font.pixelSize: 12
                        color: Theme.textOnPrimary
                    }
                    Text {
                        text: card.label
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsCaption
                        font.bold: true
                        color: Theme.textOnPrimary
                    }
                }
            }

            MouseArea {
                id: cardDragArea
                anchors.fill: parent
                enabled: ConfigService.desktopEditMode
                hoverEnabled: true
                cursorShape: card.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                property real grabOffsetX: 0
                property real grabOffsetY: 0

                onPressed: function(mouse) {
                    var p = mapToItem(card.surfaceItem, mouse.x, mouse.y);
                    grabOffsetX = p.x - card.x;
                    grabOffsetY = p.y - card.y;
                    card.dragX = card.x;
                    card.dragY = card.y;
                    card.dragging = true;
                }
                onPositionChanged: function(mouse) {
                    if (!card.dragging) return;
                    var p = mapToItem(card.surfaceItem, mouse.x, mouse.y);
                    var c = ConfigService.snapWidgetPos(
                        p.x - grabOffsetX,
                        p.y - grabOffsetY,
                        card.screenW,
                        card.screenH,
                        card.width,
                        card.height
                    );
                    card.dragX = c.x;
                    card.dragY = c.y;
                }
                function finishDrag() {
                    if (!card.dragging) return;
                    card.dragging = false;
                    ConfigService.setWidgetPos(card.monitorName, card.widgetId, card.dragX, card.dragY, card.screenW, card.screenH);
                }
                onReleased: finishDrag()
                onCanceled: finishDrag()
            }
        }
    }

    component MediaButton: Rectangle {
        id: btn
        property string icon: ""
        property string label: ""
        signal triggered()

        implicitWidth: 28
        implicitHeight: 28
        radius: height / 2
        opacity: enabled ? 1.0 : 0.4
        color: btnHover.hovered ? Theme.itemHover : "transparent"
        Accessible.role: Accessible.Button
        Accessible.name: btn.label
        Accessible.onPressAction: btn.triggered()

        Text {
            anchors.centerIn: parent
            text: btn.icon
            font.family: Theme.fontIcons
            font.pixelSize: 15
            color: Theme.textPrimary
        }
        HoverHandler { id: btnHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: btn.triggered() }
    }

    component StatRow: RowLayout {
        id: stat
        property string icon: ""
        property string label: ""
        property string value: ""
        property real pct: 0
        Layout.fillWidth: true
        spacing: 8

        Text {
            Layout.preferredWidth: 16
            horizontalAlignment: Text.AlignHCenter
            text: stat.icon
            font.family: Theme.fontIcons
            font.pixelSize: 15
            color: Theme.accent
        }
        Text {
            Layout.preferredWidth: 48
            text: stat.label
            font.family: Theme.fontDisplay
            font.pixelSize: Theme.fsLabel
            color: Theme.textSecondary
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 6
            radius: height / 2
            color: Theme.itemSelected

            Rectangle {
                width: parent.width * Math.max(0, Math.min(100, stat.pct)) / 100
                height: parent.height
                radius: parent.radius
                color: Theme.accent
                Behavior on width { NumberAnimation { duration: Theme.animDurationNormal; easing.type: Easing.OutCubic } }
            }
        }
        Text {
            Layout.preferredWidth: 44
            horizontalAlignment: Text.AlignRight
            text: stat.value
            font.family: Theme.fontMono
            font.pixelSize: Theme.fsLabel
            color: Theme.textPrimary
        }
    }

    Loader {
        objectName: "desktop_widgets_loader"
        active: (ConfigService.desktopWidgetsEnabled || ConfigService.desktopEditMode)
            && ws.empty
            && !ConfigService.gamerModeActive
            && !ShellState.screenLocked

        sourceComponent: PanelWindow {
            id: win
            screen: root.screen
            WlrLayershell.namespace: "twili:desktop-widgets"
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.keyboardFocus: (ConfigService.desktopEditMode && Popups.active === "")
                ? WlrKeyboardFocus.Exclusive
                : WlrKeyboardFocus.OnDemand // typing in the note
            exclusionMode: ExclusionMode.Ignore

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            color: "transparent"

            // Outside edit mode, empty areas never capture clicks; in edit mode, only visible cards & toolbar do
            mask: Region {
                item: notesCard.visible ? notesCard : null
                Region { item: mediaCard.visible ? mediaCard : null }
                Region { item: systemCard.visible ? systemCard : null }
                Region { item: editBar.visible ? editBar : null }
            }

            readonly property string monitorName: root.screen ? root.screen.name : ""
            readonly property int sideMargin: Theme.borderWidth + ConfigService.hyprGapsOut + 8
            readonly property int bottomMargin: Theme.borderWidth + ConfigService.hyprGapsOut + 6
            readonly property real defaultColX: Math.max(0, win.width - 300 - sideMargin)
            readonly property real systemDefaultY: Math.max(0, win.height - systemCard.height - bottomMargin)
            readonly property real mediaDefaultY: Math.max(0, systemDefaultY - mediaCard.height - Theme.spacing)
            readonly property real notesDefaultY: Math.max(0, (mediaCard.visible ? mediaDefaultY : systemDefaultY) - notesCard.height - Theme.spacing)

            readonly property var players: Mpris.players ? Mpris.players.values : []
            readonly property var player: win.players.find(p => p.playbackState === MprisPlaybackState.Playing)
                || win.players.find(p => p.playbackState === MprisPlaybackState.Paused)
                || null

            property bool _telemetryCounted: false
            function _syncTelemetry(): void {
                var want = ConfigService.desktopWidgetsEnabled;
                if (want && !_telemetryCounted) {
                    TelemetryService.desktopWidgets++;
                    _telemetryCounted = true;
                } else if (!want && _telemetryCounted) {
                    TelemetryService.desktopWidgets--;
                    _telemetryCounted = false;
                }
            }

            Component.onCompleted: {
                win._syncTelemetry();
                surface.opacity = 1.0;
            }
            Component.onDestruction: {
                if (_telemetryCounted) {
                    TelemetryService.desktopWidgets--;
                    _telemetryCounted = false;
                }
            }

            Connections {
                target: ConfigService
                function onDesktopWidgetsEnabledChanged() { win._syncTelemetry(); }
                function onDesktopEditModeChanged() {
                    if (ConfigService.desktopEditMode) noteEdit.focus = false;
                    gridCanvas.requestPaint();
                }
            }

            Shortcut {
                sequence: "Escape"
                enabled: ConfigService.desktopEditMode
                onActivated: ConfigService.desktopEditMode = false
            }

            Item {
                id: surface
                anchors.fill: parent
                opacity: 0.0
                Behavior on opacity { NumberAnimation { duration: Theme.animDurationSlow; easing.type: Easing.OutCubic } }

                // 20 px visual snap grid & safe-area guide (painted only during edit mode)
                Canvas {
                    id: gridCanvas
                    objectName: "desktop_widgets_grid"
                    anchors.fill: parent
                    z: -1
                    visible: ConfigService.desktopEditMode

                    onVisibleChanged: if (visible) requestPaint()
                    onWidthChanged: if (visible) requestPaint()
                    onHeightChanged: if (visible) requestPaint()

                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        if (!ConfigService.desktopEditMode) return;

                        var side = Theme.borderWidth + ConfigService.hyprGapsOut + 8;
                        var top = Theme.notchHeight + Math.max(8, ConfigService.hyprGapsOut);
                        var bottom = Theme.borderWidth + ConfigService.hyprGapsOut + 6;
                        var right = width - side;
                        var bot = height - bottom;

                        // Subtle tint so edit mode is immediately distinguishable
                        ctx.fillStyle = Theme.isDark ? "rgba(0, 0, 0, 0.14)" : "rgba(255, 255, 255, 0.14)";
                        ctx.fillRect(0, 0, width, height);

                        // 20 px grid dots inside safe area
                        var dotColor = Theme.isDark ? "rgba(255, 255, 255, 0.22)" : "rgba(0, 0, 0, 0.20)";
                        ctx.fillStyle = dotColor;
                        var startX = Math.ceil(side / 20) * 20;
                        var startY = Math.ceil(top / 20) * 20;
                        for (var gx = startX; gx <= right; gx += 20) {
                            for (var gy = startY; gy <= bot; gy += 20) {
                                ctx.fillRect(gx - 1, gy - 1, 2, 2);
                            }
                        }

                        // Safe-area guide frame (shows boundary below top islands)
                        ctx.strokeStyle = Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45);
                        ctx.lineWidth = 1;
                        ctx.setLineDash([6, 6]);
                        ctx.strokeRect(side + 0.5, top + 0.5, Math.max(0, right - side - 1), Math.max(0, bot - top - 1));
                    }
                }

                // Floating edit toolbar below the top islands
                Rectangle {
                    id: editBar
                    objectName: "desktop_widgets_edit_bar"
                    visible: ConfigService.desktopEditMode
                    z: 200
                    x: Math.round((surface.width - width) / 2)
                    y: Theme.notchHeight + Math.max(8, ConfigService.hyprGapsOut) + 4
                    implicitWidth: editBarRow.implicitWidth + 24
                    implicitHeight: 42
                    radius: height / 2
                    color: Theme.islandSurface
                    border.width: Theme.glassBorderWidth
                    border.color: Theme.accent

                    RowLayout {
                        id: editBarRow
                        anchors.centerIn: parent
                        spacing: 10

                        Text {
                            text: "󰆾"
                            font.family: Theme.fontIcons
                            font.pixelSize: 15
                            color: Theme.accent
                        }
                        Text {
                            text: I18n.lang === "es" ? "Mover widgets · Rejilla 20 px" : "Move widgets · 20 px grid"
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsLabel
                            font.bold: true
                            color: Theme.textPrimary
                        }

                        Rectangle {
                            objectName: "desktop_edit_reset_btn"
                            implicitWidth: resetLbl.implicitWidth + 20
                            implicitHeight: 28
                            radius: height / 2
                            opacity: ConfigService.hasCustomWidgetPositions ? 1.0 : 0.45
                            color: resetHov.hovered && ConfigService.hasCustomWidgetPositions
                                ? Theme.itemHover
                                : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08)
                            Accessible.role: Accessible.Button
                            Accessible.name: resetLbl.text
                            Accessible.onPressAction: if (ConfigService.hasCustomWidgetPositions) ConfigService.resetWidgetPositions("")

                            Text {
                                id: resetLbl
                                anchors.centerIn: parent
                                text: I18n.lang === "es" ? "Restablecer posiciones" : "Reset positions"
                                font.family: Theme.fontDisplay
                                font.pixelSize: Theme.fsCaption
                                font.bold: true
                                color: Theme.textPrimary
                            }
                            HoverHandler { id: resetHov; cursorShape: ConfigService.hasCustomWidgetPositions ? Qt.PointingHandCursor : Qt.ArrowCursor }
                            TapHandler {
                                enabled: ConfigService.hasCustomWidgetPositions
                                onTapped: ConfigService.resetWidgetPositions("")
                            }
                        }

                        Rectangle {
                            objectName: "desktop_edit_done_btn"
                            implicitWidth: doneLbl.implicitWidth + 24
                            implicitHeight: 28
                            radius: height / 2
                            color: doneHov.hovered
                                ? Qt.lighter(Theme.accent, 1.1)
                                : Theme.accent
                            Accessible.role: Accessible.Button
                            Accessible.name: doneLbl.text
                            Accessible.onPressAction: ConfigService.desktopEditMode = false

                            Text {
                                id: doneLbl
                                anchors.centerIn: parent
                                text: I18n.lang === "es" ? "Listo" : "Done"
                                font.family: Theme.fontDisplay
                                font.pixelSize: Theme.fsCaption
                                font.bold: true
                                color: Theme.textOnPrimary
                            }
                            HoverHandler { id: doneHov; cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: ConfigService.desktopEditMode = false }
                        }
                    }
                }

                DraggableCard {
                    id: notesCard
                    objectName: "desktop_widget_notes"
                    widgetId: "notes"
                    label: I18n.lang === "es" ? "Nota" : "Note"
                    monitorName: win.monitorName
                    surfaceItem: surface
                    screenW: win.width
                    screenH: win.height
                    defaultX: win.defaultColX
                    defaultY: win.notesDefaultY
                    visible: ConfigService.desktopWidgetsEnabled
                    height: Math.min(320, Math.max(130, noteEdit.contentHeight + 58))

                    RowLayout {
                        id: noteHeader
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14; topMargin: 10 }
                        height: 24

                        Text {
                            Layout.fillWidth: true
                            text: "󰏫  " + notesCard.label
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsLabel
                            font.bold: true
                            color: Theme.accent
                        }
                        Text {
                            id: noteCopy
                            property bool done: false
                            visible: noteEdit.text !== ""
                            text: done ? "󰄬" : "󰆏"
                            font.family: Theme.iconFont
                            font.pixelSize: Theme.fsTitle
                            color: copyHover.hovered || done ? Theme.accent : Theme.textSecondary
                            Accessible.role: Accessible.Button
                            Accessible.name: I18n.lang === "es" ? "Copiar nota" : "Copy note"
                            Accessible.onPressAction: copy()
                            function copy(): void {
                                Quickshell.execDetached(["wl-copy", "--", noteEdit.text]);
                                done = true;
                                copyReset.restart();
                            }
                            Timer { id: copyReset; interval: 1500; onTriggered: noteCopy.done = false }
                            HoverHandler { id: copyHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler { enabled: !ConfigService.desktopEditMode; onTapped: noteCopy.copy() }
                        }
                    }

                    Flickable {
                        id: noteFlick
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; top: noteHeader.bottom; margins: 14; topMargin: 6 }
                        contentHeight: noteEdit.height
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        TextEdit {
                            id: noteEdit
                            width: noteFlick.width
                            height: Math.max(noteFlick.height, contentHeight)
                            enabled: NotesService.ready && !ConfigService.desktopEditMode
                            textFormat: TextEdit.PlainText
                            wrapMode: TextEdit.Wrap
                            selectByMouse: true
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsBody
                            color: Theme.textPrimary
                            selectionColor: Theme.accent
                            selectedTextColor: Theme.textOnPrimary
                            Accessible.role: Accessible.EditableText
                            Accessible.name: I18n.lang === "es" ? "Nota de escritorio" : "Desktop note"

                            Component.onCompleted: text = NotesService.text
                            onTextChanged: if (activeFocus) NotesService.edit(text)
                            onCursorRectangleChanged: {
                                var r = cursorRectangle;
                                if (r.y < noteFlick.contentY) noteFlick.contentY = r.y;
                                else if (r.y + r.height > noteFlick.contentY + noteFlick.height) noteFlick.contentY = r.y + r.height - noteFlick.height;
                            }
                            Keys.onEscapePressed: focus = false

                            // Another screen edited the note, or the file finished loading
                            Connections {
                                target: NotesService
                                function onTextChanged() { if (noteEdit.text !== NotesService.text) noteEdit.text = NotesService.text; }
                            }

                            Text {
                                visible: noteEdit.text === "" && !noteEdit.activeFocus
                                text: I18n.lang === "es" ? "Escribe aquí…" : "Write here…"
                                font.family: Theme.fontDisplay
                                font.pixelSize: Theme.fsBody
                                color: Theme.textMuted
                            }
                        }
                    }
                }

                DraggableCard {
                    id: mediaCard
                    objectName: "desktop_widget_media"
                    widgetId: "media"
                    label: I18n.lang === "es" ? "Música" : "Music"
                    monitorName: win.monitorName
                    surfaceItem: surface
                    screenW: win.width
                    screenH: win.height
                    defaultX: win.defaultColX
                    defaultY: win.mediaDefaultY
                    visible: ConfigService.desktopWidgetsEnabled && (win.player !== null || ConfigService.desktopEditMode)
                    height: 88

                    RowLayout {
                        anchors { fill: parent; margins: 12 }
                        spacing: 12

                        ClippingRectangle {
                            implicitWidth: 64
                            implicitHeight: 64
                            radius: Theme.radiusM
                            color: Theme.itemSelected

                            Text {
                                anchors.centerIn: parent
                                text: "󰎆"
                                font.family: Theme.fontIcons
                                font.pixelSize: 24
                                color: Theme.accent
                            }
                            Image {
                                anchors.fill: parent
                                source: win.player?.trackArtUrl ?? ""
                                sourceSize: Qt.size(128, 128)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            Text {
                                Layout.fillWidth: true
                                text: win.player ? (win.player.trackTitle || "") : (I18n.lang === "es" ? "Sin reproducción" : "Nothing playing")
                                textFormat: Text.PlainText
                                font.family: Theme.fontDisplay
                                font.pixelSize: Theme.fsBody
                                font.bold: true
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                            }
                            Text {
                                Layout.fillWidth: true
                                text: win.player ? (win.player.trackArtist || "") : (I18n.lang === "es" ? "Reproductor de música" : "Media player")
                                textFormat: Text.PlainText
                                font.family: Theme.fontDisplay
                                font.pixelSize: Theme.fsLabel
                                color: Theme.textSecondary
                                elide: Text.ElideRight
                            }
                            RowLayout {
                                Layout.leftMargin: -6
                                spacing: 4

                                MediaButton {
                                    icon: "󰒮"
                                    label: I18n.lang === "es" ? "Anterior" : "Previous"
                                    enabled: !ConfigService.desktopEditMode && (win.player?.canGoPrevious ?? false)
                                    onTriggered: win.player.previous()
                                }
                                MediaButton {
                                    icon: win.player?.playbackState === MprisPlaybackState.Playing ? "󰏤" : "󰐊"
                                    label: I18n.lang === "es" ? "Reproducir o pausar" : "Play or pause"
                                    enabled: !ConfigService.desktopEditMode && (win.player?.canTogglePlaying ?? false)
                                    onTriggered: win.player.togglePlaying()
                                }
                                MediaButton {
                                    icon: "󰒭"
                                    label: I18n.lang === "es" ? "Siguiente" : "Next"
                                    enabled: !ConfigService.desktopEditMode && (win.player?.canGoNext ?? false)
                                    onTriggered: win.player.next()
                                }
                            }
                        }
                    }
                }

                DraggableCard {
                    id: systemCard
                    objectName: "desktop_widget_system"
                    widgetId: "system"
                    label: I18n.lang === "es" ? "Sistema" : "System"
                    monitorName: win.monitorName
                    surfaceItem: surface
                    screenW: win.width
                    screenH: win.height
                    defaultX: win.defaultColX
                    defaultY: win.systemDefaultY
                    visible: ConfigService.desktopWidgetsEnabled
                    height: stats.implicitHeight + 28

                    ColumnLayout {
                        id: stats
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
                        spacing: 10

                        StatRow { icon: "󰻠"; label: "CPU"; pct: TelemetryService.cpuUsage; value: TelemetryService.cpuUsageStr }
                        StatRow { icon: "󰍛"; label: "RAM"; pct: TelemetryService.ramUsage; value: TelemetryService.ramUsedStr }
                        StatRow { icon: "󰔏"; label: "Temp"; pct: TelemetryService.tempCpu; value: TelemetryService.cpuTempStr }
                        StatRow {
                            visible: ShellState.hasBattery
                            icon: "󰁹"
                            label: I18n.lang === "es" ? "Batería" : "Battery"
                            pct: BatteryService.batteryPercent
                            value: BatteryService.batteryPercent + "%"
                        }
                    }
                }
            }
        }
    }
}
