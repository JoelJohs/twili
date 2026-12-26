import QtQuick
import Quickshell
import Quickshell.Widgets
import "../"
import "../services"

// Circular user avatar clipped by ClippingRectangle with mipmap downscaling and initial fallback.
ClippingRectangle {
    id: root

    property real size: 56
    property string source: ConfigService.avatarSource
    property string fallbackText: (Quickshell.env("USER") || "U").slice(0, 1).toUpperCase()
    property string fallbackFontFamily: Theme.fontDisplay
    property real fallbackPixelSize: Math.round(size * 0.38)
    property real borderWidth: 2
    property color borderColor: Theme.accent
    property color fallbackBg: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)

    readonly property int imageStatus: avatarImg.status
    readonly property bool ready: avatarImg.status === Image.Ready

    implicitWidth: size
    implicitHeight: size
    width: size
    height: size
    radius: size / 2
    color: fallbackBg
    border.width: borderWidth
    border.color: borderColor
    contentUnderBorder: true

    Image {
        id: avatarImg
        anchors.fill: parent
        source: root.source
        fillMode: Image.PreserveAspectCrop
        mipmap: true
        smooth: true
        asynchronous: true
        visible: status === Image.Ready
    }

    Text {
        anchors.centerIn: parent
        visible: !root.ready
        text: root.fallbackText
        font.family: root.fallbackFontFamily
        font.pixelSize: root.fallbackPixelSize
        font.bold: true
        color: Theme.accent
    }
}
