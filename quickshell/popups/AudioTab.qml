import QtQuick
import QtQuick.Layouts
import Quickshell
import "../"
import "../services"

// ============================================================
// Twili Shell - AudioTab (Top Control Center)
// Master Volume (AudioService) + Screen Brightness (BrightnessService)
// ============================================================

Item {
    id: root

    readonly property int volPct: Math.round(AudioService.volume * 100)
    readonly property int brightPct: BrightnessService.brightnessPercent

    Column {
        anchors.fill: parent
        anchors.margins: 4
        spacing: 14

        // ── 1. Header ─────────────────────────────────────────
        Item {
            width: parent.width
            height: 32

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "Audio y Brillo"
                font.pixelSize: 16
                font.weight: Font.Bold
                color: Theme.textPrimary
            }
        }

        // ── 2. Volumen Maestro Card ───────────────────────────
        Rectangle {
            width: parent.width
            height: volCol.implicitHeight + 28
            radius: Theme.cornerRadius
            color: Qt.rgba(1, 1, 1, 0.04)
            border.color: Qt.rgba(1, 1, 1, 0.08)
            border.width: 1

            ColumnLayout {
                id: volCol
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: 14
                }
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 34
                        radius: 10
                        color: AudioService.muted
                            ? Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, 0.18)
                            : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                        border.color: AudioService.muted ? Theme.error : Theme.accent
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: AudioService.muted ? "󰝟" : (root.volPct > 50 ? "󰕾" : (root.volPct > 0 ? "󰖀" : "󰕿"))
                            font.family: Theme.iconFont
                            font.pixelSize: 16
                            color: AudioService.muted ? Theme.error : Theme.accent
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: AudioService.toggleMute()
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        Text {
                            Layout.fillWidth: true
                            text: "Volumen Maestro"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 13
                            font.bold: true
                            color: Theme.textPrimary
                        }

                        Text {
                            Layout.fillWidth: true
                            text: AudioService.defaultSink?.description || AudioService.defaultSink?.name || "Salida predeterminada"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 10
                            color: Theme.textSecondary
                            elide: Text.ElideRight
                        }
                    }

                    Text {
                        text: AudioService.muted ? "Mute" : (root.volPct + "%")
                        font.family: Theme.fontDisplay
                        font.pixelSize: 13
                        font.bold: true
                        color: AudioService.muted ? Theme.error : (root.volPct > 100 ? Theme.error : Theme.accent)
                    }
                }

                // Volume Slider (0..150%)
                Rectangle {
                    id: volTrack
                    Layout.fillWidth: true
                    Layout.preferredHeight: 10
                    radius: 5
                    color: Theme.surfaceLow
                    border.color: Theme.cardBorder
                    border.width: 1

                    Rectangle {
                        height: parent.height
                        width: Math.max(0, Math.min(parent.width, (AudioService.volume / 1.5) * parent.width))
                        radius: 5
                        color: AudioService.muted ? Theme.textMuted : (root.volPct > 100 ? Theme.error : Theme.accent)
                    }

                    MouseArea {
                        anchors.fill: parent
                        anchors.topMargin: -8
                        anchors.bottomMargin: -8
                        cursorShape: Qt.PointingHandCursor
                        onPressed: function(mouse) {
                            AudioService.setVolume((mouse.x / width) * 1.5);
                        }
                        onPositionChanged: function(mouse) {
                            if (pressed) AudioService.setVolume((mouse.x / width) * 1.5);
                        }
                    }
                }
            }
        }

        // ── 3. Brillo de Pantalla Card ────────────────────────
        Rectangle {
            width: parent.width
            height: brightCol.implicitHeight + 28
            radius: Theme.cornerRadius
            color: Qt.rgba(1, 1, 1, 0.04)
            border.color: Qt.rgba(1, 1, 1, 0.08)
            border.width: 1

            ColumnLayout {
                id: brightCol
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: 14
                }
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 34
                        radius: 10
                        color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                        border.color: Theme.accent
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: BrightnessService.icon
                            font.family: Theme.iconFont
                            font.pixelSize: 16
                            color: Theme.accent
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "Brillo de Pantalla"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    Text {
                        text: root.brightPct + "%"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.accent
                    }
                }

                // Brightness Slider (1..100%)
                Rectangle {
                    id: brightTrack
                    Layout.fillWidth: true
                    Layout.preferredHeight: 10
                    radius: 5
                    color: Theme.surfaceLow
                    border.color: Theme.cardBorder
                    border.width: 1

                    Rectangle {
                        height: parent.height
                        width: Math.max(0, Math.min(parent.width, BrightnessService.brightness * parent.width))
                        radius: 5
                        color: Theme.accent
                    }

                    MouseArea {
                        anchors.fill: parent
                        anchors.topMargin: -8
                        anchors.bottomMargin: -8
                        cursorShape: Qt.PointingHandCursor
                        onPressed: function(mouse) {
                            var pct = Math.max(1, Math.min(100, Math.round((mouse.x / width) * 100)));
                            BrightnessService.setBrightness(pct);
                        }
                        onPositionChanged: function(mouse) {
                            if (pressed) {
                                var pct = Math.max(1, Math.min(100, Math.round((mouse.x / width) * 100)));
                                BrightnessService.setBrightness(pct);
                            }
                        }
                    }
                }
            }
        }
    }
}
