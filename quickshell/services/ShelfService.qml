pragma Singleton
import QtQuick
import Quickshell

// Temporary file shelf: holds file URLs until they are removed or the shell restarts.
Singleton {
    id: root

    property var urls: []
    property bool dragging: false // an item is being dragged out, the bar lets the pointer through

    function add(list): void {
        var next = root.urls.slice();
        for (var i = 0; i < list.length; i++) {
            var u = String(list[i]);
            if (u.startsWith("file://") && next.indexOf(u) === -1) next.push(u);
        }
        root.urls = next;
    }

    function remove(url: string): void {
        root.urls = root.urls.filter(u => u !== url);
    }
}
