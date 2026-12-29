//@ pragma Env QS_NO_RELOAD_POPUP=1
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "popups"
import "services"

// ============================================================
// Twili Shell Root
// Entrypoint for Quickshell.
// Orchestrates:
// - Píldoras Modulares y MorphOverlay (Bar.qml per screen: WlrLayer.Top, exclusionMode: ExclusionMode.Normal, exclusiveZone: 34, mask: Region, implicitHeight: isSurfaceExpanded ? 540 : 44)
// - Background AC / Battery Brightness Watcher
// ============================================================

ShellRoot {
    id: root

    // Singletons are lazy: create it now so it records window history before the first Alt+Tab
    readonly property var _switcher: SwitcherService

    function focusedScreenName(): string {
        return Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "";
    }

    IpcHandler {
        target: "bar"

        function toggleAudio(): void {
            Popups.toggleControlCenter("audio", root.focusedScreenName());
        }

        function toggleConnectivity(): void {
            Popups.toggleControlCenter("wifi", root.focusedScreenName());
        }

        function toggleBattery(): void {
            Popups.toggleControlCenter("power", root.focusedScreenName());
        }

        function toggleSession(): void {
            Popups.toggle("session", root.focusedScreenName());
        }

        function toggleWorkspace(): void {
            Popups.toggle("overview", root.focusedScreenName());
        }

        function closePopups(): void {
            Popups.closeAll();
        }
    }

    IpcHandler {
        target: "connectivity"

        function toggle(): void {
            Popups.toggleControlCenter("wifi", root.focusedScreenName());
        }

        function show(): void {
            Popups.openControlCenter("wifi", root.focusedScreenName());
        }

        function hide(): void {
            Popups.close("control");
        }

        function openPage(pageName: string): void {
            Popups.openControlCenter(pageName || "wifi", root.focusedScreenName());
        }
    }

    IpcHandler {
        target: "notifications"

        function toggle(): void {
            Popups.toggle("notifications", root.focusedScreenName());
        }

        function show(): void {
            Popups.open("notifications", root.focusedScreenName());
        }

        function hide(): void {
            Popups.close("notifications");
        }

        function clearAll(): void {
            NotificationService.dismissAll();
        }
    }

    IpcHandler {
        target: "clipboard"

        function toggle(): void {
            var mon = root.focusedScreenName();
            if (Popups.active === "notifications" && Popups.notifPanelTab === "clipboard" && (!mon || Popups.activeScreen === mon)) {
                Popups.close("notifications");
            } else {
                Popups.notifPanelTab = "clipboard";
                ClipboardService.refresh();
                Popups.open("notifications", mon);
            }
        }

        function open(): void {
            Popups.notifPanelTab = "clipboard";
            ClipboardService.refresh();
            Popups.open("notifications", root.focusedScreenName());
        }

        function close(): void {
            Popups.close("notifications");
        }
    }

    IpcHandler {
        target: "glyphpicker"

        function toggle(): void {
            var mon = root.focusedScreenName();
            if (Popups.active === "notifications" && Popups.notifPanelTab === "glyphs" && (!mon || Popups.activeScreen === mon)) {
                Popups.close("notifications");
            } else {
                Popups.notifPanelTab = "glyphs";
                Popups.open("notifications", mon);
            }
        }

        function open(): void {
            Popups.notifPanelTab = "glyphs";
            Popups.open("notifications", root.focusedScreenName());
        }

        function close(): void {
            Popups.close("notifications");
        }
    }

    IpcHandler {
        target: "quicksettings"

        function toggle(): void {
            Popups.toggleControlCenter("quick", root.focusedScreenName());
        }

        function show(): void {
            Popups.openControlCenter("quick", root.focusedScreenName());
        }

        function hide(): void {
            Popups.close("control");
        }

        function toggleDnd(): void {
            ShellState.dnd = !ShellState.dnd;
        }
    }

    IpcHandler {
        target: "launcher"

        function toggle(): void {
            Popups.openDashboard("apps", true);
        }

        function show(): void {
            Popups.openDashboard("apps", false);
        }

        function hide(): void {
            Popups.close("dashboard");
        }
    }

    IpcHandler {
        target: "settings"

        function toggle(): void {
            Popups.openDashboard("config", true);
        }

        function show(): void {
            Popups.openDashboard("config", false);
        }

        function hide(): void {
            Popups.close("dashboard");
        }
    }

    IpcHandler {
        target: "focus"

        function toggle(): void {
            ConfigService.toggleFocusMode();
        }

        function on(): void {
            ConfigService.focusModeActive = true;
        }

        function off(): void {
            ConfigService.focusModeActive = false;
        }
    }

    IpcHandler {
        target: "lock"

        function lock(): void {
            lockScreenOverlay.lock();
        }

        function unlock(): void {
            lockScreenOverlay.unlock();
        }
    }

    IpcHandler {
        target: "session"

        function toggle(): void {
            Popups.toggle("session", root.focusedScreenName());
        }

        function open(): void {
            Popups.open("session", root.focusedScreenName());
        }

        function show(): void {
            Popups.open("session", root.focusedScreenName());
        }

        function close(): void {
            Popups.close("session");
        }

        function hide(): void {
            Popups.close("session");
        }
    }

    IpcHandler {
        target: "overview"

        function toggle(): void {
            Popups.toggle("overview", root.focusedScreenName());
        }

        function open(): void {
            Popups.open("overview", root.focusedScreenName());
        }

        function close(): void {
            Popups.close("overview");
        }
    }

    // Alt+Tab: Hyprland sends these directly, without spawning a process (binds/windows.lua)
    GlobalShortcut { name: "switcherNext"; description: "Next window"; onPressed: SwitcherService.step(1) }
    GlobalShortcut { name: "switcherPrev"; description: "Previous window"; onPressed: SwitcherService.step(-1) }
    GlobalShortcut { name: "switcherCommit"; description: "Focus the selected window"; onReleased: SwitcherService.commit() }

    IpcHandler {
        target: "display"

        function toggle(): void {
            Popups.toggle("display", root.focusedScreenName());
        }

        function open(): void {
            Popups.open("display", root.focusedScreenName());
        }

        function close(): void {
            Popups.close("display");
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (!event || !event.name) return;
            if (event.name === "monitoradded" || event.name === "monitoraddedv2") {
                var payload = String(event.data || "");
                if (payload.indexOf("eDP") !== 0 && Popups.active !== "display") {
                    Popups.open("display", root.focusedScreenName());
                }
            }
        }
    }

    IpcHandler {
        target: "capture"

        function toggle(): void {
            Popups.toggle("capture", root.focusedScreenName());
        }

        function open(): void {
            Popups.open("capture", root.focusedScreenName());
        }

        function close(): void {
            Popups.close("capture");
        }

        function stopRecording(): void {
            CaptureService.stopRecording();
        }

        function syncRecord(): void {
            CaptureService.syncRecord();
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: Bar {
            required property ShellScreen modelData
            screen: modelData
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: ScreenBorder {
            required property ShellScreen modelData
            screen: modelData
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: DesktopClock {
            required property ShellScreen modelData
            screen: modelData
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: DesktopWaves {
            required property ShellScreen modelData
            screen: modelData
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: DesktopWidgets {
            required property ShellScreen modelData
            screen: modelData
        }
    }

    Dashboard {
        id: dashboardOverlay
    }

    WallpaperDrawer {
        id: wallpaperDrawerOverlay
    }

    LockScreen {
        id: lockScreenOverlay
    }

    // ── Clipboard History Store Watchers (wl-paste -> cliphist)
    Process {
        command: ["wl-paste", "--watch", "cliphist", "store"]
        running: true
    }

    Process {
        command: ["wl-paste", "--type", "image", "--watch", "cliphist", "store"]
        running: true
    }
}
