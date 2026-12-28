import QtQuick
import QtQuick.Layouts
import "../../../../../"
import "ScrollHelper.js" as ScrollHelper

// Reusable slider row with editable number, Tab focus, Accessible semantics,
// and keyboard/wheel adjustment ONLY when focused (avoids hijacking page scroll).
Rectangle {
    id: root

    required property string label
    property string description: ""
    property real value: 0
    property real from: 0
    property real to: 100
    property real stepSize: 1
    property int decimals: 0
    property string suffix: ""
    property bool neverAtMax: false
    property string neverLabel: I18n.t("idle_never")
    property bool enabled: true
    property bool highlighted: false
    property real _wheelAccum: 0
    signal moved(real nextValue)
    signal committed(real nextValue)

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

    readonly property int _stepCount: {
        var base = Math.max(1, Math.round((root.to - root.from) / Math.max(0.0001, root.stepSize)));
        return root.neverAtMax ? (base + 1) : base;
    }

    readonly property real _frac: {
        if (root.neverAtMax && root.value <= 0) return 1.0;
        var span = root.to - root.from;
        if (span <= 0) return 0.0;
        var baseSteps = Math.max(1, Math.round(span / Math.max(0.0001, root.stepSize)));
        var idx = Math.max(0, Math.min(baseSteps, (root.value - root.from) / Math.max(0.0001, root.stepSize)));
        return Math.max(0.0, Math.min(1.0, idx / root._stepCount));
    }

    function _formatVal(v: real): string {
        if (root.neverAtMax && v <= 0) return root.neverLabel;
        return root.decimals > 0 ? v.toFixed(root.decimals) : String(Math.round(v));
    }

    function _valueFromRatio(ratio: real): real {
        var r = Math.max(0.0, Math.min(1.0, ratio));
        var idx = Math.round(r * root._stepCount);
        if (root.neverAtMax && idx >= root._stepCount) return 0;
        var raw = root.from + idx * root.stepSize;
        var clamped = Math.max(root.from, Math.min(root.to, raw));
        return root.decimals > 0 ? Number(clamped.toFixed(root.decimals)) : Math.round(clamped);
    }

    function _stepBy(dir: int): void {
        if (!root.enabled) return;
        var curIdx;
        if (root.neverAtMax && root.value <= 0) {
            curIdx = root._stepCount;
        } else {
            curIdx = Math.round((root.value - root.from) / Math.max(0.0001, root.stepSize));
        }
        var nextIdx = Math.max(0, Math.min(root._stepCount, curIdx + dir));
        var nextVal = (root.neverAtMax && nextIdx >= root._stepCount)
            ? 0
            : Math.max(root.from, Math.min(root.to, root.from + nextIdx * root.stepSize));
        nextVal = root.decimals > 0 ? Number(nextVal.toFixed(root.decimals)) : Math.round(nextVal);
        root.moved(nextVal);
        root.committed(nextVal);
    }

    Layout.fillWidth: true
    implicitHeight: mainCol.implicitHeight + 14
    radius: Theme.radiusM
    color: root.highlighted
        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
        : (root.activeFocus ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.08) : "transparent")
    border.color: (root.highlighted || root.activeFocus) ? Theme.accent : "transparent"
    border.width: (root.highlighted || root.activeFocus) ? 1 : 0

    activeFocusOnTab: root.enabled
    Accessible.role: Accessible.Slider
    Accessible.name: root.label
    Accessible.description: root.description

    Keys.onLeftPressed: function(ev) {
        if (root.activeFocus) {
            root._stepBy(-1);
            ev.accepted = true;
        }
    }
    Keys.onRightPressed: function(ev) {
        if (root.activeFocus) {
            root._stepBy(1);
            ev.accepted = true;
        }
    }

    WheelHandler {
        enabled: root.enabled && root.activeFocus
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: function(ev) {
            if (ev.angleDelta.y === 0) return;
            root._wheelAccum += ev.angleDelta.y;
            while (Math.abs(root._wheelAccum) >= 120) {
                var dir = root._wheelAccum > 0 ? 1 : -1;
                root._wheelAccum -= dir * 120;
                root._stepBy(dir);
            }
            ev.accepted = true;
        }
    }

    ColumnLayout {
        id: mainCol
        anchors {
            fill: parent
            leftMargin: 10
            rightMargin: 10
            topMargin: 7
            bottomMargin: 7
        }
        spacing: 6
        opacity: root.enabled ? 1.0 : 0.45

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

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

            Row {
                spacing: 4

                Rectangle {
                    width: (root.neverAtMax && root.value <= 0 && !numInput.activeFocus) ? 60 : 50
                    height: 24
                    radius: Theme.radiusS
                    color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.06)
                    border.color: numInput.activeFocus ? Theme.accent : "transparent"
                    border.width: numInput.activeFocus ? 1 : 0

                    TextInput {
                        id: numInput
                        anchors.fill: parent
                        anchors.margins: 2
                        enabled: root.enabled
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsCaption
                        font.bold: true
                        color: Theme.accent
                        selectByMouse: true
                        text: root._formatVal(root.value)
                        onActiveFocusChanged: {
                            if (activeFocus) {
                                text = root.decimals > 0 ? root.value.toFixed(root.decimals) : String(Math.round(root.value));
                            } else {
                                text = Qt.binding(function() { return root._formatVal(root.value); });
                            }
                        }
                        onEditingFinished: {
                            var parsed = parseFloat(text.replace(",", "."));
                            if (!isNaN(parsed)) {
                                var nextVal;
                                if (root.neverAtMax && parsed <= 0) {
                                    nextVal = 0;
                                } else {
                                    nextVal = Math.max(root.from, Math.min(root.to, parsed));
                                    nextVal = root.decimals > 0 ? Number(nextVal.toFixed(root.decimals)) : Math.round(nextVal);
                                }
                                if (Math.abs(nextVal - root.value) > 0.0001) {
                                    root.moved(nextVal);
                                    root.committed(nextVal);
                                }
                            }
                            focus = false;
                        }
                    }
                }

                Text {
                    visible: root.suffix !== "" && (!(root.neverAtMax && root.value <= 0) || numInput.activeFocus)
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.suffix
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.fsCaption
                    color: Theme.textSecondary
                }
            }
        }

        // Slider track
        Item {
            id: trackWrap
            Layout.fillWidth: true
            Layout.preferredHeight: 18

            Rectangle {
                id: track
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 6
                radius: height / 2
                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: root._frac * parent.width
                    radius: Theme.radiusS
                    color: Theme.accent
                }

                Rectangle {
                    width: 14
                    height: 14
                    radius: height / 2
                    anchors.verticalCenter: parent.verticalCenter
                    x: root._frac * (parent.width - width)
                    color: Theme.textPrimary
                    border.color: Theme.accent
                    border.width: 2
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: root.enabled
                cursorShape: Qt.PointingHandCursor
                function _applyX(mx) {
                    var v = root._valueFromRatio(mx / track.width);
                    root.moved(v);
                }
                onPressed: function(ev) { root.forceActiveFocus(); _applyX(ev.x); }
                onPositionChanged: function(ev) { if (pressed) _applyX(ev.x); }
                onReleased: function(ev) {
                    var v = root._valueFromRatio(ev.x / track.width);
                    root.moved(v);
                    root.committed(v);
                }
            }
        }
    }
}
