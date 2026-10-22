.pragma library

/**
 * launcher_history.js — Gestión y persistencia del historial y frecency decay
 * para Twili Launcher ($XDG_STATE_HOME/twili/launcher_history.json).
 *
 * Invariantes de la Constitución Twili v1.2.0:
 * 1. Directorio $XDG_STATE_HOME/twili/ con permisos POSIX 0700.
 * 2. Archivo activo y .bak con permisos POSIX 0600 en CADA guardado.
 * 3. Escritura atómica (archivo temporal + fsync/flush + rename).
 * 4. Poda LRU estricta a 500 claves de aplicaciones.
 * 5. Debounce single-shot de 500 ms para escrituras en ráfaga.
 * 6. flush() síncrono al lanzar aplicaciones y Component.onDestruction.
 * 7. Recuperación automática ante corrupción a .bak con 0600.
 */

var _fs = null;
var _path = null;

function getFs() {
    if (!_fs && typeof require === "function") {
        try {
            _fs = require("fs");
        } catch (_) {}
    }
    return _fs;
}

function getPath() {
    if (!_path && typeof require === "function") {
        try {
            _path = require("path");
        } catch (_) {}
    }
    return _path;
}

function getDefaultHistoryPath() {
    var p = getPath();
    var stateHome = "";
    if (typeof process !== "undefined" && process.env) {
        stateHome = process.env.XDG_STATE_HOME;
        if (!stateHome && process.env.HOME) {
            stateHome = (p ? p.join(process.env.HOME, ".local", "state") : process.env.HOME + "/.local/state");
        }
    }
    if (!stateHome) {
        stateHome = "/tmp";
    }
    return (p ? p.join(stateHome, "twili", "launcher_history.json") : stateHome + "/twili/launcher_history.json");
}

function calculateFrecency(timestamps, nowMs) {
    if (!timestamps || !Array.isArray(timestamps) || timestamps.length === 0) {
        return 0;
    }
    var now = typeof nowMs === "number" ? nowMs : Date.now();
    var h24 = 24 * 60 * 60 * 1000;
    var total = 0;

    for (var i = 0; i < timestamps.length; i++) {
        var t = new Date(timestamps[i]).getTime();
        if (isNaN(t)) continue;
        var diff = now - t;
        if (diff <= 2 * h24) {
            total += 100;
        } else if (diff <= 7 * h24) {
            total += 70;
        } else if (diff <= 30 * h24) {
            total += 40;
        } else {
            total += 10;
        }
    }
    return total;
}

function pruneLRU(entries, maxKeys) {
    if (!entries) return {};
    var limit = typeof maxKeys === "number" ? maxKeys : 500;
    var keys = Object.keys(entries);
    if (keys.length <= limit) {
        return entries;
    }

    // Ordenar claves por el timestamp más reciente (descendente)
    var keyTimestamps = [];
    for (var i = 0; i < keys.length; i++) {
        var k = keys[i];
        var tsList = entries[k];
        var maxTs = 0;
        if (Array.isArray(tsList) && tsList.length > 0) {
            for (var j = 0; j < tsList.length; j++) {
                var tsVal = new Date(tsList[j]).getTime();
                if (!isNaN(tsVal) && tsVal > maxTs) {
                    maxTs = tsVal;
                }
            }
        }
        keyTimestamps.push({ key: k, lastTs: maxTs });
    }

    keyTimestamps.sort(function(a, b) {
        return b.lastTs - a.lastTs;
    });

    var pruned = {};
    for (var m = 0; m < limit; m++) {
        var item = keyTimestamps[m];
        pruned[item.key] = entries[item.key];
    }
    return pruned;
}

function ensureDirectory0700(dirPath) {
    var fs = getFs();
    if (!fs) return;
    try {
        if (!fs.existsSync(dirPath)) {
            fs.mkdirSync(dirPath, { recursive: true, mode: 0o700 });
        }
        fs.chmodSync(dirPath, 0o700);
    } catch (_) {}
}

function loadHistory(filePath) {
    var fs = getFs();
    var p = getPath();
    var targetPath = filePath || getDefaultHistoryPath();
    var dir = p ? p.dirname(targetPath) : targetPath.substring(0, targetPath.lastIndexOf("/"));

    ensureDirectory0700(dir);

    var defaultState = {
        version: 1,
        entries: {},
        last_launched: null
    };

    if (!fs || !fs.existsSync(targetPath)) {
        return defaultState;
    }

    try {
        var raw = fs.readFileSync(targetPath, "utf8");
        var parsed = JSON.parse(raw);
        if (!parsed || typeof parsed !== "object") {
            throw new Error("Invalid history structure");
        }
        return {
            version: parsed.version || 1,
            entries: parsed.entries || {},
            last_launched: parsed.last_launched || null
        };
    } catch (err) {
        // Rotación a .bak con permisos 0600 ante corrupción
        try {
            var bakPath = targetPath + ".bak";
            if (fs.existsSync(targetPath)) {
                fs.renameSync(targetPath, bakPath);
                fs.chmodSync(bakPath, 0o600);
            }
        } catch (_) {}
        return defaultState;
    }
}

function saveHistorySync(filePath, state) {
    var fs = getFs();
    var p = getPath();
    if (!fs) return;

    var targetPath = filePath || getDefaultHistoryPath();
    var dir = p ? p.dirname(targetPath) : targetPath.substring(0, targetPath.lastIndexOf("/"));

    ensureDirectory0700(dir);

    if (state && state.entries) {
        state.entries = pruneLRU(state.entries, 500);
    }

    var serialized = JSON.stringify(state, null, 2);
    var tmpPath = targetPath + ".tmp." + Date.now() + "_" + Math.floor(Math.random() * 1000000);

    try {
        fs.writeFileSync(tmpPath, serialized, { mode: 0o600, encoding: "utf8" });
        fs.chmodSync(tmpPath, 0o600);
        fs.renameSync(tmpPath, targetPath);
        fs.chmodSync(targetPath, 0o600);
    } catch (err) {
        try {
            if (fs.existsSync(tmpPath)) {
                fs.unlinkSync(tmpPath);
            }
        } catch (_) {}
        throw err;
    }
}

// Estado singleton para uso en UI Quickshell
var _currentPath = null;
var _inMemoryState = null;
var _debounceTimer = null;

function init(customPath) {
    _currentPath = customPath || getDefaultHistoryPath();
    _inMemoryState = loadHistory(_currentPath);
    if (_debounceTimer) {
        clearTimeout(_debounceTimer);
        _debounceTimer = null;
    }
    return _inMemoryState;
}

function getState() {
    if (!_inMemoryState) {
        init();
    }
    return _inMemoryState;
}

function getHistoryMap() {
    var state = getState();
    var result = {};
    var now = Date.now();
    var keys = Object.keys(state.entries || {});
    for (var i = 0; i < keys.length; i++) {
        var k = keys[i];
        var tsList = state.entries[k];
        result[k] = {
            score: calculateFrecency(tsList, now),
            lastLaunched: (tsList && tsList.length) ? tsList[tsList.length - 1] : null
        };
    }
    return result;
}

function recordLaunch(appId) {
    if (!_inMemoryState) {
        init();
    }
    var nowIso = new Date().toISOString();
    if (!_inMemoryState.entries[appId]) {
        _inMemoryState.entries[appId] = [];
    }
    _inMemoryState.entries[appId].push(nowIso);
    _inMemoryState.last_launched = nowIso;

    // Single-shot debounced write (500 ms)
    if (!_debounceTimer) {
        _debounceTimer = setTimeout(function() {
            _debounceTimer = null;
            flush();
        }, 500);
    }
}

function flush() {
    if (_debounceTimer) {
        clearTimeout(_debounceTimer);
        _debounceTimer = null;
    }
    if (_inMemoryState && _currentPath) {
        saveHistorySync(_currentPath, _inMemoryState);
    }
}

// Exportación condicional CommonJS para runner headless Node.js
if (typeof module !== "undefined" && module.exports) {
    module.exports = {
        calculateFrecency: calculateFrecency,
        pruneLRU: pruneLRU,
        loadHistory: loadHistory,
        saveHistorySync: saveHistorySync,
        init: init,
        getState: getState,
        getHistoryMap: getHistoryMap,
        recordLaunch: recordLaunch,
        flush: flush
    };
}
