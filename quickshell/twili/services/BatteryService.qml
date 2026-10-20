pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.UPower

QtObject {
    id: bat

    readonly property var dev: UPower.displayDevice
    readonly property bool hasBattery: dev !== null && dev.isPresent && dev.isLaptopBattery
    readonly property int percentage: (dev && hasBattery) ? Math.round(dev.percentage * 100) : 0
    readonly property bool isCharging: (dev && hasBattery) ? (dev.state === 1 || dev.state === 4 || !UPower.onBattery) : false
}
