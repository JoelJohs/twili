import QtQuick
import QtQuick.Layouts
import "popups"
import ".."

// ============================================================
// Twili Shell - MorphOverlay (Dynamic Island Architecture for Right Modules)
// - Homologated with DynamicIsland.qml: a single elastic capsule.
// - In-place morphing: starts at origin pill (origX, origY, origW, origH)
//   and expands downwards (height: targetH) and sideways (width: targetW)
//   anchored at top line (topMargin: 6 / origY).
// - Content transition:
//   - 0-40%: Immediate fade-out of resting pill glyphs.
//   - 40-100%: Smooth fade-in of panel controls.
// - Collapse: Click outside, re-click top header, or Escape.
// - Zero shifts: origin pill retains layout footprint in RowLayout.
// ============================================================

Item {
    id: root

    property alias backdropAreaItem: backdropArea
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
    property color currentColor: Theme.isDark ? "#171821" : "#f1f3f7"
    property real contentOpacity: 0.0
    property real restingOpacity: 1.0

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
            // Centered under the connectivity pill
            targX = origX + (origW / 2) - (targetW / 2);
        } else if (domain === "battery") {
            // Right-aligned with the battery pill's right edge
            targX = origX + origW - targetW;
        } else if (domain === "workspace") {
            // Left-aligned with the workspace pill
            targX = origX;
        } else {
            // Audio: centered under audio pill
            targX = origX + (origW / 2) - (targetW / 2);
        }

        // Clamp within screen boundaries with 12px margin
        var screenW = (root.width > 0) ? root.width : 1920;
        targX = Math.max(12, Math.min(screenW - targetW - 12, targX));

        // Exact top alignment with the bar pill line (NO offset!)
        var targY = origY;
        console.log(">>> MORPH OPEN: domain=" + domain + " origX=" + origX + " origY=" + origY + " origW=" + origW + " origH=" + origH + " targX=" + targX + " targY=" + targY);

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
            root.currentColor = Theme.isDark ? "#171821" : "#f1f3f7";
            root.restingOpacity = 1.0;
            root.contentOpacity = 0.0;
            root.activeDomain = domain;
            root.isOpen = true;

            // Trigger morph animation to target geometry
            root.targetXHolder = targX;
            root.targetYHolder = targY;
            root.targetWHolder = targetW;
            root.targetHHolder = targetH;
            morphTimer.restart();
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
            root.restingOpacity = 0.0;
            root.currentX = targX;
            root.currentY = targY;
            root.currentWidth = targetW;
            root.currentHeight = targetH;
            root.currentRadius = 18;
            root.currentColor = Theme.isDark ? "#171821" : "#f1f3f7";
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
            root.restingOpacity = 0.0;
            contentFadeTimer.restart();
        }
    }

    // Delay content appearance until container reaches ~40% expansion
    Timer {
        id: contentFadeTimer
        interval: Math.round(Theme.animDurationSpatial * 0.40)
        repeat: false
        onTriggered: {
            root.contentOpacity = 1.0;
        }
    }

    // ── Public Trigger: Close Morph ───────────────────────────
    function close() {
        if (!root.isOpen) return;

        // Immediately hide expanded content so only clean capsule contracts
        contentFadeTimer.stop();
        root.contentOpacity = 0.0;
        root.restingOpacity = 1.0;

        // Animate back to origin pill bounds
        root.animEnabled = true;
        root.currentX = root.originX;
        root.currentY = root.originY;
        root.currentWidth = root.originWidth;
        root.currentHeight = root.originHeight;
        root.currentRadius = Theme.pillRadius;
        root.currentColor = Theme.islandSurface;

        closeFinishTimer.restart();
    }

    Timer {
        id: closeFinishTimer
        interval: Theme.animDurationSpatial + 20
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
        id: backdropArea
        anchors.fill: parent
        enabled: root.isOpen
        onClicked: root.close()
    }

    // ── Morphing Dynamic Island Card (Unified In-Place Transform) ──
    Rectangle {
        id: morphCard
        visible: root.isOpen
        x: root.currentX
        y: root.currentY
        width: root.currentWidth
        height: root.currentHeight
        radius: root.currentRadius
        color: root.currentColor
        border.color: Theme.islandSurfaceBorder
        border.width: 1
        clip: true

        focus: root.isOpen
        Keys.onEscapePressed: root.close()

        // Kinematic transitions: Easing.OutCubic ensures silky, natural in-place growth without jarring overshoot
        Behavior on x {
            enabled: root.animEnabled
            NumberAnimation {
                duration: Theme.animDurationSpatial
                easing.type: Easing.OutCubic
            }
        }
        Behavior on y {
            enabled: root.animEnabled
            NumberAnimation {
                duration: Theme.animDurationSpatial
                easing.type: Easing.OutCubic
            }
        }
        Behavior on width {
            enabled: root.animEnabled
            NumberAnimation {
                duration: Theme.animDurationSpatial
                easing.type: Easing.OutCubic
            }
        }
        Behavior on height {
            enabled: root.animEnabled
            NumberAnimation {
                duration: Theme.animDurationSpatial
                easing.type: Easing.OutCubic
            }
        }
        Behavior on radius {
            enabled: root.animEnabled
            NumberAnimation { duration: Theme.animDurationNormal }
        }
        Behavior on color {
            enabled: root.animEnabled
            ColorAnimation { duration: Theme.animDurationNormal }
        }

        // Absorbs inner clicks so they don't propagate to the backdrop
        MouseArea {
            anchors.fill: parent
            z: -1
        }

        // ── 0-40% Morphing State: Resting Representation ────
        Item {
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            height: 32
            width: parent.width
            opacity: root.restingOpacity

            Behavior on opacity {
                NumberAnimation { duration: Math.round(Theme.animDurationSpatial * 0.35) }
            }

            // Audio compact representation
            RowLayout {
                anchors.centerIn: parent
                visible: root.activeDomain === "audio"
                spacing: 5

                Text {
                    font.family: Theme.iconFont
                    font.pixelSize: 13
                    color: Theme.accent
                    text: "󰕾"
                }
                Text {
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.textPrimary
                    text: Math.round(AudioService.volume * 100) + "%"
                }
            }

            // Connectivity compact representation
            RowLayout {
                anchors.centerIn: parent
                visible: root.activeDomain === "connectivity"
                spacing: 6

                Text {
                    font.family: Theme.iconFont
                    font.pixelSize: 13
                    color: Theme.accent
                    text: "󰤨"
                }
                Text {
                    font.family: Theme.iconFont
                    font.pixelSize: 13
                    color: Theme.accent
                    text: "󰂯"
                }
            }

            // Battery compact representation
            RowLayout {
                anchors.centerIn: parent
                visible: root.activeDomain === "battery"
                spacing: 4

                Text {
                    font.family: Theme.iconFont
                    font.pixelSize: 14
                    color: Theme.accent
                    text: BatteryService.getBatteryIcon(BatteryService.batteryPercent, BatteryService.isCharging)
                }
                Text {
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.textPrimary
                    text: BatteryService.batteryPercent + "%"
                }
            }

            // 4. Workspace Pill Resting Representation
            RowLayout {
                anchors.centerIn: parent
                visible: root.activeDomain === "workspace"
                spacing: 6

                Text {
                    font.family: Theme.iconFont
                    font.pixelSize: 13
                    color: Theme.accent
                    text: "󰕮"
                }

                Text {
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.accent
                    text: "Workspace"
                }
            }
        }

        // ── 40-100% Morphing State: Interactive Expanded Panel ──
        Item {
            anchors.fill: parent
            opacity: root.contentOpacity

            Behavior on opacity {
                NumberAnimation { duration: Math.round(Theme.animDurationSpatial * 0.45) }
            }

            // 1. Audio Content
            Item {
                anchors.fill: parent
                visible: root.activeDomain === "audio"

                AudioPopup {
                    anchors.fill: parent
                    isOpen: root.isOpen && root.activeDomain === "audio"
                    onCloseRequested: root.close()
                }
            }

            // 2. Connectivity Content
            Item {
                anchors.fill: parent
                visible: root.activeDomain === "connectivity"

                ConnectivityPopup {
                    anchors.fill: parent
                    isOpen: root.isOpen && root.activeDomain === "connectivity"
                    onCloseRequested: root.close()
                }
            }

            // 3. Battery Content
            Item {
                anchors.fill: parent
                visible: root.activeDomain === "battery"

                BatteryPopup {
                    anchors.fill: parent
                    isOpen: root.isOpen && root.activeDomain === "battery"
                    onCloseRequested: root.close()
                }
            }

            // 4. Workspace Content
            Item {
                anchors.fill: parent
                visible: root.activeDomain === "workspace"

                WorkspacePopup {
                    anchors.fill: parent
                    isOpen: root.isOpen && root.activeDomain === "workspace"
                    onCloseRequested: root.close()
                }
            }
        }
    }
}
