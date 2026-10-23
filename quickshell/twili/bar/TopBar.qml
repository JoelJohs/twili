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

    // Dynamic height expands locally without altering exclusiveZone
    implicitHeight: Theme.pillHeight + (animProgress * (ShellMetrics.panelHeight + Theme.spacingSm))
    exclusiveZone: visible ? (Theme.pillHeight + (Theme.spacingSm * 2)) : 0
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    visible: !HyprlandIpc.isFullscreenFor(screen ? screen.name : "")
    aboveWindows: true
    focusable: false
    color: "transparent"

    function open() {
        if (isExpanded && animProgress === 1.0) return;
        isExpanded = true;
        expandAnim.stop();
        contractAnim.stop();
        expandAnim.from = animProgress;
        expandAnim.to = 1.0;
        expandAnim.duration = Math.max(10, (1.0 - animProgress) * ShellMetrics.openDuration);
        expandAnim.start();
    }

    function close() {
        if (!isExpanded && animProgress === 0.0) return;
        isExpanded = false;
        expandAnim.stop();
        contractAnim.stop();
        contractAnim.from = animProgress;
        contractAnim.to = 0.0;
        contractAnim.duration = Math.max(10, animProgress * ShellMetrics.closeDuration);
        contractAnim.start();
    }

    function toggleAudio() {
        if (isExpanded) {
            close();
        } else {
            open();
        }
    }

    NumberAnimation {
        id: expandAnim
        target: root
        property: "animProgress"
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: contractAnim
        target: root
        property: "animProgress"
        easing.type: Easing.OutCubic
    }

    // ── Contextual Auto-Dismiss Listeners (US3 / FR-007) ──────────────
    Connections {
        target: HyprlandIpc
        function onWorkspaceChanged() { root.close(); }
        function onMonitorChanged() { root.close(); }
        function onWindowOpened() { root.close(); }
        function onFullscreenChanged(isFs) { if (isFs) root.close(); }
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

    // ── 1. Top Bar Horizontal Background ──────────────────────────────
    Rectangle {
        id: barBackground
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: ShellMetrics.barHeight
        radius: ShellMetrics.barRadius
        color: Theme.surface
        border.color: Theme.outline_variant
        border.width: 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: ShellMetrics.padding
            anchors.rightMargin: ShellMetrics.padding

            // ── Left Section: Modular future menu slot + Workspaces ──
            RowLayout {
                id: leftSection
                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                spacing: ShellMetrics.spacing

                Item {
                    id: menuSlot
                    implicitWidth: 0
                    implicitHeight: 0
                    visible: false
                }

                Workspaces {
                    id: workspaces
                }
            }

            // ── Spacer Left ──────────────────────────────────────────
            Item { Layout.fillWidth: true }

            // ── Center Section: System Clock ─────────────────────────
            Clock {
                id: clock
                Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
            }

            // ── Spacer Right ─────────────────────────────────────────
            Item { Layout.fillWidth: true }

            // ── Right Section: Status Tray (WiFi, Battery, Volume) ───
            StatusTray {
                id: statusTray
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                onVolumeTriggered: root.toggleAudio()
                onHoverOpenRequested: root.open()
                onHoverCloseRequested: root.close()
            }
        }
    }

    // ── 2. In-Place Expanding Panel Section (US2 / T016 & T017) ───────
    // Attached directly below the status tray, morphing height and fading content
    Rectangle {
        id: panelContainer
        anchors.top: barBackground.bottom
        anchors.topMargin: 4
        anchors.right: barBackground.right
        width: ShellMetrics.panelWidth
        height: root.animProgress * ShellMetrics.panelHeight
        radius: ShellMetrics.barRadius
        color: "transparent"
        clip: true
        visible: root.animProgress > 0

        AudioPanel {
            id: audioPanel
            anchors.top: parent.top
            anchors.right: parent.right
            width: ShellMetrics.panelWidth
            height: ShellMetrics.panelHeight

            // Content opacity fade transition (125 ms open, 100 ms close)
            opacity: Math.max(0.0, Math.min(1.0, (root.animProgress - 0.15) / 0.85))
        }
    }
}
