import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../components"
import ".."

// ============================================================
// Twili Shell - Connectivity & Power Drawer (Muesca Derecha)
// Slides out from the right perimeter with 5 navigation tabs:
// - Wi-Fi
// - Bluetooth
// - VPN
// - Hotspot
// - Energía (Discharge/charge Watts, battery health %, ASUS Care Mode 80%)
// Seamlessly melts into the screen frame with concave flares,
// and auto-dismisses on any click outside or Esc.
// ============================================================

PanelWindow {
    id: root

    readonly property int fw: Theme.cornerRadius
    readonly property int fh: Theme.cornerRadius + 8
    readonly property int popupWidth: 460
    readonly property int popupHeight: 640

    property string page: Popups.networkPage || "wifi"
    property bool isOpen: false
    property bool windowVisible: false
    property var quickControlRef: null

    WlrLayershell.namespace: "twili:connectivity"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore

    Shortcut {
        enabled: root.isOpen
        sequence: "Escape"
        onActivated: root.close()
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: root.isOpen || root.windowVisible

    mask: Region {
        item: root.isOpen ? backdropArea : null
    }

    function toggle() {
        if (root.isOpen) root.close();
        else root.open();
    }

    function open() {
        if (root.quickControlRef) root.quickControlRef.isOpen = false;
        closeTimer.stop();
        Popups.networkOpen = true;
        root.windowVisible = true;
        root.isOpen = true;
    }

    function close() {
        root.isOpen = false;
        Popups.networkOpen = false;
        closeTimer.restart();
    }

    function setPage(p: string) {
        if (!p || p === "") p = "wifi";
        root.page = p;
        Popups.networkPage = p;
        if (!root.isOpen) root.open();
    }

    function togglePage(p: string) {
        if (!p || p === "") p = "wifi";
        if (root.isOpen && root.page === p) {
            root.close();
            return;
        }
        setPage(p);
    }

    Connections {
        target: Popups
        function onNetworkOpenChanged() {
            if (Popups.networkOpen) {
                root.page = (Popups.networkPage && Popups.networkPage !== "") ? Popups.networkPage : "wifi";
                if (!root.isOpen) root.open();
            } else if (!Popups.networkOpen && root.isOpen) {
                root.close();
            }
        }

        function onNetworkPageChanged() {
            if (Popups.networkPage && Popups.networkPage !== "") {
                root.page = Popups.networkPage;
            }
        }
    }

    Timer {
        id: closeTimer
        interval: 220
        repeat: false
        onTriggered: {
            root.windowVisible = false;
        }
    }

    // ── Fullscreen Backdrop (Click outside to close) ─────────
    MouseArea {
        id: backdropArea
        anchors.fill: parent
        onClicked: root.close()
    }

    // ── IPC Handler ───────────────────────────────────────────
    IpcHandler {
        target: "connectivity"

        function toggle(): void {
            root.toggle();
        }

        function show(): void {
            root.open();
        }

        function hide(): void {
            root.close();
        }

        function openPage(pageName: string): void {
            root.togglePage(pageName);
        }
    }

    // ── Top-Right Notch Drawer (Brain_Shell Image 3 Melting into Frame) ──
    Item {
        id: sizer
        anchors.top: parent.top
        anchors.topMargin: Theme.notchHeight
        anchors.right: parent.right
        anchors.rightMargin: root.isOpen ? 0 : -width
        clip: true

        width: root.popupWidth + root.fw
        height: root.popupHeight

        Behavior on anchors.rightMargin { NumberAnimation { duration: Theme.animDuration; easing.type: Easing.OutCubic } }

        // Block clicks from hitting backdropArea
        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        Keys.onEscapePressed: root.close()

        PopupShape {
            id: bg
            anchors.fill: parent
            attachedEdge: "right"
            color: Theme.islandSurface
            borderColor: Theme.islandSurfaceBorder
            borderWidth: Theme.borderStroke
            radius: Theme.cornerRadius
            flareWidth: root.fw
            flareHeight: root.fh
        }

        Item {
            id: contentArea
            anchors {
                fill: parent
                topMargin: root.fh + 10
                bottomMargin: root.fh + 10
                leftMargin: 16
                rightMargin: root.fw + 4
            }

            // ── Top Navigation Tab Bar (Matches Brain_Shell Image 2) ──
            TabSwitcher {
                id: tabBar
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                }
                orientation: "horizontal"
                width: parent.width
                currentPage: root.page
                model: [
                    { key: "wifi",      icon: "󰤨", label: "Wi-Fi"     },
                    { key: "bluetooth", icon: "󰂯", label: "Bluetooth" },
                    { key: "vpn",       icon: "󰦝", label: "VPN"       },
                    { key: "hotspot",   icon: "󰀃", label: "Hotspot"   },
                    { key: "power",     icon: "󰂄", label: "Energía"   }
                ]
                onPageChanged: function(key) {
                    root.setPage(key);
                }
            }

            // ── Tab Content Container Below Tabs ─────────────
            Item {
                id: tabContainer
                anchors {
                    top: tabBar.bottom
                    topMargin: 12
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                }

                Loader {
                    anchors.fill: parent
                    active: root.page === "wifi"
                    source: "WifiTab.qml"
                }

                Loader {
                    anchors.fill: parent
                    active: root.page === "bluetooth"
                    source: "BluetoothTab.qml"
                }

                Loader {
                    anchors.fill: parent
                    active: root.page === "vpn"
                    source: "VPNTab.qml"
                }

                Loader {
                    anchors.fill: parent
                    active: root.page === "hotspot"
                    source: "HotspotTab.qml"
                }

                Loader {
                    anchors.fill: parent
                    active: root.page === "power"
                    source: "PowerTab.qml"
                }
            }
        }
    }
}
