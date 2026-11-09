pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// ============================================================
// Twili Shell - ClipboardService (Single Source of Truth)
// Reactive cliphist integration for text and image history.
// ============================================================

QtObject {
    id: root

    property var items: []
    property bool isLoading: false
    readonly property string clipThumbsDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/twili/cliphist-thumbs"

    property var _listProc: Process {
        id: listProc
        command: [
            "bash", "-c",
            "if command -v cliphist >/dev/null 2>&1; then " +
            "  DIR=\"" + root.clipThumbsDir + "\"; mkdir -p \"$DIR\" 2>/dev/null; " +
            "  cliphist list 2>/dev/null | head -n 50 | while IFS= read -r line; do " +
            "    echo \"$line\"; " +
            "    if echo \"$line\" | grep -qi \"binary data\"; then " +
            "      id=$(echo \"$line\" | cut -f1); " +
            "      file=\"$DIR/$id.png\"; " +
            "      if [ ! -s \"$file\" ]; then printf '%b' \"$line\" | cliphist decode > \"$file\" 2>/dev/null || true; fi; " +
            "    fi; " +
            "  done; " +
            "fi"
        ]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.isLoading = false;
                if (!text || text.trim().length === 0) {
                    root.items = [];
                    return;
                }
                var lines = text.trim().split("\n");
                var list = [];
                for (var i = 0; i < lines.length; i++) {
                    var l = lines[i].trim();
                    if (!l) continue;
                    var tabIdx = l.indexOf("\t");
                    var clipId = (tabIdx !== -1) ? l.substring(0, tabIdx).trim() : l.replace(/\D.*/, "").trim();
                    var cleanText = (tabIdx !== -1) ? l.substring(tabIdx + 1) : l.replace(/^\d+\s+/, "");
                    var isImg = cleanText.indexOf("[[ binary data") !== -1 || cleanText.toLowerCase().indexOf("binary data") !== -1;
                    var thumbUrl = isImg ? root.ensureThumbnail(clipId, l) : "";
                    list.push({
                        raw: l,
                        clipId: clipId,
                        text: cleanText,
                        isImage: isImg,
                        thumbUrl: thumbUrl
                    });
                }
                root.items = list;
            }
        }
    }

    function refresh() {
        if (!listProc.running) {
            root.isLoading = true;
            listProc.running = true;
        }
    }

    function ensureThumbnail(clipId, rawItem) {
        if (!clipId) return "";
        var thumbPath = root.clipThumbsDir + "/" + clipId + ".png";
        return "file://" + thumbPath;
    }

    function copyItem(rawItem) {
        Quickshell.execDetached([
            "bash", "-c",
            "if command -v cliphist >/dev/null 2>&1; then printf '%b' " + JSON.stringify(rawItem) + " | cliphist decode | wl-copy 2>/dev/null || printf '%b' " + JSON.stringify(rawItem) + " | wl-copy; else printf '%b' " + JSON.stringify(rawItem) + " | wl-copy; fi"
        ]);
    }

    function deleteItem(rawItem) {
        Quickshell.execDetached([
            "bash", "-c",
            "if command -v cliphist >/dev/null 2>&1; then printf '%b' " + JSON.stringify(rawItem) + " | cliphist delete 2>/dev/null || true; fi"
        ]);
        var next = [];
        for (var i = 0; i < root.items.length; i++) {
            if (root.items[i].raw !== rawItem) next.push(root.items[i]);
        }
        root.items = next;
    }

    function wipe() {
        Quickshell.execDetached([
            "bash", "-c",
            "if command -v cliphist >/dev/null 2>&1; then cliphist wipe 2>/dev/null || true; fi"
        ]);
        root.items = [];
    }

    Component.onCompleted: {
        root.refresh();
    }
}
