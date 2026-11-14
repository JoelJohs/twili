import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../../"
import "../../../services"

// ============================================================
// Twili Shell - Bento DigitalClockCard Multimodo
// Stacked digits (HH / mm :ss) with bottom pill mode switcher.
// Matches Brain_Shell reference layout.
// ============================================================

Rectangle {
    id: root

    radius: Theme.cornerRadius
    color: Theme.cardBackground
    border.color: Theme.cardBorder
    border.width: 1
    clip: true

    property date currentTime: new Date()
    property string activeMode: "clock" // "clock" | "timer" | "alarm" | "stopwatch"

    Timer {
        interval: 1000
        repeat: true
        running: root.visible
        onTriggered: root.currentTime = new Date()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 6

        // ── Main Content Area (per mode) ──────────────────────
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // ── Mode 1: CLOCK (Stacked Digits with Diagonal Offset) ──
            Item {
                anchors.fill: parent
                visible: root.activeMode === "clock"

                Row {
                    anchors.centerIn: parent
                    spacing: 12

                    Item {
                        anchors.verticalCenter: parent.verticalCenter
                        readonly property int charOffset: 38
                        width: hhText.implicitWidth + charOffset
                        height: hhText.implicitHeight + mmText.implicitHeight - 14

                        Text {
                            id: hhText
                            anchors.left: parent.left
                            anchors.top: parent.top
                            text: Qt.formatDateTime(root.currentTime, "HH")
                            font.family: Theme.fontDisplay
                            font.pixelSize: 66
                            font.bold: true
                            font.letterSpacing: -4
                            color: Theme.textPrimary
                        }

                        Text {
                            id: mmText
                            anchors.left: parent.left
                            anchors.leftMargin: parent.charOffset
                            anchors.top: hhText.bottom
                            anchors.topMargin: -14
                            text: Qt.formatDateTime(root.currentTime, "mm")
                            font.family: Theme.fontDisplay
                            font.pixelSize: 66
                            font.bold: true
                            font.letterSpacing: -4
                            color: Theme.accent
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Qt.formatDateTime(root.currentTime, "ss")
                        font.family: Theme.fontMono
                        font.pixelSize: 20
                        font.bold: true
                        color: Theme.textMuted
                    }
                }
            }

            // ── Mode 2: TIMER ─────────────────────────────────
            ColumnLayout {
                anchors.centerIn: parent
                visible: root.activeMode === "timer"
                spacing: 6

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: TimerService.formattedTimerRemaining
                    font.family: Theme.fontMono
                    font.pixelSize: 36
                    font.bold: true
                    color: TimerService.timerRemaining === 0 ? Theme.error : Theme.textPrimary
                }

                // Quick Presets
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 6
                    visible: !TimerService.isTimerRunning

                    Repeater {
                        model: [
                            { label: "1m", sec: 60 },
                            { label: "5m", sec: 300 },
                            { label: "10m", sec: 600 },
                            { label: "25m", sec: 1500 }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            implicitWidth: 36
                            implicitHeight: 20
                            radius: 5
                            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
                            Text {
                                anchors.centerIn: parent
                                text: parent.modelData.label
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.accent
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: TimerService.setTimerDuration(parent.modelData.sec)
                            }
                        }
                    }
                }

                // Start/Pause/Reset Controls
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 10

                    Rectangle {
                        implicitWidth: 64
                        implicitHeight: 24
                        radius: 6
                        color: Theme.accent
                        Text {
                            anchors.centerIn: parent
                            text: TimerService.isTimerRunning ? "Pause" : "Start"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.textOnPrimary
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (TimerService.isTimerRunning) TimerService.pauseTimer();
                                else TimerService.startTimer();
                            }
                        }
                    }

                    Rectangle {
                        implicitWidth: 54
                        implicitHeight: 24
                        radius: 6
                        color: Qt.rgba(Theme.textSecondary.r, Theme.textSecondary.g, Theme.textSecondary.b, 0.15)
                        Text {
                            anchors.centerIn: parent
                            text: "Reset"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.textPrimary
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: TimerService.resetTimer()
                        }
                    }
                }
            }

            // ── Mode 3: ALARMS ────────────────────────────────
            ColumnLayout {
                anchors.fill: parent
                visible: root.activeMode === "alarm"
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "Alarms (" + TimerService.alarms.length + ")"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 11
                        font.bold: true
                        color: Theme.textPrimary
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        implicitWidth: 20
                        implicitHeight: 20
                        radius: 4
                        color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.15)
                        Text {
                            anchors.centerIn: parent
                            text: "+"
                            font.pixelSize: 14
                            font.bold: true
                            color: Theme.accent
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                var now = new Date();
                                var hh = (now.getHours() + 1) % 24;
                                var timeStr = (hh < 10 ? "0" + hh : hh) + ":00";
                                TimerService.addAlarm(timeStr, "Alarm " + (TimerService.alarms.length + 1));
                            }
                        }
                    }
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    model: TimerService.alarms
                    spacing: 4

                    delegate: Rectangle {
                        required property var modelData
                        width: ListView.view.width
                        height: 26
                        radius: 5
                        color: Qt.rgba(Theme.cardBorder.r, Theme.cardBorder.g, Theme.cardBorder.b, 0.1)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 8

                            Text {
                                text: modelData.time
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                font.bold: true
                                color: modelData.enabled ? Theme.textPrimary : Theme.textMuted
                            }

                            Text {
                                text: modelData.label
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                color: Theme.textSecondary
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }

                            // Toggle
                            Rectangle {
                                implicitWidth: 28
                                implicitHeight: 16
                                radius: 8
                                color: modelData.enabled ? Theme.accent : Qt.rgba(Theme.textMuted.r, Theme.textMuted.g, Theme.textMuted.b, 0.3)
                                Rectangle {
                                    width: 12; height: 12; radius: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: modelData.enabled ? 14 : 2
                                    color: "#ffffff"
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: TimerService.toggleAlarm(modelData.id)
                                }
                            }

                            // Delete
                            Text {
                                text: "✕"
                                font.pixelSize: 10
                                color: delM.containsMouse ? Theme.error : Theme.textMuted
                                MouseArea {
                                    id: delM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: TimerService.removeAlarm(modelData.id)
                                }
                            }
                        }
                    }
                }
            }

            // ── Mode 4: STOPWATCH ─────────────────────────────
            ColumnLayout {
                anchors.centerIn: parent
                visible: root.activeMode === "stopwatch"
                spacing: 8

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: TimerService.formattedStopwatch
                    font.family: Theme.fontMono
                    font.pixelSize: 34
                    font.bold: true
                    color: Theme.textPrimary
                }

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 10

                    Rectangle {
                        implicitWidth: 64
                        implicitHeight: 24
                        radius: 6
                        color: Theme.accent
                        Text {
                            anchors.centerIn: parent
                            text: TimerService.isStopwatchRunning ? "Pause" : "Start"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.textOnPrimary
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (TimerService.isStopwatchRunning) TimerService.pauseStopwatch();
                                else TimerService.startStopwatch();
                            }
                        }
                    }

                    Rectangle {
                        implicitWidth: 54
                        implicitHeight: 24
                        radius: 6
                        color: Qt.rgba(Theme.textSecondary.r, Theme.textSecondary.g, Theme.textSecondary.b, 0.15)
                        Text {
                            anchors.centerIn: parent
                            text: "Reset"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.textPrimary
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: TimerService.resetStopwatch()
                        }
                    }
                }
            }
        }

        // ── Bottom Mode Switcher Pill Bar ─────────────────────
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 12

            Repeater {
                model: [
                    { id: "clock", icon: "󰥔", label: "Clock" },
                    { id: "timer", icon: "󰔚", label: "Timer" },
                    { id: "alarm", icon: "󰂞", label: "Alarm" },
                    { id: "stopwatch", icon: "󱎫", label: "Stopwatch" }
                ]

                delegate: Rectangle {
                    required property var modelData
                    readonly property bool isSelected: root.activeMode === modelData.id
                    implicitWidth: modePillRow.implicitWidth + 20
                    implicitHeight: 28
                    radius: 14
                    color: isSelected ? Theme.accent : (modeM.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
                    Behavior on color { ColorAnimation { duration: 120 } }

                    RowLayout {
                        id: modePillRow
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            font.family: "Symbols Nerd Font"
                            font.pixelSize: 12
                            color: parent.parent.isSelected ? Theme.textOnPrimary : Theme.textMuted
                            text: parent.parent.modelData.icon
                        }

                        Text {
                            text: parent.parent.modelData.label
                            font.family: Theme.fontDisplay
                            font.pixelSize: 11
                            font.bold: parent.parent.isSelected
                            color: parent.parent.isSelected ? Theme.textOnPrimary : Theme.textMuted
                        }
                    }

                    MouseArea {
                        id: modeM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeMode = parent.modelData.id
                    }
                }
            }
        }
    }
}
