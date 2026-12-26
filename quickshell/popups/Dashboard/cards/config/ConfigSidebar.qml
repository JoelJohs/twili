pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../../"

// ============================================================
// Twili Shell - ConfigSidebar (Driven by ConfigView.pages registry)
// ============================================================

Item {
    id: root

    property var pages: []
    property string currentPageId: ""
    signal pageSelected(string pageId)

    width: 210
    height: parent ? parent.height : 0

    Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: navCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: navCol
            width: parent.width
            spacing: 4

            Repeater {
                model: root.pages

                delegate: Rectangle {
                    id: pageItem
                    required property var modelData
                    readonly property bool isSelected: root.currentPageId === modelData.id

                    width: parent.width
                    height: 48
                    radius: 12
                    activeFocusOnTab: true
                    Accessible.role: Accessible.ListItem
                    Accessible.name: modelData.label + (modelData.description ? (" — " + modelData.description) : "")

                    color: isSelected
                        ? Theme.accent
                        : (itemHover.hovered ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08) : "transparent")
                    border.color: (activeFocus && !isSelected) ? Theme.accent : "transparent"
                    border.width: (activeFocus && !isSelected) ? 1 : 0
                    Behavior on color { ColorAnimation { duration: 120 } }

                    Keys.onReturnPressed: function(ev) { root.pageSelected(pageItem.modelData.id); ev.accepted = true; }
                    Keys.onEnterPressed: function(ev) { root.pageSelected(pageItem.modelData.id); ev.accepted = true; }
                    Keys.onSpacePressed: function(ev) { root.pageSelected(pageItem.modelData.id); ev.accepted = true; }

                    RowLayout {
                        anchors {
                            fill: parent
                            leftMargin: 12
                            rightMargin: 12
                        }
                        spacing: 10

                        Text {
                            text: pageItem.modelData.icon
                            font.family: Theme.iconFont
                            font.pixelSize: 15
                            color: pageItem.isSelected ? Theme.textOnPrimary : Theme.textSecondary
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                Layout.fillWidth: true
                                text: pageItem.modelData.label
                                font.family: Theme.fontDisplay
                                font.pixelSize: 12
                                font.bold: true
                                color: pageItem.isSelected ? Theme.textOnPrimary : Theme.textPrimary
                                elide: Text.ElideRight
                            }

                            Text {
                                visible: (pageItem.modelData.description || "") !== ""
                                Layout.fillWidth: true
                                text: pageItem.modelData.description || ""
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                color: pageItem.isSelected
                                    ? Qt.rgba(Theme.textOnPrimary.r, Theme.textOnPrimary.g, Theme.textOnPrimary.b, 0.80)
                                    : Theme.textMuted
                                elide: Text.ElideRight
                            }
                        }
                    }

                    HoverHandler { id: itemHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.pageSelected(pageItem.modelData.id)
                    }
                }
            }
        }
    }
}
