import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io

// ============================================================
// Twili Shell Session Menu (Overlay de Acciones de Sistema)
// Features:
// - Píldora/Bento card anclada al extremo superior derecho.
// - Acciones: Bloquear, Suspender, Cerrar Sesión, Reiniciar, Apagar.
// - Confirmación de seguridad en acciones críticas.
// - Exclusión mutua y dismiss por clic fuera (backdrop).
// - Tokens cinemáticos de Theme.qml y micro-scale táctil.
// ============================================================

PanelWindow {
    id: root

    property var quickSettingsRef: null
    property var dynamicIslandRef: null
    property var launcherRef: null
    property var workspaceOverviewRef: null
    property var settingsRef: null

    readonly property string iconFont: "Symbols Nerd Font"

    WlrLayershell.namespace: "twili:session"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: root.sessionVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: root.sessionVisible

    mask: Region {
        item: root.sessionVisible ? backdropArea : null
    }

    property bool sessionVisible: false
    property string pendingAction: "" // "poweroff", "reboot", "exit"

    function open(): void {
        if (root.quickSettingsRef && root.quickSettingsRef.quickSettingsVisible) {
            root.quickSettingsRef.close();
        }
        if (root.dynamicIslandRef && root.dynamicIslandRef.currentState !== "idle") {
            root.dynamicIslandRef.currentState = "idle";
        }
        if (root.launcherRef && root.launcherRef.launcherVisible) {
            root.launcherRef.close();
        }
        if (root.settingsRef && root.settingsRef.settingsVisible) {
            root.settingsRef.close();
        }
        root.pendingAction = "";
        root.sessionVisible = true;
    }

    function close(): void {
        root.pendingAction = "";
        root.sessionVisible = false;
    }

    function toggle(): void {
        if (root.sessionVisible) {
            root.close();
        } else {
            root.open();
        }
    }

    function executeAction(act): void {
        root.close();
        if (act === "lock") {
            Quickshell.execDetached(["hyprlock"]);
        } else if (act === "suspend") {
            Quickshell.execDetached(["systemctl", "suspend"]);
        } else if (act === "exit") {
            Quickshell.execDetached(["hyprctl", "dispatch", "exit"]);
        } else if (act === "reboot") {
            Quickshell.execDetached(["systemctl", "reboot"]);
        } else if (act === "poweroff") {
            Quickshell.execDetached(["systemctl", "poweroff"]);
        }
    }

    IpcHandler {
        target: "session"
        function toggle(): void { root.toggle(); }
        function show(): void { root.open(); }
        function hide(): void { root.close(); }
    }

    // ── Full-Screen Backdrop Area for Outside Clicks ─────────
    MouseArea {
        id: backdropArea
        anchors.fill: parent
        enabled: root.sessionVisible
        onClicked: root.close()
    }

    // ── Resting Power Pill (Oculto; la sesión se invoca desde el logo de Arch en Bar.qml) ──
    Rectangle {
        id: powerPill
        visible: false
        anchors.top: parent.top
        anchors.topMargin: 6
        anchors.right: parent.right
        anchors.rightMargin: 12
        width: 32
        height: 32
        radius: 16
        color: pillMouseArea.containsMouse ? Theme.itemHover : Theme.islandSurface
        border.color: pillMouseArea.containsMouse ? Theme.error : Theme.islandSurfaceBorder
        border.width: 1

        scale: pillMouseArea.pressed ? 0.94 : (pillMouseArea.containsMouse ? 1.05 : 1.0)
        Behavior on scale {
            NumberAnimation {
                duration: Theme.animDurationFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.curveEffects
            }
        }

        Text {
            anchors.centerIn: parent
            font.family: root.iconFont
            font.pixelSize: 14
            color: pillMouseArea.containsMouse ? Theme.error : Theme.textPrimary
            text: "⏻"
        }

        MouseArea {
            id: pillMouseArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.toggle()
        }
    }

    // ── Session Card (Anclado a la izquierda bajo el logo de Arch) ─────────
    Rectangle {
        id: sessionCard
        anchors.top: parent.top
        anchors.topMargin: 48
        anchors.left: parent.left
        anchors.leftMargin: 12
        width: 310
        height: cardCol.implicitHeight + 28
        radius: 18
        color: Theme.islandSurface
        border.color: Theme.islandSurfaceBorder
        border.width: 1

        scale: root.sessionVisible ? 1.0 : 0.94
        opacity: root.sessionVisible ? 1.0 : 0.0

        Behavior on scale {
            NumberAnimation {
                duration: root.sessionVisible ? Theme.animDurationSpatial : Theme.animDurationFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.sessionVisible ? Theme.curveFastSpatial : Theme.curveAccel
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.animDurationNormal
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.curveEffects
            }
        }

        focus: true
        Keys.onEscapePressed: root.close()

        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            id: cardCol
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 14
            spacing: 12

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    implicitWidth: 26
                    implicitHeight: 26
                    radius: 13
                    color: Theme.itemHover

                    Text {
                        anchors.centerIn: parent
                        font.family: root.iconFont
                        font.pixelSize: 13
                        color: Theme.accent
                        text: "󰐥"
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        text: "Opciones de Sesión"
                        color: Theme.textPrimary
                        font.pixelSize: 13
                        font.bold: true
                    }

                    Text {
                        text: (Quickshell.env("USER") || "Usuario") + " en Arch Linux"
                        color: Theme.textSecondary
                        font.pixelSize: 10
                    }
                }

                Rectangle {
                    implicitWidth: 24
                    implicitHeight: 24
                    radius: 12
                    color: closeArea.containsMouse ? Theme.itemHover : "transparent"

                    Text {
                        anchors.centerIn: parent
                        font.family: root.iconFont
                        font.pixelSize: 11
                        color: Theme.textMuted
                        text: "󰅖"
                    }

                    MouseArea {
                        id: closeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.close()
                    }
                }
            }

            // Divider
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Theme.islandSurfaceBorder
            }

            // Normal Action Buttons (when no confirmation pending)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6
                visible: root.pendingAction.length === 0

                // 1. Bloquear
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 38
                    radius: 10
                    color: lockArea.containsMouse ? Theme.itemHover : "transparent"
                    border.color: lockArea.containsMouse ? Theme.islandSurfaceBorder : "transparent"
                    border.width: 1

                    scale: lockArea.pressed ? 0.97 : (lockArea.containsMouse ? 1.01 : 1.0)
                    Behavior on scale {
                        NumberAnimation { duration: Theme.animDurationFast; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveEffects }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Text {
                            font.family: root.iconFont
                            font.pixelSize: 15
                            color: Theme.accent
                            text: "󰌾"
                        }
                        Text {
                            Layout.fillWidth: true
                            text: "Bloquear pantalla"
                            color: Theme.textPrimary
                            font.pixelSize: 12
                            font.bold: true
                        }
                    }

                    MouseArea {
                        id: lockArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.executeAction("lock")
                    }
                }

                // 2. Suspender
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 38
                    radius: 10
                    color: suspArea.containsMouse ? Theme.itemHover : "transparent"
                    border.color: suspArea.containsMouse ? Theme.islandSurfaceBorder : "transparent"
                    border.width: 1

                    scale: suspArea.pressed ? 0.97 : (suspArea.containsMouse ? 1.01 : 1.0)
                    Behavior on scale {
                        NumberAnimation { duration: Theme.animDurationFast; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveEffects }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Text {
                            font.family: root.iconFont
                            font.pixelSize: 15
                            color: Theme.accent
                            text: "󰤄"
                        }
                        Text {
                            Layout.fillWidth: true
                            text: "Suspender equipo"
                            color: Theme.textPrimary
                            font.pixelSize: 12
                            font.bold: true
                        }
                    }

                    MouseArea {
                        id: suspArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.executeAction("suspend")
                    }
                }

                // 3. Cerrar Sesión
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 38
                    radius: 10
                    color: exitArea.containsMouse ? Theme.itemHover : "transparent"
                    border.color: exitArea.containsMouse ? Theme.islandSurfaceBorder : "transparent"
                    border.width: 1

                    scale: exitArea.pressed ? 0.97 : (exitArea.containsMouse ? 1.01 : 1.0)
                    Behavior on scale {
                        NumberAnimation { duration: Theme.animDurationFast; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveEffects }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Text {
                            font.family: root.iconFont
                            font.pixelSize: 15
                            color: Theme.textSecondary
                            text: "󰍃"
                        }
                        Text {
                            Layout.fillWidth: true
                            text: "Cerrar sesión"
                            color: Theme.textPrimary
                            font.pixelSize: 12
                            font.bold: true
                        }
                    }

                    MouseArea {
                        id: exitArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.pendingAction = "exit"
                    }
                }

                // 4. Reiniciar
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 38
                    radius: 10
                    color: rebootArea.containsMouse ? Theme.itemHover : "transparent"
                    border.color: rebootArea.containsMouse ? Theme.islandSurfaceBorder : "transparent"
                    border.width: 1

                    scale: rebootArea.pressed ? 0.97 : (rebootArea.containsMouse ? 1.01 : 1.0)
                    Behavior on scale {
                        NumberAnimation { duration: Theme.animDurationFast; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveEffects }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Text {
                            font.family: root.iconFont
                            font.pixelSize: 15
                            color: Theme.accent
                            text: "󰑐"
                        }
                        Text {
                            Layout.fillWidth: true
                            text: "Reiniciar sistema"
                            color: Theme.textPrimary
                            font.pixelSize: 12
                            font.bold: true
                        }
                    }

                    MouseArea {
                        id: rebootArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.pendingAction = "reboot"
                    }
                }

                // 5. Apagar
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 38
                    radius: 10
                    color: pwrArea.containsMouse ? Theme.errorContainer : "transparent"
                    border.color: pwrArea.containsMouse ? Theme.error : "transparent"
                    border.width: 1

                    scale: pwrArea.pressed ? 0.97 : (pwrArea.containsMouse ? 1.01 : 1.0)
                    Behavior on scale {
                        NumberAnimation { duration: Theme.animDurationFast; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveEffects }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Text {
                            font.family: root.iconFont
                            font.pixelSize: 15
                            color: Theme.error
                            text: "󰐥"
                        }
                        Text {
                            Layout.fillWidth: true
                            text: "Apagar equipo"
                            color: pwrArea.containsMouse ? Theme.error : Theme.textPrimary
                            font.pixelSize: 12
                            font.bold: true
                        }
                    }

                    MouseArea {
                        id: pwrArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.pendingAction = "poweroff"
                    }
                }
            }

            // Confirmation View (when pendingAction is set)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12
                visible: root.pendingAction.length > 0

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 48
                    radius: 10
                    color: Theme.errorContainer
                    border.color: Theme.error
                    border.width: 1

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 8

                        Text {
                            font.family: root.iconFont
                            font.pixelSize: 18
                            color: Theme.error
                            text: "󰀪"
                        }

                        Text {
                            text: {
                                if (root.pendingAction === "poweroff") return "¿Confirmar apagado del equipo?";
                                if (root.pendingAction === "reboot") return "¿Confirmar reinicio del sistema?";
                                if (root.pendingAction === "exit") return "¿Confirmar cierre de sesión?";
                                return "¿Continuar?";
                            }
                            color: Theme.textPrimary
                            font.pixelSize: 12
                            font.bold: true
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    // Cancel
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 36
                        radius: 10
                        color: cancelArea.containsMouse ? Theme.itemHover : Theme.surfaceContainer
                        border.color: Theme.islandSurfaceBorder
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "Cancelar"
                            color: Theme.textSecondary
                            font.pixelSize: 12
                            font.bold: true
                        }

                        MouseArea {
                            id: cancelArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.pendingAction = ""
                        }
                    }

                    // Confirm
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 36
                        radius: 10
                        color: confirmArea.containsMouse ? Theme.error : Theme.errorContainer
                        border.color: Theme.error
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "Confirmar"
                            color: confirmArea.containsMouse ? Theme.textOnPrimary : Theme.error
                            font.pixelSize: 12
                            font.bold: true
                        }

                        MouseArea {
                            id: confirmArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.executeAction(root.pendingAction)
                        }
                    }
                }
            }
        }
    }
}
