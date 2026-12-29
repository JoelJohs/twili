pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Desktop note: a single plain-text file shared by every screen's widget.
Singleton {
    id: root

    property string text: ""
    property bool ready: false // never write before knowing what is on disk

    function edit(value: string): void {
        if (!root.ready || value === root.text) return;
        root.text = value;
        saveTimer.restart();
    }

    Timer {
        id: saveTimer
        interval: 400
        onTriggered: file.setText(root.text)
    }

    FileView {
        id: file
        path: ConfigService.stateDir + "/twili/notes.txt"
        atomicWrites: true
        onLoaded: {
            if (saveTimer.running) return;
            root.text = file.text();
            root.ready = true;
        }
        onLoadFailed: error => root.ready = error === FileViewError.FileNotFound
    }
}
