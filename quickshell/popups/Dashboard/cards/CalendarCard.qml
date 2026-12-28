import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../../"

// ============================================================
// Twili Shell - Bento CalendarCard
// Interactive month navigator with localized day matrix.
// ============================================================

Rectangle {
    id: root

    radius: Theme.cornerRadius
    color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.03)
    border.width: 0
    clip: true

    property int viewMonth: new Date().getMonth()
    property int viewYear: new Date().getFullYear()

    function prevMonth(): void {
        if (root.viewMonth === 0) {
            root.viewMonth = 11;
            root.viewYear--;
        } else {
            root.viewMonth--;
        }
    }

    function nextMonth(): void {
        if (root.viewMonth === 11) {
            root.viewMonth = 0;
            root.viewYear++;
        } else {
            root.viewMonth++;
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 6

        // Month Navigation Header
        RowLayout {
            Layout.fillWidth: true

            Text {
                text: "‹"
                font.pixelSize: Theme.fsHeading
                font.bold: true
                color: prevMouse.containsMouse ? Theme.accent : Theme.textMuted
                MouseArea {
                    id: prevMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.prevMonth()
                }
            }

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: I18n.formatDate(new Date(root.viewYear, root.viewMonth, 1), "MMMM yyyy").toUpperCase()
                font.family: Theme.fontDisplay
                font.pixelSize: Theme.fsCaption
                font.bold: true
                color: Theme.accent
            }

            Text {
                text: "›"
                font.pixelSize: Theme.fsHeading
                font.bold: true
                color: nextMouse.containsMouse ? Theme.accent : Theme.textMuted
                MouseArea {
                    id: nextMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.nextMonth()
                }
            }
        }

        // Days of week header
        RowLayout {
            Layout.fillWidth: true
            spacing: 2

            Repeater {
                model: (I18n.lang === "es") ? ["D", "L", "M", "M", "J", "V", "S"] : ["S", "M", "T", "W", "T", "F", "S"]
                delegate: Text {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.fsCaption
                    font.bold: true
                    color: Theme.textMuted
                }
            }
        }

        // Calendar Grid Matrix (7 columns, 5-6 rows: 35 or 42 cells)
        GridLayout {
            id: grid
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: 7
            rows: 5
            rowSpacing: 2
            columnSpacing: 2

            readonly property int firstDayOfWeek: new Date(root.viewYear, root.viewMonth, 1).getDay()
            readonly property int daysInMonth: new Date(root.viewYear, root.viewMonth + 1, 0).getDate()
            readonly property int daysInPrevMonth: new Date(root.viewYear, root.viewMonth, 0).getDate()

            Repeater {
                model: 35
                delegate: Rectangle {
                    required property int index
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: Theme.radiusS

                    readonly property int dayOffset: index - grid.firstDayOfWeek + 1
                    readonly property bool isCurrentMonthDay: dayOffset >= 1 && dayOffset <= grid.daysInMonth
                    readonly property bool isPrevMonthDay: dayOffset < 1
                    readonly property bool isNextMonthDay: dayOffset > grid.daysInMonth

                    readonly property int displayDay: {
                        if (isCurrentMonthDay) return dayOffset;
                        if (isPrevMonthDay) return grid.daysInPrevMonth + dayOffset;
                        return dayOffset - grid.daysInMonth;
                    }

                    readonly property bool isToday: isCurrentMonthDay &&
                                                    (dayOffset === new Date().getDate()) &&
                                                    (root.viewMonth === new Date().getMonth()) &&
                                                    (root.viewYear === new Date().getFullYear())

                    color: isToday ? Theme.accent : (hoverMouse.containsMouse && isCurrentMonthDay ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12) : "transparent")

                    Text {
                        anchors.centerIn: parent
                        text: parent.displayDay
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fsCaption
                        font.bold: parent.isToday
                        color: parent.isToday ? Theme.textOnPrimary : (parent.isCurrentMonthDay ? Theme.textPrimary : Qt.rgba(Theme.textMuted.r, Theme.textMuted.g, Theme.textMuted.b, 0.4))
                    }

                    MouseArea {
                        id: hoverMouse
                        anchors.fill: parent
                        hoverEnabled: parent.isCurrentMonthDay
                    }
                }
            }
        }
    }
}
