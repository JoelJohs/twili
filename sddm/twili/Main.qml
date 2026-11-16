// qmllint disable unqualified
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtCore
import "."

// ============================================================
// Twili SDDM Theme (Pure Qt6, Zero FBOs)
// Supports LayoutPreset: "notch-frame" | "minimal-center" | "side-card"
// Supports static pre-blurred PNG and live video wallpapers (QtMultimedia)
// ============================================================

Rectangle {
    id: root
    width: Screen.width > 0 ? Screen.width : 1920
    height: Screen.height > 0 ? Screen.height : 1080

    function cfg(key, fallback) {
        if (typeof config !== "undefined" && config && config[key] !== undefined && config[key] !== "") {
            return config[key];
        }
        return fallback;
    }

    function safeColor(val, fallback) {
        const s = String(val || "").trim();
        if (/^#[0-9a-fA-F]{6}$/.test(s) || /^#[0-9a-fA-F]{8}$/.test(s)) {
            return s;
        }
        return fallback;
    }

    readonly property string layoutPreset: cfg("LayoutPreset", "notch-frame")
    readonly property color bgColor: safeColor(cfg("BackgroundColor", ""), "#131218")
    readonly property color surfaceColor: safeColor(cfg("SurfaceColor", ""), "#211e24")
    readonly property color surfaceHighColor: safeColor(cfg("SurfaceHighColor", ""), "#2c292f")
    readonly property color accentColor: safeColor(cfg("AccentColor", ""), "#bcc3ff")
    readonly property color textColor: safeColor(cfg("TextColor", ""), "#f8fafc")
    readonly property color subtextColor: safeColor(cfg("SubtextColor", ""), "#94a3b8")
    readonly property color borderColor: safeColor(cfg("BorderColor", ""), "#45475a")
    readonly property color errorColor: safeColor(cfg("ErrorColor", ""), "#ffb4ab")
    readonly property string fontUI: cfg("FontFamily", "sans-serif")
    readonly property string fontMono: cfg("MonoFontFamily", "monospace")
    readonly property string bgSource: cfg("Background", "background.png")
    readonly property string bgFallback: cfg("BackgroundFallback", "background.png")
    readonly property bool bgIsVideo: /\.(mp4|webm|mkv)$/i.test(bgSource)
    readonly property string avatarSource: cfg("Avatar", "avatar.png")

    color: root.bgColor

    property int sessionIndex: (typeof sessionModel !== "undefined" && sessionModel && sessionModel.lastIndex >= 0) ? sessionModel.lastIndex : 0
    property int userIndex: (typeof userModel !== "undefined" && userModel && userModel.lastIndex >= 0) ? userModel.lastIndex : 0
    property string errorMessage: ""
    property bool capsLockOn: false

    function formatTime(d) {
        const hh = String(d.getHours()).padStart(2, "0");
        const mm = String(d.getMinutes()).padStart(2, "0");
        return hh + " : " + mm;
    }

    function formatDateEs(d) {
        const days = ["Domingo", "Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado"];
        const months = ["Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio",
                        "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"];
        return days[d.getDay()] + ", " + d.getDate() + " de " + months[d.getMonth()] + " " + d.getFullYear();
    }

    property string timeStr: formatTime(new Date())
    property string dateStr: formatDateEs(new Date())

    readonly property string currentUser: {
        if (typeof userModel !== "undefined" && userModel) {
            if (typeof userModel.data === "function" && typeof userModel.index === "function") {
                const n = userModel.data(userModel.index(root.userIndex, 0), Qt.UserRole + 1);
                if (n) return n;
            }
            if (userModel.lastUser) return userModel.lastUser;
        }
        return "jojo";
    }

    readonly property string currentSessionName: {
        if (typeof sessionModel !== "undefined" && sessionModel && typeof sessionModel.data === "function" && typeof sessionModel.index === "function") {
            const s = sessionModel.data(sessionModel.index(root.sessionIndex, 0), Qt.UserRole + 4);
            if (s) return s;
        }
        return "Hyprland";
    }

    function submitLogin() {
        if (pwdInput.text.length === 0) {
            root.errorMessage = "Introduce tu contraseña";
            return;
        }
        root.errorMessage = "";
        if (typeof sddm !== "undefined" && sddm && typeof sddm.login === "function") {
            sddm.login(root.currentUser, pwdInput.text, root.sessionIndex);
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            const now = new Date();
            root.timeStr = root.formatTime(now);
            root.dateStr = root.formatDateEs(now);
        }
    }

    Connections {
        target: typeof sddm !== "undefined" ? sddm : null
        function onLoginFailed() {
            root.errorMessage = "Contraseña incorrecta";
            pwdInput.text = "";
            pwdInput.forceActiveFocus();
        }
    }

    // ── Pre-blurred Image Fallback + Optional Live Video Wallpaper ──
    Image {
        id: bgImg
        property int fallbackStep: 0
        readonly property string cacheBase: StandardPaths.writableLocation(StandardPaths.GenericCacheLocation)
        anchors.fill: parent
        source: {
            if (fallbackStep === 0) return root.bgIsVideo ? root.bgFallback : root.bgSource;
            if (fallbackStep === 1) return cacheBase + "/twili/sddm_wallpaper_blurred.png";
            return cacheBase + "/twili/lock_wallpaper_blurred.png";
        }
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: status === Image.Ready
        onStatusChanged: {
            if (status === Image.Error && fallbackStep < 2) {
                fallbackStep += 1;
            }
        }
    }

    Loader {
        anchors.fill: parent
        active: root.bgIsVideo
        sourceComponent: Component {
            Item {
                anchors.fill: parent
                // Loaded dynamically so QtMultimedia stays optional if not installed
                Component.onCompleted: {
                    const qmlStr = 'import QtQuick; import QtMultimedia; Item { anchors.fill: parent; MediaPlayer { id: mp; source: "'
                        + root.bgSource + '"; loops: MediaPlayer.Infinite; videoOutput: vo; Component.onCompleted: play() } VideoOutput { id: vo; anchors.fill: parent; fillMode: VideoOutput.PreserveAspectCrop } }';
                    try { Qt.createQmlObject(qmlStr, this, "SddmLiveVideo"); } catch (e) {}
                }
            }
        }
    }

    // ── Notch-Frame Perimeter Canvas (Concave Notches, Zero FBOs) ─
    NotchFrameCanvas {
        id: notchFrameCanvas
        visible: root.layoutPreset === "notch-frame"
        anchors.fill: parent
        fillColor: Qt.rgba(root.surfaceColor.r, root.surfaceColor.g, root.surfaceColor.b, 0.96)
        strokeColor: root.borderColor
        strokeWidth: 1.5
        sideMargin: 92
        topMargin: 72
        bottomMargin: 72
        topNotchWidth: Math.min(500, width * 0.36)
        topNotchDepth: 103
        bottomNotchWidth: Math.min(460, width * 0.36)
        bottomNotchDepth: 84
    }

    // ── Alternative Containers (minimal-center / side-card) ───
    Rectangle {
        visible: root.layoutPreset === "minimal-center"
        width: 400
        height: 330
        anchors.centerIn: parent
        radius: 22
        color: Qt.rgba(root.surfaceColor.r, root.surfaceColor.g, root.surfaceColor.b, 0.92)
        border.color: root.borderColor
        border.width: 1
    }

    Rectangle {
        visible: root.layoutPreset === "side-card"
        width: 400
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
        color: Qt.rgba(root.surfaceColor.r, root.surfaceColor.g, root.surfaceColor.b, 0.94)
        border.color: root.borderColor
        border.width: 1
    }

    // ── Top Clock & Date ──────────────────────────────────────
    Column {
        anchors.horizontalCenter: root.layoutPreset === "side-card" ? undefined : parent.horizontalCenter
        anchors.left: root.layoutPreset === "side-card" ? parent.left : undefined
        anchors.leftMargin: root.layoutPreset === "side-card" ? 48 : 0
        anchors.top: root.layoutPreset === "minimal-center" ? undefined : parent.top
        anchors.topMargin: root.layoutPreset === "side-card" ? 80 : 28
        anchors.verticalCenter: root.layoutPreset === "minimal-center" ? parent.verticalCenter : undefined
        anchors.verticalCenterOffset: root.layoutPreset === "minimal-center" ? -90 : 0
        spacing: 4

        Text {
            anchors.horizontalCenter: root.layoutPreset === "side-card" ? undefined : parent.horizontalCenter
            text: root.timeStr
            font.family: root.fontUI
            font.pixelSize: root.layoutPreset === "notch-frame" ? 78 : 44
            font.bold: true
            color: root.textColor
        }

        Text {
            anchors.horizontalCenter: root.layoutPreset === "side-card" ? undefined : parent.horizontalCenter
            text: root.dateStr
            font.family: root.fontUI
            font.pixelSize: 13
            color: root.subtextColor
        }
    }

    // ── Top-Right Lock & Keyboard Status (Pure QML, Zero Missing Glyphs) ──
    Row {
        visible: root.layoutPreset === "notch-frame"
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 24
        anchors.rightMargin: 92
        spacing: 10

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.capsLockOn ? "ES · MAYÚS" : "ES"
            font.family: root.fontMono
            font.pixelSize: 11
            color: root.capsLockOn ? root.errorColor : root.subtextColor
        }

        Item {
            width: 14
            height: 16
            anchors.verticalCenter: parent.verticalCenter

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 1
                width: 8
                height: 8
                radius: 4
                color: "transparent"
                border.color: root.accentColor
                border.width: 1.8
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 6
                width: 12
                height: 9
                radius: 2
                color: root.accentColor
            }
        }
    }

    // ── Login Box (Avatar + Greeting + Password) ──────────────
    ColumnLayout {
        width: 360
        anchors.horizontalCenter: root.layoutPreset === "side-card" ? undefined : parent.horizontalCenter
        anchors.left: root.layoutPreset === "side-card" ? parent.left : undefined
        anchors.leftMargin: root.layoutPreset === "side-card" ? 40 : 0
        anchors.bottom: root.layoutPreset === "minimal-center" ? undefined : parent.bottom
        anchors.bottomMargin: root.layoutPreset === "side-card" ? 180 : 26
        anchors.verticalCenter: root.layoutPreset === "minimal-center" ? parent.verticalCenter : undefined
        anchors.verticalCenterOffset: root.layoutPreset === "minimal-center" ? 55 : 0
        spacing: 12

        RowLayout {
            Layout.alignment: root.layoutPreset === "side-card" ? Qt.AlignLeft : Qt.AlignHCenter
            spacing: 14

            Rectangle {
                Layout.preferredWidth: 52
                Layout.preferredHeight: 52
                radius: 12
                color: root.surfaceHighColor
                border.color: root.accentColor
                border.width: 1.5
                clip: true

                Image {
                    anchors.fill: parent
                    source: root.avatarSource
                    fillMode: Image.PreserveAspectCrop
                    visible: status === Image.Ready
                }

                Text {
                    anchors.centerIn: parent
                    visible: parent.children[0].status !== Image.Ready
                    text: root.currentUser.charAt(0).toUpperCase()
                    font.family: root.fontUI
                    font.pixelSize: 18
                    font.bold: true
                    color: root.accentColor
                }
            }

            ColumnLayout {
                spacing: 2
                Text {
                    text: root.currentUser
                    font.family: root.fontUI
                    font.pixelSize: 20
                    font.weight: Font.DemiBold
                    color: root.textColor
                }
                Text {
                    text: root.currentSessionName + " • Arch Linux"
                    font.family: root.fontMono
                    font.pixelSize: 11
                    color: root.subtextColor
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            radius: 12
            color: Qt.rgba(root.textColor.r, root.textColor.g, root.textColor.b, pwdInput.activeFocus ? 0.11 : 0.07)
            border.color: root.errorMessage !== "" ? root.errorColor : "transparent"
            border.width: root.errorMessage !== "" ? 1.5 : 0

            Behavior on color { ColorAnimation { duration: 140 } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 8
                spacing: 8

                TextInput {
                    id: pwdInput
                    Layout.fillWidth: true
                    echoMode: TextInput.Password
                    font.family: root.fontUI
                    font.pixelSize: 13
                    color: root.textColor
                    clip: true
                    focus: true
                    onAccepted: root.submitLogin()
                    Component.onCompleted: forceActiveFocus()

                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_CapsLock) {
                            root.capsLockOn = !root.capsLockOn;
                        }
                    }

                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: pwdInput.text.length === 0 ? Text.AlignHCenter : Text.AlignLeft
                        visible: !pwdInput.text
                        text: "Contraseña"
                        font.family: root.fontUI
                        font.pixelSize: 12
                        color: root.subtextColor
                    }
                }

                Rectangle {
                    visible: pwdInput.text.length > 0
                    Layout.preferredWidth: 24
                    Layout.preferredHeight: 24
                    radius: 12
                    color: root.accentColor

                    Text {
                        anchors.centerIn: parent
                        text: "→"
                        font.pixelSize: 12
                        font.bold: true
                        color: root.bgColor
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.submitLogin()
                    }
                }
            }
        }

        Text {
            visible: root.errorMessage !== "" || root.capsLockOn
            Layout.alignment: root.layoutPreset === "side-card" ? Qt.AlignLeft : Qt.AlignHCenter
            text: root.errorMessage !== "" ? root.errorMessage : "BLOQ MAYÚS ACTIVADO"
            font.family: root.fontMono
            font.pixelSize: 10
            color: root.errorColor
        }
    }

    // ── Bottom-Left: Sysfetch Swatches + Flat Session Pill ────
    Row {
        anchors { left: parent.left; bottom: parent.bottom; leftMargin: 92; bottomMargin: 20 }
        spacing: 12

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 5
            Repeater {
                model: [root.accentColor, root.surfaceHighColor, root.textColor, root.subtextColor, root.errorColor]
                delegate: Rectangle {
                    required property color modelData
                    width: 9
                    height: 9
                    radius: 4.5
                    color: modelData
                }
            }
        }

        Rectangle {
            width: sessTxt.implicitWidth + 24
            height: 32
            radius: 16
            color: sessMouse.containsMouse
                ? Qt.rgba(root.textColor.r, root.textColor.g, root.textColor.b, 0.14)
                : Qt.rgba(root.textColor.r, root.textColor.g, root.textColor.b, 0.06)

            Behavior on color { ColorAnimation { duration: 140 } }

            Text {
                id: sessTxt
                anchors.centerIn: parent
                text: root.currentSessionName
                font.family: root.fontMono
                font.pixelSize: 11
                color: root.textColor
            }

            MouseArea {
                id: sessMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (typeof sessionModel !== "undefined" && sessionModel && sessionModel.rowCount() > 0) {
                        root.sessionIndex = (root.sessionIndex + 1) % sessionModel.rowCount();
                    }
                }
            }
        }

        Rectangle {
            visible: typeof userModel !== "undefined" && userModel && userModel.rowCount() > 1
            width: usrTxt.implicitWidth + 24
            height: 32
            radius: 16
            color: usrMouse.containsMouse
                ? Qt.rgba(root.textColor.r, root.textColor.g, root.textColor.b, 0.14)
                : Qt.rgba(root.textColor.r, root.textColor.g, root.textColor.b, 0.06)

            Behavior on color { ColorAnimation { duration: 140 } }

            Text {
                id: usrTxt
                anchors.centerIn: parent
                text: root.currentUser
                font.family: root.fontMono
                font.pixelSize: 11
                color: root.subtextColor
            }

            MouseArea {
                id: usrMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (typeof userModel !== "undefined" && userModel && userModel.rowCount() > 0) {
                        root.userIndex = (root.userIndex + 1) % userModel.rowCount();
                    }
                }
            }
        }
    }

    // ── Bottom-Right: Flat Tonal Power Pills ──────────────────
    Row {
        anchors { right: parent.right; bottom: parent.bottom; rightMargin: 92; bottomMargin: 20 }
        spacing: 8

        Repeater {
            model: [
                { id: "suspend", icon: "⏾", label: "Suspender" },
                { id: "reboot",  icon: "↻", label: "Reiniciar" },
                { id: "power",   icon: "⏻", label: "Apagar"    }
            ]

            delegate: Rectangle {
                id: pwrBtn
                required property var modelData
                width: pwrRow.implicitWidth + 24
                height: 32
                radius: 16
                color: pwrMouse.pressed
                    ? root.accentColor
                    : (pwrMouse.containsMouse
                        ? Qt.rgba(root.textColor.r, root.textColor.g, root.textColor.b, 0.14)
                        : Qt.rgba(root.textColor.r, root.textColor.g, root.textColor.b, 0.06))

                Behavior on color { ColorAnimation { duration: 140 } }

                Row {
                    id: pwrRow
                    anchors.centerIn: parent
                    spacing: 6
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: pwrBtn.modelData.icon
                        font.pixelSize: 12
                        color: pwrMouse.pressed ? root.bgColor : root.accentColor
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: pwrBtn.modelData.label
                        font.family: root.fontUI
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: pwrMouse.pressed ? root.bgColor : root.textColor
                    }
                }

                MouseArea {
                    id: pwrMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (typeof sddm === "undefined" || !sddm) return;
                        if (pwrBtn.modelData.id === "suspend" && sddm.suspend) sddm.suspend();
                        else if (pwrBtn.modelData.id === "reboot" && sddm.reboot) sddm.reboot();
                        else if (pwrBtn.modelData.id === "power" && sddm.powerOff) sddm.powerOff();
                    }
                }
            }
        }
    }
}
