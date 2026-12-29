// qmllint disable uncreatable-type
import QtQuick
import Quickshell
import Quickshell.Wayland
import "."
import "services"

// ============================================================
// Twili Shell - DesktopClock (41.2)
// Bottom-layer desktop clock & single-line date, one per monitor.
// - No focus, no pointer input (empty mask: Region {}).
// - Updates once per minute aligned to :00 (avoids blur.xray churn).
// - Hidden in gamer mode or when disabled in Appearance settings.
// - Uses theme text color with crisp short shadow (no blur, >= 3:1 on black/white).
// ============================================================

PanelWindow {
    id: root
    objectName: "desktop_clock_window"

    readonly property bool shouldShow: ConfigService.desktopClockEnabled
        && !ConfigService.gamerModeActive
        && !ShellState.screenLocked

    WlrLayershell.namespace: "twili:desktop-clock"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        left: true
        bottom: true
    }

    margins {
        left: Theme.borderWidth + ConfigService.hyprGapsOut + 8
        bottom: Theme.borderWidth + ConfigService.hyprGapsOut + 6
    }

    color: "transparent"
    visible: root.shouldShow
    implicitWidth: Math.max(220, clockCol.implicitWidth + 12)
    implicitHeight: Math.max(84, clockCol.implicitHeight + 10)

    // Never intercepts mouse clicks
    mask: Region {}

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

    // Crisp short shadow color contrasting with Theme.textPrimary (no blur)
    readonly property color shadowColor: Theme.isDark
        ? Qt.rgba(0.05, 0.05, 0.08, 0.82)
        : Qt.rgba(0.97, 0.97, 0.99, 0.88)

    Column {
        id: clockCol
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        spacing: 2

        Text {
            objectName: "desktop_clock_time"
            text: Qt.formatDateTime(root.now, "HH:mm")
            font.family: Theme.fontDisplay
            font.pixelSize: 64
            font.weight: Font.Bold
            color: Theme.textPrimary
            style: Text.Outline
            styleColor: root.shadowColor
        }

        Text {
            objectName: "desktop_clock_date"
            text: root.formatDateLine(root.now)
            font.family: Theme.fontDisplay
            font.pixelSize: Theme.fsTitle
            font.weight: Font.Medium
            color: Theme.textPrimary
            style: Text.Outline
            styleColor: root.shadowColor
        }
    }
}
