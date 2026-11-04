import QtQuick
import "popups"

// ============================================================
// Twili Shell - MorphOverlay (Container Transform Pattern)
// - Fluid container transform from origin pill bounds to popup panel.
// - Origin pill stays in layout with zero opacity; neighbors never shift.
// - Reversible, seamless morphing with click-outside and Escape dismiss.
// - No traditional desktop 'X' close button.
// ============================================================

Item {
    id: root

    property bool isOpen: false
    property string activeDomain: "" // "audio" | "connectivity" | "battery"
    property var activeSourcePill: null

    // Origin Coordinates (where the pill is located in the bar)
    property real originX: 0
    property real originY: 0
    property real originWidth: 0
    property real originHeight: 0

    // Animated Morph Geometry
    property real currentX: 0
    property real currentY: 0
    property real currentWidth: 0
    property real currentHeight: 0
    property real currentRadius: Theme.pillRadius
    property color currentColor: Theme.glassBackground
    property real contentOpacity: 0.0

    property bool animEnabled: false

    signal morphOpened(string domain)
    signal morphClosed()

    // ── Public Trigger: Open or Switch Domain ─────────────────
    function open(domain, sourceItem, targetWidth, targetHeight) {
        if (!sourceItem) return;

        // If clicking the currently open domain, close it
        if (root.isOpen && root.activeDomain === domain) {
            root.close();
            return;
        }

        var pt = sourceItem.mapToItem(root, 0, 0);
        var origX = pt.x;
        var origY = pt.y;
        var origW = sourceItem.width > 0 ? sourceItem.width : sourceItem.implicitWidth;
        var origH = sourceItem.height > 0 ? sourceItem.height : sourceItem.implicitHeight;

        var targetW = targetWidth;
        var targetH = targetHeight;

        var targX;
        if (domain === "connectivity") {
            // Strictly centered directly beneath the connectivity pill
            targX = origX + (origW / 2) - (targetW / 2);
        } else if (domain === "battery") {
            // Right-aligned with the battery pill's right edge
            targX = origX + origW - targetW;
        } else {
            // Audio: centered under audio pill
            targX = origX + (origW / 2) - (targetW / 2);
        }

        // Clamp within screen boundaries with 12px margin
        var screenW = (root.width > 0) ? root.width : 1920;
        targX = Math.max(12, Math.min(screenW - targetW - 12, targX));
        var targY = origY + origH + 6;

        if (!root.isOpen) {
            // First open: Start exactly at origin pill geometry without animation
            root.animEnabled = false;
            root.originX = origX;
            root.originY = origY;
            root.originWidth = origW;
            root.originHeight = origH;
            root.activeSourcePill = sourceItem;

            root.currentX = origX;
            root.currentY = origY;
            root.currentWidth = origW;
            root.currentHeight = origH;
            root.currentRadius = Theme.pillRadius;
            root.currentColor = Theme.glassBackground;
            root.contentOpacity = 0.0;
            root.activeDomain = domain;
            root.isOpen = true;

            // Trigger morph animation to target geometry
            morphTimer.restart();
            root.targetXHolder = targX;
            root.targetYHolder = targY;
            root.targetWHolder = targetW;
            root.targetHHolder = targetH;
        } else {
            // Switching between pills: Fluid glide to new target
            root.activeSourcePill = sourceItem;
            root.originX = origX;
            root.originY = origY;
            root.originWidth = origW;
            root.originHeight = origH;
            root.activeDomain = domain;

            // Cross-fade content during glide
            root.contentOpacity = 0.0;
            root.currentX = targX;
            root.currentY = targY;
            root.currentWidth = targetW;
            root.currentHeight = targetH;
            root.currentRadius = 18;
            root.currentColor = Theme.surfaceContainer;
            contentFadeTimer.restart();
        }

        morphCard.forceActiveFocus();
        morphOpened(domain);
    }

    // Holders for deferred target activation
    property real targetXHolder: 0
    property real targetYHolder: 0
    property real targetWHolder: 0
    property real targetHHolder: 0

    Timer {
        id: morphTimer
        interval: 16
        repeat: false
        onTriggered: {
            root.animEnabled = true;
            root.currentX = root.targetXHolder;
            root.currentY = root.targetYHolder;
            root.currentWidth = root.targetWHolder;
            root.currentHeight = root.targetHHolder;
            root.currentRadius = 18;
            root.currentColor = Theme.surfaceContainer;
            contentFadeTimer.restart();
        }
    }

    // Delay content appearance until container reaches ~50% expansion
    Timer {
        id: contentFadeTimer
        interval: Math.round(Theme.animSpatial * 0.5)
        repeat: false
        onTriggered: {
            root.contentOpacity = 1.0;
        }
    }

    // ── Public Trigger: Close Morph ───────────────────────────
    function close() {
        if (!root.isOpen) return;

        // Immediately hide content so only clean container contracts
        contentFadeTimer.stop();
        root.contentOpacity = 0.0;

        // Animate back to origin pill bounds
        root.animEnabled = true;
        root.currentX = root.originX;
        root.currentY = root.originY;
        root.currentWidth = root.originWidth;
        root.currentHeight = root.originHeight;
        root.currentRadius = Theme.pillRadius;
        root.currentColor = Theme.glassBackground;

        closeFinishTimer.restart();
    }

    Timer {
        id: closeFinishTimer
        interval: Theme.animSpatial + 20
        repeat: false
        onTriggered: {
            root.isOpen = false;
            root.activeDomain = "";
            root.activeSourcePill = null;
            root.animEnabled = false;
            morphClosed();
        }
    }

    // ── Backdrop for Outside Clicks ───────────────────────────
    MouseArea {
        anchors.fill: parent
        enabled: root.isOpen
        onClicked: root.close()
    }

    // ── Morphing Surface Card ─────────────────────────────────
    Rectangle {
        id: morphCard
        visible: root.isOpen
        x: root.currentX
        y: root.currentY
        width: root.currentWidth
        height: root.currentHeight
        radius: root.currentRadius
        color: root.currentColor
        border.color: root.isOpen ? Theme.primary : Theme.glassBorderColor
        border.width: Theme.glassBorderWidth
        clip: true

        focus: root.isOpen
        Keys.onEscapePressed: root.close()

        // Smooth animations on geometry changes
        Behavior on x {
            enabled: root.animEnabled
            NumberAnimation { duration: Theme.animSpatial; easing.type: Easing.OutCubic }
        }
        Behavior on y {
            enabled: root.animEnabled
            NumberAnimation { duration: Theme.animSpatial; easing.type: Easing.OutCubic }
        }
        Behavior on width {
            enabled: root.animEnabled
            NumberAnimation { duration: Theme.animSpatial; easing.type: Easing.OutCubic }
        }
        Behavior on height {
            enabled: root.animEnabled
            NumberAnimation { duration: Theme.animSpatial; easing.type: Easing.OutCubic }
        }
        Behavior on radius {
            enabled: root.animEnabled
            NumberAnimation { duration: Theme.animNormal }
        }
        Behavior on color {
            enabled: root.animEnabled
            ColorAnimation { duration: Theme.animNormal }
        }

        // Absorbs clicks inside the card so they don't hit the backdrop
        MouseArea {
            anchors.fill: parent
        }

        // ── Content Switcher with Cross-Fade ──────────────────
        Item {
            anchors.fill: parent
            opacity: root.contentOpacity

            Behavior on opacity {
                NumberAnimation { duration: Theme.animFast }
            }

            // 1. Audio Content
            Item {
                anchors.fill: parent
                visible: root.activeDomain === "audio"

                AudioPopup {
                    anchors.fill: parent
                    isOpen: true
                    onCloseRequested: root.close()
                }
            }

            // 2. Connectivity Content
            Item {
                anchors.fill: parent
                visible: root.activeDomain === "connectivity"

                ConnectivityPopup {
                    anchors.fill: parent
                    isOpen: true
                    onCloseRequested: root.close()
                }
            }

            // 3. Battery Content
            Item {
                anchors.fill: parent
                visible: root.activeDomain === "battery"

                BatteryPopup {
                    anchors.fill: parent
                    isOpen: true
                    onCloseRequested: root.close()
                }
            }
        }
    }
}
