pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: net

    property bool hasWifi: false
    property bool connected: false
    property string ssid: ""
    property int signal: 0

    // Passive monitor process running nmcli monitor
    // Only emits events when connection status changes (zero periodic polling)
    property var _monitor: Process {
        command: ["nmcli", "monitor"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                net.refreshStatus();
            }
        }
    }

    // Process to query current WiFi state upon event
    property var _query: Process {
        command: ["nmcli", "-t", "-f", "DEVICE,TYPE,STATE,CONNECTION", "dev"]
        stdout: SplitParser {
            onRead: line => {
                let parts = line.split(":");
                if (parts.length >= 3 && parts[1] === "wifi") {
                    net.hasWifi = true;
                    if (parts[2].startsWith("connected")) {
                        net.connected = true;
                        net.ssid = parts[3] || "WiFi";
                    } else {
                        net.connected = false;
                        net.ssid = "";
                    }
                }
            }
        }
    }

    // Read wireless quality from /proc/net/wireless if available
    property var _procWireless: FileView {
        path: "/proc/net/wireless"
        watchChanges: false
    }

    function refreshStatus() {
        _query.running = false;
        _query.running = true;
        try {
            let content = _procWireless.text();
            if (content) {
                let lines = content.split("\n");
                for (let i = 0; i < lines.length; i++) {
                    let l = lines[i].trim();
                    if (l.indexOf(":") > -1 && l.indexOf("Inter") === -1 && l.indexOf("face") === -1) {
                        let parts = l.split(/\s+/);
                        if (parts.length >= 3) {
                            let qual = parseFloat(parts[2].replace(".", ""));
                            if (!isNaN(qual)) {
                                net.signal = Math.round(Math.min(100, Math.max(0, (qual / 70.0) * 100)));
                            }
                        }
                    }
                }
            }
        } catch (e) {}
    }

    Component.onCompleted: {
        refreshStatus();
    }
}
