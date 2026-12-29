import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."
import "../services"

// ============================================================
// Twili Shell - CaptureModal (In-Notch Center Island Capture Panel)
// Born directly from centerNotch via Bar.qml (no separate window/card).
// - Keys: 1..4 capture/OCR, 5..6 recording, A system audio toggle, Esc close.
// - Closes the island before CaptureService takes the shot.
// ============================================================

Item {
    id: root
    objectName: "capture_panel"

    property bool active: false
    readonly property int preferredHeight: mainCol.implicitHeight + 28

    focus: true

    onActiveChanged: {
        if (root.active) {
            Qt.callLater(function() {
                if (root.active) root.forceActiveFocus();
            });
        }
    }

    readonly property var captureOptions: [
        {
            id: "region",
            icon: "󰩭",
            label: I18n.lang === "es" ? "Región" : "Region",
            sub: I18n.lang === "es" ? "Selección libre" : "Free selection",
            keyHint: "1",
            enabled: true
        },
        {
            id: "window",
            icon: "󰖯",
            label: I18n.lang === "es" ? "Ventana" : "Window",
            sub: I18n.lang === "es" ? "Ventana activa" : "Active window",
            keyHint: "2",
            enabled: true
        },
        {
            id: "screen",
            icon: "󰍹",
            label: I18n.lang === "es" ? "Pantalla" : "Screen",
            sub: I18n.lang === "es" ? "Monitor actual" : "Focused monitor",
            keyHint: "3",
            enabled: true
        },
        {
            id: "ocr",
            icon: "󰗧",
            label: I18n.lang === "es" ? "OCR Texto" : "OCR Text",
            sub: CaptureService.hasTesseract
                 ? (I18n.lang === "es" ? "Copiar texto" : "Copy text")
                 : (I18n.lang === "es" ? "Falta tesseract" : "Missing tesseract"),
            keyHint: "4",
            enabled: CaptureService.hasTesseract
        }
    ]

    readonly property var recordOptions: [
        {
            id: "record-region",
            icon: "󰕧",
            label: I18n.lang === "es" ? "Grabar región" : "Record region",
            sub: CaptureService.hasWfRecorder
                 ? (I18n.lang === "es" ? "Área MP4" : "Area MP4")
                 : (I18n.lang === "es" ? "Falta wf-recorder" : "Missing wf-recorder"),
            keyHint: "5",
            enabled: CaptureService.hasWfRecorder && !CaptureService.isRecording
        },
        {
            id: "record-screen",
            icon: "󰻂",
            label: I18n.lang === "es" ? "Grabar pantalla" : "Record screen",
            sub: CaptureService.hasWfRecorder
                 ? (I18n.lang === "es" ? "Monitor MP4" : "Monitor MP4")
                 : (I18n.lang === "es" ? "Falta wf-recorder" : "Missing wf-recorder"),
            keyHint: "6",
            enabled: CaptureService.hasWfRecorder && !CaptureService.isRecording
        }
    ]

    function _triggerOption(opt): void {
        if (!opt || !opt.enabled) return;
        CaptureService.triggerCapture(opt.id, CaptureService.includeSystemAudio);
    }

    Keys.onPressed: function(event) {
        if (!root.active) return;
        if (event.isAutoRepeat) {
            event.accepted = true;
            return;
        }
        if (event.modifiers & Qt.MetaModifier) return;

        if (event.key === Qt.Key_Escape) {
            Popups.close("capture");
            event.accepted = true;
        } else if (event.key === Qt.Key_1) {
            root._triggerOption(root.captureOptions[0]);
            event.accepted = true;
        } else if (event.key === Qt.Key_2) {
            root._triggerOption(root.captureOptions[1]);
            event.accepted = true;
        } else if (event.key === Qt.Key_3) {
            root._triggerOption(root.captureOptions[2]);
            event.accepted = true;
        } else if (event.key === Qt.Key_4) {
            root._triggerOption(root.captureOptions[3]);
            event.accepted = true;
        } else if (event.key === Qt.Key_5) {
            root._triggerOption(root.recordOptions[0]);
            event.accepted = true;
        } else if (event.key === Qt.Key_6) {
            root._triggerOption(root.recordOptions[1]);
            event.accepted = true;
        } else if (event.key === Qt.Key_A) {
            CaptureService.includeSystemAudio = !CaptureService.includeSystemAudio;
            event.accepted = true;
        }
    }

    ColumnLayout {
        id: mainCol
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        anchors.topMargin: 12
        spacing: 12

        // ── Header ─────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                font.family: Theme.iconFont
                font.pixelSize: 16
                color: Theme.accent
                text: "󰹑"
            }

            Text {
                Layout.fillWidth: true
                text: I18n.lang === "es" ? "Captura y grabación" : "Capture & Recording"
                font.family: Theme.fontDisplay
                font.pixelSize: Theme.fsTitle
                font.weight: Font.DemiBold
                color: Theme.textPrimary
            }
        }

        // ── Active Recording Banner (when recording) ───────
        Rectangle {
            visible: CaptureService.isRecording
            Layout.fillWidth: true
            Layout.preferredHeight: 42
            radius: Theme.radiusL
            color: Theme.cardBackground
            border.width: 1
            border.color: Theme.error

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 10
                spacing: 10

                Rectangle {
                    Layout.preferredWidth: 10
                    Layout.preferredHeight: 10
                    radius: height / 2
                    color: Theme.error
                }

                Text {
                    Layout.fillWidth: true
                    text: (I18n.lang === "es" ? "Grabación en curso · " : "Recording active · ") + CaptureService.elapsedText
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.fsLabel
                    font.weight: Font.DemiBold
                    color: Theme.textPrimary
                }

                Rectangle {
                    Layout.preferredWidth: stopLabel.implicitWidth + 20
                    Layout.preferredHeight: 26
                    radius: Theme.radiusM
                    color: stopBtnMouse.containsMouse ? Theme.error : Theme.surfaceHigh
                    border.width: 1
                    border.color: Theme.error

                    Text {
                        id: stopLabel
                        anchors.centerIn: parent
                        text: I18n.lang === "es" ? "󰓛 Detener" : "󰓛 Stop"
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsCaption
                        font.weight: Font.DemiBold
                        color: stopBtnMouse.containsMouse ? Theme.textOnPrimary : Theme.error
                    }

                    MouseArea {
                        id: stopBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            CaptureService.stopRecording();
                            Popups.close("capture");
                        }
                    }
                }
            }
        }

        // ── Section 1: Capture & OCR ───────────────────────
        Text {
            text: I18n.lang === "es" ? "CAPTURA" : "CAPTURE"
            font.family: Theme.fontDisplay
            font.pixelSize: Theme.fsCaption
            font.weight: Font.Bold
            font.letterSpacing: 0.8
            color: Theme.textSecondary
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 4
            columnSpacing: 10
            rowSpacing: 10

            Repeater {
                model: root.captureOptions

                delegate: Rectangle {
                    required property var modelData
                    required property int index

                    Layout.fillWidth: true
                    Layout.preferredHeight: 92
                    radius: Theme.radiusL
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.label
                    color: modelData.enabled && capMouse.containsMouse
                           ? Theme.surfaceHigh
                           : Theme.cardBackground
                    opacity: modelData.enabled ? 1.0 : 0.45

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                font.family: Theme.iconFont
                                font.pixelSize: 20
                                color: modelData.enabled ? Theme.accent : Theme.textSecondary
                                text: modelData.icon
                            }

                            Item { Layout.fillWidth: true }

                            Rectangle {
                                Layout.preferredWidth: 20
                                Layout.preferredHeight: 18
                                radius: Theme.radiusS
                                color: Theme.itemHover

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.keyHint
                                    font.family: Theme.fontMono
                                    font.pixelSize: Theme.fsCaption
                                    font.weight: Font.DemiBold
                                    color: Theme.textSecondary
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        Text {
                            Layout.fillWidth: true
                            text: modelData.label
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsLabel
                            font.weight: Font.DemiBold
                            color: Theme.textPrimary
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: modelData.sub
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsCaption
                            color: modelData.enabled ? Theme.textSecondary : Theme.error
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: capMouse
                        anchors.fill: parent
                        enabled: modelData.enabled
                        hoverEnabled: true
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root._triggerOption(modelData)
                    }
                }
            }
        }

        // ── Section 2: Screen Recording ────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                Layout.fillWidth: true
                text: I18n.lang === "es" ? "GRABACIÓN" : "RECORDING"
                font.family: Theme.fontDisplay
                font.pixelSize: Theme.fsCaption
                font.weight: Font.Bold
                font.letterSpacing: 0.8
                color: Theme.textSecondary
            }

            Rectangle {
                Layout.preferredWidth: audioRow.implicitWidth + 18
                Layout.preferredHeight: 26
                radius: height / 2
                color: CaptureService.includeSystemAudio ? Theme.accent : Theme.cardBackground
                opacity: CaptureService.hasWfRecorder ? 1.0 : 0.45

                RowLayout {
                    id: audioRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        font.family: Theme.iconFont
                        font.pixelSize: 12
                        color: CaptureService.includeSystemAudio ? Theme.textOnPrimary : Theme.textSecondary
                        text: CaptureService.includeSystemAudio ? "󰕾" : "󰖁"
                    }

                    Text {
                        text: I18n.lang === "es" ? "Audio del sistema" : "System audio"
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsCaption
                        font.weight: Font.Medium
                        color: CaptureService.includeSystemAudio ? Theme.textOnPrimary : Theme.textSecondary
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: CaptureService.hasWfRecorder
                    hoverEnabled: true
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: CaptureService.includeSystemAudio = !CaptureService.includeSystemAudio
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Repeater {
                model: root.recordOptions

                delegate: Rectangle {
                    required property var modelData
                    required property int index

                    Layout.fillWidth: true
                    Layout.preferredHeight: 60
                    radius: Theme.radiusL
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.label
                    color: modelData.enabled && recMouse.containsMouse
                           ? Theme.surfaceHigh
                           : Theme.cardBackground
                    opacity: modelData.enabled ? 1.0 : 0.45

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10

                        Text {
                            font.family: Theme.iconFont
                            font.pixelSize: 20
                            color: modelData.enabled ? Theme.error : Theme.textSecondary
                            text: modelData.icon
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                Layout.fillWidth: true
                                text: modelData.label
                                font.family: Theme.fontDisplay
                                font.pixelSize: Theme.fsLabel
                                font.weight: Font.DemiBold
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.sub
                                font.family: Theme.fontDisplay
                                font.pixelSize: Theme.fsCaption
                                color: CaptureService.hasWfRecorder ? Theme.textSecondary : Theme.error
                                elide: Text.ElideRight
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 20
                            Layout.preferredHeight: 18
                            radius: Theme.radiusS
                            color: Theme.itemHover

                            Text {
                                anchors.centerIn: parent
                                text: modelData.keyHint
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.fsCaption
                                font.weight: Font.DemiBold
                                color: Theme.textSecondary
                            }
                        }
                    }

                    MouseArea {
                        id: recMouse
                        anchors.fill: parent
                        enabled: modelData.enabled
                        hoverEnabled: true
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root._triggerOption(modelData)
                    }
                }
            }
        }
    }
}
