// qmllint disable uncreatable-type
import QtQuick
import Quickshell
import Quickshell.Wayland
import "."
import "services"
import "components"

// ============================================================
// Twili Shell - DesktopClock (41.2)
// Bottom-layer two-line desktop clock & date, one per monitor (same signature as the lock screen).
// - Only on workspaces without windows; its timer stops while hidden.
// - No focus, no pointer input (empty mask: Region {}).
// - Updates once per minute aligned to :00 (avoids blur.xray churn).
// - Hidden in gamer mode or when disabled in Appearance settings.
// - Uses theme text color with crisp short shadow (no blur, >= 3:1 on black/white).
// ============================================================

PanelWindow {
    id: root
    objectName: "desktop_clock_window"

    EmptyWorkspace { id: ws; screen: root.screen }

    readonly property string monitorName: root.screen ? root.screen.name : ""
    readonly property int digitSize: Math.round((root.screen ? root.screen.height : 1080) * 0.17)
    readonly property bool shouldShow: ConfigService.desktopClockEnabled
        && ws.empty
        && !ConfigService.gamerModeActive
        && !ShellState.screenLocked

    WlrLayershell.namespace: "twili:desktop-clock"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: root.shouldShow

    // Never intercepts mouse clicks outside edit mode; in edit mode, only the clock box captures drags
    mask: Region {
        item: ConfigService.desktopEditMode ? clockBox : null
    }

    property date now: new Date()

    function formatDateLine(d: date): string {
        if (I18n.lang === "en") {
            var daysEn = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
            var monthsEn = ["January", "February", "March", "April", "May", "June",
                            "July", "August", "September", "October", "November", "December"];
            return daysEn[d.getDay()] + ", " + monthsEn[d.getMonth()] + " " + d.getDate();
        }
        var daysEs = ["Domingo", "Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado"];
        var monthsEs = ["enero", "febrero", "marzo", "abril", "mayo", "junio",
                        "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"];
        return daysEs[d.getDay()] + ", " + d.getDate() + " de " + monthsEs[d.getMonth()];
    }

    function scheduleNextMinute(): void {
        var d = new Date();
        root.now = d;
        var msToNext = (60 - d.getSeconds()) * 1000 - d.getMilliseconds() + 50;
        minuteTimer.interval = Math.max(1000, msToNext);
        if (root.shouldShow) minuteTimer.restart();
    }

    Timer {
        id: minuteTimer
        interval: 60000
        repeat: false
        onTriggered: root.scheduleNextMinute()
    }

    onShouldShowChanged: {
        if (root.shouldShow) {
            root.scheduleNextMinute();
        } else {
            minuteTimer.stop();
        }
    }

    Component.onCompleted: {
        if (root.shouldShow) root.scheduleNextMinute();
    }

    // The clock sits on the wallpaper, so its ink follows the wallpaper, not the light/dark mode
    readonly property bool lightInk: Theme.wallpaperLuma < 0 ? Theme.isDark : Theme.wallpaperLuma < 0.5
    readonly property color ink: lightInk ? "#f2f2f5" : "#17171c"
    readonly property color accentInk: Theme.isDark === lightInk ? Theme.accent : (lightInk ? Qt.lighter(Theme.accent, 1.6) : Qt.darker(Theme.accent, 2.0))
    readonly property color shadowColor: lightInk ? Qt.rgba(0.05, 0.05, 0.08, 0.82) : Qt.rgba(0.97, 0.97, 0.99, 0.55)

    Item {
        id: clockBox
        objectName: "desktop_clock_box"

        property bool dragging: false
        property real dragX: 0
        property real dragY: 0

        width: Math.max(220, clockCol.implicitWidth + 12)
        height: Math.max(84, clockCol.implicitHeight + 10)

        readonly property real defaultX: Theme.borderWidth + ConfigService.hyprGapsOut + 8
        readonly property real defaultY: Math.max(0, root.height - height - (Theme.borderWidth + ConfigService.hyprGapsOut + 6))
        readonly property var resolvedPos: ConfigService.resolveWidgetPos(
            ConfigService.desktopWidgetPositions,
            root.monitorName,
            "clock",
            root.width,
            root.height,
            width,
            height,
            defaultX,
            defaultY
        )

        x: dragging ? dragX : resolvedPos.x
        y: dragging ? dragY : resolvedPos.y

        Column {
            id: clockCol
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            spacing: 2
            opacity: root.shouldShow ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: Theme.animDurationSlow; easing.type: Easing.OutCubic } }

            Column {
                spacing: -Math.round(root.digitSize * 0.175)

                Text {
                    objectName: "desktop_clock_hours"
                    text: Qt.formatDateTime(root.now, "HH")
                    font.family: Theme.fontDisplay
                    font.pixelSize: root.digitSize
                    font.weight: Font.Bold
                    lineHeight: 0.90
                    color: root.ink
                    style: Text.Outline
                    styleColor: root.shadowColor
                }

                Text {
                    objectName: "desktop_clock_minutes"
                    text: Qt.formatDateTime(root.now, "mm")
                    font.family: Theme.fontDisplay
                    font.pixelSize: root.digitSize
                    font.weight: Font.Light
                    lineHeight: 0.90
                    color: root.accentInk
                    style: Text.Outline
                    styleColor: root.shadowColor
                }
            }

            Text {
                objectName: "desktop_clock_date"
                text: root.formatDateLine(root.now)
                font.family: Theme.fontDisplay
                font.pixelSize: Theme.fsHeading
                font.weight: Font.Medium
                color: root.ink
                style: Text.Outline
                styleColor: root.shadowColor
            }
        }

        // Edit-mode drag handle overlay
        Rectangle {
            id: clockEditFrame
            objectName: "desktop_clock_drag_overlay"
            anchors.fill: parent
            anchors.margins: -8
            visible: ConfigService.desktopEditMode
            radius: Theme.cornerRadius
            color: clockBox.dragging
                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                : (clockDragArea.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.09) : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.12))
            border.width: clockBox.dragging ? 2 : 1.5
            border.color: clockBox.dragging ? Theme.accent : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.7)

            Rectangle {
                anchors { top: parent.top; right: parent.right; margins: 8 }
                implicitWidth: clockTagRow.implicitWidth + 14
                implicitHeight: 24
                radius: height / 2
                color: Theme.accent

                Row {
                    id: clockTagRow
                    anchors.centerIn: parent
                    spacing: 5
                    Text {
                        text: "󰆾"
                        font.family: Theme.fontIcons
                        font.pixelSize: 12
                        color: Theme.textOnPrimary
                    }
                    Text {
                        text: I18n.lang === "es" ? "Reloj" : "Clock"
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsCaption
                        font.bold: true
                        color: Theme.textOnPrimary
                    }
                }
            }

            MouseArea {
                id: clockDragArea
                anchors.fill: parent
                enabled: ConfigService.desktopEditMode
                hoverEnabled: true
                cursorShape: clockBox.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                property real grabOffsetX: 0
                property real grabOffsetY: 0

                onPressed: function(mouse) {
                    var p = mapToItem(root.contentItem, mouse.x, mouse.y);
                    grabOffsetX = p.x - clockBox.x;
                    grabOffsetY = p.y - clockBox.y;
                    clockBox.dragX = clockBox.x;
                    clockBox.dragY = clockBox.y;
                    clockBox.dragging = true;
                }
                onPositionChanged: function(mouse) {
                    if (!clockBox.dragging) return;
                    var p = mapToItem(root.contentItem, mouse.x, mouse.y);
                    var c = ConfigService.snapWidgetPos(
                        p.x - grabOffsetX,
                        p.y - grabOffsetY,
                        root.width,
                        root.height,
                        clockBox.width,
                        clockBox.height
                    );
                    clockBox.dragX = c.x;
                    clockBox.dragY = c.y;
                }
                function finishDrag() {
                    if (!clockBox.dragging) return;
                    clockBox.dragging = false;
                    ConfigService.setWidgetPos(root.monitorName, "clock", clockBox.dragX, clockBox.dragY, root.width, root.height);
                }
                onReleased: finishDrag()
                onCanceled: finishDrag()
            }
        }
    }
}
