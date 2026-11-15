pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// ============================================================
// Twili Shell - CaptureService Singleton
// Orchestrates screenshot, OCR, and wf-recorder state cleanly
// with a 250 ms anti-self-capture delay and FileView state watch.
// ============================================================

QtObject {
    id: root

    property bool hasWfRecorder: false
    property bool hasTesseract: false
    property bool isRecording: false
    property int recordingStartedAt: 0
    property int elapsedSeconds: 0
    property bool includeSystemAudio: true

    property string _pendingMode: ""
    property bool _pendingAudio: false

    readonly property string elapsedText: {
        var mins = Math.floor(root.elapsedSeconds / 60);
        var secs = root.elapsedSeconds % 60;
        var mStr = mins < 10 ? ("0" + mins) : ("" + mins);
        var sStr = secs < 10 ? ("0" + secs) : ("" + secs);
        return mStr + ":" + sStr;
    }

    readonly property string _scriptPath: {
        var cfg = Quickshell.env("XDG_CONFIG_HOME") || ((Quickshell.env("HOME") || "") + "/.config");
        return cfg + "/hypr/binds/screenshot.sh";
    }

    readonly property string _statePath: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/twili_recording.json"

    function _updateElapsed(): void {
        if (!root.isRecording || root.recordingStartedAt <= 0) {
            root.elapsedSeconds = 0;
            return;
        }
        var nowSec = Math.floor(Date.now() / 1000);
        root.elapsedSeconds = Math.max(0, nowSec - root.recordingStartedAt);
    }

    function _parseState(raw: string): void {
        if (!raw || raw.trim() === "") {
            root.isRecording = false;
            root.recordingStartedAt = 0;
            root.elapsedSeconds = 0;
            return;
        }
        try {
            var data = JSON.parse(raw);
            root.isRecording = !!data.recording;
            root.recordingStartedAt = Number(data.startedAt || 0);
            root._updateElapsed();
        } catch (e) {
            root.isRecording = false;
            root.recordingStartedAt = 0;
            root.elapsedSeconds = 0;
        }
    }

    function triggerCapture(mode: string, withAudio: bool): void {
        Popups.captureOpen = false;
        root._pendingMode = mode;
        root._pendingAudio = withAudio;
        delayTimer.restart();
    }

    function stopRecording(): void {
        Quickshell.execDetached([root._scriptPath, "stop"]);
        root.isRecording = false;
        root.recordingStartedAt = 0;
        root.elapsedSeconds = 0;
    }

    // Check optional tools once at startup (zero polling)
    property var _toolProbe: Process {
        command: ["bash", "-c", "command -v wf-recorder >/dev/null 2>&1 && echo wf; command -v tesseract >/dev/null 2>&1 && echo tess"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = text.split("\n");
                for (var i = 0; i < lines.length; i++) {
                    var t = lines[i].trim();
                    if (t === "wf") root.hasWfRecorder = true;
                    if (t === "tess") root.hasTesseract = true;
                }
            }
        }
    }

    property var _delayTimer: Timer {
        id: delayTimer
        interval: 250
        repeat: false
        onTriggered: {
            if (!root._pendingMode) return;
            var args = [root._scriptPath, root._pendingMode];
            if ((root._pendingMode === "record-region" || root._pendingMode === "record-screen") && root._pendingAudio) {
                args.push("--audio");
            }
            Quickshell.execDetached(args);
            if (root._pendingMode === "record-region" || root._pendingMode === "record-screen") {
                stateSyncTimer.restart();
            }
            root._pendingMode = "";
        }
    }

    property var _stateSyncTimer: Timer {
        id: stateSyncTimer
        interval: 600
        repeat: false
        onTriggered: stateFile.reload()
    }

    property var _elapsedTimer: Timer {
        interval: 1000
        running: root.isRecording
        repeat: true
        onTriggered: root._updateElapsed()
    }

    property var _stateFile: FileView {
        id: stateFile
        path: root._statePath
        watchChanges: true
        onLoaded: root._parseState(stateFile.text())
        onLoadFailed: {
            root.isRecording = false;
            root.recordingStartedAt = 0;
            root.elapsedSeconds = 0;
        }
        onFileChanged: reload()
    }
}
