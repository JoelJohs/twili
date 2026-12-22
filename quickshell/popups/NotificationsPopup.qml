import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Notifications
import "../components"
import ".."

// ============================================================
// Twili Shell - NotificationsPopup (Cajón Lateral Unificado)
// Drawer lateral con selector de pestañas:
// 1. Notificaciones: alertas del sistema, urgencias, acciones, descarte.
// 2. Portapapeles: historial de copiado de cliphist con buscador,
//    previsualización de texto e imágenes, y limpieza rápida.
// ============================================================

PanelWindow {
    id: root

    readonly property int fw: Theme.cornerRadius
    readonly property int fh: Theme.cornerRadius + 8
    readonly property int popupWidth: 380
    readonly property int popupHeight: 580

    property bool isOpen: Popups.notificationsOpen
    property bool windowVisible: false
    property var quickControlRef: null

    function cleanNotificationAppName(rawName) {
        if (!rawName || rawName === "" || rawName === "notify-send" || rawName === "Brain_Shell" || rawName.toLowerCase() === "sistema") {
            return "Twili Notify";
        }
        return rawName;
    }

    WlrLayershell.namespace: "twili:notifications"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore

    Shortcut {
        enabled: root.isOpen
        sequence: "Escape"
        onActivated: root.close()
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: root.isOpen || root.windowVisible

    mask: Region {
        item: root.isOpen ? backdropArea : null
    }

    function toggle() {
        if (root.isOpen) root.close();
        else root.open();
    }

    function open() {
        if (root.quickControlRef) root.quickControlRef.isOpen = false;
        closeTimer.stop();
        Popups.notificationsOpen = true;
        root.windowVisible = true;
        root.isOpen = true;
    }

    function close() {
        root.isOpen = false;
        Popups.notificationsOpen = false;
        closeTimer.restart();
    }

    Connections {
        target: Popups
        function onNotificationsOpenChanged() {
            if (Popups.notificationsOpen) {
                if (!root.isOpen) root.open();
            } else if (!Popups.notificationsOpen && root.isOpen) {
                root.close();
            }
        }
    }

    Timer {
        id: closeTimer
        interval: 220
        repeat: false
        onTriggered: {
            root.windowVisible = false;
        }
    }

    // ── Fullscreen Backdrop (Click outside to close) ─────────
    MouseArea {
        id: backdropArea
        anchors.fill: parent
        onClicked: root.close()
    }

    // ── IPC Handlers ──────────────────────────────────────────
    IpcHandler {
        target: "notifications"

        function toggle(): void {
            root.toggle();
        }

        function show(): void {
            root.open();
        }

        function hide(): void {
            root.close();
        }

        function clearAll(): void {
            NotificationService.dismissAll();
        }
    }

    // ── Top-Right Notch Drawer (Brain_Shell Image 5 Melting into Frame) ──
    Item {
        id: sizer
        anchors.top: parent.top
        anchors.topMargin: Theme.notchHeight
        anchors.right: parent.right
        anchors.rightMargin: root.isOpen ? 0 : -width
        clip: true

        width: root.popupWidth + root.fw
        height: root.popupHeight

        Behavior on anchors.rightMargin { NumberAnimation { duration: Theme.animDuration; easing.type: Easing.OutCubic } }

        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        Keys.onEscapePressed: root.close()

        PopupShape {
            id: bg
            anchors.fill: parent
            attachedEdge: "right"
            color: Theme.islandSurface
            borderColor: Theme.islandSurfaceBorder
            borderWidth: Theme.borderStroke
            radius: Theme.cornerRadius
            flareWidth: root.fw
            flareHeight: root.fh
        }

        Item {
            id: contentArea
            anchors {
                fill: parent
                topMargin: root.fh + 8
                bottomMargin: root.fh + 8
                leftMargin: 16
                rightMargin: root.fw + 6
            }

            // ── Header (Notificaciones + Clear Button) ────────
            Item {
                id: header
                width: parent.width
                height: 42
                anchors.top: parent.top

                Row {
                    anchors {
                        left: parent.left
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: 8

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󰂚"
                        font.family: Theme.iconFont
                        font.pixelSize: 15
                        color: Theme.accent
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Notificaciones"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: NotificationService.count > 0
                        width: Math.max(16, countTxt.implicitWidth + 6)
                        height: 16
                        radius: 8
                        color: Theme.accent

                        Text {
                            id: countTxt
                            anchors.centerIn: parent
                            text: NotificationService.count.toString()
                            font.pixelSize: 9
                            font.bold: true
                            color: "#151412"
                        }
                    }
                }

                // Botón Limpiar todo
                Rectangle {
                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    visible: NotificationService.count > 0
                    width: clearRow.implicitWidth + 14
                    height: 24
                    radius: 6
                    color: clearHov.hovered ? Qt.rgba(248/255, 113/255, 113/255, 0.20) : Qt.rgba(1, 1, 1, 0.05)
                    border.color: clearHov.hovered ? "#f87171" : Qt.rgba(1, 1, 1, 0.10)
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: 120 } }

                    Row {
                        id: clearRow
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "󰆴"
                            font.family: Theme.iconFont
                            font.pixelSize: 11
                            color: clearHov.hovered ? "#f87171" : Theme.textSecondary
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Limpiar todo"
                            font.pixelSize: 10
                            font.bold: true
                            color: clearHov.hovered ? "#f87171" : Theme.textSecondary
                        }
                    }

                    HoverHandler { id: clearHov; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: NotificationService.dismissAll()
                    }
                }

                // Divider line under header
                Rectangle {
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                    }
                    height: 1
                    color: Qt.rgba(1, 1, 1, 0.07)
                }
            }

            // ══════════════════════════════════════════════════════════
            // VISTA DE NOTIFICACIONES
            // ══════════════════════════════════════════════════════════
            Item {
                id: notificationsView
                anchors {
                    top: header.bottom
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                    topMargin: 8
                }

                // Estado Vacío Notificaciones
                Column {
                    anchors.centerIn: parent
                    spacing: 10
                    visible: NotificationService.count === 0

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "󰂛"
                        font.family: Theme.iconFont
                        font.pixelSize: 42
                        color: Qt.rgba(1, 1, 1, 0.22)
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Sin notificaciones pendientes"
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Todas las alertas fueron atendidas"
                        font.pixelSize: 11
                        color: Theme.textSecondary
                    }
                }

                // Lista de Notificaciones
                ListView {
                    id: notifListView
                    anchors.fill: parent
                    visible: NotificationService.count > 0
                    clip: true
                    spacing: 8
                    model: NotificationService.list

                    delegate: Rectangle {
                        id: notifCard
                        required property var modelData
                        required property int index

                        readonly property color urgencyColor: {
                            if (!modelData || modelData.urgency === undefined) return Theme.accent;
                            switch (modelData.urgency) {
                                case NotificationUrgency.Critical: return "#f87171";
                                case NotificationUrgency.Low: return Qt.rgba(1, 1, 1, 0.25);
                                default: return Theme.accent;
                            }
                        }

                        width: notifListView.width
                        implicitHeight: cardLayout.implicitHeight + 20
                        radius: 12
                        color: Qt.rgba(1, 1, 1, 0.04)
                        border.color: cardHov.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.07)
                        border.width: 1

                        Behavior on border.color { ColorAnimation { duration: 120 } }

                        // Urgency indicator strip
                        Rectangle {
                            anchors {
                                left: parent.left
                                top: parent.top
                                bottom: parent.bottom
                                topMargin: 10
                                bottomMargin: 10
                            }
                            width: 3
                            radius: 2
                            color: notifCard.urgencyColor
                        }

                        ColumnLayout {
                            id: cardLayout
                            anchors {
                                left: parent.left
                                right: parent.right
                                top: parent.top
                                leftMargin: 14
                                rightMargin: 12
                                topMargin: 10
                            }
                            spacing: 4

                            // Row: App Icon + App Name + Time
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Item {
                                    width: 16
                                    height: 16
                                    Layout.alignment: Qt.AlignVCenter

                                    Image {
                                        id: notifIcon
                                        anchors.fill: parent
                                        source: {
                                            var ic = notifCard.modelData?.appIcon ?? "";
                                            if (ic === "") return "";
                                            if (ic.startsWith("/")) return "file://" + ic;
                                            return Quickshell.iconPath(ic, true);
                                        }
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                        visible: source !== "" && status === Image.Ready
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: width / 2
                                        color: Qt.rgba(1, 1, 1, 0.10)
                                        visible: !notifIcon.visible

                                        Text {
                                            anchors.centerIn: parent
                                            text: root.cleanNotificationAppName(notifCard.modelData?.appName).charAt(0).toUpperCase()
                                            color: Theme.textPrimary
                                            font.pixelSize: 9
                                            font.bold: true
                                        }
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: root.cleanNotificationAppName(notifCard.modelData?.appName)
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.textSecondary
                                    elide: Text.ElideRight
                                }
                            }

                            // Summary
                            Text {
                                Layout.fillWidth: true
                                text: notifCard.modelData?.summary ?? ""
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.textPrimary
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                                visible: text !== ""
                            }

                            // Body
                            Text {
                                Layout.fillWidth: true
                                text: notifCard.modelData?.body ?? ""
                                font.pixelSize: 12
                                color: Theme.textSecondary
                                wrapMode: Text.WordWrap
                                maximumLineCount: 3
                                elide: Text.ElideRight
                                textFormat: Text.StyledText
                                visible: text !== ""
                            }
                        }

                        // Dismiss button
                        Rectangle {
                            anchors {
                                right: parent.right
                                top: parent.top
                                margins: 8
                            }
                            width: 22
                            height: 22
                            radius: 11
                            color: dismHov.hovered ? Qt.rgba(248/255, 113/255, 113/255, 0.20) : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                font.pixelSize: 10
                                color: dismHov.hovered ? "#f87171" : Theme.textMuted
                            }

                            HoverHandler { id: dismHov; cursorShape: Qt.PointingHandCursor }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    if (notifCard.modelData && typeof notifCard.modelData.dismiss === "function") {
                                        notifCard.modelData.dismiss();
                                    }
                                }
                            }
                        }

                        HoverHandler { id: cardHov }
                    }
                }
            }
        }
    }
}
