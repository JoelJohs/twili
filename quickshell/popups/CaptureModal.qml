import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."
import "../services"

// ============================================================
// Twili Shell - CaptureModal (Captura, OCR y Grabación)
// Bento Liquid Glass modal with 250 ms anti-self-capture delay,
// tool availability degradation, and keyboard shortcuts [1-4].
// ============================================================

PanelWindow {
    id: root

    WlrLayershell.namespace: "twili:capture"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: Popups.captureOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: Popups.captureOpen

    mask: Region {
        item: Popups.captureOpen ? backdropArea : null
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
            label: I18n.lang === "es" ? "Grabar Región" : "Record Region",
            sub: CaptureService.hasWfRecorder
                 ? (I18n.lang === "es" ? "Área MP4" : "Area MP4")
                 : (I18n.lang === "es" ? "Falta wf-recorder" : "Missing wf-recorder"),
            keyHint: "5",
            enabled: CaptureService.hasWfRecorder && !CaptureService.isRecording
        },
        {
            id: "record-screen",
            icon: "󰻂",
            label: I18n.lang === "es" ? "Grabar Pantalla" : "Record Screen",
            sub: CaptureService.hasWfRecorder
                 ? (I18n.lang === "es" ? "Monitor MP4" : "Monitor MP4")
                 : (I18n.lang === "es" ? "Falta wf-recorder" : "Missing wf-recorder"),
            keyHint: "6",
            enabled: CaptureService.hasWfRecorder && !CaptureService.isRecording
        }
    ]

    function open(): void {
        Popups.closeAll();
        Popups.captureOpen = true;
    }

    function close(): void {
        Popups.captureOpen = false;
    }

    function toggle(): void {
        if (Popups.captureOpen) {
            close();
        } else {
            open();
        }
    }

    function _triggerOption(opt): void {
        if (!opt || !opt.enabled) return;
        CaptureService.triggerCapture(opt.id, CaptureService.includeSystemAudio);
    }

    Connections {
        target: Popups
        function onCaptureOpenChanged() {
            if (Popups.captureOpen) {
                keyCatcher.forceActiveFocus();
            }
        }
    }

    Item {
        id: backdropArea
        anchors.fill: parent

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.38)
            opacity: Popups.captureOpen ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }

        Item {
            id: keyCatcher
            anchors.fill: parent
            focus: Popups.captureOpen

            Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Escape) {
                    root.close();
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
        }

        // ── Bento Liquid Glass Modal Card ──────────────────────────
        Rectangle {
            id: modalCard
            width: Math.min(parent.width - 48, 560)
            height: mainCol.implicitHeight + 36
            anchors.centerIn: parent
            radius: Theme.cornerRadius
            color: Theme.surfaceContainer
            border.width: 1
            border.color: Theme.cardBorder

            // 1px specular top bevel (Liquid Glass)
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Theme.cornerRadius
                anchors.rightMargin: Theme.cornerRadius
                height: 1
                color: Qt.rgba(1, 1, 1, 0.22)
            }

            // Swallow clicks inside the card
            MouseArea {
                anchors.fill: parent
                onClicked: function(mouse) { mouse.accepted = true; }
            }

            ColumnLayout {
                id: mainCol
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 18
                spacing: 14

                // ── Header ─────────────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 32
                        radius: 10
                        color: Theme.surfaceHigh
                        border.width: 1
                        border.color: Theme.cardBorder

                        Text {
                            anchors.centerIn: parent
                            font.family: "Symbols Nerd Font"
                            font.pixelSize: 16
                            color: Theme.accent
                            text: "󰹑"
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        Text {
                            text: I18n.lang === "es" ? "Captura, OCR y Grabación" : "Capture, OCR & Recording"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                            color: Theme.textPrimary
                        }

                        Text {
                            text: I18n.lang === "es"
                                  ? "El modal se oculta 250 ms antes de capturar"
                                  : "Modal hides 250 ms before capture"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 11
                            color: Theme.textSecondary
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 28
                        radius: 8
                        color: closeMouse.containsMouse ? Theme.surfaceHigh : Theme.surfaceLow
                        border.width: 1
                        border.color: Theme.cardBorder

                        Text {
                            anchors.centerIn: parent
                            font.family: "Symbols Nerd Font"
                            font.pixelSize: 13
                            color: Theme.textSecondary
                            text: "󰅖"
                        }

                        MouseArea {
                            id: closeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.close()
                        }
                    }
                }

                // ── Active Recording Banner (when recording) ───────
                Rectangle {
                    visible: CaptureService.isRecording
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    radius: 12
                    color: Theme.surfaceLow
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
                            radius: 5
                            color: Theme.error
                        }

                        Text {
                            Layout.fillWidth: true
                            text: (I18n.lang === "es" ? "Grabación en curso · " : "Recording active · ") + CaptureService.elapsedText
                            font.family: Theme.fontDisplay
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: Theme.textPrimary
                        }

                        Rectangle {
                            Layout.preferredWidth: stopLabel.implicitWidth + 20
                            Layout.preferredHeight: 28
                            radius: 8
                            color: stopBtnMouse.containsMouse ? Theme.error : Theme.surfaceHigh
                            border.width: 1
                            border.color: Theme.error

                            Text {
                                id: stopLabel
                                anchors.centerIn: parent
                                text: I18n.lang === "es" ? "󰓛 Detener" : "󰓛 Stop"
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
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
                                    root.close();
                                }
                            }
                        }
                    }
                }

                // ── Section 1: Capture & OCR ───────────────────────
                Text {
                    text: I18n.lang === "es" ? "CAPTURA Y TEXTO" : "CAPTURE & TEXT"
                    font.family: Theme.fontDisplay
                    font.pixelSize: 10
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
                            Layout.preferredHeight: 96
                            radius: 12
                            color: modelData.enabled && capMouse.containsMouse
                                   ? Theme.surfaceHigh
                                   : Theme.surfaceLow
                            border.width: 1
                            border.color: modelData.enabled && capMouse.containsMouse
                                          ? Theme.accent
                                          : Theme.cardBorder
                            opacity: modelData.enabled ? 1.0 : 0.45

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true

                                    Text {
                                        font.family: "Symbols Nerd Font"
                                        font.pixelSize: 20
                                        color: modelData.enabled ? Theme.accent : Theme.textSecondary
                                        text: modelData.icon
                                    }

                                    Item { Layout.fillWidth: true }

                                    Rectangle {
                                        Layout.preferredWidth: 20
                                        Layout.preferredHeight: 18
                                        radius: 5
                                        color: Theme.surfaceContainer
                                        border.width: 1
                                        border.color: Theme.cardBorder

                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.keyHint
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 10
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
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    color: Theme.textPrimary
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.sub
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 10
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
                        text: I18n.lang === "es" ? "GRABACIÓN DE PANTALLA" : "SCREEN RECORDING"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        font.letterSpacing: 0.8
                        color: Theme.textSecondary
                    }

                    // Audio toggle pill
                    Rectangle {
                        Layout.preferredWidth: audioRow.implicitWidth + 18
                        Layout.preferredHeight: 26
                        radius: 13
                        color: CaptureService.includeSystemAudio ? Theme.accent : Theme.surfaceLow
                        border.width: 1
                        border.color: CaptureService.includeSystemAudio ? Theme.accent : Theme.cardBorder
                        opacity: CaptureService.hasWfRecorder ? 1.0 : 0.45

                        RowLayout {
                            id: audioRow
                            anchors.centerIn: parent
                            spacing: 5

                            Text {
                                font.family: "Symbols Nerd Font"
                                font.pixelSize: 12
                                color: CaptureService.includeSystemAudio ? Theme.textOnPrimary : Theme.textSecondary
                                text: CaptureService.includeSystemAudio ? "󰕾" : "󰖁"
                            }

                            Text {
                                text: I18n.lang === "es" ? "Audio del sistema" : "System audio"
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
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
                            Layout.preferredHeight: 62
                            radius: 12
                            color: modelData.enabled && recMouse.containsMouse
                                   ? Theme.surfaceHigh
                                   : Theme.surfaceLow
                            border.width: 1
                            border.color: modelData.enabled && recMouse.containsMouse
                                          ? Theme.accent
                                          : Theme.cardBorder
                            opacity: modelData.enabled ? 1.0 : 0.45

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 10

                                Text {
                                    font.family: "Symbols Nerd Font"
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
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                        color: Theme.textPrimary
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.sub
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 10
                                        color: CaptureService.hasWfRecorder ? Theme.textSecondary : Theme.error
                                        elide: Text.ElideRight
                                    }
                                }

                                Rectangle {
                                    Layout.preferredWidth: 20
                                    Layout.preferredHeight: 18
                                    radius: 5
                                    color: Theme.surfaceContainer
                                    border.width: 1
                                    border.color: Theme.cardBorder

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.keyHint
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 10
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
    }
}
