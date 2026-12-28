import QtQuick
import ".."

// ============================================================
// Twili Shell - PopupSlide (Brain_Shell Animation Container)
// Universal slide-in/out animation container with hover support,
// self-hover tracking, and clean windowVisible lifecycle.
// ============================================================

Item {
    id: root

    // ── Required properties ──────────────────────────────────
    property string edge: "right"   // "left" | "right" | "top" | "bottom"
    property bool open: false       // Bound to open state

    // ── Hover-to-open (optional) ──────────────────────────────
    property bool hoverEnabled: false
    property bool triggerHovered: false

    // ── Universal timing ──────────────────────────────────────
    property int slideDuration: Theme.animDurationNormal
    property int closeDelay: Theme.animDurationNormal + 200

    // ── Output: Bind PopupWindow / PanelWindow visible to this
    property bool windowVisible: false

    // Emitted after closeDelay when hover leaves
    signal closeRequested()

    // ── Internal ──────────────────────────────────────────────
    property bool _selfHovered: false

    readonly property bool _effectiveOpen:
        open || (hoverEnabled && (triggerHovered || _selfHovered))

    default property alias content: inner.data

    clip: true

    // ── State machine ─────────────────────────────────────────
    on_EffectiveOpenChanged: {
        if (_effectiveOpen) {
            hoverCloseTimer.stop();
            slideCloseTimer.stop();
            windowVisible = true;
        } else {
            if (hoverEnabled) {
                hoverCloseTimer.restart();
            } else if (root.slideDuration <= 0) {
                slideCloseTimer.stop();
                windowVisible = false;
            } else {
                slideCloseTimer.restart();
            }
        }
    }

    // Wait for slide-out to finish before hiding window (click-close path)
    Timer {
        id: slideCloseTimer
        interval: root.slideDuration + 20
        repeat: false
        onTriggered: root.windowVisible = false
    }

    // Hover leave — wait closeDelay then emit closeRequested
    Timer {
        id: hoverCloseTimer
        interval: root.closeDelay
        repeat: false
        onTriggered: {
            if (!root.triggerHovered && !root._selfHovered) {
                root.windowVisible = false;
                root.closeRequested();
            }
        }
    }

    // ── Sliding container ─────────────────────────────────────
    Item {
        id: inner
        width: parent.width
        height: parent.height

        x: root._effectiveOpen ? 0 : (root.edge === "left"  ? -width :
                                      root.edge === "right" ?  width : 0)

        y: root._effectiveOpen ? 0 : (root.edge === "top"    ? -height :
                                      root.edge === "bottom" ?  height : 0)

        Behavior on x { NumberAnimation { duration: root.slideDuration; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: root.slideDuration; easing.type: Easing.OutCubic } }

        HoverHandler {
            onHoveredChanged: root._selfHovered = hovered
        }
    }
}
