import QtQuick
import QtQuick.Layouts
import "../theme"
import "../services"

Rectangle {
    id: root

    implicitWidth: ShellMetrics.panelWidth
    implicitHeight: ShellMetrics.panelHeight
    radius: ShellMetrics.barRadius
    color: Theme.surface
    border.color: Theme.outline_variant
    border.width: 1

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        // ── 1. Header: Title & Output label ───────────────────────────
        RowLayout {
            Layout.fillWidth: true

            Text {
                text: "Control de Audio"
                color: Theme.on_surface
                font.bold: true
                font.pixelSize: 13
            }

            Item { Layout.fillWidth: true }

            Text {
                text: AudioService.muted ? "Silenciado" : Math.round(AudioService.volume * 100) + "%"
                color: AudioService.muted ? Theme.error : Theme.primary
                font.pixelSize: 12
                font.bold: true
            }
        }

        // ── 2. Master Volume Slider & Mute Toggle ─────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            // Mute toggle button
            Rectangle {
                implicitWidth: 32
                implicitHeight: 32
                radius: 6
                color: AudioService.muted ? Theme.error : (muteMouse.containsMouse ? Theme.surface_container_high : Theme.surface_variant)

                Text {
                    anchors.centerIn: parent
                    text: AudioService.muted ? "󰝟" : "󰕾"
                    color: AudioService.muted ? Theme.on_error : Theme.on_surface
                    font.family: Theme.iconFontFamily
                    font.pixelSize: 15
                }

                MouseArea {
                    id: muteMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: AudioService.toggleMute()
                }
            }

            // Interactive volume slider track
            Rectangle {
                id: sliderTrack
                Layout.fillWidth: true
                implicitHeight: 28
                radius: 6
                color: Theme.surface_container_high
                clip: true

                // Progress fill
                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: Math.max(0, Math.min(sliderTrack.width, sliderTrack.width * AudioService.volume))
                    radius: 6
                    color: AudioService.muted ? Theme.outline : Theme.primary
                    opacity: 0.85
                }

                // Volume text inside track
                Text {
                    anchors.centerIn: parent
                    text: Math.round(AudioService.volume * 100) + "%"
                    color: AudioService.volume > 0.5 ? Theme.on_primary : Theme.on_surface
                    font.pixelSize: 11
                    font.bold: true
                }

                MouseArea {
                    id: sliderMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor

                    function updateVolume(mouseEvent) {
                        let newVol = mouseEvent.x / sliderTrack.width;
                        AudioService.setVolume(newVol);
                    }

                    onPressed: mouse => updateVolume(mouse)
                    onPositionChanged: mouse => {
                        if (pressed) updateVolume(mouse);
                    }
                }
            }
        }

        // Divider
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: Theme.outline_variant
            opacity: 0.5
        }

        // ── 3. Output Sinks List ──────────────────────────────────────
        Text {
            text: "Dispositivo de salida:"
            color: Theme.on_surface_variant
            font.pixelSize: 11
        }

        ListView {
            id: sinksList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 4
            model: AudioService.sinks

            delegate: Rectangle {
                id: sinkItem
                required property var modelData

                readonly property bool isSelected: AudioService.defaultSink && AudioService.defaultSink.name === modelData.name
                readonly property bool isHovered: sinkMouse.containsMouse

                width: sinksList.width
                implicitHeight: 26
                radius: 4
                color: isSelected ? Theme.primary_container : (isHovered ? Theme.surface_container_high : "transparent")

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 6

                    Text {
                        text: sinkItem.isSelected ? "●" : "○"
                        color: sinkItem.isSelected ? Theme.primary : Theme.outline
                        font.pixelSize: 10
                    }

                    Text {
                        Layout.fillWidth: true
                        text: sinkItem.modelData.description || sinkItem.modelData.name || "Salida"
                        color: sinkItem.isSelected ? Theme.on_primary_container : Theme.on_surface
                        font.pixelSize: 11
                        font.bold: sinkItem.isSelected
                        elide: Text.ElideRight
                    }
                }

                MouseArea {
                    id: sinkMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: AudioService.setDefaultSink(sinkItem.modelData)
                }
            }
        }
    }
}
