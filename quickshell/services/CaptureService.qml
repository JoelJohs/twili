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

    readonly property string _statePath: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/twili-record.pid"

    function _updateElapsed(): void {
        if (!root.isRecording || root.recordingStartedAt <= 0) {
            root.elapsedSeconds = 0;
            return;
        }
        var nowSec = Math.floor(Date.now() / 1000);
        root.elapsedSeconds = Math.max(0, nowSec - root.recordingStartedAt);
    }

    function _parseState(raw: string): void {
        var trimmed = raw ? raw.trim() : "";
        if (trimmed === "") {
            root.isRecording = false;
            root.recordingStartedAt = 0;
            root.elapsedSeconds = 0;
            return;
        }
        var pid = parseInt(trimmed.split("\n")[0], 10);
        if (!isNaN(pid) && pid > 0) {
            if (!root.isRecording || root.recordingStartedAt <= 0) {
                root.recordingStartedAt = Math.floor(Date.now() / 1000);
            }
            root.isRecording = true;
            root._updateElapsed();
        } else {
            root.isRecording = false;
            root.recordingStartedAt = 0;
            root.elapsedSeconds = 0;
        }
    }

    function triggerCapture(mode: string, withAudio: bool): void {
        Popups.close("capture");
        root._pendingMode = mode;
        root._pendingAudio = withAudio;
        delayTimer.restart();
    }

    function stopRecording(): void {
        Quickshell.execDetached(["twili", "record"]);
        root.isRecording = false;
        root.recordingStartedAt = 0;
        root.elapsedSeconds = 0;
    }

    function syncRecord(): void {
        stateFile.reload();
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
        // Wait for centerNotch collapse (Theme.animNormal = 220 ms) + compositor commit
        interval: Theme.reduceMotion ? 80 : 300
        repeat: false
        onTriggered: {
            if (!root._pendingMode) return;
            var m = root._pendingMode;
            var args = ["twili"];
            if (m === "record-region" || m === "record-screen") {
                args.push("record");
                if (m === "record-region") args.push("-r");
                if (root._pendingAudio) args.push("-s");
                Quickshell.execDetached(args);
                stateSyncTimer.restart();
            } else {
                args.push("screenshot");
                if (m === "region") { args.push("-r"); args.push("-f"); }
                else if (m === "area-review") { args.push("-r"); args.push("-f"); args.push("--swappy"); }
                else if (m === "window") { args.push("-w"); }
                else if (m === "ocr") { args.push("--ocr"); args.push("-f"); }
                Quickshell.execDetached(args);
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
