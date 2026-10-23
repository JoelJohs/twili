import QtQuick
import QtQuick.Layouts
import "../theme"
import "../services"

RowLayout {
    id: root
    spacing: 12

    property string activationMode: "click" // "click" or "hover"
    signal volumeTriggered()
    signal hoverOpenRequested()
    signal hoverCloseRequested()

    Timer {
        id: hoverOpenTimer
        interval: ShellMetrics.hoverOpenDelay // 150 ms
        repeat: false
        onTriggered: {
            if (root.activationMode === "hover" && volMouse.containsMouse) {
                root.hoverOpenRequested();
            }
        }
    }

    Timer {
        id: hoverCloseTimer
        interval: ShellMetrics.hoverCloseDelay // 250 ms
        repeat: false
        onTriggered: {
            if (root.activationMode === "hover" && !volMouse.containsMouse) {
                root.hoverCloseRequested();
            }
        }
    }

    // ── 1. WiFi Indicator (auto-hidden if no WiFi hardware) ───────────
    RowLayout {
        id: wifiIndicator
        visible: NetworkService.hasWifi
        spacing: 4

        Text {
            text: {
                if (!NetworkService.connected) return "󰤭";
                if (NetworkService.signal > 75) return "󰤨";
                if (NetworkService.signal > 50) return "󰤥";
                if (NetworkService.signal > 25) return "󰤢";
                return "󰤟";
            }
            color: NetworkService.connected ? Theme.on_surface : Theme.outline
            font.family: Theme.iconFontFamily
            font.pixelSize: 14
        }

        Text {
            visible: NetworkService.connected
            text: NetworkService.ssid.length > 0 ? NetworkService.ssid : "WiFi"
            color: Theme.on_surface_variant
            font.pixelSize: 11
            elide: Text.ElideRight
            Layout.maximumWidth: 100
        }
    }

    // ── 2. Battery Indicator (auto-hidden if no battery) ──────────────
    RowLayout {
        id: batteryIndicator
        visible: BatteryService.hasBattery
        spacing: 4

        Text {
            text: {
                if (BatteryService.isCharging) return "󰂄";
                let pct = BatteryService.percentage;
                if (pct > 90) return "󰁹";
                if (pct > 70) return "󰂁";
                if (pct > 50) return "󰁿";
                if (pct > 30) return "󰁽";
                if (pct > 10) return "󰁻";
                return "󰂎";
            }
            color: {
                if (BatteryService.isCharging) return Theme.primary;
                if (BatteryService.percentage <= 15) return Theme.error;
                return Theme.on_surface;
            }
            font.family: Theme.iconFontFamily
            font.pixelSize: 14
        }

        Text {
            text: BatteryService.percentage + "%"
            color: BatteryService.percentage <= 15 ? Theme.error : Theme.on_surface_variant
            font.pixelSize: 11
        }
    }

    // ── 3. Volume Interactive Trigger ─────────────────────────────────
    Rectangle {
        id: volumeTrigger
        implicitWidth: volLayout.implicitWidth + 12
        implicitHeight: 24
        radius: 6
        color: volMouse.containsMouse ? Theme.surface_container_high : "transparent"

        RowLayout {
            id: volLayout
            anchors.centerIn: parent
            spacing: 4

            Text {
                text: {
                    if (AudioService.muted || AudioService.volume === 0) return "󰝟";
                    if (AudioService.volume > 0.6) return "󰕾";
                    if (AudioService.volume > 0.3) return "󰖀";
                    return "󰕿";
                }
                color: AudioService.muted ? Theme.outline : Theme.primary
                font.family: Theme.iconFontFamily
                font.pixelSize: 14
            }

            Text {
                text: AudioService.muted ? "Mute" : Math.round(AudioService.volume * 100) + "%"
                color: AudioService.muted ? Theme.outline : Theme.on_surface
                font.pixelSize: 11
                font.bold: true
            }
        }

        MouseArea {
            id: volMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor

            onClicked: root.volumeTriggered()

            onEntered: {
                if (root.activationMode === "hover") {
                    hoverCloseTimer.stop();
                    hoverOpenTimer.restart();
                }
            }

            onExited: {
                if (root.activationMode === "hover") {
                    hoverOpenTimer.stop();
                    hoverCloseTimer.restart();
                }
            }
        }
    }
}
