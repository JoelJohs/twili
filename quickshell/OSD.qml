import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pipewire

// ============================================================
// Twili Shell OSD (Volume & Brightness Overlay)
// Features:
// - Reactive volume changes via Quickshell.Services.Pipewire (zero polling).
// - IPC-driven brightness changes (quickshell ipc call osd showBrightness <val>).
// - Single-shot dismiss timer (zero repetitive timers).
// - Input mask restricted strictly to the visible OSD pill.
// - Nerd Font icons declared via token.
// ============================================================

PanelWindow {
    id: root

    readonly property string iconFont: "Symbols Nerd Font"

    WlrLayershell.namespace: "twili:osd"
    WlrLayershell.layer: WlrLayer.Overlay

    anchors {
        bottom: true
    }
    margins {
        bottom: 60
    }

    implicitWidth: 240
    implicitHeight: 52
    color: "transparent"
    visible: osdVisible

    mask: Region {
        item: root.osdVisible ? osdCard : null
    }

    property bool osdVisible: false
    property string osdType: "volume" // "volume" | "brightness"
    property int osdValue: 50
    property bool osdMuted: false

    // ── Single-shot auto-dismiss timer ────────────────────────
    Timer {
        id: dismissTimer
        interval: 1500
        repeat: false
        running: false
        onTriggered: {
            root.osdVisible = false;
        }
    }

    function triggerOsd(type, val, muted) {
        root.osdType = type;
        root.osdValue = Math.max(0, Math.min(100, val));
        root.osdMuted = muted;
        root.osdVisible = true;
        dismissTimer.restart();
    }

    // ── Reactive PipeWire Volume ──────────────────────────────
    property var defaultSink: Pipewire.defaultAudioSink
    property real currentVolume: (defaultSink && defaultSink.audio) ? defaultSink.audio.volume : 0.0
    property bool isMuted: (defaultSink && defaultSink.audio) ? defaultSink.audio.muted : false
    property bool isReady: false

    Component.onCompleted: {
        Qt.callLater(() => { root.isReady = true; });
    }

    onCurrentVolumeChanged: {
        if (!root.isReady) return;
        root.triggerOsd("volume", Math.round(root.currentVolume * 100), root.isMuted);
    }

    onIsMutedChanged: {
        if (!root.isReady) return;
        root.triggerOsd("volume", Math.round(root.currentVolume * 100), root.isMuted);
    }

    // ── Brightness IPC Handler ────────────────────────────────
    IpcHandler {
        target: "osd"

        function showBrightness(val: string): void {
            var num = parseFloat(val);
            if (isNaN(num)) num = 50;
            root.triggerOsd("brightness", Math.round(num), false);
        }
    }

    // ── UI Card ───────────────────────────────────────────────
    Rectangle {
        id: osdCard
        anchors.fill: parent
        radius: 16
        color: Theme.surface
        border.color: Theme.outlineVariant
        border.width: 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            spacing: 12

            Text {
                font.family: root.iconFont
                font.pixelSize: 18
                color: root.osdMuted ? Theme.error : Theme.primary

                text: {
                    if (root.osdType === "brightness") {
                        return "󰃠";
                    }
                    if (root.osdMuted || root.osdValue === 0) {
                        return "󰝟";
                    }
                    if (root.osdValue < 33) {
                        return "󰕿";
                    }
                    if (root.osdValue < 66) {
                        return "󰖀";
                    }
                    return "󰕾";
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 6
                radius: 3
                color: Theme.surfaceContainer

                Rectangle {
                    width: parent.width * (root.osdValue / 100.0)
                    height: parent.height
                    radius: 3
                    color: root.osdMuted ? Theme.error : Theme.primary

                    Behavior on width {
                        NumberAnimation { duration: 100; easing.type: Easing.OutQuad }
                    }
                }
            }

            Text {
                text: root.osdMuted ? "Mute" : root.osdValue + "%"
                color: Theme.textOnSurface
                font.pixelSize: 12
                font.bold: true
                Layout.preferredWidth: 36
                horizontalAlignment: Text.AlignRight
            }
        }
    }
}
