pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// ============================================================
// Twili Shell - WallpaperService Singleton
// Reactively watches ~/.cache/twili/wallpapers.json via FileView
// and dispatches application commands to Twili CLI in the background.
// ============================================================

QtObject {
    id: root

    property var wallpapers: []
    readonly property bool isOpen: Popups.active === "wallpaper"

    function toggle(): void {
        Popups.toggle("wallpaper");
    }

    function open(): void {
        Popups.open("wallpaper");
    }

    function close(): void {
        Popups.close("wallpaper");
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

    // ── Ingest Wallpapers Process (twili wallpaper ingest --json) ──
    property bool isIngesting: false
    property string ingestStatus: ""
    property var lastIngestSummary: null

    signal ingestFinished(var summary)

    function ingestWallpapers(): void {
        if (isIngesting) return;
        isIngesting = true;
        ingestStatus = (typeof I18n !== "undefined" && I18n.lang === "en")
            ? "Processing wallpapers..."
            : "Procesando fondos...";
        ingestProcess.running = true;
    }

    function refreshCatalog(): void {
        catalogFile.reload();
        root.parseCatalog(catalogFile.text());
    }

    property var _ingestProcess: Process {
        id: ingestProcess
        command: ["twili", "wallpaper", "ingest", "--json"]
        running: false
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    const data = JSON.parse(line);
                    root.lastIngestSummary = data;
                } catch(e) {}
            }
        }
        onExited: function(code) {
            root.isIngesting = false;
            root.refreshCatalog();
            const isEn = (typeof I18n !== "undefined" && I18n.lang === "en");
            if (code === 0 && root.lastIngestSummary) {
                const s = root.lastIngestSummary;
                if (s.imported === 0 && s.total === 0) {
                    root.ingestStatus = isEn ? "0 raw wallpapers found in ~/Pictures/raw" : "0 fondos nuevos en ~/Pictures/raw";
                } else {
                    root.ingestStatus = isEn
                        ? s.imported + " wallpapers imported successfully" + (s.transcoded > 0 ? " (" + s.transcoded + " transcoded)" : "")
                        : s.imported + " fondos importados con éxito" + (s.transcoded > 0 ? " (" + s.transcoded + " transcodificados)" : "");
                }
            } else if (code === 0) {
                root.ingestStatus = isEn ? "Import completed" : "Importación completada";
            } else {
                root.ingestStatus = isEn ? "Error processing wallpapers" : "Error al procesar fondos";
            }
            root.ingestFinished(root.lastIngestSummary);
        }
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
