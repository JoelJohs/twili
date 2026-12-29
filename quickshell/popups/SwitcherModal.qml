import QtQuick
import Quickshell.Widgets
import ".."
import "../services"

// Alt+Tab strip inside the center island: app icons plus the selected window title.
Item {
    id: root
    objectName: "switcher_panel"

    property int maxSafeWidth: 900
    readonly property int tile: 64
    readonly property int preferredWidth: Math.min(maxSafeWidth, Math.max(280, SwitcherService.windows.length * (tile + 8) + 24))
    readonly property int preferredHeight: tile + 56

    // Hyprland's release bind misses Alt going up while Tab is still down; the focused surface does not
    focus: true
    Component.onCompleted: forceActiveFocus()
    Keys.onReleased: event => { if (event.key === Qt.Key_Alt) SwitcherService.commit(); }
    Keys.onEscapePressed: Popups.close("switcher")

    ListView {
        id: strip
        anchors { top: parent.top; topMargin: 14; horizontalCenter: parent.horizontalCenter }
        width: Math.min(contentWidth, root.width - 24)
        height: root.tile
        orientation: ListView.Horizontal
        spacing: 8
        clip: true
        model: SwitcherService.windows
        currentIndex: SwitcherService.index
        highlightMoveDuration: Theme.animDurationFast

        delegate: Rectangle {
            id: tileItem
            required property var modelData
            required property int index
            width: root.tile
            height: root.tile
            radius: Theme.radiusL
            color: ListView.isCurrentItem ? Theme.itemSelected : "transparent"
            border.width: ListView.isCurrentItem ? 2 : 0
            border.color: Theme.accent
            Accessible.role: Accessible.Button
            Accessible.name: modelData.title

            IconImage {
                anchors.centerIn: parent
                visible: tileItem.modelData.icon !== ""
                implicitSize: 40
                source: tileItem.modelData.icon
            }
            Text {
                anchors.centerIn: parent
                visible: tileItem.modelData.icon === ""
                text: "󰣆"
                font.family: Theme.fontIcons
                font.pixelSize: 30
                color: Theme.accent
            }
            TapHandler {
                onTapped: {
                    SwitcherService.index = tileItem.index;
                    SwitcherService.commit();
                }
            }
        }
    }

    Text {
        anchors { top: strip.bottom; topMargin: 10; left: parent.left; right: parent.right; margins: 16 }
        horizontalAlignment: Text.AlignHCenter
        text: SwitcherService.windows[SwitcherService.index]?.title ?? ""
        textFormat: Text.PlainText
        font.family: Theme.fontDisplay
        font.pixelSize: Theme.fsBody
        font.weight: Font.Medium
        color: Theme.textPrimary
        elide: Text.ElideRight
    }
}
