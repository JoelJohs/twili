pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import "."

// ============================================================
// Twili Shell - NotificationService Singleton
// Central FreeDesktop NotificationServer providing tracked alerts,
// app actions, persistence, and mass dismiss to all shell popups.
// ============================================================

NotificationServer {
    id: root

    actionsSupported: true
    bodyHyperlinksSupported: true
    bodyImagesSupported: true
    bodyMarkupSupported: true
    imageSupported: true
    persistenceSupported: true
    keepOnReload: true

    signal notificationAdded(var notification)
    signal cleared()

    property var list: []
    property var _timestamps: ({})
    readonly property int count: list.length

    function cleanAppName(rawName) {
        if (!rawName || rawName === "" || rawName === "notify-send" || rawName === "Brain_Shell"
            || rawName.toLowerCase() === "sistema" || rawName.toLowerCase() === "twili") {
            return "Twili Notify";
        }
        return rawName;
    }

    function timeFor(notif) {
        if (!notif) return "";
        var key = notif.id !== undefined ? String(notif.id) : "";
        return (key && root._timestamps[key]) ? root._timestamps[key] : "";
    }

    function isCritical(notif) {
        if (!notif || notif.urgency === undefined) return false;
        return notif.urgency === NotificationUrgency.Critical
            || notif.urgency === 2
            || String(notif.urgency).toLowerCase() === "critical";
    }

    // Returns ms until banner auto-dismiss; 0 means persistent (critical or expireTimeout === 0).
    function bannerTimeoutMs(notif) {
        if (!notif) return 5000;
        if (root.isCritical(notif)) return 0;
        var t = notif.expireTimeout;
        if (t === 0) return 0;
        if (t !== undefined && t !== null && !isNaN(t) && t > 0) {
            var ms = t > 100 ? Math.round(t) : Math.round(t * 1000);
            return Math.max(1000, Math.min(60000, ms));
        }
        return 5000;
    }

    function visibleActions(notif) {
        if (!notif || !notif.actions) return [];
        var out = [];
        for (var i = 0; i < notif.actions.length; i++) {
            var a = notif.actions[i];
            if (a && a.identifier !== "default" && (a.text || "") !== "") out.push(a);
        }
        return out;
    }

    function invokeDefaultAction(notif) {
        if (!notif || !notif.actions) return false;
        for (var i = 0; i < notif.actions.length; i++) {
            var a = notif.actions[i];
            if (a && a.identifier === "default" && typeof a.invoke === "function") {
                a.invoke();
                return true;
            }
        }
        return false;
    }

    readonly property var groupedList: {
        var map = {};
        var groups = [];
        for (var i = 0; i < root.list.length; i++) {
            var n = root.list[i];
            if (!n) continue;
            var name = root.cleanAppName(n.appName);
            if (!map[name]) {
                map[name] = {
                    appName: name,
                    appIcon: n.appIcon || "",
                    items: [n]
                };
                groups.push(map[name]);
            } else {
                map[name].items.push(n);
            }
        }
        return groups;
    }

    property bool _ready: false

    property Timer _startupTimer: Timer {
        interval: 400
        running: true
        repeat: false
        onTriggered: root._ready = true
    }

    onNotification: function(notif) {
        notif.tracked = true;

        // Prevent duplicate entries in list
        for (var i = 0; i < root.list.length; i++) {
            if (root.list[i] === notif) return;
        }

        var key = notif.id !== undefined ? String(notif.id) : ("n_" + Date.now());
        var ts = Object.assign({}, root._timestamps);
        ts[key] = Qt.formatTime(new Date(), "HH:mm");
        root._timestamps = ts;

        root.list = [notif].concat(root.list);

        if (root._ready) {
            notificationAdded(notif);
        }

        notif.onClosed.connect(function() {
            var updated = [];
            for (var j = 0; j < root.list.length; j++) {
                if (root.list[j] !== notif) {
                    updated.push(root.list[j]);
                }
            }
            root.list = updated;
            if (root._timestamps[key]) {
                var nextTs = Object.assign({}, root._timestamps);
                delete nextTs[key];
                root._timestamps = nextTs;
            }
        });
    }

    function dismiss(notif) {
        if (notif && typeof notif.dismiss === "function") {
            notif.dismiss();
        }
    }

    function dismissAll() {
        if (root.list && root.list.length > 0) {
            var current = root.list.slice();
            for (var i = 0; i < current.length; i++) {
                if (current[i] && typeof current[i].dismiss === "function") {
                    current[i].dismiss();
                }
            }
            root.list = [];
            root._timestamps = ({});
        }
        root.cleared();
    }
}
