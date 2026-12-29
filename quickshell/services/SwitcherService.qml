pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import ".."

// Alt+Tab: windows of every workspace, most recently used first.
Singleton {
    id: root

    property var recent: []   // window addresses, latest first
    property var windows: []  // snapshot taken when the switcher opens
    property int index: 0

    function iconFor(appClass: string): string {
        if (!appClass) return "";
        var entry = DesktopEntries.heuristicLookup(appClass) || DesktopEntries.byId(appClass) || DesktopEntries.byId(appClass.toLowerCase());
        if (entry && entry.icon) {
            var p = Quickshell.iconPath(entry.icon, true);
            if (p) return p;
        }
        return Quickshell.iconPath(appClass.toLowerCase(), true);
    }

    function _touch(): void {
        var top = Hyprland.activeToplevel;
        if (top) root.recent = [top.address].concat(root.recent.filter(a => a !== top.address)).slice(0, 100);
    }

    function _rank(addr: string): int {
        var i = root.recent.indexOf(addr);
        return i < 0 ? root.recent.length : i;
    }

    function step(delta: int): void {
        if (Popups.active !== "switcher") {
            var tops = (Hyprland.toplevels.values || []).filter(t => t && t.workspace && t.workspace.id > 0);
            if (tops.length === 0) return;
            tops.sort((a, b) => root._rank(a.address) - root._rank(b.address));
            root.windows = tops.map(t => ({
                addr: t.address,
                title: t.title || "",
                icon: root.iconFor(t.lastIpcObject?.class ?? ""),
                active: t === Hyprland.activeToplevel
            }));
            // With nothing focused (empty workspace) the first press lands on the latest window
            root.index = (root.windows[0].active || delta < 0) ? 0 : -1;
            Popups.open("switcher", Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "");
        }
        var n = root.windows.length;
        root.index = (root.index + delta + n) % n;
    }

    function commit(): void {
        if (Popups.active !== "switcher") return;
        Popups.close("switcher");
        root.focusWindow(root.windows[root.index].addr);
    }

    // Hyprland ignores focus changes while a panel still holds exclusive keyboard focus, and the
    // panel only lets go on its next frame, so retry until the window is really focused.
    function focusWindow(addr: string): void {
        focusRetry.addr = addr.replace(/^0x/, "");
        focusRetry.tries = 0;
        focusRetry.restart();
    }

    Timer {
        id: focusRetry
        property string addr: ""
        property int tries: 0
        interval: 25
        repeat: true
        onTriggered: {
            if (tries > 0 && Hyprland.activeToplevel?.address === addr || ++tries > 10) {
                stop();
                return;
            }
            Hyprland.dispatch('hl.dsp.focus({ window = "address:0x' + addr + '" })');
        }
    }

    Component.onCompleted: root._touch()

    Connections {
        target: Hyprland
        function onActiveToplevelChanged() { root._touch(); }
    }
}
