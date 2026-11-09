import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../components"
import ".."

// ============================================================
// Twili Shell - AudioPopup (Brain_Shell Right-Edge Audio Drawer)
// Slides out from the right screen perimeter with 3 pages:
// Output Devices, Input Devices, and App-by-App PipeWire Mixer.
// Seamlessly melts into the screen frame with concave flares
// and auto-dismisses on any click outside or Esc.
// ============================================================

PanelWindow {
    id: root

    readonly property int fw: Theme.cornerRadius
    readonly property int fh: Theme.cornerRadius + 8
    readonly property int popupHeight: 400
    readonly property int maxWidth: 330

    readonly property var pageWidths: ({
        "output": 250,
        "input": 250,
        "mixer": 330
    })

    WlrLayershell.namespace: "twili:audio"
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

    property bool isOpen: false
    property bool windowVisible: false
    property var quickControlRef: null

    function toggle() {
        if (root.isOpen) root.close();
        else root.open();
    }

    function open() {
        if (root.quickControlRef) root.quickControlRef.isOpen = false;
        closeTimer.stop();
        root.windowVisible = true;
        root.isOpen = true;
    }

    function close() {
        root.isOpen = false;
        closeTimer.restart();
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
        target: "audio"

        function toggle(): void {
            root.toggle();
        }

        function show(): void {
            root.open();
        }

        function hide(): void {
            root.close();
        }

        function openPage(page: string): void {
            audioControl.currentPage = page;
            root.open();
        }
    }

    // ── Right-Edge Drawer (Brain_Shell Melting into Frame) ──
    Item {
        id: sizer
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.rightMargin: root.isOpen ? 0 : -width
        clip: true

        width: (root.pageWidths[audioControl.currentPage] || root.maxWidth) + root.fw
        height: root.popupHeight

        Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on anchors.rightMargin { NumberAnimation { duration: Theme.animDuration; easing.type: Easing.OutCubic } }

        // Block clicks from hitting backdropArea
        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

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

        AudioControl {
            id: audioControl
            anchors {
                fill: parent
                topMargin: root.fh + 6
                bottomMargin: root.fh + 6
                leftMargin: 10
                rightMargin: root.fw - 4
            }
            onCloseRequested: root.close()
        }
    }
}
