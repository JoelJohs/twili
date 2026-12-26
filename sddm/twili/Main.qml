// qmllint disable unqualified
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtCore

// ============================================================
// Twili Split-Screen SDDM Theme (Pure Qt6, Zero FBOs)
// Sugar Candy-inspired split layout with pre-rendered blur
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

    function fileUrl(p) {
        const s = String(p || "").trim();
        if (!s) return "";
        if (s.startsWith("file://") || s.startsWith("qrc:/")) return s;
        if (s.startsWith("/")) return "file://" + s;
        return s;
    }

    readonly property color bgColor: safeColor(cfg("BackgroundColor", ""), "#131318")
    readonly property color surfaceColor: safeColor(cfg("SurfaceColor", ""), "#211e24")
    readonly property color textColor: safeColor(cfg("TextColor", ""), "#e4e1e9")
    readonly property color subtextColor: safeColor(cfg("SubtextColor", ""), "#c7c5d0")
    readonly property color accentColor: safeColor(cfg("AccentColor", ""), "#bcc3ff")
    readonly property color onAccentColor: safeColor(cfg("OnAccentColor", ""), "#242b61")
    readonly property color borderColor: safeColor(cfg("BorderColor", ""), "#46464f")
    readonly property color errorColor: safeColor(cfg("ErrorColor", ""), "#ffb4ab")
    readonly property string fontUI: cfg("FontFamily", "sans-serif")
    readonly property string fontMono: cfg("MonoFontFamily", "monospace")
    readonly property string greetingText: cfg("GreetingText", "Bienvenido")
    readonly property string hourFormat: cfg("HourFormat", "HH:mm")
    readonly property string dateFormat: cfg("DateFormat", "dddd, d 'de' MMMM")

    readonly property string bgSource: fileUrl(cfg("Background", "background.png"))
    readonly property string bgFallback: fileUrl(cfg("BackgroundFallback", "background.png"))
    readonly property bool bgIsVideo: /\.(mp4|webm|mkv)$/i.test(bgSource)
    readonly property string blurredSource: fileUrl(cfg("BlurredBackground", "background_blurred.png"))
    readonly property string avatarSource: fileUrl(cfg("Avatar", "avatar.png"))

    color: root.bgColor

    property int sessionIndex: (typeof sessionModel !== "undefined" && sessionModel && sessionModel.lastIndex >= 0) ? sessionModel.lastIndex : 0
    property int userIndex: (typeof userModel !== "undefined" && userModel && userModel.lastIndex >= 0) ? userModel.lastIndex : 0
    property string errorMessage: ""
    property bool showPassword: false

    readonly property string defaultUserName: {
        if (typeof userModel !== "undefined" && userModel) {
            if (typeof userModel.data === "function" && typeof userModel.index === "function") {
                const n = userModel.data(userModel.index(root.userIndex, 0), Qt.UserRole + 1);
                if (n) return n;
            }
            if (userModel.lastUser) return userModel.lastUser;
        }
        return "";
    }

    readonly property string currentSessionName: {
        if (typeof sessionModel !== "undefined" && sessionModel && typeof sessionModel.data === "function" && typeof sessionModel.index === "function") {
            const s = sessionModel.data(sessionModel.index(root.sessionIndex, 0), Qt.UserRole + 4);
            if (s) return s;
        }
        return "Hyprland";
    }

    readonly property bool canSuspend: (typeof sddm !== "undefined" && sddm && sddm.canSuspend !== undefined) ? sddm.canSuspend : true
    readonly property bool canReboot: (typeof sddm !== "undefined" && sddm && sddm.canReboot !== undefined) ? sddm.canReboot : true
    readonly property bool canPowerOff: (typeof sddm !== "undefined" && sddm && sddm.canPowerOff !== undefined) ? sddm.canPowerOff : true

    property date nowDate: new Date()

    function cycleUser() {
        if (typeof userModel !== "undefined" && userModel && userModel.count > 1) {
            root.userIndex = (root.userIndex + 1) % userModel.count;
            userInput.text = root.defaultUserName;
        }
    }

    function cycleSession() {
        if (typeof sessionModel !== "undefined" && sessionModel && sessionModel.count > 1) {
            root.sessionIndex = (root.sessionIndex + 1) % sessionModel.count;
        }
    }

    function submitLogin() {
        const uname = userInput.text.trim();
        if (uname.length === 0) {
            root.errorMessage = "Enter username";
            userInput.forceActiveFocus();
            return;
        }
        if (pwdInput.text.length === 0) {
            root.errorMessage = "Enter password";
            pwdInput.forceActiveFocus();
            return;
        }
        root.errorMessage = "";
        if (typeof sddm !== "undefined" && sddm && typeof sddm.login === "function") {
            sddm.login(uname, pwdInput.text, root.sessionIndex);
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.nowDate = new Date()
    }

    Connections {
        target: typeof sddm !== "undefined" ? sddm : null
        function onLoginFailed() {
            root.errorMessage = "Login failed!";
            pwdInput.text = "";
            pwdInput.forceActiveFocus();
        }
    }

    // 1. Sharp Base Wallpaper (100% screen; clean on the ~62% right side)
    Image {
        id: sharpBg
        property int step: 0
        readonly property string cacheBase: StandardPaths.writableLocation(StandardPaths.GenericCacheLocation)
        anchors.fill: parent
        source: {
            if (step === 0) return root.bgIsVideo ? root.bgFallback : root.bgSource;
            if (step === 1) return root.bgFallback;
            return fileUrl(cacheBase + "/twili/sddm_wallpaper_blurred.png");
        }
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        onStatusChanged: {
            if (status === Image.Error && step < 2) step += 1;
        }
    }

    Loader {
        anchors.fill: parent
        active: root.bgIsVideo
        sourceComponent: Component {
            Item {
                Component.onCompleted: {
                    const qmlStr = 'import QtQuick; import QtMultimedia; Item { anchors.fill: parent; MediaPlayer { source: "'
                        + root.bgSource + '"; loops: MediaPlayer.Infinite; videoOutput: vo; Component.onCompleted: play() } VideoOutput { id: vo; anchors.fill: parent; fillMode: VideoOutput.PreserveAspectCrop } }';
                    try { Qt.createQmlObject(qmlStr, this, "SddmLiveVideo"); } catch (e) {}
                }
            }
        }
    }

    // 2. Left Split Panel (pre-rendered blurred crop aligned pixel-for-pixel)
    Item {
        id: leftPanel
        width: Math.max(380, parent.width * 0.38)
        height: parent.height
        clip: true

        Image {
            id: blurredBg
            property int step: 0
            readonly property string cacheBase: StandardPaths.writableLocation(StandardPaths.GenericCacheLocation)
            x: 0
            y: 0
            width: root.width
            height: root.height
            source: {
                if (step === 0) return root.blurredSource;
                if (step === 1) return fileUrl(cacheBase + "/twili/sddm_wallpaper_blurred.png");
                if (step === 2) return root.bgSource;
                return root.bgFallback;
            }
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            onStatusChanged: {
                if (status === Image.Error && step < 3) step += 1;
            }
        }

        Rectangle {
            anchors.fill: parent
            color: root.surfaceColor
            opacity: 0.42
        }

        Rectangle {
            width: 1
            height: parent.height
            anchors.right: parent.right
            color: Qt.rgba(1, 1, 1, 0.12)
        }

        // Vertically balanced content column
        Item {
            anchors.fill: parent
            anchors.margins: 28

            ColumnLayout {
                anchors.centerIn: parent
                width: Math.min(320, parent.width * 0.78)
                spacing: 14

                // Header: Greeting, Digital Clock, Date
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.greetingText
                        color: root.textColor
                        font.family: root.fontUI
                        font.pixelSize: 30
                        font.weight: Font.Medium
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Qt.formatDateTime(root.nowDate, root.hourFormat)
                        color: root.textColor
                        font.family: root.fontMono
                        font.pixelSize: 52
                        font.bold: true
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Qt.formatDateTime(root.nowDate, root.dateFormat)
                        color: root.subtextColor
                        font.family: root.fontUI
                        font.pixelSize: 14
                    }
                }

                Item { Layout.preferredHeight: 10 }

                // Circular user avatar (collapsed with zero gap when avatar.png is absent)
                Item {
                    id: sddmAvatarBox
                    objectName: "sddm_avatar"
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 72
                    Layout.preferredHeight: 72
                    visible: sddmAvatarImg.status === Image.Ready

                    Image {
                        id: sddmAvatarImg
                        visible: false
                        source: root.avatarSource
                        onStatusChanged: {
                            if (status === Image.Ready) sddmAvatarCanvas.loadImage(source);
                            sddmAvatarCanvas.requestPaint();
                        }
                    }

                    Canvas {
                        id: sddmAvatarCanvas
                        anchors.fill: parent
                        onImageLoaded: requestPaint()
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const url = sddmAvatarImg.source.toString();
                            if (sddmAvatarImg.status !== Image.Ready || sddmAvatarImg.implicitWidth <= 0 || sddmAvatarImg.implicitHeight <= 0 || !isImageLoaded(url)) return;
                            ctx.save();
                            ctx.beginPath();
                            ctx.arc(width / 2, height / 2, width / 2 - 1.5, 0, Math.PI * 2);
                            ctx.clip();
                            const side = Math.min(sddmAvatarImg.implicitWidth, sddmAvatarImg.implicitHeight);
                            const sx = (sddmAvatarImg.implicitWidth - side) / 2;
                            const sy = (sddmAvatarImg.implicitHeight - side) / 2;
                            ctx.drawImage(url, sx, sy, side, side, 0, 0, width, height);
                            ctx.restore();
                            ctx.strokeStyle = root.accentColor;
                            ctx.lineWidth = 1.5;
                            ctx.beginPath();
                            ctx.arc(width / 2, height / 2, width / 2 - 1, 0, Math.PI * 2);
                            ctx.stroke();
                        }
                    }
                }

                // Username Pill
                Rectangle {
                    Layout.fillWidth: true
                    height: 44
                    radius: height / 2
                    color: Qt.rgba(root.bgColor.r, root.bgColor.g, root.bgColor.b, 0.55)
                    border.width: userInput.activeFocus ? 2 : 1
                    border.color: userInput.activeFocus ? root.accentColor : Qt.rgba(root.subtextColor.r, root.subtextColor.g, root.subtextColor.b, 0.45)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 10

                        Canvas {
                            width: 16
                            height: 16
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                ctx.strokeStyle = root.subtextColor;
                                ctx.lineWidth = 1.6;
                                ctx.beginPath();
                                ctx.arc(8, 5.2, 3, 0, Math.PI * 2);
                                ctx.stroke();
                                ctx.beginPath();
                                ctx.arc(8, 14.5, 5.2, Math.PI * 1.15, Math.PI * 1.85);
                                ctx.stroke();
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.cycleUser()
                            }
                        }

                        TextInput {
                            id: userInput
                            Layout.fillWidth: true
                            text: root.defaultUserName
                            color: root.textColor
                            font.family: root.fontUI
                            font.pixelSize: 14
                            clip: true
                            verticalAlignment: TextInput.AlignVCenter
                            KeyNavigation.tab: pwdInput
                            Keys.onReturnPressed: pwdInput.forceActiveFocus()
                            Keys.onEnterPressed: pwdInput.forceActiveFocus()
                        }
                    }
                }

                // Password Pill
                Rectangle {
                    Layout.fillWidth: true
                    height: 44
                    radius: height / 2
                    color: Qt.rgba(root.bgColor.r, root.bgColor.g, root.bgColor.b, 0.55)
                    border.width: pwdInput.activeFocus ? 2 : 1
                    border.color: pwdInput.activeFocus ? root.accentColor : Qt.rgba(root.subtextColor.r, root.subtextColor.g, root.subtextColor.b, 0.45)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 10

                        Canvas {
                            width: 16
                            height: 16
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                ctx.strokeStyle = root.subtextColor;
                                ctx.lineWidth = 1.6;
                                ctx.beginPath();
                                ctx.arc(8, 5.5, 3, Math.PI, 0);
                                ctx.stroke();
                                ctx.strokeRect(3.5, 7, 9, 6.5);
                            }
                        }

                        TextInput {
                            id: pwdInput
                            Layout.fillWidth: true
                            focus: true
                            echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                            color: root.textColor
                            font.family: root.fontUI
                            font.pixelSize: 14
                            clip: true
                            verticalAlignment: TextInput.AlignVCenter
                            KeyNavigation.tab: userInput
                            Keys.onReturnPressed: root.submitLogin()
                            Keys.onEnterPressed: root.submitLogin()

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Password"
                                color: root.subtextColor
                                opacity: 0.65
                                font: parent.font
                                visible: pwdInput.text.length === 0
                            }
                        }
                    }
                }

                // Show Password Toggle
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    spacing: 8

                    Rectangle {
                        width: 16
                        height: 16
                        radius: 4
                        color: root.showPassword ? root.accentColor : "transparent"
                        border.width: 1.5
                        border.color: root.showPassword ? root.accentColor : root.subtextColor

                        Text {
                            anchors.centerIn: parent
                            visible: root.showPassword
                            text: "✓"
                            color: root.onAccentColor
                            font.pixelSize: 11
                            font.bold: true
                        }
                    }

                    Text {
                        text: "Show Password"
                        color: root.subtextColor
                        font.family: root.fontUI
                        font.pixelSize: 12
                    }

                    MouseArea {
                        Layout.fillWidth: true
                        height: 18
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.showPassword = !root.showPassword
                    }

                    // Bind click to the whole row
                    TapHandler {
                        onTapped: root.showPassword = !root.showPassword
                    }
                }

                // Error status
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    visible: root.errorMessage.length > 0
                    text: root.errorMessage
                    color: root.errorColor
                    font.family: root.fontUI
                    font.pixelSize: 12
                    font.bold: true
                }

                // Login Pill Button
                Rectangle {
                    id: loginBtn
                    Layout.fillWidth: true
                    height: 44
                    radius: height / 2
                    color: root.accentColor
                    opacity: loginMouse.pressed ? 0.8 : (loginMouse.containsMouse ? 0.92 : 1.0)
                    scale: loginMouse.pressed ? 0.985 : 1.0

                    Behavior on opacity { NumberAnimation { duration: 110 } }
                    Behavior on scale { NumberAnimation { duration: 110 } }

                    Text {
                        anchors.centerIn: parent
                        text: "Login"
                        color: root.onAccentColor
                        font.family: root.fontUI
                        font.pixelSize: 14
                        font.bold: true
                    }

                    MouseArea {
                        id: loginMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.submitLogin()
                    }
                }

                // Session Selector
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Session: " + root.currentSessionName
                    color: sessionMouse.containsMouse ? root.accentColor : root.subtextColor
                    font.family: root.fontUI
                    font.pixelSize: 12

                    MouseArea {
                        id: sessionMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.cycleSession()
                    }
                }

                Item { Layout.preferredHeight: 14 }

                // Bottom Power Controls (Suspend, Reboot, Shutdown)
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 26

                    Repeater {
                        model: [
                            { id: "suspend", label: "Suspend", enabled: root.canSuspend },
                            { id: "reboot", label: "Reboot", enabled: root.canReboot },
                            { id: "power", label: "Shutdown", enabled: root.canPowerOff }
                        ]

                        ColumnLayout {
                            id: pwrCol
                            required property var modelData
                            spacing: 6
                            opacity: pwrCol.modelData.enabled ? 1.0 : 0.4

                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                width: 38
                                height: 38
                                radius: 19
                                color: pwrMouse.containsMouse ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.16) : "transparent"
                                border.width: 1
                                border.color: pwrMouse.containsMouse ? root.accentColor : root.subtextColor

                                Canvas {
                                    anchors.centerIn: parent
                                    width: 18
                                    height: 18
                                    property color strokeCol: pwrMouse.containsMouse ? root.accentColor : root.textColor
                                    onStrokeColChanged: requestPaint()
                                    onPaint: {
                                        const ctx = getContext("2d");
                                        ctx.clearRect(0, 0, width, height);
                                        ctx.strokeStyle = strokeCol;
                                        ctx.lineWidth = 1.7;
                                        ctx.lineCap = "round";
                                        const kind = pwrCol.modelData.id;
                                        if (kind === "suspend") {
                                            ctx.beginPath();
                                            ctx.arc(9.5, 9, 5.5, 0.35 * Math.PI, 1.65 * Math.PI);
                                            ctx.stroke();
                                        } else if (kind === "reboot") {
                                            ctx.beginPath();
                                            ctx.arc(9, 9, 5.5, 0.25 * Math.PI, 1.85 * Math.PI);
                                            ctx.stroke();
                                            ctx.beginPath();
                                            ctx.moveTo(13.5, 3.5);
                                            ctx.lineTo(14.5, 6.5);
                                            ctx.lineTo(11.5, 6.5);
                                            ctx.stroke();
                                        } else {
                                            ctx.beginPath();
                                            ctx.arc(9, 9.5, 5.5, -0.32 * Math.PI, 1.32 * Math.PI);
                                            ctx.stroke();
                                            ctx.beginPath();
                                            ctx.moveTo(9, 3);
                                            ctx.lineTo(9, 8.5);
                                            ctx.stroke();
                                        }
                                    }
                                }

                                MouseArea {
                                    id: pwrMouse
                                    anchors.fill: parent
                                    enabled: pwrCol.modelData.enabled
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (typeof sddm === "undefined" || !sddm) return;
                                        if (pwrCol.modelData.id === "suspend" && sddm.suspend) sddm.suspend();
                                        else if (pwrCol.modelData.id === "reboot" && sddm.reboot) sddm.reboot();
                                        else if (pwrCol.modelData.id === "power" && sddm.powerOff) sddm.powerOff();
                                    }
                                }
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: pwrCol.modelData.label
                                color: root.subtextColor
                                font.family: root.fontUI
                                font.pixelSize: 11
                            }
                        }
                    }
                }
            }
        }
    }

    Component.onCompleted: pwdInput.forceActiveFocus()
}
