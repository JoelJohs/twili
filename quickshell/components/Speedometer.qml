import QtQuick
import "../"

// ============================================================
// Twili Shell - Speedometer Arc Gauge Component
// Radial arc meter with title label, percentage, and detail text.
// ============================================================

Item {
    id: root

    property string label: ""
    property real percent: 0.0 // 0.0 - 100.0
    property string centerText: "0%"
    property string bottomText: ""
    property bool active: true
    property color accentColor: Theme.accent
    property real size: 1.0

    implicitWidth: Math.round(130 * size)
    implicitHeight: Math.round(135 * size)

    // Top Label
    Text {
        id: nameLabel
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        text: root.label
        font.family: Theme.fontDisplay
        font.pixelSize: Math.max(8, Math.round(11 * root.size))
        font.bold: true
        color: root.active ? Theme.textSecondary : Theme.textMuted
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    // Arc Canvas
    Canvas {
        id: arc
        anchors {
            top: nameLabel.bottom
            topMargin: Math.round(4 * root.size)
            horizontalCenter: parent.horizontalCenter
        }
        width: Math.min(parent.width, parent.height - nameLabel.implicitHeight - 6)
        height: width

        readonly property real cx: width / 2
        readonly property real cy: height / 2
        readonly property real radius: width / 2 - Math.round(8 * root.size)
        readonly property real thickness: Math.max(4, Math.round(7 * root.size))

        readonly property real startAngle: 150 * Math.PI / 180
        readonly property real sweepAngle: 240 * Math.PI / 180

        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)

            var sa = arc.startAngle
            var sw = arc.sweepAngle

            // Track background arc
            ctx.beginPath()
            ctx.arc(arc.cx, arc.cy, arc.radius, sa, sa + sw, false)
            ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.08)
            ctx.lineWidth = arc.thickness
            ctx.lineCap = "round"
            ctx.stroke()

            // Fill arc
            var fillPct = root.active ? Math.max(0.0, Math.min(1.0, root.percent / 100.0)) : 0.0
            if (fillPct > 0.0) {
                ctx.beginPath()
                ctx.arc(arc.cx, arc.cy, arc.radius, sa, sa + sw * fillPct, false)
                ctx.strokeStyle = root.active
                    ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 1.0)
                    : Qt.rgba(1, 1, 1, 0.15)
                ctx.lineWidth = arc.thickness
                ctx.lineCap = "round"
                ctx.stroke()
            }
        }

        function _paint(): void {
            if (root.visible && arc.visible && arc.width > 0 && arc.height > 0) arc.requestPaint();
        }

        onVisibleChanged: _paint()

        Connections {
            target: root
            function onVisibleChanged() { arc._paint() }
            function onPercentChanged() { arc._paint() }
            function onActiveChanged() { arc._paint() }
            function onAccentColorChanged() { arc._paint() }
            function onSizeChanged() { arc._paint() }
        }
    }

    // Center Content
    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: arc.top
        width: arc.width
        height: arc.height

        Column {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: Math.round(4 * root.size)
            spacing: 1
            opacity: root.active ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 180 } }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.centerText
                font.family: Theme.fontDisplay
                font.pixelSize: Math.max(10, Math.round(17 * root.size))
                font.bold: true
                color: Theme.textPrimary
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.bottomText
                font.family: Theme.fontMono
                font.pixelSize: Math.max(7, Math.round(9 * root.size))
                color: Theme.textMuted
                visible: root.bottomText !== ""
            }
        }

        // Deactivated overlay
        Text {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: Math.round(4 * root.size)
            text: "Off"
            font.family: Theme.fontDisplay
            font.pixelSize: Math.max(8, Math.round(13 * root.size))
            font.bold: true
            color: Theme.textMuted
            opacity: root.active ? 0.0 : 1.0
            Behavior on opacity { NumberAnimation { duration: 180 } }
        }
    }
}
