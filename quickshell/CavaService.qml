pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import "services"
import "CavaParser.js" as CavaParser

// ============================================================
// Twili Shell - CavaService (Single Source of Truth for Audio Spectrum)
// Shares a single CAVA stream across all shell components.
// Zero CPU overhead when audio is idle or muted.
// ============================================================

QtObject {
    id: root

    readonly property int barCount: 16
    property var values: {
        var a = [];
        for (var i = 0; i < root.barCount; i++) a.push(0);
        return a;
    }

    readonly property bool hasMprisPlaying: {
        if (!Mpris.players || !Mpris.players.values) return false;
        for (var i = 0; i < Mpris.players.values.length; i++) {
            var p = Mpris.players.values[i];
            if (p && p.playbackState === MprisPlaybackState.Playing) return true;
        }
        return false;
    }

    property var _sinkLinks: PwNodeLinkTracker {
        id: sinkLinks
        node: Pipewire.defaultAudioSink
    }

    property var _linkTracker: PwObjectTracker {
        objects: Pipewire.defaultAudioSink
            ? [Pipewire.defaultAudioSink].concat(sinkLinks.linkGroups)
            : []
    }

    readonly property bool hasAudioOutputStreams: {
        var sink = Pipewire.defaultAudioSink;
        if (!sink || !sinkLinks.linkGroups) return false;
        var groups = sinkLinks.linkGroups;
        for (var j = 0; j < groups.length; j++) {
            var g = groups[j];
            if (g && g.target === sink && g.state === PwLinkState.Active) {
                return true;
            }
        }
        return false;
    }

    readonly property bool isAudioActive: root.hasMprisPlaying || root.hasAudioOutputStreams
    readonly property bool gamerModeActive: typeof ConfigService !== "undefined" ? ConfigService.gamerModeActive : false

    onIsAudioActiveChanged: {
        if (!root.isAudioActive) {
            var zeros = [];
            for (var i = 0; i < root.barCount; i++) zeros.push(0);
            root.values = zeros;
        }
    }

    property var _cavaProc: Process {
        id: cavaProcess
        command: [
            "bash", "-c",
            "if ! command -v cava >/dev/null 2>&1; then exit 1; fi; " +
            "CONFIG=\"${XDG_RUNTIME_DIR:-/tmp}/twili-cava-16.conf\"; " +
            "cat << 'EOF' > \"$CONFIG\"\n" +
            "[general]\nbars = 16\nframerate = 30\nautosens = 1\nsensitivity = 110\n\n" +
            "[input]\nmethod = pipewire\n\n" +
            "[output]\nmethod = raw\nraw_target = /dev/stdout\ndata_format = ascii\nascii_max_range = 100\nbar_delimiter = 59\nframe_delimiter = 10\nchannels = mono\n\n" +
            "[smoothing]\nmonstercat = 1\nwaves = 1\nnoise_reduction = 77\n" +
            "EOF\n" +
            "exec cava -p \"$CONFIG\" 2>/dev/null"
        ]
        running: root.isAudioActive && !root.gamerModeActive && !Theme.screenLocked

        stdout: SplitParser {
            splitMarker: "\n"
            onRead: data => {
                var vals = CavaParser.parseFrame(data, root.barCount, 100);
                if (vals) root.values = vals;
            }
        }
    }
}
