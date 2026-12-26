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
    readonly property int count: list.length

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
        }
        root.cleared();
    }
}
