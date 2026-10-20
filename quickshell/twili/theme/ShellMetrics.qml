pragma Singleton
import QtQuick

QtObject {
    id: metrics

    // Kinetic timing constants (ms) per spec FR-004 & T002
    readonly property int openDuration: 250
    readonly property int closeDuration: 200
    readonly property int hoverOpenDelay: 150
    readonly property int hoverCloseDelay: 250
    readonly property int fadeOpenDuration: 125
    readonly property int fadeCloseDuration: 100

    // Spatial & layout dimensions
    readonly property int barHeight: 34
    readonly property int barRadius: 8
    readonly property int frameThickness: 3
    readonly property int frameRadius: 8

    // Expandable panel dimensions (audio panel)
    readonly property int panelWidth: 320
    readonly property int panelHeight: 180

    // UI elements geometry
    readonly property int iconSize: 16
    readonly property int spacing: 8
    readonly property int padding: 8
}
