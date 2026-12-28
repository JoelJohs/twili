import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "."
import "services"
import "popups/Dashboard/views"

// ============================================================
// Twili Shell - Bento Dashboard Hero (Brain_Shell Architecture)
// Dimensions: 900 x 520 px, WlrLayer.Overlay, anchored under center notch.
// Tabs: Home, System, Apps, Config.
// Connected to Asus Battery Care 80%, MPRIS, PipeWire, Matugen, and i18n.
// ============================================================

PanelWindow {
    id: root

    readonly property string iconFont: "Symbols Nerd Font"
    readonly property int animDuration: 320
    readonly property int fw: Theme.notchRadius
    readonly property int fh: Theme.notchRadius

    property date currentTime: new Date()

    Timer {
        interval: 1000
        running: root.isOpen
        repeat: true
        onTriggered: root.currentTime = new Date()
    }

    WlrLayershell.namespace: "twili:dashboard"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore

    readonly property bool isOpen: Popups.active === "dashboard"
    property bool wantsFocus: false
    WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    onIsOpenChanged: {
        if (root.isOpen) {
            closeTimer.stop();
            root.windowVisible = true;
            root.currentTime = new Date();
            focusGrabTimer.restart();
            BrightnessService.refresh();
        } else {
            root.wantsFocus = false;
            focusGrabTimer.stop();
            closeTimer.restart();
        }
    }

    Connections {
        target: Popups
        function onDashboardRequested(tab: string, toggleMode: bool) {
            if (tab === "keybinds") {
                if (toggleMode && root.isOpen && root.activeTab === "config" && configView.activePageId === "keybinds") {
                    root.close();
                } else {
                    root.activeTab = "config";
                    configView.activePageId = "keybinds";
                    root.open();
                }
            } else if (tab === "apps") {
                if (toggleMode && root.isOpen && root.activeTab === "apps") {
                    root.close();
                } else {
                    root.activeTab = "apps";
                    root.open();
                }
            } else if (tab && tab.length > 0) {
                if (toggleMode && root.isOpen && root.activeTab === tab) {
                    root.close();
                } else {
                    root.activeTab = tab;
                    root.open();
                }
            } else if (toggleMode) {
                root.toggle();
            } else {
                root.open();
            }
        }
    }

    readonly property var _tabOrder: ["home", "system", "apps", "config"]

    function cycleTab(delta: int): void {
        var idx = root._tabOrder.indexOf(root.activeTab);
        if (idx < 0) idx = 0;
        root.activeTab = root._tabOrder[(idx + delta + root._tabOrder.length) % root._tabOrder.length];
    }

    Shortcut {
        enabled: root.isOpen
        sequence: "Escape"
        onActivated: root.close()
    }

    Shortcut {
        enabled: root.isOpen
        sequence: "Ctrl+Tab"
        onActivated: root.cycleTab(1)
    }

    Shortcut {
        enabled: root.isOpen
        sequence: "Ctrl+Shift+Tab"
        onActivated: root.cycleTab(-1)
    }

    Shortcut {
        enabled: root.isOpen
        sequence: "Ctrl+Backtab"
        onActivated: root.cycleTab(-1)
    }

    Shortcut {
        enabled: root.isOpen
        sequence: "Ctrl+1"
        onActivated: root.activeTab = "home"
    }

    Shortcut {
        enabled: root.isOpen
        sequence: "Ctrl+2"
        onActivated: root.activeTab = "system"
    }

    Shortcut {
        enabled: root.isOpen
        sequence: "Ctrl+3"
        onActivated: root.activeTab = "apps"
    }

    Shortcut {
        enabled: root.isOpen
        sequence: "Ctrl+4"
        onActivated: root.activeTab = "config"
    }

    property string activeTab: "home" // "home" | "system" | "apps" | "config"
    property alias currentTab: root.activeTab

    function openAppsLauncher() {
        root.activeTab = "apps";
        root.open();
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    property bool windowVisible: false
    visible: root.isOpen || root.windowVisible

    mask: Region {
        item: root.isOpen ? backdropArea : null
    }

    function open() {
        Popups.open("dashboard");
    }

    function close() {
        Popups.close("dashboard");
    }

    function toggle() {
        Popups.toggle("dashboard");
    }

    function openKeybinds() {
        if (root.isOpen && root.activeTab === "config" && configView.activePageId === "keybinds") {
            root.close();
        } else {
            root.activeTab = "config";
            configView.activePageId = "keybinds";
            root.open();
        }
    }

    Timer {
        id: closeTimer
        interval: 340
        repeat: false
        onTriggered: {
            root.windowVisible = false;
        }
    }

    Timer {
        id: focusGrabTimer
        interval: 20
        repeat: false
        onTriggered: {
            if (root.isOpen) root.wantsFocus = true;
        }
    }

    // ── IPC Handler ───────────────────────────────────────────
    IpcHandler {
        target: "dashboard"
        property alias isOpen: root.isOpen

        function toggle() {
            root.toggle();
        }

        function show() {
            root.open();
        }

        function hide() {
            root.close();
        }

        function openTab(tabName: string) {
            if (tabName === "keybinds") {
                root.openKeybinds();
                return;
            }
            root.activeTab = tabName;
            root.open();
        }

        function openKeybinds() {
            root.openKeybinds();
        }

        function openAppsLauncher() {
            if (root.isOpen && root.activeTab === "apps") {
                root.close();
            } else {
                root.activeTab = "apps";
                root.open();
            }
        }
    }

    // ── Backdrop (Click outside to close) ─────────────────────
    MouseArea {
        id: backdropArea
        anchors.fill: parent
        onClicked: root.close()
    }

    // ── Main Bento Sizer Container (Expands Seamlessly from y = 0) ──
    Item {
        id: sizer
        anchors.top: parent.top
        anchors.topMargin: 0
        anchors.horizontalCenter: parent.horizontalCenter
        clip: true

        width: root.isOpen ? Theme.dashboardWidth : Theme.cNotchMinWidth
        height: root.isOpen ? Theme.dashboardHeight : Theme.notchHeight

        Behavior on width { NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic } }
        Behavior on height { NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic } }

        // Block clicks from hitting backdrop
        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        // Background and organic chassis are rendered directly by
        // Bar.qml's SeamlessBarShape (centerNotch) for zero-seam continuity.

        // ── Dashboard Inner Content ───────────────────────────
        Item {
            id: contentArea
            anchors {
                fill: parent
                topMargin: 4
                leftMargin: 10
                rightMargin: 10
                bottomMargin: 10
            }
            opacity: root.isOpen ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: Theme.animNormal } }

            ColumnLayout {
                anchors.fill: parent
                spacing: 8

                // ── Tab Bar Navigation (Segmented Liquid Glass Capsule) ──
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: tabRow.implicitWidth + 8
                    implicitHeight: 34
                    radius: height / 2
                    color: Theme.isDark ? Qt.rgba(0, 0, 0, 0.25) : Qt.rgba(1, 1, 1, 0.25)
                    border.color: Theme.islandSurfaceBorder
                    border.width: 0

                    RowLayout {
                        id: tabRow
                        anchors.centerIn: parent
                        spacing: 2

                        Repeater {
                            model: [
                                { key: "home",   icon: "󰋜", label: I18n.t("home") },
                                { key: "system", icon: "󰻠", label: I18n.t("system") },
                                { key: "apps",   icon: "󱓞", label: I18n.t("apps") },
                                { key: "config", icon: "󰒓", label: I18n.t("config") }
                            ]

                            delegate: Rectangle {
                                id: tabBtn
                                required property var modelData
                                readonly property bool isSelected: root.activeTab === modelData.key

                                implicitWidth: tabContentRow.implicitWidth + 20
                                implicitHeight: 28
                                radius: height / 2

                                color: isSelected
                                    ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                                    : (tabMouse.containsMouse ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08) : "transparent")
                                border.color: isSelected ? Theme.accent : "transparent"
                                border.width: 1
                                Behavior on color { ColorAnimation { duration: Theme.animFast } }

                                RowLayout {
                                    id: tabContentRow
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Text {
                                        font.family: root.iconFont
                                        font.pixelSize: 12
                                        color: tabBtn.isSelected ? Theme.accent : Theme.text
                                        opacity: tabBtn.isSelected ? 1.0 : (tabMouse.containsMouse ? 1.0 : 0.85)
                                        text: tabBtn.modelData.icon
                                    }

                                    Text {
                                        text: tabBtn.modelData.label
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: Theme.fsCaption
                                        font.bold: tabBtn.isSelected
                                        color: tabBtn.isSelected ? Theme.accent : Theme.text
                                        opacity: tabBtn.isSelected ? 1.0 : (tabMouse.containsMouse ? 1.0 : 0.85)
                                    }
                                }

                                MouseArea {
                                    id: tabMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.activeTab = tabBtn.modelData.key
                                }
                            }
                        }
                    }
                }

                // ── Active Page Area ─────────────────────────
                Item {
                    id: pagesContainer
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    // ═════════════════════════════════════════
                    // TAB 1: HOME (BENTO HERO GRID)
                    // ═════════════════════════════════════════
                    HomeView {
                        anchors.fill: parent
                        visible: root.activeTab === "home"
                        active: root.isOpen && root.activeTab === "home"
                    }

                    // ═════════════════════════════════════════
                    // TAB 2: SYSTEM (TELEMETRÍA EN TIEMPO REAL)
                    // ═════════════════════════════════════════
                    SystemView {
                        anchors.fill: parent
                        visible: root.activeTab === "system"
                        active: root.isOpen && root.activeTab === "system"
                    }

                    // ═════════════════════════════════════════
                    // TAB 3: APPS (EXPLORADOR EN DOS COLUMNAS)
                    // ═════════════════════════════════════════
                    AppsView {
                        anchors.fill: parent
                        visible: root.activeTab === "apps"
                        active: root.isOpen && root.activeTab === "apps"
                        onAppLaunched: root.close()
                    }

                    // ═════════════════════════════════════════
                    // TAB 4: CONFIG (CENTRO INTEGRAL DE CONFIGURACIÓN)
                    // ═════════════════════════════════════════
                    ConfigView {
                        id: configView
                        anchors.fill: parent
                        visible: root.activeTab === "config"
                    }
                }
            }
        }

        Keys.onEscapePressed: root.close()
    }
}
