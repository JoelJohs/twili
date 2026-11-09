pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import "."

// ============================================================
// Twili Shell - ShellState Singleton
// Global reactive states for Connectivity, VPN, Bluetooth & Hardware
// ============================================================

QtObject {
    id: root

    property bool focusMode: false
    property bool dnd: false
    property bool screenRecord: false
    property bool hotspot: false
    property bool airplane: false

    // WiFi & Network state
    property bool wifiOn: true

    // VPN state (written by VPNTab, read by bar indicators)
    property bool vpnActive: false
    property bool vpnConnecting: false
    property string vpnName: ""

    // Bluetooth state
    property bool btPowered: true
    property bool btConnected: false

    // Hardware battery detection
    property bool hasBattery: (UPower.displayDevice !== null && UPower.displayDevice !== undefined && UPower.displayDevice.isLaptopBattery)
}
