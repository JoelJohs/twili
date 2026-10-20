import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"

Item {
    id: root

    property var screen: null

    // ── 1. Top Frame Strip ────────────────────────────────────────────
    PanelWindow {
        id: topStrip
        screen: root.screen
        anchors {
            top: true
            left: true
            right: true
        }
        implicitHeight: ShellMetrics.frameThickness
        exclusiveZone: ShellMetrics.frameThickness
        aboveWindows: true
        focusable: false
        color: Theme.outline_variant
    }

    // ── 2. Bottom Frame Strip ─────────────────────────────────────────
    PanelWindow {
        id: bottomStrip
        screen: root.screen
        anchors {
            bottom: true
            left: true
            right: true
        }
        implicitHeight: ShellMetrics.frameThickness
        exclusiveZone: ShellMetrics.frameThickness
        aboveWindows: true
        focusable: false
        color: Theme.outline_variant
    }

    // ── 3. Left Frame Strip ───────────────────────────────────────────
    PanelWindow {
        id: leftStrip
        screen: root.screen
        anchors {
            left: true
            top: true
            bottom: true
        }
        implicitWidth: ShellMetrics.frameThickness
        exclusiveZone: ShellMetrics.frameThickness
        aboveWindows: true
        focusable: false
        color: Theme.outline_variant
    }

    // ── 4. Right Frame Strip ──────────────────────────────────────────
    PanelWindow {
        id: rightStrip
        screen: root.screen
        anchors {
            right: true
            top: true
            bottom: true
        }
        implicitWidth: ShellMetrics.frameThickness
        exclusiveZone: ShellMetrics.frameThickness
        aboveWindows: true
        focusable: false
        color: Theme.outline_variant
    }
}
