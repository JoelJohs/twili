pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

QtObject {
    id: audio

    // Bindings to PipeWire
    readonly property var defaultSink: Pipewire.defaultAudioSink
    readonly property real volume: (defaultSink && defaultSink.audio) ? defaultSink.audio.volume : 0.0
    readonly property bool muted: (defaultSink && defaultSink.audio) ? defaultSink.audio.muted : false
    readonly property string sinkName: defaultSink ? (defaultSink.description || defaultSink.name) : "No Output"
    readonly property var sinks: {
        if (!Pipewire.nodes) return [];
        let list = [];
        for (let i = 0; i < Pipewire.nodes.values.length; i++) {
            let node = Pipewire.nodes.values[i];
            if (node && node.audio && !node.isSource) {
                list.push(node);
            }
        }
        return list;
    }

    function setVolume(val) {
        if (!defaultSink || !defaultSink.audio) return;
        defaultSink.audio.volume = Math.max(0.0, Math.min(1.0, val));
    }

    function toggleMute() {
        if (!defaultSink || !defaultSink.audio) return;
        defaultSink.audio.muted = !defaultSink.audio.muted;
    }

    function setDefaultSink(node) {
        if (!node) return;
        Pipewire.defaultAudioSink = node;
    }
}
