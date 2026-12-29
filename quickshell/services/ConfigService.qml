pragma ComponentBehavior: Bound
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Services.UPower
import ".."

// ============================================================
// Twili Shell - ConfigService (Singleton)
// Reactive configuration engine backed by FileView & JsonAdapter
// on ~/.local/state/twili/config.json with 50 ms write debounce.
// ============================================================

Singleton {
    id: root

    readonly property alias adapter: configAdapter
    readonly property string stateDir: Quickshell.env("XDG_STATE_HOME") || ((Quickshell.env("HOME") || "") + "/.local/state")
    readonly property string filePath: stateDir + "/twili/config.json"
    property bool ready: false
    property int debounceMs: 50

    // ── Reactive Aliases directly mapped to JsonAdapter ───────────────────
    property alias language: configAdapter.language
    property alias avatarPath: configAdapter.avatarPath
    readonly property string _homeDir: Quickshell.env("HOME") || ""
    readonly property string _customAvatarFile: (avatarPath || "").replace(/^file:\/\//, "").trim()
    property bool _customAvatarExists: true
    readonly property string _defaultFaceUrl: _homeDir ? _toFileUrl(_homeDir + "/.face") : ""
    readonly property string avatarSource: (_customAvatarFile !== "" && _customAvatarExists)
        ? _toFileUrl(_customAvatarFile)
        : _defaultFaceUrl

    function _toFileUrl(path: string): string {
        if (!path) return "";
        return "file://" + path.split("/").map(encodeURIComponent).join("/");
    }

    on_CustomAvatarFileChanged: {
        _customAvatarExists = true;
        if (_customAvatarFile !== "") {
            _avatarExistsProc.running = false;
            _avatarExistsProc.command = ["test", "-f", _customAvatarFile];
            _avatarExistsProc.running = true;
        }
    }

    Process {
        id: _avatarExistsProc
        running: false
        onExited: function(code) {
            root._customAvatarExists = (code === 0);
        }
    }
    property alias focusModeBoot: configAdapter.focusModeBoot
    property alias focusModeHoverExpand: configAdapter.focusModeHoverExpand
    property alias reduceMotion: configAdapter.reduceMotion
    property alias desktopClockEnabled: configAdapter.desktopClockEnabled
    property alias desktopWavesEnabled: configAdapter.desktopWavesEnabled
    property alias desktopWidgetsEnabled: configAdapter.desktopWidgetsEnabled
    property alias desktopWidgetPositions: configAdapter.desktopWidgetPositions
    property bool desktopEditMode: false
    readonly property bool hasCustomWidgetPositions: {
        var map = desktopWidgetPositions;
        if (!map || typeof map !== "object") return false;
        var mons = Object.keys(map);
        for (var i = 0; i < mons.length; i++) {
            var entry = map[mons[i]];
            if (entry && typeof entry === "object" && Object.keys(entry).length > 0) return true;
        }
        return false;
    }

    function clampWidgetPos(x: real, y: real, screenW: real, screenH: real, itemW: real, itemH: real): var {
        var sideMargin = Theme.borderWidth + root.hyprGapsOut + 8;
        var topMargin = Theme.notchHeight + Math.max(8, root.hyprGapsOut);
        var bottomMargin = Theme.borderWidth + root.hyprGapsOut + 6;
        var maxX = Math.max(sideMargin, screenW - itemW - sideMargin);
        var maxY = Math.max(topMargin, screenH - itemH - bottomMargin);
        return {
            x: Math.round(Math.max(sideMargin, Math.min(maxX, x))),
            y: Math.round(Math.max(topMargin, Math.min(maxY, y)))
        };
    }

    function snapWidgetPos(x: real, y: real, screenW: real, screenH: real, itemW: real, itemH: real): var {
        var snappedX = Math.round(x / 20) * 20;
        var snappedY = Math.round(y / 20) * 20;
        return root.clampWidgetPos(snappedX, snappedY, screenW, screenH, itemW, itemH);
    }

    function resolveWidgetPos(positions, monitorName: string, widgetId: string, screenW: real, screenH: real, itemW: real, itemH: real, defaultX: real, defaultY: real): var {
        var rawX = defaultX;
        var rawY = defaultY;
        if (positions && monitorName && positions[monitorName] && positions[monitorName][widgetId]) {
            var saved = positions[monitorName][widgetId];
            if (typeof saved.x === "number" && isFinite(saved.x) && typeof saved.y === "number" && isFinite(saved.y)) {
                rawX = saved.x * screenW;
                rawY = saved.y * screenH;
            }
        }
        return root.clampWidgetPos(rawX, rawY, screenW, screenH, itemW, itemH);
    }

    function setWidgetPos(monitorName: string, widgetId: string, x: real, y: real, screenW: real, screenH: real): void {
        if (!root.adapter || !monitorName || !widgetId || screenW <= 0 || screenH <= 0) return;
        var rx = Math.round(Math.max(0, Math.min(1, x / screenW)) * 10000) / 10000;
        var ry = Math.round(Math.max(0, Math.min(1, y / screenH)) * 10000) / 10000;
        var prev = root.adapter.desktopWidgetPositions;
        var next = {};
        if (prev && typeof prev === "object") {
            var keys = Object.keys(prev);
            for (var i = 0; i < keys.length; i++) next[keys[i]] = prev[keys[i]];
        }
        var prevMon = next[monitorName];
        var monCopy = {};
        if (prevMon && typeof prevMon === "object") {
            var wKeys = Object.keys(prevMon);
            for (var j = 0; j < wKeys.length; j++) monCopy[wKeys[j]] = prevMon[wKeys[j]];
        }
        monCopy[widgetId] = { x: rx, y: ry };
        next[monitorName] = monCopy;
        root.adapter.desktopWidgetPositions = next;
        fileWriteTimer.restart();
    }

    function resetWidgetPositions(monitorName): void {
        if (!root.adapter) return;
        if (monitorName && typeof monitorName === "string") {
            var prev = root.adapter.desktopWidgetPositions;
            var next = {};
            if (prev && typeof prev === "object") {
                var keys = Object.keys(prev);
                for (var i = 0; i < keys.length; i++) {
                    if (keys[i] !== monitorName) next[keys[i]] = prev[keys[i]];
                }
            }
            root.adapter.desktopWidgetPositions = next;
        } else {
            root.adapter.desktopWidgetPositions = {};
        }
        fileWriteTimer.restart();
    }
    property bool focusModeActive: false
    property bool caffeineOn: false
    readonly property bool suspendAllowed: root.ready
        && root.idleSuspendMinutes > 0
        && !root.caffeineOn
        && !CavaService.isAudioActive
    readonly property int edgeTriggerThickness: 4
    property bool _focusBootApplied: false
    property bool _startupEffectsApplied: false

    function toggleFocusMode(): void {
        focusModeActive = !focusModeActive;
    }

    // Focus joins the windows (Brain_Shell: gaps_in 0, gaps_out 10); hypr_overrides.conf is never touched
    // A function, not a property: onFocusModeActiveChanged runs before dependent bindings update
    function liveGaps(): string {
        return "gaps_in = " + (focusModeActive ? 0 : hyprGapsIn) + ", gaps_out = " + (focusModeActive ? 10 : hyprGapsOut);
    }

    function applyFocusGaps(): void {
        if (gamerModeActive) return; // gamer mode owns the gaps; its exit reloads Hyprland and lands here again
        Quickshell.execDetached(["hyprctl", "eval", "hl.config({ general = { " + liveGaps() + " } })"]);
    }

    onFocusModeActiveChanged: applyFocusGaps()
    onGamerModeActiveChanged: {
        if (gamerModeActive && desktopEditMode) desktopEditMode = false;
        if (!gamerModeActive && focusModeActive) applyFocusGaps();
    }

    // A Hyprland reload restores the static config, so re-apply whichever mode is on
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (!event || event.name !== "configreloaded") return;
            if (root.gamerModeActive) Quickshell.execDetached(["twili", "gamer", "refresh"]);
            else if (root.focusModeActive) root.applyFocusGaps();
        }
    }
    property alias hyprGapsIn: configAdapter.hyprGapsIn
    property alias hyprGapsOut: configAdapter.hyprGapsOut
    property alias hyprRounding: configAdapter.hyprRounding
    property alias hyprBorderSize: configAdapter.hyprBorderSize
    property alias hyprShadowEnabled: configAdapter.hyprShadowEnabled
    property alias hyprShadowRange: configAdapter.hyprShadowRange
    property alias hyprBlurVibrancy: configAdapter.hyprBlurVibrancy
    property alias gpuEcoTuning: configAdapter.gpuEcoTuning
    property alias themeMode: configAdapter.themeMode
    property alias activePowerProfile: configAdapter.activePowerProfile
    property alias autoPowerProfile: configAdapter.autoPowerProfile
    property alias idleDimMinutes: configAdapter.idleDimMinutes
    property alias idleLockMinutes: configAdapter.idleLockMinutes
    property alias idleSuspendMinutes: configAdapter.idleSuspendMinutes
    property alias nightLightEnabled: configAdapter.nightLightEnabled
    property alias nightLightTemp: configAdapter.nightLightTemp
    property alias displayTopology: configAdapter.displayTopology
    property alias activeShader: configAdapter.activeShader
    property alias shaderIntensity: configAdapter.shaderIntensity
    property alias uiFontFamily: configAdapter.uiFontFamily
    property alias monoFontFamily: configAdapter.monoFontFamily
    property alias lockscreenPreset: configAdapter.lockscreenPreset
    property alias sddmWallpaperPath: configAdapter.sddmWallpaperPath
    property var monitorOverrideLines: []
    property bool gamerModeActive: false
    property bool hasPerformanceProfile: false

    function toggleGamerMode(): void {
        Quickshell.execDetached(["twili", "gamer", "toggle"]);
    }

    // ── Storage & Maintenance Telemetry ───────────────────────────────────
    property string diskRootUsage: "..."
    property int diskRootPercent: 0
    property string diskHomeUsage: "..."
    property int diskHomePercent: 0
    property string twiliStateSize: "..."
    property string clipboardCacheSize: "..."
    property string thumbnailCacheSize: "..."
    property int notificationsCount: 0
    property bool isStorageRefreshing: false

    // ── Environment & System Specs ────────────────────────────────────────
    property string twiliVersion: "v1.0.0"
    property string hyprlandVersion: "0.57.0"
    property string linuxKernel: "Linux"
    property string systemHost: "twili"
    property string qtQuickshellVersion: "Qt 6.8+ / Quickshell"
    property string systemArch: "x86_64"
    property string systemDistro: "Arch Linux"
    property string systemCpu: "AMD Ryzen 3 3250U"
    property string systemGpu: "AMD Radeon Vega 3 Graphics"
    property string systemRam: "16 GB"
    property string systemStorageFree: "831 GB libres"

    // ── Apply Hyprland Window Geometry Overrides ──────────────────────────
    function applyHyprGeometry() {
        if (!root.adapter) return;
        var gapsIn = root.adapter.hyprGapsIn;
        var gapsOut = root.adapter.hyprGapsOut;
        var rounding = root.adapter.hyprRounding;
        var borderSize = root.adapter.hyprBorderSize;
        var shadowEnabled = root.adapter.hyprShadowEnabled;
        var shadowRange = root.adapter.hyprShadowRange;
        var blurVibrancy = root.adapter.hyprBlurVibrancy;
        var gpuEco = root.adapter.gpuEcoTuning;

        var blurPasses = gpuEco ? 2 : 3;
        var blurSize = gpuEco ? 6 : 8;
        var shadowPower = gpuEco ? 2 : 4;
        var blurXray = gpuEco ? "true" : "false";

        var luaCode = "hl.config({ general = { " + root.liveGaps() + ", border_size = " + borderSize + " }, decoration = { rounding = " + rounding + ", shadow = { enabled = " + (shadowEnabled ? "true" : "false") + ", range = " + shadowRange + ", render_power = " + shadowPower + " }, blur = { vibrancy = " + blurVibrancy.toFixed(2) + ", passes = " + blurPasses + ", size = " + blurSize + ", xray = " + blurXray + ", new_optimizations = true } } })";
        Quickshell.execDetached(["hyprctl", "eval", luaCode]);

        var overridesPath = root.stateDir + "/twili/hypr_overrides.conf";
        var confContent = "# Twili Hyprland Visual Overrides (Auto-generated)\n"
            + "general:gaps_in = " + gapsIn + "\n"
            + "general:gaps_out = " + gapsOut + "\n"
            + "general:border_size = " + borderSize + "\n"
            + "decoration:rounding = " + rounding + "\n"
            + "decoration:shadow:enabled = " + (shadowEnabled ? "true" : "false") + "\n"
            + "decoration:shadow:range = " + shadowRange + "\n"
            + "decoration:shadow:render_power = " + shadowPower + "\n"
            + "decoration:blur:vibrancy = " + blurVibrancy.toFixed(2) + "\n"
            + "decoration:blur:passes = " + blurPasses + "\n"
            + "decoration:blur:size = " + blurSize + "\n"
            + "decoration:blur:new_optimizations = true\n"
            + "decoration:blur:xray = " + blurXray + "\n";

        if (root.monitorOverrideLines && root.monitorOverrideLines.length > 0) {
            for (var i = 0; i < root.monitorOverrideLines.length; i++) {
                confContent += "monitor = " + root.monitorOverrideLines[i] + "\n";
            }
        }

        saveOverridesProc.command = [
            "bash", "-c",
            "printf '%s' '" + confContent.replace(/'/g, "'\\''") + "' > '" + overridesPath + ".tmp' && mv -f '" + overridesPath + ".tmp' '" + overridesPath + "'"
        ];
        saveOverridesProc.running = true;
    }

    function setDisplayTopology(mode, monitorRules) {
        if (root.adapter) {
            root.adapter.displayTopology = mode;
        }
        root.monitorOverrideLines = Array.isArray(monitorRules) ? monitorRules : [];
        root.applyHyprGeometry();
    }

    function applyDisplayTopology(modeId) {
        var mons = Hyprland.monitors ? Hyprland.monitors.values : [];
        var intName = "eDP-1";
        var exts = [];
        for (var i = 0; i < mons.length; i++) {
            var m = mons[i];
            if (!m || !m.name) continue;
            if (m.name.indexOf("eDP") === 0) intName = m.name;
            else exts.push(m.name);
        }
        if (modeId !== "internal" && exts.length === 0) return false;

        var rules = [];
        if (modeId === "internal") {
            rules.push(intName + ",preferred,auto,1");
            for (var j = 0; j < exts.length; j++) rules.push(exts[j] + ",disable");
        } else if (modeId === "mirror") {
            rules.push(intName + ",preferred,auto,1");
            for (var k = 0; k < exts.length; k++) rules.push(exts[k] + ",preferred,auto,1,mirror," + intName);
        } else if (modeId === "extend") {
            rules.push(intName + ",preferred,auto,1");
            for (var n = 0; n < exts.length; n++) rules.push(exts[n] + ",preferred,auto-right,1");
        } else if (modeId === "external") {
            rules.push(exts[0] + ",preferred,0x0,1");
            for (var p = 1; p < exts.length; p++) rules.push(exts[p] + ",preferred,auto-right,1");
            rules.push(intName + ",disable");
        } else {
            return false;
        }

        var luaRules = [];
        var persistedRules = [];
        for (var r = 0; r < rules.length; r++) {
            var parts = rules[r].split(",");
            var outName = parts[0] || "";
            var out = JSON.stringify(outName);
            if (parts[1] === "disable") {
                luaRules.push("hl.monitor({ output = " + out + ", disabled = true, mirror = \"\" })");
                // Nunca persistir el apagado de la pantalla interna para evitar arrancar a oscuras
                if (outName.indexOf("eDP") !== 0) {
                    persistedRules.push(rules[r]);
                }
            } else {
                var mode = JSON.stringify(parts[1] || "preferred");
                var pos = JSON.stringify(parts[2] || "auto");
                var scale = parseFloat(parts[3]) || 1;
                var mirrorVal = (parts[4] === "mirror" && parts[5]) ? parts[5] : "";
                luaRules.push("hl.monitor({ output = " + out + ", disabled = false, mode = " + mode + ", position = " + pos + ", scale = " + scale + ", mirror = " + JSON.stringify(mirrorVal) + " })");
                persistedRules.push(rules[r]);
            }
        }
        if (luaRules.length > 0) {
            Quickshell.execDetached(["hyprctl", "eval", luaRules.join("; ")]);
        }
        root.setDisplayTopology(modeId, persistedRules);
        return true;
    }

    FileView {
        id: overridesFileView
        path: root.stateDir + "/twili/hypr_overrides.conf"
        onLoaded: {
            if (root.monitorOverrideLines && root.monitorOverrideLines.length > 0) return;
            var raw = overridesFileView.text();
            if (!raw) return;
            var lines = raw.split("\n");
            var loaded = [];
            for (var i = 0; i < lines.length; i++) {
                var m = lines[i].match(/^\s*monitor\s*=\s*(.+)$/);
                if (m) {
                    var rule = m[1].trim();
                    if (rule.length > 0 && !/^eDP[^,]*,\s*disable$/i.test(rule)) loaded.push(rule);
                }
            }
            if (loaded.length > 0) root.monitorOverrideLines = loaded;
        }
    }

    Process {
        id: saveOverridesProc
    }

    function resetVisualOverrides(): void {
        root.monitorOverrideLines = [];
        if (root.adapter) {
            root.adapter.hyprGapsIn = 4;
            root.adapter.hyprGapsOut = 14;
            root.adapter.hyprRounding = 17;
            root.adapter.hyprBorderSize = 1;
            root.adapter.hyprShadowEnabled = true;
            root.adapter.hyprShadowRange = 15;
            root.adapter.hyprBlurVibrancy = 0.40;
            root.adapter.gpuEcoTuning = true;
        }
        var overridesPath = root.stateDir + "/twili/hypr_overrides.conf";
        Quickshell.execDetached([
            "bash", "-c",
            "rm -f \"$1\" && hyprctl reload >/dev/null 2>&1 && notify-send -a 'Twili' -t 2000 \"$2\" \"$3\"",
            "_", overridesPath,
            I18n.lang === "es" ? "Ajustes visuales" : "Visual settings",
            I18n.lang === "es" ? "Restablecidos a valores base" : "Reset to defaults"
        ]);
    }

    Timer {
        id: shaderDebounceTimer
        interval: 120
        repeat: false
        onTriggered: {
            const name = root.activeShader;
            const intensity = Math.max(0.1, Math.min(1.0, root.shaderIntensity));
            if (!name) {
                Quickshell.execDetached(["hyprctl", "eval", "hl.config({ decoration = { screen_shader = '' } })"]);
                return;
            }
            const cfgDir = Quickshell.env("XDG_CONFIG_HOME") || ((Quickshell.env("HOME") || "") + "/.config");
            const cacheDir = Quickshell.env("XDG_CACHE_HOME") || ((Quickshell.env("HOME") || "") + "/.cache");
            const srcPath = cfgDir + "/hypr/shaders/" + name + ".glsl";
            const outPath = cacheDir + "/twili/active_shader.glsl";
            const py = "import pathlib; s=pathlib.Path('" + srcPath + "').read_text().replace('void main()','void _twili_orig_main()',1); "
                + "s += '\\nvoid main() { vec4 _twili_orig = texture(tex, v_texcoord); _twili_orig_main(); fragColor = mix(_twili_orig, fragColor, " + intensity.toFixed(2) + "); }\\n'; "
                + "out=pathlib.Path('" + outPath + "'); out.parent.mkdir(parents=True, exist_ok=True); out.write_text(s)";
            Quickshell.execDetached([
                "bash", "-c",
                "python3 -c \"" + py + "\" && hyprctl eval \"hl.config({ decoration = { screen_shader = '" + outPath + "' } })\""
            ]);
        }
    }

    function applyScreenShader(name: string, intensity: real): void {
        if (!root.adapter) return;
        root.adapter.activeShader = name;
        root.adapter.shaderIntensity = Math.max(0.1, Math.min(1.0, intensity));
        shaderDebounceTimer.restart();
    }

    property string _pendingColorScheme: ""

    Timer {
        id: colorSchemeTimer
        interval: 150
        repeat: false
        onTriggered: {
            if (root._pendingColorScheme === "") return;
            colorSchemeProc.targetScheme = root._pendingColorScheme;
            colorSchemeProc.command = ["twili", "theme", "apply", "--scheme", root._pendingColorScheme, "--no-wallpaper"];
            colorSchemeProc.running = false;
            colorSchemeProc.running = true;
        }
    }

    Process {
        id: colorSchemeProc
        property string targetScheme: ""
        command: ["twili", "theme", "apply", "--scheme", "dark", "--no-wallpaper"]
        running: false
        onExited: function(code) {
            if (code === 0 && targetScheme !== "" && root.adapter) {
                root.adapter.themeMode = targetScheme;
            }
        }
    }

    function setColorScheme(scheme: string): void {
        if (scheme !== "dark" && scheme !== "light" && scheme !== "auto") return;
        if (typeof Theme !== "undefined" && !Theme.supportsColorMode(scheme)) return;
        root._pendingColorScheme = scheme;
        colorSchemeTimer.restart();
    }

    function setLockscreenPreset(preset: string): void {
        if (!root.adapter) return;
        root.adapter.lockscreenPreset = preset;
        const pFile = root.stateDir + "/twili/lock_preset";
        Quickshell.execDetached([
            "bash", "-c",
            "mkdir -p '" + root.stateDir + "/twili' && printf '%s' '" + preset + "' > '" + pFile + "' && twili theme apply >/dev/null 2>&1"
        ]);
    }

    function setSddmWallpaper(wallPath: string): void {
        if (!root.adapter) return;
        root.adapter.sddmWallpaperPath = wallPath || "";
        Quickshell.execDetached([
            "bash", "-c",
            "mkdir -p \"$2/twili\" && printf '%s' \"$1\" > \"$2/twili/sddm_wallpaper_path\" && twili theme apply >/dev/null 2>&1 && notify-send -a 'Twili' -t 1800 'SDDM' \"$3\"",
            "--", wallPath || "", root.stateDir,
            I18n.lang === "es"
                ? "Fondo SDDM actualizado (pulsa Aplicar a SDDM para copiarlo al sistema)"
                : "SDDM wallpaper updated (press Apply to SDDM to copy it to the system)"
        ]);
    }

    function syncSddmTheme(): void {
        const sddmSrc = (root.adapter && root.adapter.sddmWallpaperPath) ? root.adapter.sddmWallpaperPath : "";
        const avatarSrc = (root.adapter && root.adapter.avatarPath) ? root.adapter.avatarPath.replace(/^file:\/\//, "") : "";
        Quickshell.execDetached([
            "bash", "-c",
            "ST=\"${XDG_STATE_HOME:-$HOME/.local/state}/twili/sddm_theme.conf\"; " +
            "BG_SHARP=\"${XDG_CACHE_HOME:-$HOME/.cache}/twili/sddm_wallpaper.png\"; " +
            "BG_BLUR=\"${XDG_CACHE_HOME:-$HOME/.cache}/twili/sddm_wallpaper_blurred.png\"; " +
            "[ -f \"$BG_BLUR\" ] || BG_BLUR=\"${XDG_CACHE_HOME:-$HOME/.cache}/twili/lock_wallpaper_blurred.png\"; " +
            "TD=\"${XDG_STATE_HOME:-$HOME/.local/state}/twili/repos/twili/sddm/twili\"; " +
            "[ -d \"$TD\" ] || TD=\"/usr/share/sddm/themes/twili\"; " +
            "SRC=\"$1\"; " +
            "[ -n \"$SRC\" ] && [ -f \"$SRC\" ] || SRC=$(jq -r '.wallpaper_path // empty' \"${XDG_STATE_HOME:-$HOME/.local/state}/twili/theme/current.json\" 2>/dev/null || true); " +
            "AVATAR=\"$2\"; " +
            "[ -n \"$AVATAR\" ] && [ -f \"$AVATAR\" ] || AVATAR=\"$HOME/.face\"; " +
            "pkexec bash -c '" +
            "set -e; " +
            "TD=\"$1\"; ST=\"$2\"; BG_BLUR=\"$3\"; SRC=\"$4\"; AVATAR=\"$5\"; BG_SHARP=\"$6\"; " +
            "mkdir -p /usr/share/sddm/themes/twili; " +
            "cp -fL \"$TD/Main.qml\" \"$TD/metadata.desktop\" /usr/share/sddm/themes/twili/; " +
            "install -m 0644 \"$ST\" /usr/share/sddm/themes/twili/theme.conf; " +
            "if [ -f \"$BG_BLUR\" ]; then install -m 0644 \"$BG_BLUR\" /usr/share/sddm/themes/twili/background_blurred.png; fi; " +
            "EXT=\"${SRC##*.}\"; EXT=$(printf \"%s\" \"$EXT\" | tr \"[:upper:]\" \"[:lower:]\"); " +
            "if [ -n \"$SRC\" ] && [ -f \"$SRC\" ] && { [ \"$EXT\" = \"mp4\" ] || [ \"$EXT\" = \"webm\" ] || [ \"$EXT\" = \"mkv\" ]; }; then " +
            "  install -m 0644 \"$SRC\" \"/usr/share/sddm/themes/twili/background.$EXT\"; " +
            "  if [ -f \"$BG_SHARP\" ]; then install -m 0644 \"$BG_SHARP\" /usr/share/sddm/themes/twili/background.png; " +
            "  elif [ -f \"$BG_BLUR\" ]; then install -m 0644 \"$BG_BLUR\" /usr/share/sddm/themes/twili/background.png; fi; " +
            "elif [ -n \"$SRC\" ] && [ -f \"$SRC\" ]; then " +
            "  install -m 0644 \"$SRC\" /usr/share/sddm/themes/twili/background.png; " +
            "elif [ -f \"$BG_SHARP\" ]; then " +
            "  install -m 0644 \"$BG_SHARP\" /usr/share/sddm/themes/twili/background.png; " +
            "elif [ -f \"$BG_BLUR\" ]; then " +
            "  install -m 0644 \"$BG_BLUR\" /usr/share/sddm/themes/twili/background.png; " +
            "fi; " +
            "if [ -f \"$AVATAR\" ]; then install -m 0644 \"$AVATAR\" /usr/share/sddm/themes/twili/avatar.png; fi" +
            "' _ \"$TD\" \"$ST\" \"$BG_BLUR\" \"$SRC\" \"$AVATAR\" \"$BG_SHARP\" " +
            "&& notify-send -a 'Twili' -t 2000 'SDDM' \"$3\"",
            "--", sddmSrc, avatarSrc,
            I18n.lang === "es"
                ? "Tema y fondo sincronizados en /usr/share/sddm/themes/twili"
                : "Theme and wallpaper synced to /usr/share/sddm/themes/twili"
        ]);
    }

    // ── Power & Display Methods ──────────────────────────────────────────
    function setPowerProfile(profile) {
        if (!root.adapter) return;
        root.adapter.activePowerProfile = profile;
        var label = profile === "performance"
            ? I18n.t("profile_perf")
            : (profile === "power-saver" ? I18n.t("profile_saver") : I18n.t("profile_balanced"));
        var title = I18n.lang === "es" ? "Perfil de energía" : "Power profile";
        var okBody = (I18n.lang === "es" ? "Activo: " : "Active: ") + label;
        var errBody = (I18n.lang === "es" ? "No se pudo cambiar a " : "Could not switch to ") + label;
        Quickshell.execDetached([
            "bash", "-c",
            "if powerprofilesctl set \"$1\" 2>/dev/null; then notify-send -a 'Twili' -t 1800 -r 9998 \"$2\" \"$3\"; else notify-send -a 'Twili' -u normal -t 2500 \"$2\" \"$4\"; fi",
            "_", profile, title, okBody, errBody
        ]);
        powerProfileSyncTimer.restart();
    }

    Timer {
        id: powerProfileSyncTimer
        interval: 250
        repeat: false
        onTriggered: {
            powerProfileQueryProc.running = false;
            powerProfileQueryProc.running = true;
        }
    }

    function applyAutoPowerProfile(): void {
        if (!root.ready || !root.adapter || !root.adapter.autoPowerProfile) return;
        if (root.gamerModeActive) return;
        var target = UPower.onBattery ? "power-saver" : "balanced";
        if (root.adapter.activePowerProfile === target) return;
        root.setPowerProfile(target);
    }

    Connections {
        target: UPower
        function onOnBatteryChanged() {
            root.applyAutoPowerProfile();
        }
    }

    Process {
        id: caffeineProc
        command: [
            "systemd-inhibit", "--what=idle:sleep",
            "--who=Twili", "--why=Caffeine mode", "sleep", "infinity"
        ]
        running: root.caffeineOn
    }

    IdleMonitor {
        id: suspendMonitor
        enabled: root.suspendAllowed
        timeout: Math.max(1, root.idleSuspendMinutes * 60)
        respectInhibitors: true
        onIsIdleChanged: {
            if (isIdle && root.suspendAllowed) {
                Quickshell.execDetached(["systemctl", "suspend"]);
            }
        }
    }

    function applyIdleTimers() {
        if (!root.adapter) return;
        var dimMin = Math.max(0, root.adapter.idleDimMinutes);
        var lockMin = Math.max(0, root.adapter.idleLockMinutes);

        var conf = "general {\n"
            + "    lock_cmd = quickshell ipc call lock lock || pidof hyprlock || hyprlock\n"
            + "    before_sleep_cmd = loginctl lock-session\n"
            + "}\n";

        if (dimMin > 0) {
            conf += "\nlistener {\n"
                + "    timeout = " + (dimMin * 60) + "\n"
                + "    on-timeout = brightnessctl -s set 10%\n"
                + "    on-resume = brightnessctl -r\n"
                + "}\n";
        }

        if (lockMin > 0) {
            conf += "\nlistener {\n"
                + "    timeout = " + (lockMin * 60) + "\n"
                + "    on-timeout = loginctl lock-session\n"
                + "}\n";
        }

        var idlePath = root.stateDir + "/twili/hypridle.conf";
        saveIdleProc.command = [
            "bash", "-c",
            "printf '%s' '" + conf.replace(/'/g, "'\\''") + "' > '" + idlePath + ".tmp' && mv -f '" + idlePath + ".tmp' '" + idlePath + "' && (pkill -x hypridle || true); sleep 0.2; setsid -f hypridle -c '" + idlePath + "' >/dev/null 2>&1 || true"
        ];
        saveIdleProc.running = true;
    }

    Process {
        id: saveIdleProc
    }

    function applyNightLight() {
        if (!root.adapter) return;
        var enabled = root.adapter.nightLightEnabled;
        var temp = Math.max(2500, Math.min(6500, root.adapter.nightLightTemp));
        if (!enabled || temp >= 6500) {
            Quickshell.execDetached([
                "bash", "-c",
                "pkill -x hyprsunset 2>/dev/null; pkill -x gammastep 2>/dev/null; pkill -x wlsunset 2>/dev/null || true"
            ]);
        } else {
            Quickshell.execDetached([
                "bash", "-c",
                "pkill -x hyprsunset 2>/dev/null; pkill -x gammastep 2>/dev/null; pkill -x wlsunset 2>/dev/null || true; if command -v hyprsunset >/dev/null 2>&1; then hyprsunset -t " + temp + " & elif command -v gammastep >/dev/null 2>&1; then gammastep -O " + temp + " & elif command -v wlsunset >/dev/null 2>&1; then wlsunset -t " + temp + " & fi"
            ]);
        }
    }

    Process {
        id: powerProfileQueryProc
        command: ["powerprofilesctl", "get"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                var p = data.trim();
                if (p === "performance" || p === "balanced" || p === "power-saver") {
                    if (root.adapter) root.adapter.activePowerProfile = p;
                }
            }
        }
    }

    Process {
        id: powerProfileListProc
        command: ["powerprofilesctl", "list"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                if (data.indexOf("performance:") !== -1) root.hasPerformanceProfile = true;
            }
        }
    }

    // ── Maintenance & Storage Methods ─────────────────────────────────────
    function refreshStorageStats() {
        if (!storageStatsProc.running) {
            root.isStorageRefreshing = true;
            storageStatsProc.running = true;
        }
    }

    function wipeClipboard() {
        Quickshell.execDetached([
            "bash", "-c",
            "if command -v cliphist >/dev/null 2>&1; then cliphist wipe 2>/dev/null || true; fi; " +
            "rm -rf \"$HOME/.cache/cliphist\"/* \"$XDG_RUNTIME_DIR/twili/cliphist-thumbs\"/* 2>/dev/null || true"
        ]);
        root.clipboardCacheSize = "0B";
        storageRefreshTimer.restart();
    }

    function clearNotifications() {
        var notifPath = root.stateDir + "/twili/notifications.json";
        Quickshell.execDetached([
            "bash", "-c",
            "printf '[]' > '" + notifPath + "' 2>/dev/null || true"
        ]);
        root.notificationsCount = 0;
        storageRefreshTimer.restart();
    }

    function purgeThumbnails() {
        Quickshell.execDetached([
            "bash", "-c",
            "rm -rf \"$HOME/.cache/thumbnails\"/* 2>/dev/null || true"
        ]);
        root.thumbnailCacheSize = "0B";
        storageRefreshTimer.restart();
    }

    function restartShell() {
        Quickshell.execDetached(["systemctl", "--user", "restart", "twili-shell.service"]);
    }

    function copySystemSpecs() {
        var text = "╭───────────────────────────────────────────╮\n"
            + "│  Twili Shell — Hardware & Gaming Specs    │\n"
            + "╰───────────────────────────────────────────╯\n"
            + "  • Procesador (CPU):  " + root.systemCpu + "\n"
            + "  • Gráficos (GPU):    " + root.systemGpu + "\n"
            + "  • Memoria (RAM):     " + root.systemRam + "\n"
            + "  • Almacenamiento:    " + root.systemStorageFree + "\n"
            + "  • Sistema / Distro:  " + root.systemDistro + " (" + root.systemArch + ")\n"
            + "  • Kernel Linux:      " + root.linuxKernel + "\n"
            + "  • Compositor:        Hyprland " + root.hyprlandVersion + "\n"
            + "  • Shell UI & Stack:  Twili " + root.twiliVersion + " (" + root.qtQuickshellVersion + ")\n"
            + "  • Host:              " + root.systemHost + "\n";
        Quickshell.execDetached([
            "bash", "-c",
            "printf '%b' " + JSON.stringify(text) + " | wl-copy 2>/dev/null || true"
        ]);
    }

    Process {
        id: sysSpecsProc
        command: [
            "bash", "-c",
            "HYPR_V=$(hyprctl version 2>/dev/null | awk '/Tag:/ {print $2}' | tr -d 'v,' || echo '0.57.0'); " +
            "KERNEL_V=$(uname -r); " +
            "ARCH_V=$(uname -m); " +
            "HOST_V=\"$(whoami)@$(cat /etc/hostname 2>/dev/null || uname -n)\"; " +
            "QS_V=$(quickshell --version 2>/dev/null | awk '{print $1 \" \" $2}' || echo 'Quickshell 0.3.2'); " +
            "DISTRO_V=$(grep -m1 '^NAME=' /etc/os-release 2>/dev/null | cut -d= -f2- | tr -d '\"' || echo 'Arch Linux'); " +
            "CPU_V=$(grep -m1 'model name' /proc/cpuinfo 2>/dev/null | cut -d: -f2- | sed -e 's/^[ \t]*//; s/ with Radeon Graphics//' || echo 'x86 CPU'); " +
            "CORES_V=$(nproc 2>/dev/null || echo '4'); " +
            "GPU_V=$(glxinfo -B 2>/dev/null | awk -F: '/Device:/ {print $2}' | head -n1 | sed -e 's/^[ \t]*//; s/ (.*//' || echo ''); " +
            "[ -z \"$GPU_V\" ] && GPU_V=$(lspci 2>/dev/null | grep -iE 'vga|3d' | head -n1 | cut -d: -f3- | sed -e 's/^[ \t]*//; s/ (rev.*)//' || echo 'Integrated GPU'); " +
            "RAM_V=$(free -h 2>/dev/null | awk '/^Mem:/ {print $2}' || echo '16Gi'); " +
            "DISK_V=$(df -h /home 2>/dev/null | awk 'NR==2 {print $4 \" libres (\" $2 \" tot)\"}' || echo ''); " +
            "printf '%s|%s|%s|%s|%s|%s|%s (%s hilos)|%s|%s RAM|%s\n' " +
            "\"$HYPR_V\" \"$KERNEL_V\" \"$ARCH_V\" \"$HOST_V\" \"Qt 6.8+ / $QS_V\" \"$DISTRO_V\" \"$CPU_V\" \"$CORES_V\" \"$GPU_V\" \"$RAM_V\" \"$DISK_V\""
        ]
        running: true
        stdout: SplitParser {
            onRead: data => {
                var raw = data.trim();
                if (!raw) return;
                var parts = raw.split("|");
                if (parts.length >= 10) {
                    if (parts[0]) root.hyprlandVersion = parts[0];
                    if (parts[1]) root.linuxKernel = parts[1];
                    if (parts[2]) root.systemArch = parts[2];
                    if (parts[3]) root.systemHost = parts[3];
                    if (parts[4]) root.qtQuickshellVersion = parts[4];
                    if (parts[5]) root.systemDistro = parts[5];
                    if (parts[6]) root.systemCpu = parts[6];
                    if (parts[7]) root.systemGpu = parts[7];
                    if (parts[8]) root.systemRam = parts[8];
                    if (parts[9]) root.systemStorageFree = parts[9];
                }
            }
        }
    }

    Process {
        id: storageStatsProc
        command: [
            "bash", "-c",
            "eval $(df -h / | awk 'NR==2 {print \"R_USED=\\\"\" $3 \"\\\"; R_TOT=\\\"\" $2 \"\\\"; R_PCT=\\\"\" $5 \"\\\"\"}'); " +
            "eval $(df -h /home | awk 'NR==2 {print \"H_USED=\\\"\" $3 \"\\\"; H_TOT=\\\"\" $2 \"\\\"; H_PCT=\\\"\" $5 \"\\\"\"}'); " +
            "TWILI_SZ=$(du -sh \"$HOME/.local/state/twili\" 2>/dev/null | awk '{print $1}' || echo \"0B\"); " +
            "THUMB_SZ=$(du -sh \"$HOME/.cache/thumbnails\" 2>/dev/null | awk '{print $1}' || echo \"0B\"); " +
            "CLIP_DB_SZ=$(du -sh \"$HOME/.cache/cliphist\" 2>/dev/null | awk '{print $1}' || echo \"0B\"); " +
            "NOTIF_CNT=$(jq 'length' \"$HOME/.local/state/twili/notifications.json\" 2>/dev/null || grep -c '\"id\"' \"$HOME/.local/state/twili/notifications.json\" 2>/dev/null || echo 0); " +
            "printf \"%s|%s|%s|%s|%s|%s|%s|%s|%s|%s\\n\" " +
            "  \"$R_USED / $R_TOT\" \"$R_PCT\" \"$H_USED / $H_TOT\" \"$H_PCT\" " +
            "  \"$TWILI_SZ\" \"$CLIP_DB_SZ\" \"$THUMB_SZ\" \"$NOTIF_CNT\" " +
            "  \"${R_PCT%\\%}\" \"${H_PCT%\\%}\""
        ]
        running: false
        stdout: SplitParser {
            onRead: data => {
                root.isStorageRefreshing = false;
                var raw = data.trim();
                if (!raw) return;
                var parts = raw.split("|");
                if (parts.length >= 10) {
                    root.diskRootUsage = parts[0];
                    root.diskRootPercent = parseInt(parts[8], 10) || 0;
                    root.diskHomeUsage = parts[2];
                    root.diskHomePercent = parseInt(parts[9], 10) || 0;
                    root.twiliStateSize = parts[4];
                    root.clipboardCacheSize = parts[5];
                    root.thumbnailCacheSize = parts[6];
                    root.notificationsCount = parseInt(parts[7], 10) || 0;
                }
            }
        }
    }

    Timer {
        id: storageRefreshTimer
        interval: 1200
        repeat: false
        onTriggered: root.refreshStorageStats()
    }

    // ── Helper Methods ───────────────────────────────────────────────────
    function getValue(key, fallback) {
        if (!root.adapter) return fallback;
        var val = root.adapter[key];
        return val !== undefined ? val : fallback;
    }

    function setValue(key, value) {
        if (!root.adapter) return;
        root.adapter[key] = value;
        fileWriteTimer.restart();
    }

    // ── Debounce Timers ──────────────────────────────────────────────────
    Timer {
        id: fileReloadTimer
        interval: root.debounceMs
        repeat: false
        onTriggered: configFileView.reload()
    }

    Timer {
        id: fileWriteTimer
        interval: root.debounceMs
        repeat: false
        onTriggered: configFileView.writeAdapter()
    }

    // ── Directory bootstrap ──────────────────────────────────────────────
    Component.onCompleted: {
        mkdirProc.running = true;
        root.refreshStorageStats();
    }

    Process {
        id: mkdirProc
        command: ["mkdir", "-p", root.stateDir + "/twili"]
        onExited: function(code) {
            configFileView.reload();
        }
    }

    // ── FileView with JsonAdapter ────────────────────────────────────────
    FileView {
        id: configFileView
        path: root.filePath
        watchChanges: true
        onFileChanged: fileReloadTimer.restart()
        onAdapterUpdated: fileWriteTimer.restart()
        onLoaded: {
            root.ready = true;
            if (!root._focusBootApplied) {
                root._focusBootApplied = true;
                root.focusModeActive = configAdapter.focusModeBoot;
            }
            if (typeof I18n !== "undefined" && root.adapter.language) {
                I18n.lang = root.adapter.language;
            }
            if (typeof ShellState !== "undefined" && ShellState.dnd !== root.adapter.dndEnabled) {
                ShellState.dnd = root.adapter.dndEnabled;
            }
            if (!root._startupEffectsApplied) {
                root._startupEffectsApplied = true;
                root.applyAutoPowerProfile();
                root.applyIdleTimers();
                if (configAdapter.nightLightEnabled) {
                    root.applyNightLight();
                }
                if (configAdapter.activeShader && configAdapter.activeShader.length > 0) {
                    root.applyScreenShader(configAdapter.activeShader, configAdapter.shaderIntensity);
                }
            }
        }
        onLoadFailed: function(error) {
            writeAdapter();
            root.ready = true;
            if (!root._focusBootApplied) {
                root._focusBootApplied = true;
                root.focusModeActive = configAdapter.focusModeBoot;
            }
        }

        JsonAdapter {
            id: configAdapter

            property string language: "es"              // "es" | "en"
            property string avatarPath: ""              // empty = wallpaper fallback
            property bool focusModeBoot: false          // Start shell with notches hidden
            property bool focusModeHoverExpand: true    // Expand notches when hovering top edge
            property bool reduceMotion: false           // Disable UI animations and loading spinners
            property bool desktopClockEnabled: true     // Bottom-layer desktop clock (41.2)
            property bool desktopWavesEnabled: true     // Bottom-layer CAVA audio wave on empty workspace (41.3)
            property bool desktopWidgetsEnabled: true   // Note, music & system cards on empty workspace
            property var desktopWidgetPositions: ({})   // Per-monitor proportional widget positions (44.1)
            property int hyprGapsIn: 4
            property int hyprGapsOut: 14
            property int hyprRounding: 17
            property int hyprBorderSize: 1
            property bool hyprShadowEnabled: true
            property int hyprShadowRange: 15
            property real hyprBlurVibrancy: 0.40
            property bool gpuEcoTuning: true
            property string themeMode: "dark"
            property string activePowerProfile: "balanced" // "power-saver" | "balanced" | "performance"
            property bool autoPowerProfile: true
            property int idleDimMinutes: 5
            property int idleLockMinutes: 10
            property int idleSuspendMinutes: 20
            property bool nightLightEnabled: false
            property int nightLightTemp: 4500              // Kelvin (2500 .. 6500)
            property string displayTopology: "internal"    // "internal" | "mirror" | "extend" | "external"
            property string activeShader: ""
            property real shaderIntensity: 0.75
            property string uiFontFamily: "sans-serif"
            property string monoFontFamily: "monospace"
            property string lockscreenPreset: "side-card"
            property string sddmWallpaperPath: ""
            property bool dndEnabled: false
        }
    }

    // ── Gamer Mode State Watcher ──────────────────────────────────────────
    property var _preGamerLiquid: null

    FileView {
        id: gamerModeFileView
        path: Quickshell.env("XDG_RUNTIME_DIR")
            ? (Quickshell.env("XDG_RUNTIME_DIR") + "/twili-gamer.state")
            : (root.stateDir + "/twili/gamer_mode.json")
        watchChanges: true
        onFileChanged: root._parseGamerMode()
        onLoaded: root._parseGamerMode()
    }

    function _parseGamerMode(): void {
        gamerModeFileView.reload();
        var raw = gamerModeFileView.text();
        if (!raw || raw.trim() === "") return;
        try {
            const data = JSON.parse(raw);
            const isGamer = Boolean(data.active);
            if (root.gamerModeActive !== isGamer) {
                root.gamerModeActive = isGamer;
                if (typeof Theme !== "undefined" && Theme.setShellLiquidEnabled) {
                    if (isGamer) {
                        root._preGamerLiquid = Theme.shellLiquidEnabled;
                        Theme.setShellLiquidEnabled(false);
                    } else if (root._preGamerLiquid !== null) {
                        Theme.setShellLiquidEnabled(root._preGamerLiquid);
                        root._preGamerLiquid = null;
                    }
                }
            }
        } catch (e) {
            // ignore
        }
    }

    // ── Language & DND synchronization ───────────────────────────────────
    Connections {
        target: root.adapter
        function onLanguageChanged() {
            if (typeof I18n !== "undefined" && I18n.lang !== root.adapter.language) {
                I18n.lang = root.adapter.language;
            }
        }
        function onDndEnabledChanged() {
            if (typeof ShellState !== "undefined" && ShellState.dnd !== root.adapter.dndEnabled) {
                ShellState.dnd = root.adapter.dndEnabled;
            }
        }
        function onAutoPowerProfileChanged() {
            if (root.adapter && root.adapter.autoPowerProfile) {
                root.applyAutoPowerProfile();
            }
        }
    }

    Connections {
        target: ShellState
        function onDndChanged() {
            if (root.ready && root.adapter.dndEnabled !== ShellState.dnd) {
                root.adapter.dndEnabled = ShellState.dnd;
            }
        }
        function onScreenLockedChanged() {
            if (ShellState.screenLocked && root.desktopEditMode) {
                root.desktopEditMode = false;
            }
        }
    }

    Connections {
        target: Popups
        function onActiveChanged() {
            if (Popups.active !== "" && root.desktopEditMode) {
                root.desktopEditMode = false;
            }
        }
    }
}
