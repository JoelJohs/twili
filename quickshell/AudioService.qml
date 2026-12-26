pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// ============================================================
// Twili Shell Audio Service Singleton
// - Reactive PipeWire tracker for Default Sink & Streams.
// - Provides volume control, muting, sink selection and app mixer.
// - Zero polling: 100% event-driven via Pipewire D-Bus / Quickshell C++ bindings.
// ============================================================

QtObject {
    id: root

    property var _sinkTracker: PwObjectTracker {
        objects: [Pipewire.defaultAudioSink]
    }

    readonly property var defaultSink: Pipewire.defaultAudioSink
    readonly property real volume: defaultSink?.audio?.volume ?? 0.0
    readonly property bool muted: defaultSink?.audio?.muted ?? false
    property double lastShellChangeMs: 0

    function setVolume(val: real): void {
        root.lastShellChangeMs = Date.now();
        var clamped = Math.max(0.0, Math.min(1.5, val));
        if (defaultSink?.ready && defaultSink?.audio) {
            defaultSink.audio.muted = false;
            defaultSink.audio.volume = clamped;
        } else {
            Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", Math.round(clamped * 100) + "%"]);
        }
    }

    function toggleMute(): void {
        root.lastShellChangeMs = Date.now();
        if (defaultSink?.ready && defaultSink?.audio) {
            defaultSink.audio.muted = !defaultSink.audio.muted;
        } else {
            Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]);
        }
    }

    function getCleanSinkName(node) {
        if (!node) return "Sin salida";
        var raw = node.description || node.name || "Audio";
        raw = raw.replace(/\b(Family 17h\/19h HD Audio Controller|High Definition Audio Controller|Built-in Audio|Audio Controller)\b/gi, "Audio Integrado");
        raw = raw.replace(/\bAnalog Stereo\b/gi, "Altavoces");
        raw = raw.replace(/\bDigital Stereo \(HDMI.*?\)\b/gi, "HDMI Audio");
        return raw.trim();
    }

    readonly property string currentSinkName: getCleanSinkName(defaultSink)

    function getSinkIcon(node) {
        if (!node) return "󰕾";
        var name = (node.name || "").toLowerCase();
        var desc = (node.description || "").toLowerCase();
        if (name.indexOf("bluez") !== -1 || desc.indexOf("bluetooth") !== -1 || desc.indexOf("wh-") !== -1) return "󰂯";
        if (name.indexOf("hdmi") !== -1 || desc.indexOf("hdmi") !== -1) return "󰡁";
        if (desc.indexOf("headphone") !== -1 || desc.indexOf("auricular") !== -1) return "󰋋";
        return "󰕾";
    }

    readonly property var availableSinks: {
        var list = [];
        if (!Pipewire.nodes) return list;
        for (var i = 0; i < Pipewire.nodes.values.length; i++) {
            var n = Pipewire.nodes.values[i];
            if (n.isSink && !n.isStream) {
                list.push(n);
            }
        }
        return list;
    }

    function selectSink(node): void {
        if (!node) return;
        Pipewire.preferredDefaultAudioSink = node;
        if (node.id) {
            Quickshell.execDetached(["wpctl", "set-default", node.id.toString()]);
        }
    }

    function selectSource(node): void {
        if (!node) return;
        Pipewire.preferredDefaultAudioSource = node;
        if (node.id) {
            Quickshell.execDetached(["wpctl", "set-default", node.id.toString()]);
        }
    }

    function setSourceVolume(node, val: real): void {
        var clamped = Math.max(0.0, Math.min(1.0, val));
        if (node && node.audio) {
            node.audio.muted = false;
            node.audio.volume = clamped;
        }
    }

    function toggleSourceMute(node): void {
        if (node && node.audio) {
            node.audio.muted = !node.audio.muted;
        }
    }

    function setAppVolume(appEntry, val: real): void {
        if (!appEntry) return;
        var clamped = Math.max(0.0, Math.min(1.0, val));
        var list = appEntry.nodes && appEntry.nodes.length > 0
            ? appEntry.nodes
            : (appEntry.node ? [appEntry.node] : []);
        for (var i = 0; i < list.length; i++) {
            var n = list[i];
            if (n && n.audio) {
                n.audio.muted = false;
                n.audio.volume = clamped;
            }
        }
    }

    function toggleAppMute(appEntry): void {
        if (!appEntry) return;
        var list = appEntry.nodes && appEntry.nodes.length > 0
            ? appEntry.nodes
            : (appEntry.node ? [appEntry.node] : []);
        var curMuted = (appEntry.node && appEntry.node.audio)
            ? Boolean(appEntry.node.audio.muted)
            : (list.length > 0 && list[0] && list[0].audio ? Boolean(list[0].audio.muted) : false);
        var nextMuted = !curMuted;
        for (var i = 0; i < list.length; i++) {
            var n = list[i];
            if (n && n.audio) {
                n.audio.muted = nextMuted;
            }
        }
    }

    function getAppStreamName(node) {
        if (!node) return "App";
        if (node.properties) {
            if (node.properties["application.name"]) return node.properties["application.name"];
            if (node.properties["media.name"]) return node.properties["media.name"];
            if (node.properties["node.description"]) return node.properties["node.description"];
        }
        return node.name || "App";
    }

    function getAppIcon(name) {
        if (!name) return "󰓃";
        var n = name.toLowerCase();
        if (n.indexOf("firefox") !== -1 || n.indexOf("zen") !== -1) return "󰈹";
        if (n.indexOf("chromium") !== -1 || n.indexOf("chrome") !== -1) return "󰊯";
        if (n.indexOf("spotify") !== -1) return "󰓇";
        if (n.indexOf("discord") !== -1 || n.indexOf("vesktop") !== -1) return "󰙯";
        if (n.indexOf("steam") !== -1) return "󰓓";
        if (n.indexOf("vlc") !== -1 || n.indexOf("mpv") !== -1) return "󰕼";
        return "󰓃";
    }

    readonly property var appAudioStreams: {
        if (!Pipewire.nodes) return [];
        var appMap = {};
        var appList = [];
        for (var i = 0; i < Pipewire.nodes.values.length; i++) {
            var n = Pipewire.nodes.values[i];
            if (n.isStream) {
                if (n.isSink || (n.properties && n.properties["media.class"] === "Stream/Output/Audio")) {
                    var appName = root.getAppStreamName(n);
                    if (!appMap[appName]) {
                        appMap[appName] = {
                            name: appName,
                            icon: root.getAppIcon(appName),
                            node: n,
                            nodes: [n]
                        };
                        appList.push(appMap[appName]);
                    } else {
                        appMap[appName].nodes.push(n);
                    }
                }
            }
        }
        return appList;
    }
}
