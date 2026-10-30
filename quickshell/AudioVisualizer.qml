import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris

// ============================================================
// Twili Audio Spectrum Visualizer (CAVA Wallpaper Layer)
// - Layer: WlrLayer.Background (behind all windows and bar).
// - Reactive zero-idle execution: Process runs ONLY when
//   audio is actively playing through Pipewire/MPRIS and isEnabled.
// - 100% click-through input mask (Region { }).
// ============================================================

PanelWindow {
    id: root

    required property ShellScreen screen

    WlrLayershell.namespace: "twili:visualizer"
    WlrLayershell.layer: WlrLayer.Background
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    anchors {
        left: true
        right: true
        bottom: true
    }
    height: 120
    color: "transparent"

    // Zero mouse/touch interaction intercept on desktop wallpaper
    mask: Region {}

    property bool isEnabled: Theme.visualizerEnabled
    property var values: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]

    // ── Track Active Playback State ───────────────────────────
    readonly property bool hasMprisPlaying: {
        if (!Mpris.players || !Mpris.players.values) return false;
        for (var i = 0; i < Mpris.players.values.length; i++) {
            var p = Mpris.players.values[i];
            if (p && p.playbackState === MprisPlaybackState.Playing) return true;
        }
        return false;
    }

    readonly property bool hasAudioOutputStreams: {
        if (!Pipewire.nodes || !Pipewire.nodes.values) return false;
        for (var j = 0; j < Pipewire.nodes.values.length; j++) {
            var n = Pipewire.nodes.values[j];
            if (n && n.isStream && (n.isSink || (n.properties && n.properties["media.class"] === "Stream/Output/Audio"))) {
                if (n.audio && !n.audio.muted && n.audio.volume > 0.01) return true;
            }
        }
        return false;
    }

    readonly property bool isAudioActive: root.hasMprisPlaying || root.hasAudioOutputStreams

    // ── CAVA Managed Process ──────────────────────────────────
    Process {
        id: cavaProcess
        command: [
            "bash", "-c",
            "if ! command -v cava >/dev/null 2>&1; then exit 1; fi; " +
            "CONFIG=\"${XDG_RUNTIME_DIR:-/tmp}/twili-cava.conf\"; " +
            "cat << 'EOF' > \"$CONFIG\"\n" +
            "[general]\nbars = 16\nframerate = 30\n" +
            "[output]\nmethod = raw\nraw_target = /dev/stdout\ndata_format = ascii\nascii_max_range = 100\nbar_delimiter = 59\n" +
            "EOF\n" +
            "exec cava -p \"$CONFIG\""
        ]
        // Strictly zero CPU overhead when stopped or muted
        running: root.isEnabled && root.isAudioActive

        stdout: SplitParser {
            splitMarker: "\n"
            onRead: data => {
                var clean = data.trim();
                if (!clean) return;
                var parts = clean.split(";");
                var newVals = [];
                for (var i = 0; i < Math.min(parts.length, 16); i++) {
                    var v = parseInt(parts[i], 10);
                    newVals.push(isNaN(v) ? 0 : Math.max(0, Math.min(100, v)));
                }
                while (newVals.length < 16) newVals.push(0);
                root.values = newVals;
            }
        }
    }

    // ── Equalizer Spectrum Bars View ──────────────────────────
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 40
        anchors.rightMargin: 40
        anchors.bottomMargin: 8
        spacing: 6
        opacity: (root.isEnabled && root.isAudioActive) ? 0.85 : 0.0

        Behavior on opacity {
            NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
        }

        Repeater {
            model: root.values

            delegate: Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.max(4, Math.min(parent.width - 2, 24))
                    height: Math.max(3, (modelData / 100.0) * parent.height)
                    radius: width / 2

                    color: Theme.accent

                    Behavior on height {
                        NumberAnimation { duration: 60; easing.type: Easing.OutQuad }
                    }
                }
            }
        }
    }
}
