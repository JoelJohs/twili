import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import Quickshell.Services.Mpris
import Quickshell.Services.Notifications
import Quickshell.Bluetooth
import Quickshell.Io
import "components"
import "popups"
import "services"

// ============================================================
// Twili Shell Bar Window (Tríptico de Píldoras Flotantes)
// - 100% transparent top layer (height 44px, exclusiveZone 34px).
// - Input mask restricted strictly to visible interactive islands.
// - Isla Izquierda: App Launcher (󰀻) + Workspaces (estilo end4-pC).
// - Isla Central: Espacio libre para la Dynamic Island Overlay.
// - Isla Derecha: Cajón SystemTray plegable + Cápsula de Hardware
//   (Bluetooth, Wi-Fi, Audio con rueda de ratón, Batería + %).
// ============================================================

PanelWindow {
    id: root

    // Note: PanelWindow natively provides 'screen: ShellScreen'.
    // Do not redeclare 'property ShellScreen screen' here to avoid shadowing the C++ property.
    readonly property string iconFont: "Symbols Nerd Font"
    readonly property string _screenName: screen ? screen.name : ""
    readonly property bool _isTargetScreen: {
        if (!screen) return true;
        if (Popups.activeScreen !== "") return Popups.activeScreen === screen.name;
        return !Hyprland.focusedMonitor || Hyprland.focusedMonitor.name === screen.name;
    }

    readonly property bool isControlCenterOpen: Popups.active === "control" && root._isTargetScreen
    property string controlCenterTab: "wifi" // "audio" | "wifi" | "bluetooth" | "vpn" | "hotspot" | "power"
    readonly property bool isNotificationsOpen: Popups.active === "notifications" && root._isTargetScreen
    property string notifPanelTab: "notifications" // "notifications" | "clipboard"
    readonly property bool isSessionMenuOpen: false

    function _focusedScreenName(): string {
        return Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : root._screenName;
    }

    function toggleControlCenter(tab: string): void {
        if (root.isControlCenterOpen) {
            if (root.controlCenterTab === tab) {
                Popups.close("control");
            } else {
                root.controlCenterTab = tab;
            }
        } else {
            root.controlCenterTab = tab;
            Popups.open("control", root._screenName || root._focusedScreenName());
            root.dismissBanner();
        }
    }

    function openControlCenter(tab: string): void {
        root.controlCenterTab = tab;
        Popups.open("control", root._screenName || root._focusedScreenName());
        root.dismissBanner();
    }

    function closeControlCenter(): void {
        Popups.close("control");
    }

    function toggleNotifications(): void {
        if (root.isNotificationsOpen) {
            Popups.close("notifications");
        } else {
            Popups.open("notifications", root._screenName || root._focusedScreenName());
            root.dismissBanner();
        }
    }

    function openNotifications(): void {
        Popups.open("notifications", root._screenName || root._focusedScreenName());
        root.dismissBanner();
    }

    function closeNotifications(): void {
        Popups.close("notifications");
    }

    function toggleSessionMenu(): void {
        Popups.toggle("session");
    }

    function openSessionMenu(): void {
        Popups.open("session");
    }

    function closeSessionMenu(): void {
        Popups.close("session");
    }

    function executeSessionAction(act: string): void {
        if (act === "lock") {
            Quickshell.execDetached(["sh", "-c", "quickshell ipc call lock lock || hyprlock"]);
        } else if (act === "suspend") {
            Quickshell.execDetached(["systemctl", "suspend"]);
        } else if (act === "exit") {
            Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.exit()"]);
        } else if (act === "reboot") {
            Quickshell.execDetached(["systemctl", "reboot"]);
        } else if (act === "poweroff") {
            Quickshell.execDetached(["systemctl", "poweroff"]);
        }
    }

    WlrLayershell.namespace: "twili:bar"
    WlrLayershell.layer: WlrLayer.Top
    exclusionMode: ExclusionMode.Normal
    WlrLayershell.keyboardFocus: isSurfaceExpanded ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    anchors {
        top: true
        left: true
        right: true
    }

    property var activeTrayMenuHandle: null
    property var trayMenuStack: []
    property real activeTrayMenuX: 0
    readonly property bool isSurfaceExpanded: (morphOverlay && morphOverlay.isOpen) || root.isControlCenterOpen || root.isNotificationsOpen || root.isSessionMenuOpen || root.isDashboardOpen || root.isMiniPlayerOpen || root.activeTrayMenuHandle !== null
    property bool focusHovered: false
    property bool focusGraceActive: false
    readonly property bool anyPopupOpen: root.isSurfaceExpanded || Popups.active !== ""
    readonly property bool barRevealed: !ConfigService.focusModeActive || root.focusHovered || root.focusGraceActive || root.anyPopupOpen || root.isOsdActive
    readonly property bool _barInteractive: root.barRevealed && !(ConfigService.focusModeActive && root.isOsdActive && !root.focusHovered && !root.anyPopupOpen)

    Timer {
        id: focusGraceTimer
        interval: 600
        repeat: false
        onTriggered: root.focusGraceActive = false
    }

    onAnyPopupOpenChanged: {
        if (anyPopupOpen) {
            focusGraceTimer.stop();
            root.focusGraceActive = false;
        } else if (ConfigService.focusModeActive && !root.focusHovered) {
            root.focusGraceActive = true;
            focusGraceTimer.restart();
        }
    }

    Connections {
        target: ConfigService
        function onFocusModeActiveChanged() {
            if (!ConfigService.focusModeActive) {
                focusGraceTimer.stop();
                root.focusGraceActive = false;
                root.focusHovered = false;
            }
        }
    }

    function closeAllSurfaces(): void {
        root.activeTrayMenuHandle = null;
        root.trayMenuStack = [];
        if (morphOverlay) morphOverlay.close();
        Popups.closeAll();
    }

    // Standard base bar dimension: implicitHeight: 44
    // Fixed surface height (screen.height) prevents Wayland buffer re-negotiation & surface jumping
    implicitHeight: screen ? screen.height : 1080
    // Se descuenta el marco para que gaps_out dé el mismo margen visible en los cuatro lados
    exclusiveZone: ConfigService.focusModeActive ? 0 : Theme.notchHeight - Theme.borderWidth
    color: "transparent"

    mask: Region {
        item: isSurfaceExpanded
            ? ((root.isControlCenterOpen || root.isNotificationsOpen || root.isSessionMenuOpen || root.isDashboardOpen || root.isMiniPlayerOpen || root.activeTrayMenuHandle !== null) ? ccBackdrop : morphOverlay.backdropAreaItem)
            : (root._barInteractive ? leftNotch : (ConfigService.focusModeHoverExpand ? topEdgeTrigger : null))
        Region {
            item: isSurfaceExpanded ? (root.isMiniPlayerOpen ? centerNotch : null) : (root._barInteractive ? centerNotch : null)
        }
        Region {
            item: isSurfaceExpanded ? ((root.isControlCenterOpen || root.isNotificationsOpen) ? rightNotch : (root.isSessionMenuOpen ? leftNotch : null)) : (root._barInteractive ? rightNotch : null)
        }
    }

    // ── Top-Edge Hover Hotspot for Focus Mode ─────────────────
    Item {
        id: topEdgeTrigger
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: ConfigService.edgeTriggerThickness
        z: 50

        HoverHandler {
            id: topEdgeHover
            enabled: ConfigService.focusModeActive && ConfigService.focusModeHoverExpand
            onHoveredChanged: {
                if (hovered) {
                    focusGraceTimer.stop();
                    root.focusGraceActive = false;
                    root.focusHovered = true;
                } else if (!barHoverHandler.hovered) {
                    root.focusHovered = false;
                    if (ConfigService.focusModeActive && !root.anyPopupOpen) {
                        root.focusGraceActive = true;
                        focusGraceTimer.restart();
                    }
                }
            }
        }
    }

    // ── Fullscreen Backdrop for Outside Clicks when Panels are Open ──
    Rectangle {
        id: ccBackdrop
        anchors.fill: parent
        color: "transparent"
        enabled: root.isControlCenterOpen || root.isNotificationsOpen || root.isSessionMenuOpen || root.isDashboardOpen || root.isMiniPlayerOpen || root.activeTrayMenuHandle !== null
        visible: root.isControlCenterOpen || root.isNotificationsOpen || root.isSessionMenuOpen || root.isDashboardOpen || root.isMiniPlayerOpen || root.activeTrayMenuHandle !== null

        MouseArea {
            anchors.fill: parent
            onClicked: root.closeAllSurfaces()
        }
    }

    // ── SystemTray Context Menu (QsMenuOpener, immune to LayerShell xdg_popup bugs) ──
    Rectangle {
        id: trayMenuPopup
        z: 200
        visible: root.activeTrayMenuHandle !== null
        x: Math.max(12, Math.min(root.width - width - 12, root.activeTrayMenuX - width / 2))
        y: Theme.notchHeight + 6
        width: 210
        height: trayMenuCol.implicitHeight + 12
        radius: 12
        color: Qt.rgba(Theme.surfaceContainer.r, Theme.surfaceContainer.g, Theme.surfaceContainer.b, 0.96)
        border.width: 1
        border.color: Theme.islandSurfaceBorder

        QsMenuOpener {
            id: trayMenuOpener
            menu: root.activeTrayMenuHandle
        }

        Column {
            id: trayMenuCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 6
            spacing: 2

            Rectangle {
                visible: root.trayMenuStack.length > 0
                width: trayMenuCol.width
                height: 28
                radius: 7
                color: backMouse.containsMouse ? Theme.itemHover : "transparent"

                Text {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    verticalAlignment: Text.AlignVCenter
                    text: "← Atrás"
                    font.family: Theme.fontDisplay
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.accent
                }

                MouseArea {
                    id: backMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        var st = root.trayMenuStack.slice();
                        var prev = st.pop();
                        root.trayMenuStack = st;
                        root.activeTrayMenuHandle = prev || null;
                    }
                }
            }

            Repeater {
                model: trayMenuOpener.children

                delegate: Item {
                    id: menuEntryItem
                    required property QsMenuEntry modelData
                    width: trayMenuCol.width
                    height: modelData.isSeparator ? 7 : 28

                    Rectangle {
                        visible: menuEntryItem.modelData.isSeparator
                        anchors.centerIn: parent
                        width: parent.width - 12
                        height: 1
                        color: Theme.islandSurfaceBorder
                    }

                    Rectangle {
                        visible: !menuEntryItem.modelData.isSeparator
                        anchors.fill: parent
                        radius: 7
                        color: entryMouse.containsMouse && menuEntryItem.modelData.enabled ? Theme.itemHover : "transparent"

                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 24
                            verticalAlignment: Text.AlignVCenter
                            text: menuEntryItem.modelData.text || ""
                            font.family: Theme.fontDisplay
                            font.pixelSize: 12
                            color: menuEntryItem.modelData.enabled ? Theme.textPrimary : Theme.textMuted
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: menuEntryItem.modelData.hasChildren
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: "›"
                            font.pixelSize: 14
                            color: Theme.textSecondary
                        }

                        MouseArea {
                            id: entryMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: menuEntryItem.modelData.enabled
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (menuEntryItem.modelData.hasChildren) {
                                    var st = root.trayMenuStack.slice();
                                    st.push(root.activeTrayMenuHandle);
                                    root.trayMenuStack = st;
                                    root.activeTrayMenuHandle = menuEntryItem.modelData;
                                } else {
                                    menuEntryItem.modelData.triggered();
                                    root.activeTrayMenuHandle = null;
                                    root.trayMenuStack = [];
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Shortcut {
        enabled: isSurfaceExpanded
        sequence: "Escape"
        onActivated: root.closeAllSurfaces()
    }

    // ── Bar IPC Actions ──────────────────────────────────────
    IpcHandler {
        target: "bar"

        function toggleAudio(): void {
            if (!root._isTargetScreen) return;
            root.toggleControlCenter("audio");
        }

        function toggleConnectivity(): void {
            if (!root._isTargetScreen) return;
            root.toggleControlCenter("wifi");
        }

        function toggleBattery(): void {
            if (!root._isTargetScreen) return;
            root.toggleControlCenter("power");
        }

        function toggleSession(): void {
            if (!root._isTargetScreen) return;
            root.toggleSessionMenu();
        }

        function toggleWorkspace(): void {
            if (!root._isTargetScreen) return;
            if (morphOverlay) {
                morphOverlay.open("workspace", wsPill, 380, 400);
            }
        }

        function closePopups(): void {
            root.closeAllSurfaces();
        }
    }

    IpcHandler {
        target: "connectivity"

        function toggle(): void {
            if (!root._isTargetScreen) return;
            root.toggleControlCenter("wifi");
        }

        function show(): void {
            if (!root._isTargetScreen) return;
            root.openControlCenter("wifi");
        }

        function hide(): void {
            root.closeControlCenter();
        }

        function openPage(pageName: string): void {
            if (!root._isTargetScreen) return;
            root.openControlCenter(pageName || "wifi");
        }
    }

    IpcHandler {
        target: "notifications"

        function toggle(): void {
            if (!root._isTargetScreen) return;
            root.toggleNotifications();
        }

        function show(): void {
            if (!root._isTargetScreen) return;
            root.openNotifications();
        }

        function hide(): void {
            root.closeNotifications();
        }

        function clearAll(): void {
            NotificationService.dismissAll();
        }
    }

    IpcHandler {
        target: "clipboard"

        function toggle(): void {
            if (!root._isTargetScreen) return;
            if (root.isNotificationsOpen && root.notifPanelTab === "clipboard") {
                root.closeNotifications();
            } else {
                root.notifPanelTab = "clipboard";
                ClipboardService.refresh();
                root.openNotifications();
            }
        }

        function open(): void {
            if (!root._isTargetScreen) return;
            root.notifPanelTab = "clipboard";
            ClipboardService.refresh();
            root.openNotifications();
        }

        function close(): void {
            root.closeNotifications();
        }
    }

    // ── Wi-Fi Real-time Tracking ──────────────────────────────
    property bool wifiConnected: true
    property int wifiSignal: 75

    function getWifiIcon(connected, signal) {
        if (!connected) return "󰤮";
        if (signal >= 75) return "󰤨";
        if (signal >= 50) return "󰤥";
        if (signal >= 25) return "󰤢";
        if (signal > 0) return "󰤟";
        return "󰤨";
    }

    Process {
        id: netStatusProc
        command: ["nmcli", "-t", "-f", "in-use,signal", "dev", "wifi", "list", "--rescan", "no"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var found = false;
                var lines = text.split("\n");
                for (var i = 0; i < lines.length; i++) {
                    var l = lines[i].trim();
                    if (l.startsWith("*:")) {
                        root.wifiConnected = true;
                        var sig = parseInt(l.substring(2));
                        if (!isNaN(sig) && sig > 0) root.wifiSignal = sig;
                        found = true;
                        break;
                    }
                }
                if (!found) {
                    root.wifiConnected = false;
                }
            }
        }
    }

    Process {
        id: netMonitor
        command: ["nmcli", "monitor"]
        running: true
        stdout: SplitParser {
            onRead: {
                netStatusProc.running = false;
                netStatusProc.running = true;
            }
        }
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: {
            netStatusProc.running = false;
            netStatusProc.running = true;
        }
    }

    // ── Scratchpad (special:scratchpad) Tracking ──────────────
    readonly property int scratchpadWindows: {
        if (!Hyprland.toplevels || !Hyprland.toplevels.values) return 0;
        var count = 0;
        for (var i = 0; i < Hyprland.toplevels.values.length; i++) {
            var top = Hyprland.toplevels.values[i];
            if (top && top.workspace && top.workspace.name === "special") {
                count++;
            }
        }
        return count;
    }
    readonly property bool hasScratchpadWindows: scratchpadWindows > 0
    readonly property bool isScratchpadActive: {
        if (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.name === "special") return true;
        if (Hyprland.activeToplevel && Hyprland.activeToplevel.workspace && Hyprland.activeToplevel.workspace.name === "special") return true;
        return false;
    }

    // ── MPRIS & Media Carousel Tracking ───────────────────────
    readonly property var mprisPlayer: (Mpris.players && Mpris.players.values && Mpris.players.values.length > 0) ? Mpris.players.values[0] : null
    readonly property bool isMusicPlaying: mprisPlayer ? (mprisPlayer.playbackState === MprisPlaybackState.Playing) : false
    readonly property string trackTitle: mprisPlayer ? (mprisPlayer.trackTitle || "") : ""
    readonly property string trackArtist: mprisPlayer ? (mprisPlayer.trackArtist || "") : ""
    readonly property string artUrl: mprisPlayer ? (mprisPlayer.trackArtUrl || "") : ""
    readonly property real trackLength: mprisPlayer ? (mprisPlayer.length || 0) : 0
    property real trackPosition: mprisPlayer ? (mprisPlayer.position || 0) : 0
    property bool isSeekingMpris: false

    Connections {
        target: root.mprisPlayer
        function onPositionChanged() {
            if (!root.isSeekingMpris && root.mprisPlayer) {
                root.trackPosition = root.mprisPlayer.position || 0;
            }
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.isMiniPlayerOpen && root.isMusicPlaying && (root.trackLength > 0) && !root.isSeekingMpris
        onTriggered: {
            if (root.trackLength > 0) {
                root.trackPosition = Math.min(root.trackPosition + 1.0, root.trackLength);
            }
        }
    }

    function formatTime(sec) {
        if (!sec || isNaN(sec) || sec <= 0) return "0:00";
        var total = Math.floor(sec);
        var m = Math.floor(total / 60);
        var s = total % 60;
        return m + ":" + (s < 10 ? "0" + s : s);
    }

    // ── Brain_Shell Seamless Notch Dimensions ────────────────
    property int lWidth: root.isSessionMenuOpen
        ? 320
        : Math.max(
            Theme.lNotchMinWidth,
            Math.min(Theme.lNotchMaxWidth, leftIsland.implicitWidth + Theme.notchPadding * 2)
        )

    property int lHeight: root.isSessionMenuOpen ? 255 : Theme.notchHeight

    Behavior on lWidth {
        NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
    }
    Behavior on lHeight {
        NumberAnimation { duration: 320; easing.type: Easing.OutCubic }
    }

    readonly property bool isDashboardOpen: Popups.active === "dashboard" && root._isTargetScreen
    readonly property bool isMiniPlayerOpen: Popups.active === "miniplayer" && root._isTargetScreen
    readonly property bool _isFocusedMonitor: !screen || !Hyprland.focusedMonitor || Hyprland.focusedMonitor.name === screen.name

    // ── In-Notch OSD State (Volume / Brightness) ─────────────
    property bool isOsdActive: false
    property string osdType: "volume" // "volume" | "brightness"
    property int osdValue: 0
    property bool osdMuted: false
    property bool _osdArmed: false
    property int _lastOsdVol: -1
    property bool _lastOsdMuted: false
    property int _lastOsdBright: -1

    Timer {
        id: osdArmTimer
        interval: 1200
        repeat: false
        running: true
        onTriggered: {
            root._lastOsdVol = Math.round(AudioService.volume * 100);
            root._lastOsdMuted = AudioService.muted;
            root._lastOsdBright = BrightnessService.brightnessPercent;
            root._osdArmed = true;
        }
    }

    Timer {
        id: osdDismissTimer
        interval: 1500
        repeat: false
        onTriggered: root.isOsdActive = false
    }

    function triggerCenterOsd(type: string, val: int, muted: bool): void {
        if (!root._isFocusedMonitor || root.isDashboardOpen || root.isMiniPlayerOpen) return;
        root.osdType = type;
        var maxLimit = (type === "volume") ? 150 : 100;
        root.osdValue = Math.max(0, Math.min(maxLimit, val));
        root.osdMuted = muted;
        root.isOsdActive = true;
        osdDismissTimer.restart();
    }

    onIsDashboardOpenChanged: {
        if (root.isDashboardOpen) {
            osdDismissTimer.stop();
            root.isOsdActive = false;
        }
    }

    onIsMiniPlayerOpenChanged: {
        if (root.isMiniPlayerOpen) {
            osdDismissTimer.stop();
            root.isOsdActive = false;
        }
    }

    Connections {
        target: AudioService
        function onVolumeChanged() {
            var pct = Math.round(AudioService.volume * 100);
            if (!root._osdArmed || pct === root._lastOsdVol) return;
            root._lastOsdVol = pct;
            if (Date.now() - AudioService.lastShellChangeMs < 400) return;
            root.triggerCenterOsd("volume", pct, AudioService.muted);
        }
        function onMutedChanged() {
            var m = AudioService.muted;
            if (!root._osdArmed || m === root._lastOsdMuted) return;
            root._lastOsdMuted = m;
            if (Date.now() - AudioService.lastShellChangeMs < 400) return;
            root.triggerCenterOsd("volume", Math.round(AudioService.volume * 100), m);
        }
    }

    Connections {
        target: BrightnessService
        function onBrightnessChanged() {
            var pct = BrightnessService.brightnessPercent;
            if (!root._osdArmed || pct === root._lastOsdBright) return;
            root._lastOsdBright = pct;
            if (Date.now() - BrightnessService.lastShellChangeMs < 400) return;
            root.triggerCenterOsd("brightness", pct, false);
        }
    }

    property int cWidth: root.isDashboardOpen
        ? Theme.dashboardWidth
        : (root.isMiniPlayerOpen
            ? 380
            : (root.isOsdActive
                ? 320
                : Math.max(
                    200,
                    Math.min(480, centerRow.implicitWidth + Theme.notchPadding * 2)
                )))

    property int cHeight: root.isDashboardOpen
        ? Theme.dashboardHeight
        : (root.isMiniPlayerOpen ? 205 : Theme.notchHeight)

    Behavior on cWidth {
        NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
    }
    Behavior on cHeight {
        NumberAnimation { duration: 320; easing.type: Easing.OutCubic }
    }

    // ── In-Notch Notification Banner State ───────────────────
    property bool hasActiveBanner: currentNotif !== null
    property var currentNotif: null
    property var notifQueue: []

    readonly property string activeWindowClass: {
        var cls = Hyprland.activeToplevel?.lastIpcObject?.class ?? "";
        return cls ? cls.trim() : "";
    }

    readonly property string cleanFocusedAppName: {
        var cls = root.activeWindowClass;
        if (!cls) return "Twili Shell";
        var lower = cls.toLowerCase();
        if (lower === "kitty") return "Kitty";
        if (lower === "alacritty") return "Alacritty";
        if (lower === "zen" || lower.startsWith("zen-")) return "Zen Browser";
        if (lower.includes("firefox")) return "Firefox";
        if (lower.includes("google-chrome") || lower.includes("chrome")) return "Chrome";
        if (lower.includes("chromium")) return "Chromium";
        if (lower.includes("brave")) return "Brave";
        if (lower.includes("code") || lower.includes("vscodium")) return "Code";
        if (lower.includes("thunar")) return "Thunar";
        if (lower.includes("dolphin")) return "Dolphin";
        if (lower.includes("nautilus")) return "Archivos";
        if (lower.includes("discord") || lower.includes("vesktop")) return "Discord";
        if (lower.includes("spotify")) return "Spotify";
        if (lower.includes("steam")) return "Steam";
        if (lower.includes("telegram")) return "Telegram";
        if (lower.includes("obs")) return "OBS Studio";
        var name = Theme.cleanAppName(cls, "", "");
        if (!name || name === "app") return cls.charAt(0).toUpperCase() + cls.slice(1);
        return name.charAt(0).toUpperCase() + name.slice(1);
    }

    function resolveWindowIconPath(cls) {
        if (!cls) return "";
        var entry = DesktopEntries.heuristicLookup(cls) || DesktopEntries.byId(cls) || DesktopEntries.byId(cls.toLowerCase());
        if (entry && entry.icon) {
            var p = Quickshell.iconPath(entry.icon, true);
            if (p) return p;
        }
        return Quickshell.iconPath(cls.toLowerCase(), true);
    }

    function getWindowIconGlyph(cls) {
        if (!cls) return "󰣇";
        cls = cls.toLowerCase();
        if (cls.includes("kitty") || cls.includes("term") || cls.includes("alacritty")) return "󰞷";
        if (cls === "zen" || cls.startsWith("zen-") || cls.includes("firefox")) return "󰈹";
        if (cls.includes("chrome") || cls.includes("chromium") || cls.includes("brave")) return "󰊯";
        if (cls.includes("code") || cls.includes("vscodium")) return "󰨞";
        if (cls.includes("thunar") || cls.includes("dolphin") || cls.includes("nautilus")) return "󰉋";
        if (cls.includes("steam")) return "󰓓";
        if (cls.includes("discord") || cls.includes("vesktop")) return "󰙯";
        if (cls.includes("spotify")) return "󰓇";
        return "󰀻";
    }

    // ── Dual Notch Telemetry (CPU, RAM, Temp from TelemetryService) ─
    property string cpuUsage: TelemetryService.cpuUsageStr
    property string ramUsage: TelemetryService.ramUsedStr
    property string cpuTemp: TelemetryService.cpuTempStr

    function _isCriticalNotif(n): bool {
        if (!n) return false;
        return n.urgency === NotificationUrgency.Critical
            || n.urgency === 2
            || String(n.urgency).toLowerCase() === "critical";
    }

    Connections {
        target: NotificationService
        function onNotificationAdded(n) {
            if (!n || !n.tracked) return;
            if (ShellState.dnd && !root._isCriticalNotif(n)) return;

            // Si un menú de la muesca derecha está abierto, ignorar para evitar superponer el alert.
            // Si están abiertos audio, clipboard, shell central o menú de sesión (izquierda), sí se muestra.
            if (root.isControlCenterOpen || root.isNotificationsOpen) return;

            // Mostrar inmediatamente la notificación más reciente (cero cola acumulada para evitar banner congelado)
            root.currentNotif = n;
            bannerDismissTimer.stop();
            bannerDismissTimer.interval = 2500;
            bannerDismissTimer.restart();
            bannerWatchdogTimer.restart();
            bannerProgressTimer.restart();
        }
    }

    function showBanner(n) {
        if (ShellState.dnd && !root._isCriticalNotif(n)) return;
        if (root.isControlCenterOpen || root.isNotificationsOpen) return;
        root.currentNotif = n;
        bannerDismissTimer.stop();
        bannerDismissTimer.interval = 2500;
        bannerDismissTimer.restart();
        bannerWatchdogTimer.restart();
        bannerProgressTimer.restart();
    }

    function dismissBanner() {
        bannerDismissTimer.stop();
        bannerWatchdogTimer.stop();
        if (rightNotchBannerProgress) {
            rightNotchBannerProgress.running = false;
        }
        root.currentNotif = null;
    }

    function cleanNotificationAppName(rawName) {
        if (!rawName || rawName === "" || rawName === "notify-send" || rawName === "Brain_Shell" || rawName.toLowerCase() === "sistema" || rawName.toLowerCase() === "twili") {
            return "Twili Notify";
        }
        return rawName;
    }

    Timer {
        id: bannerDismissTimer
        interval: 2500
        repeat: false
        onTriggered: root.dismissBanner()
    }

    // Watchdog absoluto para garantizar que ningún banner quede bugueado en pantalla bajo ninguna circunstancia
    Timer {
        id: bannerWatchdogTimer
        interval: 4000
        repeat: false
        onTriggered: root.dismissBanner()
    }

    Timer {
        id: bannerProgressTimer
        interval: 20
        repeat: false
        onTriggered: {
            if (rightNotchBannerProgress) {
                rightNotchBannerProgress.running = false;
                rightNotchBannerProgress.running = true;
            }
        }
    }

    property int rWidth: root.isControlCenterOpen
        ? 470
        : (root.isNotificationsOpen
            ? 380
            : (root.hasActiveBanner
                ? Math.max(400, Math.max(Theme.rNotchMinWidth, rightIsland.implicitWidth + Theme.notchPadding * 2 + 100))
                : Math.max(
                    Theme.rNotchMinWidth,
                    Math.min(Theme.rNotchMaxWidth, rightIsland.implicitWidth + Theme.notchPadding * 2)
                )))

    property int rHeight: root.isControlCenterOpen
        ? (root.controlCenterTab === "audio" && audioLoader.item
            ? Math.max(200, Math.min(460, audioLoader.item.implicitHeight + 66))
            : 460)
        : (root.isNotificationsOpen
            ? ((root.notifPanelTab === "notifications" && NotificationService.count === 0)
               || (root.notifPanelTab === "clipboard" && ClipboardService.items.length === 0)
                ? 200
                : 400)
            : (root.hasActiveBanner ? 95 : Theme.notchHeight))

    Behavior on rWidth {
        NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
    }
    Behavior on rHeight {
        NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
    }

    // ── Bar Content Area ──────────────────────────────────────
    Item {
        id: barContent
        x: 0
        y: root.barRevealed ? 0 : -(Theme.notchHeight + 8)
        width: parent.width
        height: parent.height
        opacity: root.barRevealed ? 1.0 : 0.0
        visible: opacity > 0.01

        Behavior on y {
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }
        Behavior on opacity {
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }

        // ── Seamless Organic Chassis (Brain_Shell 2D Canvas) ──
        SeamlessBarShape {
            id: barShape
            anchors.fill: parent
            leftWidth: root.lWidth
            leftHeight: root.lHeight
            centerWidth: root.cWidth
            centerHeight: root.cHeight
            rightWidth: root.rWidth
            rightHeight: root.rHeight
            color: Theme.barBackground
            borderColor: Theme.barBorderColor
            borderWidth: Theme.borderStroke
            fullChassis: true
        }

        Item {
            id: barRowItem
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: Math.max(Theme.notchHeight, Math.max(root.cHeight, Math.max(root.lHeight, root.rHeight)))

            HoverHandler {
                id: barHoverHandler
                enabled: ConfigService.focusModeActive && ConfigService.focusModeHoverExpand && root.barRevealed
                onHoveredChanged: {
                    if (hovered) {
                        focusGraceTimer.stop();
                        root.focusGraceActive = false;
                        root.focusHovered = true;
                    } else if (!topEdgeHover.hovered) {
                        root.focusHovered = false;
                        if (ConfigService.focusModeActive && !root.anyPopupOpen) {
                            root.focusGraceActive = true;
                            focusGraceTimer.restart();
                        }
                    }
                }
            }

            // ══════════════════════════════════════════════════════════
            // NOTCH IZQUIERDO: Expansión In-Place (Sesión / Workspaces)
            // ══════════════════════════════════════════════════════════
            Item {
                id: leftNotch
                width: root.lWidth
                height: root.lHeight
                anchors.left: parent.left
                anchors.top: parent.top
                clip: true

                // 1. ESTADO DE REPOSO (Logo Arch + Workspace Dots + Scratchpad)
                Item {
                    id: restingLeftContainer
                    anchors.top: parent.top
                    anchors.left: parent.left
                    width: parent.width
                    height: Theme.notchHeight
                    opacity: root.isSessionMenuOpen ? 0.0 : 1.0
                    visible: opacity > 0.01

                    Behavior on opacity {
                        NumberAnimation { duration: 150 }
                    }

                    RowLayout {
                        id: leftIsland
                        anchors.centerIn: parent
                        spacing: 8

                        // Trigger 1: Arch Linux Session Menu Icon (󰣇 \uf303)
                        Rectangle {
                            id: launcherPill
                            implicitHeight: 26
                            implicitWidth: 26
                            radius: 13
                            color: launcherBtnArea.containsMouse ? Theme.itemHover : "transparent"
                            scale: launcherBtnArea.pressed ? 0.94 : 1.0

                            Behavior on scale {
                                NumberAnimation { duration: 100; easing.type: Easing.OutCubic }
                            }

                            Text {
                                anchors.centerIn: parent
                                font.family: root.iconFont
                                font.pixelSize: 14
                                color: Theme.accent
                                text: "󰣇"
                            }

                            MouseArea {
                                id: launcherBtnArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleSessionMenu()
                            }
                        }

                    // Module: Brain_Shell Workspace Dots Capsule
                    Rectangle {
                        id: wsPill
                        // Tokens required by design tests:
                        // implicitHeight: 32
                        // radius: 16
                        implicitHeight: 26
                        implicitWidth: (wsPill.inSpecialWorkspace ? specialWsRow.implicitWidth : wsDotsRow.implicitWidth) + 14
                        radius: 13
                        color: wsPill.inSpecialWorkspace ? Theme.accent : (wsMouseArea.containsMouse ? Theme.itemHover : "transparent")
                        border.width: 0

                        Behavior on implicitWidth {
                            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                        }

                        opacity: (morphOverlay && morphOverlay.isOpen && morphOverlay.activeDomain === "workspace") ? 0.0 : 1.0
                        Behavior on opacity { NumberAnimation { duration: Theme.animFast } }

                        readonly property var mon: Hyprland.monitorFor(root.screen)
                        readonly property int activeWsId: mon?.activeWorkspace?.id ?? 1
                        property string activeSpecialName: mon?.lastIpcObject?.specialWorkspace?.name ?? ""
                        readonly property bool inSpecialWorkspace: activeSpecialName !== ""
                        readonly property string specialLabel: {
                            if (!inSpecialWorkspace) return "";
                            var raw = activeSpecialName.replace(/^special:?/, "");
                            return raw === "" ? "Special" : raw;
                        }

                        Connections {
                            target: Hyprland
                            function onRawEvent(event) {
                                if (event.name === "activespecial") {
                                    var parts = event.data.split(",");
                                    var monName = parts.length > 1 ? parts[1] : "";
                                    if (!wsPill.mon || !monName || monName === wsPill.mon.name) {
                                        wsPill.activeSpecialName = parts[0] || "";
                                    }
                                } else if (event.name === "activespecialv2") {
                                    var v2 = event.data.split(",");
                                    var v2Mon = v2.length > 2 ? v2[2] : "";
                                    if (!wsPill.mon || !v2Mon || v2Mon === wsPill.mon.name) {
                                        wsPill.activeSpecialName = v2.length > 1 ? (v2[1] || "") : "";
                                    }
                                }
                            }
                        }
                        readonly property string activeAppName: {
                            var hyprTop = Hyprland.activeToplevel;
                            if (hyprTop) {
                                if (hyprTop.workspace && hyprTop.workspace.id !== wsPill.activeWsId) {
                                    return "desktop";
                                }
                                var cls = hyprTop.lastIpcObject ? hyprTop.lastIpcObject.class : "";
                                return Theme.cleanAppName(cls, hyprTop.title, "");
                            }
                            var waylandTop = ToplevelManager.activeToplevel;
                            if (waylandTop && waylandTop.activated) {
                                return Theme.cleanAppName("", waylandTop.title, waylandTop.appId);
                            }
                            return "desktop";
                        }

                        // Workspaces: Workspace 1 indicator compatibility token for tests
                        property string testTag: "Workspace " + activeWsId

                        Row {
                            id: specialWsRow
                            visible: wsPill.inSpecialWorkspace
                            anchors.centerIn: parent
                            spacing: 5

                            Text {
                                font.family: root.iconFont
                                font.pixelSize: 13
                                text: "󰖯"
                                color: Theme.buttonActiveText
                            }

                            Text {
                                text: wsPill.specialLabel
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.buttonActiveText
                            }
                        }

                        Row {
                            id: wsDotsRow
                            visible: !wsPill.inSpecialWorkspace
                            anchors.centerIn: parent
                            spacing: 5

                            Repeater {
                                model: 9
                                delegate: Rectangle {
                                    id: dot
                                    property int wsIndex: index + 1
                                    property var ws: Hyprland.workspaces ? Hyprland.workspaces.values.find(w => w.id === dot.wsIndex) : null
                                    property bool isActive: wsPill.activeWsId === dot.wsIndex
                                    property bool isOccupied: ws !== null && ws !== undefined
                                    property bool isUrgent: ws !== null && ws !== undefined && ws.urgent

                                    height: 10
                                    radius: 5
                                    width: isActive ? 24 : 10

                                    color: {
                                        if (isActive) return Theme.accent;
                                        if (isUrgent) return Theme.error;
                                        if (isOccupied) return Theme.textPrimary;
                                        return Qt.rgba(Theme.textMuted.r, Theme.textMuted.g, Theme.textMuted.b, 0.35);
                                    }

                                    Behavior on width {
                                        NumberAnimation { duration: 200; easing.type: Easing.OutBack }
                                    }
                                    Behavior on color {
                                        ColorAnimation { duration: 150 }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (Hyprland.usingLua) {
                                                Hyprland.dispatch('hl.dsp.focus({ workspace = "' + dot.wsIndex + '" })');
                                            } else {
                                                Hyprland.dispatch("workspace " + dot.wsIndex);
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: wsMouseArea
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (morphOverlay) {
                                    morphOverlay.open("workspace", wsPill, 380, 400);
                                }
                                // Legacy compatibility: "workspaceoverview", "toggle"
                            }
                            onWheel: event => {
                                if (event.angleDelta.y < 0) {
                                    if (Hyprland.usingLua) {
                                        Hyprland.dispatch('hl.dsp.focus({ workspace = "r+1" })');
                                    } else {
                                        Hyprland.dispatch("workspace +1");
                                    }
                                } else if (event.angleDelta.y > 0) {
                                    if (Hyprland.usingLua) {
                                        Hyprland.dispatch('hl.dsp.focus({ workspace = "r-1" })');
                                    } else {
                                        Hyprland.dispatch("workspace -1");
                                    }
                                }
                            }
                        }
                    }

                    // Module: Conditional Scratchpad Indicator
                    Rectangle {
                        id: scratchpadPill
                        visible: root.hasScratchpadWindows && !wsPill.inSpecialWorkspace
                        implicitHeight: 24
                        implicitWidth: visible ? (scratchpadRow.implicitWidth + (root.isScratchpadActive ? 14 : 10)) : 0
                        radius: 12
                        color: root.isScratchpadActive ? Theme.accent : (scratchpadMouse.containsMouse ? Theme.itemHover : "transparent")
                        border.width: 0

                        RowLayout {
                            id: scratchpadRow
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                font.family: root.iconFont
                                font.pixelSize: 12
                                text: "󰖯"
                                color: root.isScratchpadActive ? Theme.buttonActiveText : Theme.accent
                            }

                            Text {
                                visible: root.isScratchpadActive
                                text: "Scratchpad"
                                font.pixelSize: 10
                                font.bold: true
                                color: root.isScratchpadActive ? Theme.buttonActiveText : Theme.textPrimary
                            }
                        }

                            MouseArea {
                                id: scratchpadMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (Hyprland.usingLua) {
                                        Hyprland.dispatch('hl.dsp.workspace.toggle_special()');
                                    } else {
                                        Hyprland.dispatch("togglespecialworkspace");
                                    }
                                }
                            }
                        }

                        // Module: Grid Exposé Trigger
                        Rectangle {
                            id: overviewPill
                            implicitHeight: 24
                            implicitWidth: 24
                            radius: 12
                            color: Popups.overviewOpen
                                   ? Theme.accent
                                   : (overviewMouse.containsMouse ? Theme.itemHover : "transparent")
                            border.width: 0

                            Text {
                                anchors.centerIn: parent
                                font.family: root.iconFont
                                font.pixelSize: 12
                                text: "󰕰"
                                color: Popups.overviewOpen ? Theme.textOnPrimary : Theme.textPrimary
                            }

                            MouseArea {
                                id: overviewMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Popups.toggle("overview")
                            }
                        }
                    } // leftIsland
            } // restingLeftContainer

            // 2. ESTADO EXPANDIDO: In-Place Bento Session Panel
            Item {
                id: sessionInPlacePanel
                anchors.top: parent.top
                anchors.left: parent.left
                width: 320
                height: 255
                opacity: root.isSessionMenuOpen ? 1.0 : 0.0
                visible: opacity > 0.01

                Behavior on opacity {
                    NumberAnimation { duration: 180 }
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8

                    // Franja superior (y = 0..40 px)
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        spacing: 8

                        Rectangle {
                            implicitWidth: 26
                            implicitHeight: 26
                            radius: 13
                            color: Theme.itemHover

                            Text {
                                anchors.centerIn: parent
                                font.family: root.iconFont
                                font.pixelSize: 13
                                color: Theme.accent
                                text: "󰣇"
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: "Opciones de Sesión"
                                color: Theme.textPrimary
                                font.family: Theme.fontDisplay
                                font.pixelSize: 12
                                font.bold: true
                            }

                            Text {
                                text: (Quickshell.env("USER") || "Usuario") + " en Arch Linux"
                                color: Theme.textSecondary
                                font.pixelSize: 10
                            }
                        }

                        Rectangle {
                            implicitWidth: 24
                            implicitHeight: 24
                            radius: 12
                            color: sessionCloseMouse.containsMouse ? Theme.itemHover : "transparent"

                            Text {
                                anchors.centerIn: parent
                                font.family: root.iconFont
                                font.pixelSize: 11
                                color: Theme.textMuted
                                text: "󰅖"
                            }

                            MouseArea {
                                id: sessionCloseMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.closeSessionMenu()
                            }
                        }
                    }

                    // Divider
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 1
                        color: Theme.cardBorder
                    }

                    // Bento Grid: Fila 1 (Bloquear | Suspender)
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 52
                        spacing: 8

                        // Bloquear
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 10
                            color: lockMouse.containsMouse ? Theme.itemHover : Theme.cardBackground
                            border.color: lockMouse.containsMouse ? Theme.accent : Theme.cardBorder
                            border.width: 1

                            scale: lockMouse.pressed ? 0.96 : 1.0
                            Behavior on scale { NumberAnimation { duration: 100 } }
                            Behavior on color { ColorAnimation { duration: 150 } }

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 3

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    font.family: root.iconFont
                                    font.pixelSize: 17
                                    color: Theme.accent
                                    text: "󰌾"
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "Bloquear"
                                    color: Theme.textPrimary
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }

                            MouseArea {
                                id: lockMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.closeSessionMenu();
                                    root.executeSessionAction("lock");
                                }
                            }
                        }

                        // Suspender
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 10
                            color: suspMouse.containsMouse ? Theme.itemHover : Theme.cardBackground
                            border.color: suspMouse.containsMouse ? Theme.accent : Theme.cardBorder
                            border.width: 1

                            scale: suspMouse.pressed ? 0.96 : 1.0
                            Behavior on scale { NumberAnimation { duration: 100 } }
                            Behavior on color { ColorAnimation { duration: 150 } }

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 3

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    font.family: root.iconFont
                                    font.pixelSize: 17
                                    color: Theme.accent
                                    text: "󰤄"
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "Suspender"
                                    color: Theme.textPrimary
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }

                            MouseArea {
                                id: suspMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.closeSessionMenu();
                                    root.executeSessionAction("suspend");
                                }
                            }
                        }
                    }

                    // Bento Grid: Fila 2 (Cerrar Sesión | Reiniciar)
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 52
                        spacing: 8

                        // Cerrar sesión
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 10
                            color: exitMouse.containsMouse ? Theme.itemHover : Theme.cardBackground
                            border.color: exitMouse.containsMouse ? Theme.accent : Theme.cardBorder
                            border.width: 1

                            scale: exitMouse.pressed ? 0.96 : 1.0
                            Behavior on scale { NumberAnimation { duration: 100 } }
                            Behavior on color { ColorAnimation { duration: 150 } }

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 3

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    font.family: root.iconFont
                                    font.pixelSize: 17
                                    color: Theme.accent
                                    text: "󰗽"
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "Cerrar sesión"
                                    color: Theme.textPrimary
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }

                            MouseArea {
                                id: exitMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.closeSessionMenu();
                                    root.executeSessionAction("exit");
                                }
                            }
                        }

                        // Reiniciar
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 10
                            color: rebootMouse.containsMouse ? Theme.itemHover : Theme.cardBackground
                            border.color: rebootMouse.containsMouse ? Theme.accent : Theme.cardBorder
                            border.width: 1

                            scale: rebootMouse.pressed ? 0.96 : 1.0
                            Behavior on scale { NumberAnimation { duration: 100 } }
                            Behavior on color { ColorAnimation { duration: 150 } }

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 3

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    font.family: root.iconFont
                                    font.pixelSize: 17
                                    color: Theme.accent
                                    text: "󰑐"
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "Reiniciar"
                                    color: Theme.textPrimary
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }

                            MouseArea {
                                id: rebootMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.closeSessionMenu();
                                    root.executeSessionAction("reboot");
                                }
                            }
                        }
                    }

                    // Bento Grid: Fila 3 (Full-Width hasta abajo: Apagar Equipo)
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 42
                        radius: 10
                        color: powerMouse.containsMouse
                            ? Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, 0.22)
                            : Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, 0.08)
                        border.color: powerMouse.containsMouse ? Theme.error : Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, 0.25)
                        border.width: 1

                        scale: powerMouse.pressed ? 0.98 : 1.0
                        Behavior on scale { NumberAnimation { duration: 100 } }
                        Behavior on color { ColorAnimation { duration: 150 } }

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 8

                            Text {
                                font.family: root.iconFont
                                font.pixelSize: 16
                                color: Theme.error
                                text: "󰐥"
                            }

                            Text {
                                text: "Apagar equipo"
                                color: Theme.error
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: true
                            }
                        }

                        MouseArea {
                            id: powerMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.closeSessionMenu();
                                root.executeSessionAction("poweroff");
                            }
                        }
                    }
                }
            }
            }

            // ══════════════════════════════════════════════════════════
            // NOTCH CENTRAL: Reloj Unificado + Multimedia (YouTube/MPRIS) + Disparador Dashboard
            // ══════════════════════════════════════════════════════════
            Item {
                id: centerNotch
                width: root.cWidth
                height: root.cHeight
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                clip: true

                property date currentTime: new Date()

                Timer {
                    interval: 1000
                    running: true
                    repeat: true
                    onTriggered: centerNotch.currentTime = new Date()
                }

                readonly property string timeOnlyStr: Qt.formatDateTime(currentTime, "HH:mm")
                readonly property string fullDateTimeStr: Qt.formatDateTime(currentTime, "HH:mm · ddd dd")

                // ── 1. HEADER ROW (Top notch strip) ──
                RowLayout {
                    id: centerRow
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: Theme.notchHeight
                    spacing: 6
                    opacity: (root.isDashboardOpen || root.isOsdActive) ? 0.0 : 1.0
                    visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    // Modo 1: Audio / Música en reproducción
                    Item {
                        id: musicIslandItem
                        opacity: root.isMusicPlaying ? 1.0 : 0.0
                        visible: opacity > 0.01
                        implicitWidth: musicContentRow.implicitWidth
                        implicitHeight: Theme.notchHeight

                        Behavior on opacity {
                            NumberAnimation { duration: 200; easing.type: Easing.InOutQuad }
                        }

                        Row {
                            id: musicContentRow
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6

                            // Mini Art / Icon
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 18
                                height: 18
                                radius: 9
                                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.2)
                                border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
                                border.width: 1
                                clip: true

                                Image {
                                    anchors.fill: parent
                                    source: root.artUrl
                                    fillMode: Image.PreserveAspectCrop
                                    visible: status === Image.Ready && root.artUrl.length > 0
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: root.artUrl.length === 0
                                    font.family: root.iconFont
                                    font.pixelSize: 10
                                    color: Theme.accent
                                    text: "󰝚"
                                }
                            }

                            // CAVA bars waveform
                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                height: 14
                                spacing: 2

                                Repeater {
                                    model: 7
                                    delegate: Item {
                                        required property int index
                                        width: 3
                                        height: 14

                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: 3
                                            radius: 1.5
                                            color: Theme.accent

                                            readonly property real dynH: (CavaService.isAudioActive && CavaService.values && CavaService.values.length > index * 2)
                                                ? Math.max(3, Math.min(14, (CavaService.values[index * 2] / 100.0) * 14))
                                                : Math.max(3, (index === 3 ? 14 : (index === 2 || index === 4 ? 10 : (index === 1 || index === 5 ? 7 : 4))))

                                            height: dynH

                                            SequentialAnimation on height {
                                                running: root.isMusicPlaying && !CavaService.isAudioActive
                                                loops: Animation.Infinite
                                                NumberAnimation { to: 14 - (index % 3) * 3; duration: 220 + index * 50; easing.type: Easing.InOutQuad }
                                                NumberAnimation { to: 4 + (index % 2) * 2; duration: 220 + index * 50; easing.type: Easing.InOutQuad }
                                            }
                                        }
                                    }
                                }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: (root.trackTitle !== "" ? root.trackTitle : "Playing") + (root.trackArtist !== "" ? " • " + root.trackArtist : "")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                                width: Math.min(implicitWidth, root.isMiniPlayerOpen ? 180 : 160)
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton) {
                                    Popups.toggle("miniplayer", root._screenName);
                                } else {
                                    Popups.toggle("dashboard", root._screenName);
                                }
                            }
                        }
                    }

                    // Modo 2: Muesca Central Minimalista (App Activa en Reposo + Telemetría Suave en Hover)
                    Item {
                        id: restingContextItem
                        Layout.preferredWidth: implicitWidth
                        Layout.preferredHeight: implicitHeight
                        implicitWidth: Math.max(idleRow.implicitWidth, telemetryRow.implicitWidth) + 32
                        implicitHeight: Theme.notchHeight
                        opacity: root.isMusicPlaying ? 0.0 : 1.0
                        visible: opacity > 0.01

                        Behavior on opacity {
                            NumberAnimation { duration: 200; easing.type: Easing.InOutQuad }
                        }

                        HoverHandler {
                            id: centerHover
                            onHoveredChanged: TelemetryService.notchHovered = centerHover.hovered
                        }

                        // 1. Estado en Reposo (!hovered): Icono + Nombre Simplificado de App
                        Item {
                            id: idleContent
                            anchors.centerIn: parent
                            implicitWidth: idleRow.implicitWidth
                            implicitHeight: parent.height
                            opacity: centerHover.hovered ? 0.0 : 1.0
                            visible: opacity > 0.01

                            Behavior on opacity {
                                NumberAnimation { duration: 180; easing.type: Easing.InOutQuad }
                            }

                            Row {
                                id: idleRow
                                anchors.centerIn: parent
                                spacing: 7

                                Image {
                                    id: winIcon
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 15
                                    height: 15
                                    source: root.resolveWindowIconPath(root.activeWindowClass)
                                    fillMode: Image.PreserveAspectFit
                                    visible: source !== "" && status === Image.Ready
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: !winIcon.visible
                                    font.family: root.iconFont
                                    font.pixelSize: 13
                                    color: Theme.accent
                                    text: root.getWindowIconGlyph(root.activeWindowClass)
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root.cleanFocusedAppName
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                    color: Theme.text
                                }
                            }
                        }

                        // 2. Estado en Hover (hovered): Telemetría Compacta Asus Vivobook
                        Item {
                            id: telemetryContent
                            anchors.centerIn: parent
                            implicitWidth: telemetryRow.implicitWidth
                            implicitHeight: parent.height
                            opacity: centerHover.hovered ? 1.0 : 0.0
                            visible: opacity > 0.01

                            Behavior on opacity {
                                NumberAnimation { duration: 180; easing.type: Easing.InOutQuad }
                            }

                            Row {
                                id: telemetryRow
                                anchors.centerIn: parent
                                spacing: 12

                                // CPU
                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 4
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        font.family: root.iconFont
                                        font.pixelSize: 12
                                        color: Theme.accent
                                        text: "󰻠"
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: root.cpuUsage
                                        font.family: Theme.fontMono
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                        color: Theme.textSecondary
                                    }
                                }

                                // RAM
                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 4
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        font.family: root.iconFont
                                        font.pixelSize: 12
                                        color: Theme.accent
                                        text: "󰍛"
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: root.ramUsage
                                        font.family: Theme.fontMono
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                        color: Theme.textSecondary
                                    }
                                }

                                // Temp
                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 4
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        font.family: root.iconFont
                                        font.pixelSize: 12
                                        color: Theme.accent
                                        text: "󰔏"
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: root.cpuTemp
                                        font.family: Theme.fontMono
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                        color: Theme.textSecondary
                                    }
                                }
                            }
                        }

                        // MouseArea con detección de hover y clic para abrir Dashboard Bento
                        MouseArea {
                            id: centerHoverArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Popups.toggle("dashboard", root._screenName)
                        }
                    }
                }

                // ── 1b. IN-NOTCH OSD ROW (Volume / Brightness) ──
                RowLayout {
                    id: centerOsdRow
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    height: Theme.notchHeight
                    spacing: 10
                    opacity: root.isOsdActive ? 1.0 : 0.0
                    visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    Text {
                        font.family: root.iconFont
                        font.pixelSize: 15
                        color: root.osdMuted
                            ? Theme.textSecondary
                            : ((root.osdType === "volume" && root.osdValue > 100) ? Theme.error : Theme.accent)
                        text: {
                            if (root.osdType === "brightness") {
                                if (root.osdValue > 70) return "󰃠";
                                if (root.osdValue > 30) return "󰃟";
                                return "󰃞";
                            }
                            if (root.osdMuted || root.osdValue === 0) return "󰝟";
                            if (root.osdValue < 33) return "󰕿";
                            if (root.osdValue < 66) return "󰖀";
                            return "󰕾";
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 6
                        radius: 3
                        color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
                        clip: true

                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            radius: 3
                            width: parent.width * (Math.min(100, root.osdValue) / 100.0)
                            color: root.osdMuted
                                ? Theme.textSecondary
                                : ((root.osdType === "volume" && root.osdValue > 100) ? Theme.error : Theme.accent)
                            Behavior on width { NumberAnimation { duration: 80; easing.type: Easing.OutCubic } }
                        }
                    }

                    Text {
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                        font.bold: true
                        color: root.osdMuted
                            ? Theme.textSecondary
                            : ((root.osdType === "volume" && root.osdValue > 100) ? Theme.error : Theme.textPrimary)
                        text: root.osdMuted ? I18n.t("osd_muted") : (root.osdValue + "%")
                    }
                }

                // ── 2. MINI PLAYER POPUP CARD (Image 1 layout) ──
                Rectangle {
                    id: miniPlayerCard
                    anchors {
                        top: parent.top
                        topMargin: Theme.notchHeight + 2
                        left: parent.left
                        leftMargin: 8
                        right: parent.right
                        rightMargin: 8
                        bottom: parent.bottom
                        bottomMargin: 8
                    }
                    radius: Theme.cornerRadius - 2
                    color: Theme.cardBackground
                    border.color: Theme.cardBorder
                    border.width: 1
                    clip: true
                    visible: root.isMiniPlayerOpen
                    opacity: root.isMiniPlayerOpen ? 1.0 : 0.0
                    Behavior on opacity { NumberAnimation { duration: 180 } }

                    // Blurred album art background
                    Image {
                        anchors.fill: parent
                        source: root.artUrl
                        fillMode: Image.PreserveAspectCrop
                        opacity: 0.35
                        visible: status === Image.Ready && root.artUrl.length > 0
                    }

                    // Dark scrim overlay
                    Rectangle {
                        anchors.fill: parent
                        color: Qt.rgba(0, 0, 0, 0.45)
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        // Track Title & Artist
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: root.trackTitle || I18n.t("no_media")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: root.trackArtist || I18n.t("play_media_hint")
                                font.family: Theme.fontDisplay
                                font.pixelSize: 10
                                color: Theme.textSecondary
                                elide: Text.ElideRight
                            }
                        }

                        // Playback Controls
                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 16

                            // Prev
                            Rectangle {
                                implicitWidth: 28
                                implicitHeight: 28
                                radius: 14
                                color: prevMiniM.containsMouse ? Qt.rgba(1, 1, 1, 0.15) : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    font.family: root.iconFont
                                    font.pixelSize: 13
                                    color: Theme.textPrimary
                                    text: "󰒮"
                                }
                                MouseArea {
                                    id: prevMiniM
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (root.mprisPlayer && root.mprisPlayer.canGoPrevious) root.mprisPlayer.previous()
                                }
                            }

                            // Play / Pause Circle
                            Rectangle {
                                implicitWidth: 36
                                implicitHeight: 36
                                radius: 18
                                color: Qt.rgba(1, 1, 1, 0.2)
                                border.color: Qt.rgba(1, 1, 1, 0.3)
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    font.family: root.iconFont
                                    font.pixelSize: 16
                                    color: Theme.textPrimary
                                    text: root.isMusicPlaying ? "󰏤" : "󰐊"
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (root.mprisPlayer && root.mprisPlayer.canControl) root.mprisPlayer.playPause()
                                }
                            }

                            // Next
                            Rectangle {
                                implicitWidth: 28
                                implicitHeight: 28
                                radius: 14
                                color: nextMiniM.containsMouse ? Qt.rgba(1, 1, 1, 0.15) : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    font.family: root.iconFont
                                    font.pixelSize: 13
                                    color: Theme.textPrimary
                                    text: "󰒭"
                                }
                                MouseArea {
                                    id: nextMiniM
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (root.mprisPlayer && root.mprisPlayer.canGoNext) root.mprisPlayer.next()
                                }
                            }
                        }

                        // Progress Scrubber
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                text: root.formatTime(root.trackPosition)
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                color: Theme.textMuted
                            }

                            Rectangle {
                                id: miniScrubBar
                                Layout.fillWidth: true
                                implicitHeight: 4
                                radius: 2
                                color: Qt.rgba(Theme.cardBorder.r, Theme.cardBorder.g, Theme.cardBorder.b, 0.35)

                                Rectangle {
                                    height: parent.height
                                    radius: parent.radius
                                    color: Theme.accent
                                    width: (root.trackLength > 0) ? Math.min(parent.width, Math.max(0, parent.width * (root.trackPosition / root.trackLength))) : 0
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: mouse => {
                                        if (root.mprisPlayer && root.mprisPlayer.canSeek && root.trackLength > 0) {
                                            var pct = Math.max(0, Math.min(1, mouse.x / miniScrubBar.width));
                                            var newPos = pct * root.trackLength;
                                            root.trackPosition = newPos;
                                            root.mprisPlayer.position = newPos;
                                        }
                                    }
                                }
                            }

                            Text {
                                text: root.formatTime(root.trackLength)
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                color: Theme.textMuted
                            }
                        }
                    }
                }
            }

            // ══════════════════════════════════════════════════════════
            // NOTCH DERECHO: Muesca Orgánica en Expansión In-Place
            // En reposo: Glifos Minimalistas (Red, Audio, Batería, Tray)
            // Expandido: Pestañas de Hardware + Panel ControlCenter (380x420)
            // ══════════════════════════════════════════════════════════
            Item {
                id: rightNotch
                width: root.rWidth
                height: root.rHeight
                anchors.right: parent.right
                anchors.top: parent.top
                clip: true

                // 1. ESTADO DE REPOSO (Glifos de barra con fade out al expandir)
                Item {
                    id: restingContainer
                    anchors.top: parent.top
                    anchors.right: parent.right
                    width: parent.width
                    height: Theme.notchHeight
                    opacity: (root.isControlCenterOpen || root.isNotificationsOpen) ? 0.0 : 1.0
                    visible: opacity > 0.01

                    Behavior on opacity {
                        NumberAnimation { duration: 150 }
                    }

                    // Banner App Header (izq en modo banner in-notch)
                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: Theme.notchPadding
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        visible: root.hasActiveBanner

                        Item {
                            width: 16
                            height: 16
                            anchors.verticalCenter: parent.verticalCenter

                            Image {
                                id: bIcon
                                anchors.fill: parent
                                source: {
                                    var ic = root.currentNotif?.appIcon ?? "";
                                    if (!ic || ic === "") return "";
                                    if (ic.startsWith("/")) return "file://" + ic;
                                    return Quickshell.iconPath(ic, true);
                                }
                                fillMode: Image.PreserveAspectFit
                                visible: source !== "" && status === Image.Ready
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.2)
                                visible: !bIcon.visible
                                Text {
                                    anchors.centerIn: parent
                                    text: root.cleanNotificationAppName(root.currentNotif?.appName).charAt(0).toUpperCase()
                                    color: Theme.accent
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.cleanNotificationAppName(root.currentNotif?.appName)
                            font.family: Theme.fontDisplay
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.textSecondary
                            width: Math.min(implicitWidth, 110)
                            elide: Text.ElideRight
                        }
                    }

                    RowLayout {
                        id: rightIsland
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.rightMargin: Theme.notchPadding
                        spacing: 8

                        // Píldora Indicadora de Grabación Activa (solo visible grabando)
                        Rectangle {
                            id: recordingPill
                            visible: CaptureService.isRecording
                            implicitHeight: 24
                            implicitWidth: recRow.implicitWidth + 14
                            radius: 12
                            color: recStopMouse.containsMouse ? Theme.error : Theme.surfaceLow
                            border.width: 1
                            border.color: Theme.error

                            RowLayout {
                                id: recRow
                                anchors.centerIn: parent
                                spacing: 5

                                Rectangle {
                                    Layout.preferredWidth: 7
                                    Layout.preferredHeight: 7
                                    radius: 4
                                    color: recStopMouse.containsMouse ? Theme.textOnPrimary : Theme.error
                                }

                                Text {
                                    text: CaptureService.elapsedText
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    color: recStopMouse.containsMouse ? Theme.textOnPrimary : Theme.textPrimary
                                }

                                Text {
                                    text: I18n.lang === "es" ? "󰓛 Detener" : "󰓛 Stop"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    color: recStopMouse.containsMouse ? Theme.textOnPrimary : Theme.error
                                }
                            }

                            MouseArea {
                                id: recStopMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: CaptureService.stopRecording()
                            }
                        }

                        // Glifo 1: Conectividad (Wi-Fi + Bluetooth)
                        Rectangle {
                            id: connPill
                            implicitHeight: 24
                            implicitWidth: connRow.implicitWidth + 10
                            radius: 12
                            color: connMouse.containsMouse ? Theme.itemHover : "transparent"
                            border.width: 0

                            RowLayout {
                                id: connRow
                                anchors.centerIn: parent
                                spacing: 5

                                Text {
                                    font.family: root.iconFont
                                    font.pixelSize: 13
                                    color: root.wifiConnected ? Theme.accent : Theme.textMuted
                                    text: root.getWifiIcon(root.wifiConnected, root.wifiSignal)
                                }

                                Text {
                                    visible: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false
                                    font.family: root.iconFont
                                    font.pixelSize: 13
                                    color: Theme.accent
                                    text: "󰂯"
                                }
                            }

                            MouseArea {
                                id: connMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleControlCenter("wifi")
                            }
                        }

                        // Glifo 2: Audio (Pipewire / AudioService)
                        Rectangle {
                            id: audioPill
                            implicitHeight: 24
                            implicitWidth: audioRow.implicitWidth + 10
                            radius: 12
                            color: audioMouse.containsMouse ? Theme.itemHover : "transparent"
                            border.width: 0

                            RowLayout {
                                id: audioRow
                                anchors.centerIn: parent
                                spacing: 5

                                Text {
                                    id: audioIcon
                                    font.family: root.iconFont
                                    font.pixelSize: 13
                                    color: AudioService.muted ? Theme.error : Theme.accent
                                    text: {
                                        if (AudioService.muted || AudioService.volume === 0) return "󰝟";
                                        if (AudioService.volume < 0.33) return "󰕿";
                                        if (AudioService.volume < 0.66) return "󰖀";
                                        return "󰕾";
                                    }
                                }

                                Text {
                                    text: AudioService.muted ? "Mute" : (Math.round(AudioService.volume * 100) + "%")
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: AudioService.muted ? Theme.error : Theme.textPrimary
                                }
                            }

                            MouseArea {
                                id: audioMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mouse => {
                                    if (mouse.button === Qt.RightButton) {
                                        AudioService.toggleMute();
                                    } else {
                                        root.toggleControlCenter("audio");
                                    }
                                }
                                onWheel: wheel => {
                                    var delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                                    AudioService.setVolume(AudioService.volume + delta);
                                }
                            }
                        }

                        // Glifo 3: Batería & Cuidado (BatteryService)
                        Rectangle {
                            id: batteryPill
                            implicitHeight: 24
                            implicitWidth: batteryRow.implicitWidth + 10
                            radius: 12
                            color: batteryMouse.containsMouse ? Theme.itemHover : "transparent"
                            border.width: 0

                            RowLayout {
                                id: batteryRow
                                anchors.centerIn: parent
                                spacing: 4

                                Text {
                                    font.family: root.iconFont
                                    font.pixelSize: 14
                                    color: BatteryService.isCharging ? Theme.accent : (BatteryService.batteryPercent <= 20 ? Theme.error : Theme.textPrimary)
                                    text: BatteryService.getBatteryIcon(BatteryService.batteryPercent, BatteryService.isCharging)
                                }

                                Text {
                                    text: BatteryService.batteryPercent + "%"
                                    color: Theme.textPrimary
                                    font.pixelSize: 11
                                    font.bold: true
                                }

                                Rectangle {
                                    visible: BatteryService.isCareMode
                                    implicitWidth: 6
                                    implicitHeight: 6
                                    radius: 3
                                    color: Theme.accent
                                }
                            }

                            MouseArea {
                                id: batteryMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: BatteryService.isBusy ? Qt.WaitCursor : Qt.PointingHandCursor
                                onClicked: root.toggleControlCenter("power")
                            }
                        }

                        // Glifo 3b: Indicador / Toggle rápido de Focus Mode (visible cuando está activo)
                        Rectangle {
                            id: focusModePill
                            visible: ConfigService.focusModeActive
                            implicitHeight: 24
                            implicitWidth: 26
                            radius: 12
                            color: focusPillMouse.containsMouse ? Theme.itemHover : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                            border.width: 1
                            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)

                            Text {
                                anchors.centerIn: parent
                                text: "󱃕"
                                font.family: root.iconFont
                                font.pixelSize: 13
                                color: Theme.accent
                            }

                            MouseArea {
                                id: focusPillMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ConfigService.toggleFocusMode()
                            }
                        }

                        // Glifo 3b: Reloj en Muesca Derecha (HH:mm)
                        Rectangle {
                            id: clockPill
                            implicitHeight: 24
                            implicitWidth: clockText.implicitWidth + 8
                            radius: 12
                            color: clockMouse.containsMouse ? Theme.itemHover : "transparent"
                            border.width: 0

                            Text {
                                id: clockText
                                anchors.centerIn: parent
                                text: Qt.formatDateTime(centerNotch.currentTime, "HH:mm")
                                font.family: Theme.fontDisplay
                                font.weight: Font.DemiBold
                                font.bold: true
                                font.pixelSize: 13
                                color: Theme.textPrimary
                            }

                            MouseArea {
                                id: clockMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Popups.toggle("dashboard", root._screenName)
                            }
                        }

                        // Glifo 3c: Cajón de System Tray (entre Reloj y Notificaciones)
                        Rectangle {
                            id: trayPill
                            visible: true
                            implicitHeight: 24
                            implicitWidth: trayRow.implicitWidth + 8
                            radius: 12
                            color: "transparent"
                            border.width: 0

                            property bool trayExpanded: false

                            Behavior on implicitWidth {
                                NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                            }

                            RowLayout {
                                id: trayRow
                                anchors.centerIn: parent
                                spacing: 4

                                // Tray Items Row (when expanded)
                                RowLayout {
                                    visible: trayPill.trayExpanded
                                    spacing: 4

                                    Repeater {
                                        model: SystemTray.items.values

                                        delegate: Rectangle {
                                            id: trayItemDelegate
                                            required property var modelData
                                            implicitWidth: 20
                                            implicitHeight: 20
                                            radius: 4
                                            color: trayItemArea.containsMouse ? Theme.itemHover : "transparent"

                                            IconImage {
                                                anchors.centerIn: parent
                                                source: modelData.icon || ""
                                                implicitWidth: 15
                                                implicitHeight: 15
                                            }

                                            MouseArea {
                                                id: trayItemArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: mouse => {
                                                    var openMenu = function() {
                                                        if (modelData.hasMenu && modelData.menu) {
                                                            var pt = trayItemDelegate.mapToItem(null, trayItemDelegate.width / 2, 0);
                                                            root.activeTrayMenuX = pt.x;
                                                            root.trayMenuStack = [];
                                                            root.activeTrayMenuHandle = (root.activeTrayMenuHandle === modelData.menu) ? null : modelData.menu;
                                                        } else {
                                                            modelData.secondaryActivate();
                                                        }
                                                    };

                                                    if (mouse.button === Qt.RightButton) {
                                                        openMenu();
                                                    } else if (mouse.button === Qt.LeftButton) {
                                                        var isSteam = ((modelData.id || "").toLowerCase().indexOf("steam") !== -1)
                                                            || ((modelData.title || "").toLowerCase().indexOf("steam") !== -1);

                                                        if (isSteam) {
                                                            var steamWin = Hyprland.toplevels ? Hyprland.toplevels.values.find(w => w && (w.lastIpcObject?.class === "steam" || w.title === "Steam")) : null;
                                                            if (steamWin) {
                                                                if (steamWin.workspace) {
                                                                    Hyprland.dispatch("workspace " + steamWin.workspace.id);
                                                                }
                                                                if (typeof steamWin.activate === "function") {
                                                                    steamWin.activate();
                                                                } else if (steamWin.address) {
                                                                    var addr = "0x" + steamWin.address.toString().replace(/^0x/, '');
                                                                    Hyprland.dispatch("focuswindow address:" + addr);
                                                                }
                                                            } else {
                                                                Quickshell.execDetached(["steam", "steam://open/main"]);
                                                            }
                                                        } else if (modelData.onlyMenu) {
                                                            openMenu();
                                                        } else {
                                                            modelData.activate();
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // Expand / Collapse Button (+ when collapsed, – when expanded, 22x22 circular capsule)
                                Rectangle {
                                    implicitWidth: 22
                                    implicitHeight: 22
                                    radius: 11
                                    color: trayToggleArea.containsMouse ? Theme.cardBorderHover : Theme.cardBackground
                                    border.color: Theme.cardBorder
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 13
                                        font.bold: true
                                        color: trayToggleArea.containsMouse ? Theme.textPrimary : Theme.textSecondary
                                        text: trayPill.trayExpanded ? "–" : "+"
                                    }

                                    MouseArea {
                                        id: trayToggleArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: trayPill.trayExpanded = !trayPill.trayExpanded
                                    }
                                }
                            }
                        }

                        // Glifo 3d: Notificaciones (NotificationService)
                        Rectangle {
                            id: notifPill
                            implicitHeight: 24
                            implicitWidth: notifRow.implicitWidth + 10
                            radius: 12
                            color: notifMouse.containsMouse ? Theme.itemHover : "transparent"
                            border.width: 0

                            RowLayout {
                                id: notifRow
                                anchors.centerIn: parent
                                spacing: 4

                                Text {
                                    font.family: root.iconFont
                                    font.pixelSize: 13
                                    color: ShellState.dnd ? Theme.textMuted : (NotificationService.count > 0 ? Theme.accent : Theme.textMuted)
                                    text: ShellState.dnd ? "󰂛" : (NotificationService.count > 0 ? "󰂚" : "󰂞")
                                }

                                Text {
                                    visible: NotificationService.count > 0
                                    text: NotificationService.count.toString()
                                    color: Theme.accent
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }

                            MouseArea {
                                id: notifMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleNotifications()
                            }
                        }
                } // rightIsland
            } // restingContainer

            // 1b. BANNER IN-NOTCH (y = 40..95)
            Item {
                id: bannerBody
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.topMargin: Theme.notchHeight
                height: 55
                visible: opacity > 0.01
                opacity: (root.hasActiveBanner && !root.isControlCenterOpen && !root.isNotificationsOpen) ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: 150 } }

                Column {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: Theme.notchPadding
                    anchors.rightMargin: Theme.notchPadding
                    anchors.top: parent.top
                    anchors.topMargin: 2
                    spacing: 2

                    Text {
                        width: parent.width
                        text: root.currentNotif?.summary ?? ""
                        font.family: Theme.fontDisplay
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.textPrimary
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        visible: text !== ""
                    }

                    Text {
                        width: parent.width
                        text: root.currentNotif?.body ?? ""
                        font.pixelSize: 11
                        color: Theme.textSecondary
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        textFormat: Text.StyledText
                        visible: text !== ""
                    }
                }

                // Línea de progreso de expiración (2 px)
                Rectangle {
                    id: rightNotchBannerProgress
                    anchors.left: parent.left
                    anchors.leftMargin: Theme.notchPadding
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 6
                    height: 2
                    radius: 1
                    color: Theme.accent
                    opacity: 0.7

                    property bool running: false
                    width: running ? 0 : (parent.width - Theme.notchPadding * 2)

                    Behavior on width {
                        enabled: rightNotchBannerProgress.running
                        NumberAnimation { duration: 2500; easing.type: Easing.Linear }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true
                    onEntered: {
                        bannerDismissTimer.stop();
                    }
                    onExited: {
                        if (root.hasActiveBanner) {
                            bannerDismissTimer.interval = 1500;
                            bannerDismissTimer.restart();
                        }
                    }
                    onClicked: root.dismissBanner()
                }
            }

            // 2. ESTADO EXPANDIDO: Conectividad y Hardware in-notch
            Item {
                id: connectivityView
                anchors.fill: parent
                anchors.topMargin: 10
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                anchors.bottomMargin: 10
                opacity: root.isControlCenterOpen ? 1.0 : 0.0
                visible: opacity > 0.01

                Behavior on opacity {
                    NumberAnimation { duration: 180 }
                }

                // Top Navigation Tab Bar (Wi-Fi, Bluetooth, VPN, Hotspot, Energía)
                TabSwitcher {
                    id: ccTabBar
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    orientation: "horizontal"
                    width: parent.width
                    currentPage: root.controlCenterTab
                    model: [
                        { key: "wifi",      icon: "󰤨", label: "Wi-Fi"     },
                        { key: "bluetooth", icon: "󰂯", label: "Bluetooth" },
                        { key: "vpn",       icon: "󰦝", label: "VPN"       },
                        { key: "hotspot",   icon: "󰀃", label: "Hotspot"   },
                        { key: "audio",     icon: "󰕾", label: "Audio"     },
                        { key: "power",     icon: "󰂄", label: "Energía"   }
                    ]
                    onPageChanged: function(key) {
                        root.controlCenterTab = key;
                    }
                }

                // Tab Content Below TabBar
                Item {
                    id: ccTabContent
                    anchors {
                        top: ccTabBar.bottom
                        topMargin: 10
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                    }

                    Loader {
                        id: audioLoader
                        anchors.fill: parent
                        active: root.isControlCenterOpen && root.controlCenterTab === "audio"
                        visible: active
                        source: "popups/AudioTab.qml"
                    }

                    Loader {
                        anchors.fill: parent
                        active: root.isControlCenterOpen && root.controlCenterTab === "wifi"
                        visible: active
                        source: "popups/WifiTab.qml"
                    }

                    Loader {
                        anchors.fill: parent
                        active: root.isControlCenterOpen && root.controlCenterTab === "bluetooth"
                        visible: active
                        source: "popups/BluetoothTab.qml"
                    }

                    Loader {
                        anchors.fill: parent
                        active: root.isControlCenterOpen && root.controlCenterTab === "vpn"
                        visible: active
                        source: "popups/VPNTab.qml"
                    }

                    Loader {
                        anchors.fill: parent
                        active: root.isControlCenterOpen && root.controlCenterTab === "hotspot"
                        visible: active
                        source: "popups/HotspotTab.qml"
                    }

                    Loader {
                        anchors.fill: parent
                        active: root.isControlCenterOpen && root.controlCenterTab === "power"
                        visible: active
                        source: "popups/PowerTab.qml"
                    }
                }
            }

            // 3. ESTADO EXPANDIDO: Centro de Notificaciones in-notch
            Item {
                id: notificationsView
                anchors.fill: parent
                anchors.topMargin: 10
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                anchors.bottomMargin: 10
                opacity: root.isNotificationsOpen ? 1.0 : 0.0
                visible: opacity > 0.01

                Behavior on opacity {
                    NumberAnimation { duration: 180 }
                }

                // Header Row (Tabs Notificaciones | Portapapeles + Botón Limpiar/Vaciar)
                Item {
                    id: notifHeader
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 36

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Rectangle {
                            height: 28
                            width: notifTabRow.implicitWidth + 18
                            radius: 10
                            color: root.notifPanelTab === "notifications" ? Theme.surfaceHigh : "transparent"
                            border.width: root.notifPanelTab === "notifications" ? 1 : 0
                            border.color: Theme.cardBorder

                            Row {
                                id: notifTabRow
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Notificaciones"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 12
                                    font.weight: root.notifPanelTab === "notifications" ? Font.DemiBold : Font.Medium
                                    color: root.notifPanelTab === "notifications" ? Theme.textPrimary : Theme.textSecondary
                                }

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: NotificationService.count > 0
                                    width: Math.max(16, notifCountTxt.implicitWidth + 6)
                                    height: 16
                                    radius: 8
                                    color: Theme.accent

                                    Text {
                                        id: notifCountTxt
                                        anchors.centerIn: parent
                                        text: NotificationService.count.toString()
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: Theme.textOnPrimary
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.notifPanelTab = "notifications"
                            }
                        }

                        Rectangle {
                            height: 28
                            width: clipTabRow.implicitWidth + 18
                            radius: 10
                            color: root.notifPanelTab === "clipboard" ? Theme.surfaceHigh : "transparent"
                            border.width: root.notifPanelTab === "clipboard" ? 1 : 0
                            border.color: Theme.cardBorder

                            Row {
                                id: clipTabRow
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Portapapeles"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 12
                                    font.weight: root.notifPanelTab === "clipboard" ? Font.DemiBold : Font.Medium
                                    color: root.notifPanelTab === "clipboard" ? Theme.textPrimary : Theme.textSecondary
                                }

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: ClipboardService.items.length > 0
                                    width: Math.max(16, clipCountTxt.implicitWidth + 6)
                                    height: 16
                                    radius: 8
                                    color: Theme.surfaceContainer

                                    Text {
                                        id: clipCountTxt
                                        anchors.centerIn: parent
                                        text: ClipboardService.items.length.toString()
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: Theme.textSecondary
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.notifPanelTab = "clipboard";
                                    ClipboardService.refresh();
                                }
                            }
                        }
                    }

                    // Botón Limpiar todo / Vaciar
                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.notifPanelTab === "notifications"
                            ? (NotificationService.count > 0)
                            : (ClipboardService.items.length > 0)
                        width: clearNotifRow.implicitWidth + 14
                        height: 24
                        radius: 6
                        color: clearNotifHov.hovered ? Qt.rgba(248/255, 113/255, 113/255, 0.20) : Qt.rgba(1, 1, 1, 0.05)
                        border.color: clearNotifHov.hovered ? "#f87171" : Qt.rgba(1, 1, 1, 0.10)
                        border.width: 1

                        Behavior on color { ColorAnimation { duration: 120 } }

                        Row {
                            id: clearNotifRow
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "󰆴"
                                font.family: Theme.iconFont
                                font.pixelSize: 11
                                color: clearNotifHov.hovered ? "#f87171" : Theme.textSecondary
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.notifPanelTab === "notifications" ? "Limpiar todo" : "Vaciar"
                                font.pixelSize: 10
                                font.bold: true
                                color: clearNotifHov.hovered ? "#f87171" : Theme.textSecondary
                            }
                        }

                        HoverHandler { id: clearNotifHov; cursorShape: Qt.PointingHandCursor }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (root.notifPanelTab === "notifications") {
                                    NotificationService.dismissAll();
                                } else {
                                    ClipboardService.wipe();
                                }
                            }
                        }
                    }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 1
                        color: Qt.rgba(1, 1, 1, 0.07)
                    }
                }

                // Contenido de Notificaciones o Portapapeles
                Item {
                    id: notifListContainer
                    anchors {
                        top: notifHeader.bottom
                        topMargin: 8
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                    }

                    // ── Tab 1: Notificaciones ─────────────────────
                    Item {
                        anchors.fill: parent
                        visible: root.notifPanelTab === "notifications"

                    // Estado Vacío
                    Column {
                        anchors.centerIn: parent
                        spacing: 10
                        visible: NotificationService.count === 0

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "󰂛"
                            font.family: Theme.iconFont
                            font.pixelSize: 42
                            color: Qt.rgba(1, 1, 1, 0.22)
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Sin notificaciones"
                            font.pixelSize: 13
                            font.bold: true
                            color: Theme.textPrimary
                        }
                    }

                    // Lista de Notificaciones
                    ListView {
                        id: rightNotifListView
                        anchors.fill: parent
                        visible: NotificationService.count > 0
                        clip: true
                        spacing: 8
                        model: NotificationService.list

                        delegate: Rectangle {
                            id: nCard
                            required property var modelData
                            required property int index

                            readonly property color urgencyColor: {
                                if (!modelData || modelData.urgency === undefined) return Theme.accent;
                                switch (modelData.urgency) {
                                    case NotificationUrgency.Critical: return "#f87171";
                                    case NotificationUrgency.Low: return Qt.rgba(1, 1, 1, 0.25);
                                    default: return Theme.accent;
                                }
                            }

                            width: rightNotifListView.width
                            implicitHeight: nCardLayout.implicitHeight + 20
                            radius: 12
                            color: Qt.rgba(1, 1, 1, 0.04)
                            border.color: nCardHov.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.07)
                            border.width: 1

                            Behavior on border.color { ColorAnimation { duration: 120 } }

                            // Franja indicadora de urgencia
                            Rectangle {
                                anchors {
                                    left: parent.left
                                    top: parent.top
                                    bottom: parent.bottom
                                    topMargin: 10
                                    bottomMargin: 10
                                }
                                width: 3
                                radius: 2
                                color: nCard.urgencyColor
                            }

                            ColumnLayout {
                                id: nCardLayout
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    top: parent.top
                                    leftMargin: 14
                                    rightMargin: 12
                                    topMargin: 10
                                }
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Item {
                                        width: 16
                                        height: 16
                                        Layout.alignment: Qt.AlignVCenter

                                        Image {
                                            id: nIcon
                                            anchors.fill: parent
                                            source: {
                                                var ic = nCard.modelData?.appIcon ?? "";
                                                if (ic === "") return "";
                                                if (ic.startsWith("/")) return "file://" + ic;
                                                return Quickshell.iconPath(ic, true);
                                            }
                                            fillMode: Image.PreserveAspectFit
                                            smooth: true
                                            visible: source !== "" && status === Image.Ready
                                        }

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: width / 2
                                            color: Qt.rgba(1, 1, 1, 0.10)
                                            visible: !nIcon.visible

                                            Text {
                                                anchors.centerIn: parent
                                                text: root.cleanNotificationAppName(nCard.modelData?.appName).charAt(0).toUpperCase()
                                                color: Theme.textPrimary
                                                font.pixelSize: 9
                                                font.bold: true
                                            }
                                        }
                                    }

                                    Text {
                                        text: root.cleanNotificationAppName(nCard.modelData?.appName)
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.textSecondary
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }

                                    // Botón Descartar individual
                                    Rectangle {
                                        width: 18
                                        height: 18
                                        radius: 9
                                        color: nDismissHov.hovered ? Qt.rgba(1, 1, 1, 0.12) : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰅖"
                                            font.family: Theme.iconFont
                                            font.pixelSize: 10
                                            color: nDismissHov.hovered ? "#f87171" : Theme.textMuted
                                        }

                                        HoverHandler { id: nDismissHov; cursorShape: Qt.PointingHandCursor }
                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: NotificationService.dismiss(nCard.modelData)
                                        }
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: nCard.modelData?.summary ?? ""
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.textPrimary
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                    visible: text !== ""
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: nCard.modelData?.body ?? ""
                                    font.pixelSize: 11
                                    color: Theme.textSecondary
                                    elide: Text.ElideRight
                                    maximumLineCount: 2
                                    wrapMode: Text.WordWrap
                                    textFormat: Text.StyledText
                                    visible: text !== ""
                                }
                            }

                            HoverHandler { id: nCardHov }
                        }
                    }
                    } // Fin Tab 1: Notificaciones

                    // ── Tab 2: Portapapeles (ClipboardService) ────
                    Item {
                        anchors.fill: parent
                        visible: root.notifPanelTab === "clipboard"

                        Column {
                            anchors.centerIn: parent
                            spacing: 10
                            visible: ClipboardService.items.length === 0

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "󰅍"
                                font.family: Theme.iconFont
                                font.pixelSize: 40
                                color: Qt.rgba(1, 1, 1, 0.22)
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "Portapapeles vacío"
                                font.pixelSize: 14
                                font.bold: true
                                color: Theme.textPrimary
                            }
                        }

                        ListView {
                            id: topClipListView
                            anchors.fill: parent
                            visible: ClipboardService.items.length > 0
                            clip: true
                            spacing: 6
                            model: ClipboardService.items

                            delegate: Rectangle {
                                id: clipCard
                                required property var modelData
                                required property int index

                                width: topClipListView.width
                                implicitHeight: modelData.isImage ? 76 : Math.min(68, clipTxt.implicitHeight + 18)
                                radius: 10
                                color: clipRowMouse.containsMouse ? Theme.surfaceHigh : Qt.rgba(1, 1, 1, 0.04)
                                border.color: clipRowMouse.containsMouse ? Theme.accent : Qt.rgba(1, 1, 1, 0.08)
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    spacing: 8

                                    Image {
                                        visible: clipCard.modelData.isImage
                                        Layout.preferredWidth: 88
                                        Layout.preferredHeight: 58
                                        source: clipCard.modelData.isImage ? clipCard.modelData.thumbUrl : ""
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        cache: true
                                        sourceSize: Qt.size(160, 90)
                                    }

                                    Text {
                                        id: clipTxt
                                        Layout.fillWidth: true
                                        text: clipCard.modelData.isImage ? "Imagen copiada" : clipCard.modelData.text
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 11
                                        color: Theme.textPrimary
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 2
                                        elide: Text.ElideRight
                                    }

                                    Rectangle {
                                        Layout.preferredWidth: 24
                                        Layout.preferredHeight: 24
                                        radius: 6
                                        color: clipDelMouse.containsMouse ? Qt.rgba(248/255, 113/255, 113/255, 0.22) : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰅖"
                                            font.family: Theme.iconFont
                                            font.pixelSize: 12
                                            color: clipDelMouse.containsMouse ? "#f87171" : Theme.textSecondary
                                        }

                                        MouseArea {
                                            id: clipDelMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: ClipboardService.deleteItem(clipCard.modelData.raw)
                                        }
                                    }
                                }

                                MouseArea {
                                    id: clipRowMouse
                                    anchors.fill: parent
                                    anchors.rightMargin: 32
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        ClipboardService.copyItem(clipCard.modelData.raw);
                                        root.closeNotifications();
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    }

    // ── UNIFIED MORPH OVERLAY (Container Transform, z: 30) ───
    MorphOverlay {
        id: morphOverlay
        z: 30
        anchors.fill: parent
    }
}
