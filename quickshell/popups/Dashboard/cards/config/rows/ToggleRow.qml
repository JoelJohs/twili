import QtQuick
import QtQuick.Layouts
import "../../../../../"
import "ScrollHelper.js" as ScrollHelper

// Reusable toggle switch row with Tab focus and Accessible semantics.
Rectangle {
    id: root

    required property string label
    property string description: ""
    property bool checked: false
    property bool enabled: true
    property bool highlighted: false
    signal toggled(bool nextValue)

    function pulseHighlight(): void {
        root.highlighted = true;
        hlTimer.restart();
    }

    Timer {
        id: hlTimer
        interval: 900
        repeat: false
        onTriggered: root.highlighted = false
    }

    onActiveFocusChanged: if (activeFocus) ScrollHelper.ensureVisible(root)

    Layout.fillWidth: true
    implicitHeight: Math.max(44, rowLayout.implicitHeight + 14)
    radius: Theme.radiusM
    color: root.highlighted
        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
        : (root.activeFocus
            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.08)
            : (rowHover.hovered ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04) : "transparent"))
    border.color: (root.highlighted || root.activeFocus) ? Theme.accent : "transparent"
    border.width: (root.highlighted || root.activeFocus) ? 1 : 0

    activeFocusOnTab: root.enabled
    Accessible.role: Accessible.CheckBox
    Accessible.name: root.label
    Accessible.description: root.description
    Accessible.checked: root.checked

    function _activate(): void {
        if (!root.enabled) return;
        root.toggled(!root.checked);
    }

    Keys.onReturnPressed: function(ev) { root._activate(); ev.accepted = true; }
    Keys.onEnterPressed: function(ev) { root._activate(); ev.accepted = true; }
    Keys.onSpacePressed: function(ev) { root._activate(); ev.accepted = true; }

    HoverHandler { id: rowHover; enabled: root.enabled; cursorShape: Qt.PointingHandCursor }
    MouseArea {
        anchors.fill: parent
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: root._activate()
    }

    RowLayout {
        id: rowLayout
        anchors {
            fill: parent
            leftMargin: 10
            rightMargin: 10
            topMargin: 7
            bottomMargin: 7
        }
        spacing: 12
        opacity: root.enabled ? 1.0 : 0.45

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Text {
                Layout.fillWidth: true
                text: root.label
                font.family: Theme.fontDisplay
                font.pixelSize: Theme.fsLabel
                font.weight: Font.Medium
                color: Theme.textPrimary
                elide: Text.ElideRight
            }

            Text {
                visible: root.description !== ""
                Layout.fillWidth: true
                text: root.description
                font.family: Theme.fontDisplay
                font.pixelSize: Theme.fsCaption
                color: Theme.textMuted
                wrapMode: Text.WordWrap
            }
        }

        Rectangle {
            Layout.preferredWidth: 40
            Layout.preferredHeight: 22
            radius: height / 2
            color: root.checked ? Theme.accent : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
            Behavior on color { ColorAnimation { duration: Theme.animFast } }

            Rectangle {
                width: 16
                height: 16
                radius: height / 2
                anchors.verticalCenter: parent.verticalCenter
                x: root.checked ? parent.width - width - 3 : 3
                color: root.checked ? Theme.textOnPrimary : Theme.textPrimary
                Behavior on x { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
            }
        }
    }
}
