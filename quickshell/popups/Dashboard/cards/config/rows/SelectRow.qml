import QtQuick
import QtQuick.Layouts
import "../../../../../"
import "ScrollHelper.js" as ScrollHelper

// Reusable segmented choice row with Tab focus, Left/Right arrows, and Accessible semantics.
Rectangle {
    id: root

    required property string label
    property string description: ""
    property var options: [] // [{ value, label, icon? }]
    property var currentValue: null
    property bool enabled: true
    property bool highlighted: false
    signal selected(var nextValue)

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
    implicitHeight: mainCol.implicitHeight + 14
    radius: Theme.radiusM
    color: root.highlighted
        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
        : (root.activeFocus ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.08) : "transparent")
    border.color: (root.highlighted || root.activeFocus) ? Theme.accent : "transparent"
    border.width: (root.highlighted || root.activeFocus) ? 1 : 0

    activeFocusOnTab: root.enabled
    Accessible.role: Accessible.List
    Accessible.name: root.label
    Accessible.description: root.description

    function _cycle(dir: int): void {
        if (!root.enabled || !root.options || root.options.length === 0) return;
        var idx = -1;
        for (var i = 0; i < root.options.length; i++) {
            if (root.options[i].value === root.currentValue) { idx = i; break; }
        }
        var next = idx + dir;
        while (next >= 0 && next < root.options.length) {
            if (!root.options[next].disabled) {
                root.selected(root.options[next].value);
                return;
            }
            next += dir;
        }
    }

    Keys.onLeftPressed: function(ev) { root._cycle(-1); ev.accepted = true; }
    Keys.onRightPressed: function(ev) { root._cycle(1); ev.accepted = true; }

    ColumnLayout {
        id: mainCol
        anchors {
            fill: parent
            leftMargin: 10
            rightMargin: 10
            topMargin: 7
            bottomMargin: 7
        }
        spacing: 8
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

        Flow {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: root.options

                delegate: Rectangle {
                    id: optPill
                    required property var modelData
                    readonly property bool isSelected: root.currentValue === modelData.value
                    readonly property bool isDisabled: Boolean(modelData.disabled)

                    width: pillRow.implicitWidth + 22
                    height: 30
                    radius: Theme.radiusM
                    opacity: isDisabled ? 0.38 : 1.0
                    color: isSelected
                        ? Theme.accent
                        : (optHov.hovered && !isDisabled ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10) : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.06))
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }

                    Accessible.role: Accessible.Button
                    Accessible.name: optPill.modelData.label

                    Row {
                        id: pillRow
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            visible: (optPill.modelData.icon || "") !== ""
                            anchors.verticalCenter: parent.verticalCenter
                            text: optPill.modelData.icon || ""
                            font.family: Theme.iconFont
                            font.pixelSize: 12
                            color: optPill.isSelected ? Theme.textOnPrimary : Theme.textSecondary
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: optPill.modelData.label
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsCaption
                            font.bold: optPill.isSelected
                            color: optPill.isSelected ? Theme.textOnPrimary : Theme.textPrimary
                        }
                    }

                    HoverHandler { id: optHov; enabled: root.enabled && !optPill.isDisabled; cursorShape: optPill.isDisabled ? Qt.ForbiddenCursor : Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        enabled: root.enabled && !optPill.isDisabled
                        cursorShape: optPill.isDisabled ? Qt.ForbiddenCursor : Qt.PointingHandCursor
                        onClicked: root.selected(optPill.modelData.value)
                    }
                }
            }
        }
    }
}
