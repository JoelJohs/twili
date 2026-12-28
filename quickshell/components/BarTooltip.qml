import QtQuick
import ".."

// ============================================================
// Twili Shell - BarTooltip (3.4)
// Single reusable 500ms hover tooltip for icon-only bar controls
// and hidden actions (right-click / wheel). Never steals clicks
// and stays clamped inside its parent bounds.
// ============================================================
Rectangle {
    id: root
    objectName: "bar_tooltip"

    property Item anchorItem: null
    property string label: ""
    property string shortcut: ""
    property bool _shown: false

    readonly property bool hasShortcut: root.shortcut.trim() !== ""
    readonly property string fullText: hasShortcut ? (label + " · " + shortcut) : label

    enabled: false
    visible: opacity > 0.01
    opacity: (_shown && label !== "") ? 1.0 : 0.0
    radius: Theme.radiusM
    height: 26
    width: Math.min(parent ? Math.max(120, parent.width - 20) : 420, tipRow.implicitWidth + 18)

    color: Qt.rgba(Theme.surfaceContainer.r, Theme.surfaceContainer.g, Theme.surfaceContainer.b, 0.96)
    border.width: 1
    border.color: Theme.islandSurfaceBorder

    x: {
        if (!parent || !anchorItem) return 10;
        var pt = anchorItem.mapToItem(parent, anchorItem.width / 2, anchorItem.height);
        var rawX = Math.round(pt.x - width / 2);
        return Math.max(10, Math.min(parent.width - width - 10, rawX));
    }

    y: {
        if (!parent) return Theme.notchHeight + 6;
        return Math.max(6, Math.min(parent.height - height - 10, Theme.notchHeight + 6));
    }

    Behavior on opacity {
        NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
    }

    Timer {
        id: delayTimer
        interval: 500
        repeat: false
        onTriggered: {
            if (root.anchorItem && root.label !== "") {
                root._shown = true;
            }
        }
    }

    function show(target: Item, text: string, shortcutText: string): void {
        if (!target || !text || text.trim() === "") {
            root.hide();
            return;
        }
        delayTimer.stop();
        root._shown = false;
        root.anchorItem = target;
        root.label = text.trim();
        root.shortcut = (shortcutText || "").trim();
        delayTimer.restart();
    }

    function hide(): void {
        delayTimer.stop();
        root._shown = false;
    }

    Row {
        id: tipRow
        anchors.centerIn: parent
        spacing: 6

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.label
            font.family: Theme.fontDisplay
            font.pixelSize: Theme.fsCaption
            font.weight: Font.Medium
            color: Theme.textPrimary
        }

        Text {
            visible: root.hasShortcut
            anchors.verticalCenter: parent.verticalCenter
            text: "·"
            font.family: Theme.fontDisplay
            font.pixelSize: Theme.fsCaption
            color: Theme.textMuted
        }

        Text {
            visible: root.hasShortcut
            anchors.verticalCenter: parent.verticalCenter
            text: root.shortcut
            font.family: Theme.fontMono
            font.pixelSize: Theme.fsCaption
            font.weight: Font.DemiBold
            color: Theme.accent
        }
    }
}
