pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// ============================================================
// Twili Shell - WallpaperService Singleton
// Reactively watches ~/.cache/twili/wallpapers.json via FileView
// and dispatches application commands to Twili CLI in the background.
// ============================================================

QtObject {
    id: root

    property var wallpapers: []
    property bool isOpen: false

    function toggle(): void {
        isOpen = !isOpen;
    }

    function open(): void {
        isOpen = true;
    }

    function close(): void {
        isOpen = false;
    }

    // ── Apply Wallpaper via Twili CLI ────────────────────────
    function applyWallpaper(path: string, mode: string, scheme: string): void {
        if (!path || path.trim() === "") return;
        var args = ["wallpaper", "set", path];
        if (mode && mode.trim() !== "") {
            args.push("--mode");
            args.push(mode);
        }
        if (scheme && scheme.trim() !== "") {
            args.push("--scheme");
            args.push(scheme);
        }
        applyProcess.command = ["twili"].concat(args);
        applyProcess.running = true;
    }

    property var _applyProcess: Process {
        id: applyProcess
        command: ["twili", "wallpaper", "list"]
        running: false
    }

    // ── Auto-scan process if catalog is missing ──────────────
    property var _scanProcess: Process {
        id: scanProcess
        command: ["twili", "wallpaper", "scan"]
        running: false
        onExited: function(code) {
            catalogFile.reload();
            root.parseCatalog(catalogFile.text());
        }
    }

    // ── File watcher for ~/.cache/twili/wallpapers.json ──────
    property var _catalogFile: FileView {
        id: catalogFile
        path: (Quickshell.env("XDG_CACHE_HOME") || (Quickshell.env("HOME") + "/.cache")) + "/twili/wallpapers.json"
        watchChanges: true
        onLoaded: {
            root.parseCatalog(catalogFile.text());
        }
        onFileChanged: {
            reload();
            root.parseCatalog(catalogFile.text());
        }
    }

    function parseCatalog(raw: string): void {
        if (!raw || raw.trim() === "") {
            if (!scanProcess.running) {
                scanProcess.running = true;
            }
            return;
        }
        try {
            var data = JSON.parse(raw);
            if (Array.isArray(data)) {
                root.wallpapers = data;
            }
        } catch (e) {
            console.warn("WallpaperService: Error parseando wallpapers.json:", e);
        }
    }
}
