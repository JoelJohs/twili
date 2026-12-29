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

    component Card: Rectangle {
        Layout.fillWidth: true
        radius: Theme.cornerRadius
        color: Theme.islandSurface
        border.width: Theme.glassBorderWidth
        border.color: Theme.islandSurfaceBorder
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
        active: ConfigService.desktopWidgetsEnabled
            && ws.empty
            && !ConfigService.gamerModeActive
            && !ShellState.screenLocked

        sourceComponent: PanelWindow {
            id: win
            screen: root.screen
            WlrLayershell.namespace: "twili:desktop-widgets"
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand // typing in the note
            exclusionMode: ExclusionMode.Ignore

            anchors {
                right: true
                bottom: true
            }
            margins {
                right: Theme.borderWidth + ConfigService.hyprGapsOut + 8
                bottom: Theme.borderWidth + ConfigService.hyprGapsOut + 6
            }

            implicitWidth: 300
            implicitHeight: cards.implicitHeight
            color: "transparent"

            readonly property var players: Mpris.players ? Mpris.players.values : []
            readonly property var player: win.players.find(p => p.playbackState === MprisPlaybackState.Playing)
                || win.players.find(p => p.playbackState === MprisPlaybackState.Paused)
                || null

            Component.onCompleted: {
                TelemetryService.desktopWidgets++;
                cards.opacity = 1.0;
            }
            Component.onDestruction: TelemetryService.desktopWidgets--

            ColumnLayout {
                id: cards
                width: parent.width
                spacing: Theme.spacing
                opacity: 0.0
                Behavior on opacity { NumberAnimation { duration: Theme.animDurationSlow; easing.type: Easing.OutCubic } }

                Card {
                    objectName: "desktop_widget_notes"
                    implicitHeight: Math.min(200, Math.max(64, noteEdit.contentHeight + 28))

                    Flickable {
                        id: noteFlick
                        anchors { fill: parent; margins: 14 }
                        contentHeight: noteEdit.height
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        TextEdit {
                            id: noteEdit
                            width: noteFlick.width
                            height: Math.max(noteFlick.height, contentHeight)
                            enabled: NotesService.ready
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
                                text: I18n.lang === "es" ? "󰏫  Escribe una nota…" : "󰏫  Write a note…"
                                font.family: Theme.fontDisplay
                                font.pixelSize: Theme.fsBody
                                color: Theme.textMuted
                            }
                        }
                    }
                }

                Card {
                    objectName: "desktop_widget_media"
                    visible: win.player !== null
                    implicitHeight: 88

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
                                text: win.player?.trackTitle ?? ""
                                textFormat: Text.PlainText
                                font.family: Theme.fontDisplay
                                font.pixelSize: Theme.fsBody
                                font.bold: true
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                            }
                            Text {
                                Layout.fillWidth: true
                                text: win.player?.trackArtist ?? ""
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
                                    enabled: win.player?.canGoPrevious ?? false
                                    onTriggered: win.player.previous()
                                }
                                MediaButton {
                                    icon: win.player?.playbackState === MprisPlaybackState.Playing ? "󰏤" : "󰐊"
                                    label: I18n.lang === "es" ? "Reproducir o pausar" : "Play or pause"
                                    enabled: win.player?.canTogglePlaying ?? false
                                    onTriggered: win.player.togglePlaying()
                                }
                                MediaButton {
                                    icon: "󰒭"
                                    label: I18n.lang === "es" ? "Siguiente" : "Next"
                                    enabled: win.player?.canGoNext ?? false
                                    onTriggered: win.player.next()
                                }
                            }
                        }
                    }
                }

                Card {
                    objectName: "desktop_widget_system"
                    implicitHeight: stats.implicitHeight + 28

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
