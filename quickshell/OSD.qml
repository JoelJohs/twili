import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pipewire

// ============================================================
// Twili Shell OSD (Volume & Brightness Dynamic Island Overlay)
// Features:
// - Overlay Layer: exclusionMode: ExclusionMode.Ignore
//   (strictly zero tiling resize on Hyprland open windows/workspaces).
// - Anchored at the top (under bar / Dynamic Island position).
// - Reactive volume changes via Quickshell.Services.Pipewire
//   with PwObjectTracker (zero polling, immediate event reaction).
// - PipeWire volume scale up to 150% with distinctive color
//   highlight for over-amplification above 100%.
// - IPC-driven battery-aware brightness changes.
// - Single-shot dismiss timer (zero repetitive timers).
// - Input mask restricted strictly to the visible OSD pill.
// ============================================================

PanelWindow {
    id: root

    readonly property string iconFont: "Symbols Nerd Font"

    WlrLayershell.namespace: "twili:osd"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
    }
    margins {
        top: 52
    }

    implicitWidth: 260
    implicitHeight: 48
    color: "transparent"
    visible: root.osdVisible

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
        interval: 1600
        repeat: false
        running: false
        onTriggered: {
            root.osdVisible = false;
        }
    }

    function triggerOsd(type, val, muted) {
        root.osdType = type;
        var maxLimit = (type === "volume") ? 150 : 100;
        root.osdValue = Math.max(0, Math.min(maxLimit, val));
        root.osdMuted = muted;
        root.osdVisible = true;
        dismissTimer.restart();
    }

    // ── Reactive PipeWire Volume with PwObjectTracker ─────────
    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink]
    }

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

    // ── IPC Handlers ──────────────────────────────────────────
    IpcHandler {
        target: "osd"

        function showBrightness(val: string): void {
            var num = parseFloat(val);
            if (isNaN(num)) num = 50;
            root.triggerOsd("brightness", Math.round(num), false);
        }

        function showVolume(val: string, muted: bool): void {
            var num = parseFloat(val);
            if (isNaN(num)) num = 100;
            root.triggerOsd("volume", Math.round(num), !!muted);
        }
    }

    // ── UI Card (Dynamic Island Styling) ──────────────────────
    Rectangle {
        id: osdCard
        anchors.fill: parent
        radius: 18
        color: Theme.islandSurface
        border.color: Theme.islandSurfaceBorder
        border.width: 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            spacing: 10

            // Icon
            Text {
                font.family: root.iconFont
                font.pixelSize: 18
                color: root.osdMuted ? Theme.error : ((root.osdType === "volume" && root.osdValue > 100) ? Theme.error : Theme.accent)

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

            // Dual-Color Progress Track
            Rectangle {
                id: track
                Layout.fillWidth: true
                implicitHeight: 8
                radius: 4
                color: Theme.surfaceContainer
                clip: true

                // Base Fill (0% - 100%)
                Rectangle {
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    radius: 4
                    color: root.osdMuted ? Theme.error : Theme.accent

                    width: {
                        if (root.osdType === "volume") {
                            // Total scale is 150; 0-100 occupies 100/150 = 66.6%
                            var baseVal = Math.min(100, root.osdValue);
                            return parent.width * (baseVal / 150.0);
                        } else {
                            // Brightness scale is 100
                            return parent.width * (Math.min(100, root.osdValue) / 100.0);
                        }
                    }

                    Behavior on width {
                        NumberAnimation { duration: 80; easing.type: Easing.OutQuad }
                    }
                }

                // Over-amplification Boost Fill (100% - 150%) - Distinct Warning/Error Color
                Rectangle {
                    visible: root.osdType === "volume" && root.osdValue > 100
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    x: parent.width * (100.0 / 150.0)
                    width: Math.max(0, parent.width * ((root.osdValue - 100) / 150.0))
                    radius: 4
                    color: Theme.error

                    Behavior on width {
                        NumberAnimation { duration: 80; easing.type: Easing.OutQuad }
                    }
                }

                // 100% Marker tick line for volume
                Rectangle {
                    visible: root.osdType === "volume"
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    x: Math.round(parent.width * (100.0 / 150.0)) - 1
                    width: 2
                    color: Theme.islandSurfaceBorder
                }
            }

            // Percentage Text
            Text {
                text: root.osdMuted ? "Mute" : root.osdValue + "%"
                color: (root.osdType === "volume" && root.osdValue > 100) ? Theme.error : Theme.textPrimary
                font.pixelSize: 12
                font.bold: true
                Layout.preferredWidth: 38
                horizontalAlignment: Text.AlignRight
            }
        }
    }
}
