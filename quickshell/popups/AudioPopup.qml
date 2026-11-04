import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."

// ============================================================
// Twili Shell - Modular Audio Popup
// Connected directly to AudioService (PipeWire / wpctl).
// Features: Master Volume, Sink Switcher, Per-App Mixer.
// No 'X' button: Dismissed via outside click, pill re-click, or Esc.
// ============================================================

Rectangle {
    id: root

    property bool isOpen: false
    signal closeRequested()

    width: 340
    implicitHeight: col.implicitHeight + 24
    color: "transparent"
    border.width: 0

    visible: isOpen

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: 14
        spacing: 12

        // Header (Click to collapse island)
        Item {
            Layout.fillWidth: true
            implicitHeight: 24

            RowLayout {
                anchors.fill: parent
                spacing: 8

                Text {
                    text: "󰕾"
                    font.family: Theme.iconFont
                    font.pixelSize: 14
                    color: Theme.accent
                }

                Text {
                    text: "Control de Audio"
                    font.family: Theme.fontDisplay
                    font.pixelSize: 13
                    font.bold: true
                    color: Theme.textPrimary
                }
                Item { Layout.fillWidth: true }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.closeRequested()
            }
        }

        // Master Volume Row
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: AudioService.muted ? "󰝟" : (AudioService.volume > 0.5 ? "󰕾" : "󰕿")
                font.family: Theme.fontIcons
                font.pixelSize: 18
                color: AudioService.muted ? Theme.error : Theme.primary
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: AudioService.toggleMute()
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 8
                radius: 4
                color: Theme.itemHover

                Rectangle {
                    width: parent.width * (AudioService.muted ? 0 : Math.min(1.0, AudioService.volume / 1.5))
                    height: parent.height
                    radius: 4
                    color: AudioService.volume > 1.0 ? Theme.error : Theme.primary
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        var target = Math.max(0.0, Math.min(1.5, (mouse.x / width) * 1.5));
                        AudioService.setVolume(target);
                    }
                }
            }

            Text {
                text: AudioService.muted ? "Mute" : (Math.round(AudioService.volume * 100) + "%")
                font.family: Theme.fontMono
                font.pixelSize: 11
                font.bold: true
                color: AudioService.muted ? Theme.error : Theme.textPrimary
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: Theme.outline
            opacity: 0.3
        }

        // Output Devices Selector
        Text {
            text: "DISPOSITIVO DE SALIDA"
            font.pixelSize: 9
            font.bold: true
            color: Theme.textSecondary
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            Repeater {
                model: AudioService.availableSinks

                delegate: Rectangle {
                    id: sinkDelegate
                    required property var modelData
                    readonly property bool isActive: (AudioService.defaultSink && AudioService.defaultSink.id === modelData.id)
                    Layout.fillWidth: true
                    implicitHeight: 30
                    radius: 6
                    color: isActive ? Theme.itemSelected : (sinkArea.containsMouse ? Theme.itemHover : "transparent")

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 8

                        Text {
                            text: AudioService.getSinkIcon(sinkDelegate.modelData)
                            font.family: Theme.fontIcons
                            font.pixelSize: 13
                            color: sinkDelegate.isActive ? Theme.primary : Theme.textSecondary
                        }

                        Text {
                            text: AudioService.getCleanSinkName(sinkDelegate.modelData)
                            font.pixelSize: 11
                            color: sinkDelegate.isActive ? Theme.textPrimary : Theme.textSecondary
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: sinkDelegate.isActive
                            text: "󰄬"
                            font.family: Theme.iconFont
                            color: Theme.primary
                            font.bold: true
                            font.pixelSize: 13
                        }
                    }

                    MouseArea {
                        id: sinkArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: AudioService.selectSink(sinkDelegate.modelData)
                    }
                }
            }
        }

        // App Volume Mixer
        Text {
            text: "MEZCLADOR POR APLICACIÓN"
            font.pixelSize: 9
            font.bold: true
            color: Theme.textSecondary
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                visible: AudioService.appAudioStreams.length === 0
                text: "No hay aplicaciones reproduciendo audio"
                font.pixelSize: 10
                color: Theme.textMuted
                Layout.alignment: Qt.AlignHCenter
            }

            Repeater {
                model: AudioService.appAudioStreams

                delegate: RowLayout {
                    id: appDelegate
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: appDelegate.modelData.icon
                        font.family: Theme.fontIcons
                        font.pixelSize: 14
                        color: Theme.textPrimary
                    }

                    Text {
                        text: appDelegate.modelData.name
                        font.pixelSize: 11
                        color: Theme.textPrimary
                        Layout.preferredWidth: 70
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 6
                        radius: 3
                        color: Theme.itemHover

                        Rectangle {
                            width: parent.width * (appDelegate.modelData.node?.audio?.volume ?? 1.0)
                            height: parent.height
                            radius: 3
                            color: Theme.primary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                var target = Math.max(0.0, Math.min(1.0, mouse.x / width));
                                if (appDelegate.modelData.node?.audio) {
                                    appDelegate.modelData.node.audio.muted = false;
                                    appDelegate.modelData.node.audio.volume = target;
                                }
                            }
                        }
                    }

                    Text {
                        text: Math.round((appDelegate.modelData.node?.audio?.volume ?? 1.0) * 100) + "%"
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        color: Theme.textSecondary
                        Layout.preferredWidth: 32
                    }
                }
            }
        }
    }
}
