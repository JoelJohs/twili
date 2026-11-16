import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import "services"
import "CavaParser.js" as CavaParser

// ============================================================
// Twili Audio Spectrum Visualizer (CAVA Wallpaper Layer)
// - Layer: WlrLayer.Bottom (encima del wallpaper, bajo ventanas).
// - Reactive zero-idle execution: Process runs ONLY when
//   audio is actively playing through Pipewire/MPRIS and isEnabled.
// - 100% click-through input mask (Region { }).
// ============================================================

PanelWindow {
    id: root

    required property ShellScreen screen

    WlrLayershell.namespace: "twili:visualizer"
    WlrLayershell.layer: WlrLayer.Bottom
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    anchors {
        left: true
        right: true
        bottom: true
    }
    implicitHeight: Math.round(screen.height * 0.42)
    color: "transparent"

    // Zero mouse/touch interaction intercept on desktop wallpaper
    mask: Region {}

    readonly property int barCount: 64
    property bool isEnabled: Theme.visualizerEnabled
    property var values: {
        var a = [];
        for (var i = 0; i < root.barCount; i++) a.push(0);
        return a;
    }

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
            if (n && n.isStream && n.properties && n.properties["media.class"] === "Stream/Output/Audio"
                && n.audio && !n.audio.muted && n.audio.volume > 0.01) {
                return true;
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
            "[general]\nbars = 64\nframerate = 30\nautosens = 1\nsensitivity = 110\n\n" +
            "[input]\nmethod = pipewire\n\n" +
            "[output]\nmethod = raw\nraw_target = /dev/stdout\ndata_format = ascii\nascii_max_range = 100\nbar_delimiter = 59\nframe_delimiter = 10\nchannels = mono\n\n" +
            "[smoothing]\nmonstercat = 1\nwaves = 1\nnoise_reduction = 77\n" +
            "EOF\n" +
            "exec cava -p \"$CONFIG\" 2>/dev/null"
        ]
        // Strictly zero CPU overhead when stopped, muted, or Gamer Mode active
        running: root.isEnabled && root.isAudioActive && !ConfigService.gamerModeActive

        stdout: SplitParser {
            splitMarker: "\n"
            onRead: data => {
                var vals = CavaParser.parseFrame(data, root.barCount, 100);
                if (vals) root.values = vals;
            }
        }
    }

    // ── Equalizer Spectrum Bars View ──────────────────────────
    RowLayout {
        anchors.fill: parent
        anchors.margins: 10
        anchors.bottomMargin: 16
        spacing: 3
        opacity: (root.isEnabled && root.isAudioActive && !ConfigService.gamerModeActive) ? 0.9 : 0.0

        Behavior on opacity {
            NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
        }

        Repeater {
            model: root.barCount

            delegate: Item {
                id: barSlot
                Layout.fillWidth: true
                Layout.fillHeight: true

                readonly property real level: root.values[index] / 100.0
                readonly property real barHeight: Math.max(4, level * barSlot.height)

                // Glow halo
                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.max(10, parent.width - 2)
                    height: barSlot.barHeight
                    radius: width / 2
                    color: Qt.alpha(Theme.accent, 0.30)

                    Behavior on height {
                        NumberAnimation { duration: 70; easing.type: Easing.OutQuad }
                    }
                }

                // Barra principal con gradiente vertical
                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.max(6, parent.width - 10)
                    height: barSlot.barHeight
                    radius: width / 2
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.alpha(Theme.accent, 0.50) }
                        GradientStop { position: 1.0; color: Theme.accent }
                    }

                    Behavior on height {
                        NumberAnimation { duration: 70; easing.type: Easing.OutQuad }
                    }
                }
            }
        }
    }
}
