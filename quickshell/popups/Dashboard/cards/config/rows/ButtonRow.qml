import QtQuick
import QtQuick.Layouts
import "../../../../../"
import "ScrollHelper.js" as ScrollHelper

// Reusable action button row with optional two-step confirmation, Tab focus, and Accessible semantics.
Rectangle {
    id: root

    required property string label
    property string description: ""
    required property string buttonText
    property string buttonIcon: ""
    property bool danger: false
    property bool confirmRequired: false
    property string confirmText: I18n.lang === "es" ? "¿Confirmar?" : "Confirm?"
    property string doneText: ""
    property bool busy: false
    property bool enabled: true
    signal triggered()

    property bool _confirming: false
    property bool _done: false
    property bool highlighted: false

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

    Timer {
        id: confirmReset
        interval: 3000
        repeat: false
        onTriggered: root._confirming = false
    }

    Timer {
        id: doneReset
        interval: 2200
        repeat: false
        onTriggered: root._done = false
    }

    function _activate(): void {
        if (!root.enabled || root.busy) return;
        if (root.confirmRequired && !root._confirming) {
            root._confirming = true;
            confirmReset.restart();
            return;
        }
        root._confirming = false;
        confirmReset.stop();
        root.triggered();
        if (root.doneText !== "") {
            root._done = true;
            doneReset.restart();
        }
    }

    Layout.fillWidth: true
    implicitHeight: Math.max(46, rowLayout.implicitHeight + 14)
    radius: Theme.radiusM
    color: root.highlighted
        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
        : (root.activeFocus ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.08) : "transparent")
    border.color: (root.highlighted || root.activeFocus) ? Theme.accent : "transparent"
    border.width: (root.highlighted || root.activeFocus) ? 1 : 0

    activeFocusOnTab: root.enabled
    Accessible.role: Accessible.Button
    Accessible.name: root.label + " — " + root.buttonText
    Accessible.description: root.description

    Keys.onReturnPressed: function(ev) { root._activate(); ev.accepted = true; }
    Keys.onEnterPressed: function(ev) { root._activate(); ev.accepted = true; }
    Keys.onSpacePressed: function(ev) { root._activate(); ev.accepted = true; }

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
            Layout.preferredHeight: 30
            Layout.preferredWidth: btnRow.implicitWidth + 22
            radius: Theme.radiusM
            readonly property bool isWarn: root.danger || root._confirming
            color: root._confirming
                ? Theme.error
                : (btnHov.hovered
                    ? (isWarn ? Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, 0.22) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22))
                    : (isWarn ? Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, 0.12) : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08)))
            Behavior on color { ColorAnimation { duration: Theme.animFast } }

            Row {
                id: btnRow
                anchors.centerIn: parent
                spacing: 6

                Text {
                    visible: root.buttonIcon !== "" && !root._done && !root._confirming
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.buttonIcon
                    font.family: Theme.iconFont
                    font.pixelSize: 12
                    color: root.danger ? Theme.error : Theme.accent
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root._confirming ? root.confirmText : (root._done ? root.doneText : root.buttonText)
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.fsCaption
                    font.bold: true
                    color: root._confirming ? Theme.textOnPrimary : (root.danger ? Theme.error : Theme.textPrimary)
                }
            }

            HoverHandler { id: btnHov; enabled: root.enabled && !root.busy; cursorShape: Qt.PointingHandCursor }
            MouseArea {
                anchors.fill: parent
                enabled: root.enabled && !root.busy
                cursorShape: Qt.PointingHandCursor
                onClicked: root._activate()
            }
        }
    }
}
