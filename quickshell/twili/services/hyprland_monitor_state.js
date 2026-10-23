.pragma library

function createMonitorState() {
    return {
        activeMonitorName: "eDP-1",
        hasFullscreenByMonitor: {},
        hasFullscreen: false
    };
}

function setFullscreenForMonitor(state, monName, isFs) {
    if (!monName) return false;
    const cur = !!state.hasFullscreenByMonitor[monName];
    if (cur !== isFs) {
        state.hasFullscreenByMonitor[monName] = isFs;
        if (monName === state.activeMonitorName) {
            state.hasFullscreen = isFs;
        }
        return true;
    }
    return false;
}

function isFullscreenFor(state, monName) {
    if (!monName) return state.hasFullscreen;
    return !!state.hasFullscreenByMonitor[monName];
}

function syncWorkspacesFullscreen(state, workspacesList) {
    if (!Array.isArray(workspacesList)) return false;
    const nextFs = {};
    for (let i = 0; i < workspacesList.length; i++) {
        const ws = workspacesList[i];
        if (ws && ws.hasfullscreen && ws.monitor) {
            nextFs[ws.monitor] = true;
        }
    }

    let changed = false;
    const allMons = new Set([...Object.keys(state.hasFullscreenByMonitor), ...Object.keys(nextFs)]);
    for (const mon of allMons) {
        const was = !!state.hasFullscreenByMonitor[mon];
        const now = !!nextFs[mon];
        if (was !== now) {
            changed = true;
            break;
        }
    }

    if (changed) {
        state.hasFullscreenByMonitor = nextFs;
        state.hasFullscreen = !!nextFs[state.activeMonitorName];
    }
    return changed;
}

// Exportación condicional CommonJS para test runner en Node.js
if (typeof module !== 'undefined' && module.exports) {
    module.exports = {
        createMonitorState: createMonitorState,
        setFullscreenForMonitor: setFullscreenForMonitor,
        isFullscreenFor: isFullscreenFor,
        syncWorkspacesFullscreen: syncWorkspacesFullscreen
    };
}
