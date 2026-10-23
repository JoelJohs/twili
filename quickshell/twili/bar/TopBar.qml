import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../theme"
import "../services"
import "../panels"

PanelWindow {
    id: root

    // Anchoring and layout
    anchors {
        top: true
        left: true
        right: true
    }

    margins {
        top: Theme.spacingSm
        left: Theme.spacingSm
        right: Theme.spacingSm
    }

    // State & Animation
    property bool isExpanded: false
    property real animProgress: 0.0

    // Fixed height allocates space for floating panels without resizing the Wayland layer
    implicitHeight: Theme.pillHeight + ShellMetrics.panelHeight + Theme.spacingSm
    exclusiveZone: visible ? (Theme.pillHeight + (Theme.spacingSm * 2)) : 0
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    visible: !HyprlandIpc.isFullscreenFor(screen ? screen.name : "")
    aboveWindows: true
    focusable: false
    color: "transparent"

    // ── Interactive Wayland Input Mask (US1 / T006) ───────────────────
    mask: Region {
        Region { item: leftIsland }
        Region { item: centerIsland }
        Region { item: rightIsland }
        Region {
            item: root.animProgress > 0 ? panelContainer : null
            intersection: Intersection.Combine
        }
    }

    function open() {
        if (isExpanded && animProgress === 1.0) return;
        isExpanded = true;
        expandAnim.stop();
        contractAnim.stop();
        expandAnim.from = animProgress;
        expandAnim.to = 1.0;
        expandAnim.duration = Math.max(10, (1.0 - animProgress) * Theme.animDurationSlow);
        expandAnim.start();
    }

    function close() {
        if (!isExpanded && animProgress === 0.0) return;
        isExpanded = false;
        expandAnim.stop();
        contractAnim.stop();
        contractAnim.from = animProgress;
        contractAnim.to = 0.0;
        contractAnim.duration = Math.max(10, animProgress * Theme.animDurationFast);
        contractAnim.start();
    }

    function toggleAudio() {
        if (isExpanded) {
            close();
        } else {
            open();
        }
    }

    // Cinética expresiva para la tarjeta de audio (FR-006 / Spec 007)
    NumberAnimation {
        id: expandAnim
        target: root
        property: "animProgress"
        easing.type: Theme.easingEmphasized // Easing.OutBack (350 ms con overshoot)
    }

    NumberAnimation {
        id: contractAnim
        target: root
        property: "animProgress"
        easing.type: Theme.easingOutCubic // Cierre rápido en 150 ms
    }

    // ── Contextual Auto-Dismiss Listeners (US3 / FR-007) ──────────────
    Connections {
        target: HyprlandIpc
        function onWorkspaceChanged() { root.close(); }
        function onMonitorChanged() { root.close(); }
        function onWindowOpened() { root.close(); }
        function onFullscreenChanged(isFs) { if (isFs) root.close(); }
        function onMonitorFullscreenChanged(mon, isFs) {
            if (isFs && (!root.screen || mon === root.screen.name)) {
                root.close();
            }
        }
        // NOTE: follow_mouse / activewindow changes are intentionally omitted
        // to prevent mouse movement across windows from closing the panel.
    }

    // ── IPC Handler for external triggers (shortcuts / CLI) ───────────
    IpcHandler {
        target: "audio"
        function toggle() { root.toggleAudio(); }
        function open() { root.open(); }
        function close() { root.close(); }
    }

    // ── 1. Left Island: Workspaces (US1 / T007) ──────────────────────
    Rectangle {
        id: leftIsland
        anchors.top: parent.top
        anchors.left: parent.left
        height: Theme.pillHeight
        width: workspaces.implicitWidth + (Theme.pillPaddingHorizontal * 2)
        radius: Theme.radiusLg
        color: Theme.surfaceContainer
        border.color: Theme.outlineVariant
        border.width: 1

        Workspaces {
            id: workspaces
            anchors.centerIn: parent
        }
    }

    // ── 2. Center Island: Clock (US1 / T008) ───────────────────────────
    Rectangle {
        id: centerIsland
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        height: Theme.pillHeight
        width: clock.implicitWidth + (Theme.pillPaddingHorizontal * 2)
        radius: Theme.radiusLg
        color: Theme.surfaceContainer
        border.color: Theme.outlineVariant
        border.width: 1

        Clock {
            id: clock
            anchors.centerIn: parent
        }
    }

    // ── 3. Right Island: Volume & Status Tray (US1 / T009) ────────────
    Rectangle {
        id: rightIsland
        anchors.top: parent.top
        anchors.right: parent.right
        height: Theme.pillHeight
        width: statusTray.implicitWidth + (Theme.pillPaddingHorizontal * 2)
        radius: Theme.radiusLg
        color: Theme.surfaceContainer
        border.color: Theme.outlineVariant
        border.width: 1

        StatusTray {
            id: statusTray
            anchors.centerIn: parent
            onVolumeTriggered: root.toggleAudio()
            onHoverOpenRequested: root.open()
            onHoverCloseRequested: root.close()
        }
    }

    // ── 4. Floating Audio Dropdown Card (US1 / T010) ───────────────────
    Rectangle {
        id: panelContainer
        anchors.top: rightIsland.bottom
        anchors.topMargin: Theme.spacingSm + ((1.0 - Math.min(1.0, root.animProgress)) * 8)
        anchors.right: rightIsland.right
        width: ShellMetrics.panelWidth
        height: ShellMetrics.panelHeight
        radius: Theme.radiusLg
        color: Theme.surfaceContainerHigh
        border.color: Theme.outlineVariant
        border.width: 1
        opacity: root.animProgress
        clip: true
        visible: root.animProgress > 0

        AudioPanel {
            id: audioPanel
            anchors.fill: parent
            color: "transparent"
            border.color: "transparent"
        }
    }
}
