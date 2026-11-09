import QtQuick
import "../"

Rectangle {
    id: root
    width: 24
    height: 24
    radius: 4
    
    color: hover.hovered ? Theme.itemHover : "transparent"
    
    property string text: "" 
    property color textColor: Theme.textPrimary
    signal clicked()

    Text {
        anchors.centerIn: parent
        text: root.text
        color: hover.hovered ? Theme.accent : root.textColor
        font.family: Theme.iconFont
        font.pixelSize: 14
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }
    
    MouseArea {
        anchors.fill: parent
        onClicked: root.clicked()
    }
}
