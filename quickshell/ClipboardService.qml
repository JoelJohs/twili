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
    readonly property string cacheBase: Quickshell.env("XDG_CACHE_HOME") || ((Quickshell.env("HOME") || "/tmp") + "/.cache")
    readonly property string clipThumbsDir: cacheBase + "/twili/cliphist"

    property var _listProc: Process {
        id: listProc
        command: [
            "bash", "-c",
            "if command -v cliphist >/dev/null 2>&1; then " +
            "  DIR=\"" + root.clipThumbsDir + "\"; mkdir -p \"$DIR\" 2>/dev/null; " +
            "  keep_ids=\" \"; " +
            "  while IFS= read -r line; do " +
            "    printf '%s\\n' \"$line\"; " +
            "    id=$(printf '%s\\n' \"$line\" | cut -f1); " +
            "    keep_ids=\"$keep_ids$id \"; " +
            "    ext=$(printf '%s\\n' \"$line\" | sed -nE 's/.*\\[\\[ binary data .* (png|jpe?g|jpeg|webp|bmp) [0-9]+x[0-9]+.*\\]\\]/\\1/Ip' | tr '[:upper:]' '[:lower:]'); " +
            "    if [ -n \"$ext\" ]; then " +
            "      file=\"$DIR/$id.$ext\"; " +
            "      if [ ! -s \"$file\" ]; then printf '%s\\n' \"$line\" | cliphist decode > \"$file\" 2>/dev/null || rm -f \"$file\"; fi; " +
            "    fi; " +
            "  done < <(cliphist list 2>/dev/null | head -n 50); " +
            "  for f in \"$DIR\"/*; do " +
            "    [ -e \"$f\" ] || continue; " +
            "    base=$(basename \"$f\"); fid=${base%%.*}; " +
            "    case \"$keep_ids\" in *\" $fid \"*) ;; *) rm -f \"$f\" ;; esac; " +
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
                    var imgMatch = cleanText.match(/\[\[\s*binary data\s+(.+?)\s+(png|jpe?g|jpeg|webp|bmp)\s+(\d+x\d+)\s*\]\]/i);
                    var isImg = imgMatch !== null;
                    var imageExt = isImg ? imgMatch[2].toLowerCase() : "";
                    var imageBadge = isImg ? (imageExt.toUpperCase() + " • " + imgMatch[3].replace("x", "×") + " • " + imgMatch[1].trim()) : "";
                    var thumbUrl = isImg ? root.ensureThumbnail(clipId, imageExt) : "";
                    list.push({
                        raw: l,
                        clipId: clipId,
                        text: cleanText,
                        isImage: isImg,
                        imageBadge: imageBadge,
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

    function ensureThumbnail(clipId, ext) {
        if (!clipId || !ext) return "";
        return "file://" + root.clipThumbsDir + "/" + clipId + "." + ext;
    }

    function copyItem(rawItem) {
        Quickshell.execDetached([
            "bash", "-c",
            "if command -v cliphist >/dev/null 2>&1; then printf '%s\\n' " + JSON.stringify(rawItem) + " | cliphist decode | wl-copy 2>/dev/null || printf '%s' " + JSON.stringify(rawItem) + " | wl-copy; else printf '%s' " + JSON.stringify(rawItem) + " | wl-copy; fi"
        ]);
    }

    function deleteItem(rawItem) {
        var tabIdx = rawItem ? rawItem.indexOf("\t") : -1;
        var clipId = (tabIdx !== -1) ? rawItem.substring(0, tabIdx).trim() : "";
        Quickshell.execDetached([
            "bash", "-c",
            "if command -v cliphist >/dev/null 2>&1; then printf '%s\\n' " + JSON.stringify(rawItem) + " | cliphist delete 2>/dev/null || true; fi; " +
            (clipId ? ("rm -f \"" + root.clipThumbsDir + "/" + clipId + "\".* 2>/dev/null || true") : "true")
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
            "if command -v cliphist >/dev/null 2>&1; then cliphist wipe 2>/dev/null || true; fi; rm -rf \"" + root.clipThumbsDir + "\"/* 2>/dev/null || true"
        ]);
        root.items = [];
    }

    Component.onCompleted: {
        root.refresh();
    }
}
