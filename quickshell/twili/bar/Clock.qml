import QtQuick
import QtQuick.Layouts
import "../theme"

RowLayout {
    id: root

    property string timeString: ""
    property string dateString: ""

    function updateTime() {
        let now = new Date();
        timeString = Qt.formatTime(now, "HH:mm");
        dateString = Qt.formatDate(now, "ddd dd MMM");
    }

    Timer {
        id: clockTimer
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.updateTime()
    }

    Text {
        text: root.dateString
        color: Theme.on_surface_variant
        font.pixelSize: 12
    }

    Text {
        text: "·"
        color: Theme.outline
        font.pixelSize: 12
    }

    Text {
        text: root.timeString
        color: Theme.on_surface
        font.pixelSize: 12
        font.bold: true
    }
}
