pragma Singleton
import QtQuick

QtObject {
    id: metrics

    // Kinetic timing constants (ms) delegando en Theme.qml
    readonly property int openDuration: Theme.animDurationSlow
    readonly property int closeDuration: Theme.animDurationNormal
    readonly property int hoverOpenDelay: Theme.animDurationFast
    readonly property int hoverCloseDelay: 250
    readonly property int fadeOpenDuration: 125
    readonly property int fadeCloseDuration: 100

    // Spatial & layout dimensions
    readonly property int barHeight: Theme.pillHeight
    readonly property int barRadius: Theme.radiusMd
    readonly property int frameThickness: 3
    readonly property int frameRadius: Theme.radiusMd

    // Expandable panel dimensions (audio panel)
    readonly property int panelWidth: 320
    readonly property int panelHeight: 180

    // UI elements geometry
    readonly property int iconSize: 16
    readonly property int spacing: Theme.spacingSm
    readonly property int padding: Theme.paddingSm
}
