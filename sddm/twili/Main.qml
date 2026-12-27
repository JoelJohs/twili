// qmllint disable unqualified
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtCore

// ============================================================
// Twili Split-Screen SDDM Theme (Pure Qt6, Zero FBOs)
// Visual twin of LockContent's "Lateral" (side-card) style.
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

    function liftForDarkPanel(col, minLum) {
        function lin(c) { return c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4); }
        function lum(r, g, b) { return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b); }
        var r = col.r, g = col.g, b = col.b;
        for (var i = 0; i < 12 && lum(r, g, b) < minLum; i++) {
            r = r + (1.0 - r) * 0.18;
            g = g + (1.0 - g) * 0.18;
            b = b + (1.0 - b) * 0.18;
        }
        return Qt.rgba(r, g, b, 1.0);
    }

    readonly property bool isEs: Qt.locale().name.toLowerCase().startsWith("es")

    readonly property color bgColor: safeColor(cfg("BackgroundColor", ""), "#0e0e14")
    readonly property color rawAccent: safeColor(cfg("AccentColor", ""), "#bcc3ff")
    readonly property color rawError: safeColor(cfg("ErrorColor", ""), "#ffb4ab")
    readonly property color accentColor: liftForDarkPanel(rawAccent, 0.28)
    readonly property color errorColor: liftForDarkPanel(rawError, 0.26)
    readonly property color accentTextColor: "#14141c"
    readonly property string fontUI: cfg("FontFamily", "sans-serif")
    readonly property string fontMono: cfg("MonoFontFamily", "monospace")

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
    property bool editingUser: false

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

    property string activeUserName: defaultUserName
    onDefaultUserNameChanged: {
        if (!root.editingUser || root.activeUserName === "") {
            root.activeUserName = root.defaultUserName;
        }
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
    readonly property string hoursStr: String(nowDate.getHours()).padStart(2, "0")
    readonly property string minsStr: String(nowDate.getMinutes()).padStart(2, "0")
    readonly property string dateStr: {
        if (!root.isEs) {
            const daysEn = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
            const monthsEn = ["January", "February", "March", "April", "May", "June",
                              "July", "August", "September", "October", "November", "December"];
            return daysEn[nowDate.getDay()] + ", " + monthsEn[nowDate.getMonth()] + " " + nowDate.getDate() + ", " + nowDate.getFullYear();
        }
        const days = ["Domingo", "Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado"];
        const months = ["Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio",
                        "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"];
        return days[nowDate.getDay()] + ", " + nowDate.getDate() + " de " + months[nowDate.getMonth()] + " " + nowDate.getFullYear();
    }

    function cycleUser() {
        if (typeof userModel !== "undefined" && userModel && userModel.count > 1) {
            root.userIndex = (root.userIndex + 1) % userModel.count;
            root.activeUserName = root.defaultUserName;
        }
    }

    function cycleSession() {
        if (typeof sessionModel !== "undefined" && sessionModel && sessionModel.count > 1) {
            root.sessionIndex = (root.sessionIndex + 1) % sessionModel.count;
        }
    }

    function submitLogin() {
        const uname = root.activeUserName.trim();
        if (uname.length === 0) {
            root.errorMessage = root.isEs ? "Introduce el usuario" : "Enter username";
            root.editingUser = true;
            userInput.forceActiveFocus();
            return;
        }
        if (pwdInput.text.length === 0) {
            root.errorMessage = root.isEs ? "Introduce la contraseña" : "Enter password";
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
            root.errorMessage = root.isEs ? "Contraseña incorrecta" : "Incorrect password";
            pwdInput.text = "";
            pwdInput.forceActiveFocus();
        }
    }

    // 1. Sharp Base Wallpaper (~62% right side visible clean)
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

    // 2. Left Frosted Split Panel (~38%, twin of LockContent Lateral)
    Item {
        id: leftPanel
        width: Math.max(400, Math.min(560, parent.width * 0.38))
        height: parent.height
        clip: true

        readonly property bool compactH: height < 820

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

        // Dark tint ensures >= 4.5:1 contrast for all text even over pure white wallpapers
        Rectangle {
            anchors.fill: parent
            color: "#0e0e14"
            opacity: 0.64
        }

        Rectangle {
            width: 1
            height: parent.height
            anchors.right: parent.right
            color: root.errorMessage !== "" ? root.errorColor : Qt.rgba(0.96, 0.96, 0.98, 0.16)
        }

        // Hero group: Clock + Date + Avatar + Username + Password Pill
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: leftPanel.compactH ? -68 : -84
            width: Math.min(340, parent.width * 0.80)
            spacing: leftPanel.compactH ? 24 : 36

            // Clock + Date (identical typography & proportions to LockContent Lateral)
            Column {
                width: parent.width
                spacing: 6

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 4

                    Text {
                        anchors.baseline: sddmMinsText.baseline
                        text: root.hoursStr
                        font.family: root.fontMono
                        font.pixelSize: leftPanel.compactH ? 76 : 94
                        font.bold: true
                        color: "#f4f4f8"
                    }
                    Text {
                        anchors.baseline: sddmMinsText.baseline
                        text: ":"
                        font.family: root.fontMono
                        font.pixelSize: leftPanel.compactH ? 68 : 84
                        font.weight: Font.Light
                        color: "#d0d0dc"
                    }
                    Text {
                        id: sddmMinsText
                        text: root.minsStr
                        font.family: root.fontMono
                        font.pixelSize: leftPanel.compactH ? 76 : 94
                        font.weight: Font.Light
                        color: root.accentColor
                    }
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: root.dateStr
                    font.family: root.fontUI
                    font.pixelSize: 14
                    color: "#e4e4ee"
                }
            }

            // Identity + Password Pill
            Column {
                width: parent.width
                spacing: 12

                // Circular user avatar (collapsed with zero gap when avatar.png is absent)
                Item {
                    id: sddmAvatarBox
                    objectName: "sddm_avatar"
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: leftPanel.compactH ? 60 : 72
                    height: leftPanel.compactH ? 60 : 72
                    clip: true
                    visible: sddmAvatarImg.status === Image.Ready

                    Image {
                        id: sddmAvatarImg
                        opacity: 0.001
                        source: root.avatarSource
                        sourceSize: Qt.size(144, 144)
                        smooth: true
                        mipmap: true
                        onStatusChanged: sddmAvatarCanvas.requestPaint()
                    }

                    Canvas {
                        id: sddmAvatarCanvas
                        anchors.fill: parent
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            if (sddmAvatarImg.status !== Image.Ready || sddmAvatarImg.implicitWidth <= 0 || sddmAvatarImg.implicitHeight <= 0) return;
                            ctx.save();
                            ctx.beginPath();
                            ctx.arc(width / 2, height / 2, width / 2 - 1.5, 0, Math.PI * 2);
                            ctx.clip();
                            const sc = Math.max(width / sddmAvatarImg.implicitWidth, height / sddmAvatarImg.implicitHeight);
                            const dw = sddmAvatarImg.implicitWidth * sc;
                            const dh = sddmAvatarImg.implicitHeight * sc;
                            ctx.drawImage(sddmAvatarImg, (width - dw) / 2, (height - dh) / 2, dw, dh);
                            ctx.restore();
                            ctx.strokeStyle = root.accentColor;
                            ctx.lineWidth = 1.5;
                            ctx.beginPath();
                            ctx.arc(width / 2, height / 2, width / 2 - 1, 0, Math.PI * 2);
                            ctx.stroke();
                        }
                    }
                }

                // Username: plain text by default; click to edit another username
                Item {
                    width: parent.width
                    height: 30

                    Text {
                        visible: !root.editingUser && root.activeUserName !== ""
                        anchors.centerIn: parent
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: root.activeUserName
                        font.family: root.fontUI
                        font.pixelSize: 17
                        font.weight: Font.DemiBold
                        color: userHover.hovered ? root.accentColor : "#f4f4f8"
                        elide: Text.ElideRight

                        HoverHandler { id: userHover; cursorShape: Qt.PointingHandCursor }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.editingUser = true;
                                userInput.forceActiveFocus();
                                userInput.selectAll();
                            }
                        }
                    }

                    Rectangle {
                        visible: root.editingUser || root.activeUserName === ""
                        anchors.centerIn: parent
                        width: Math.min(220, parent.width)
                        height: 30
                        radius: 15
                        color: Qt.rgba(0, 0, 0, 0.32)
                        border.width: 1
                        border.color: userInput.activeFocus ? root.accentColor : Qt.rgba(0.96, 0.96, 0.98, 0.30)

                        TextInput {
                            id: userInput
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            horizontalAlignment: TextInput.AlignHCenter
                            verticalAlignment: TextInput.AlignVCenter
                            text: root.activeUserName
                            color: "#f4f4f8"
                            font.family: root.fontUI
                            font.pixelSize: 14
                            clip: true
                            onTextEdited: root.activeUserName = text
                            KeyNavigation.tab: pwdInput
                            Keys.onReturnPressed: {
                                root.editingUser = false;
                                pwdInput.forceActiveFocus();
                            }
                            Keys.onEnterPressed: {
                                root.editingUser = false;
                                pwdInput.forceActiveFocus();
                            }
                            Keys.onEscapePressed: {
                                root.editingUser = false;
                                pwdInput.forceActiveFocus();
                            }

                            Text {
                                anchors.centerIn: parent
                                text: root.isEs ? "Usuario" : "Username"
                                color: "#c8c8d4"
                                font: parent.font
                                visible: userInput.text.length === 0
                            }
                        }
                    }
                }

                // Password Pill with inline eye toggle (left) and submit arrow (right)
                Rectangle {
                    width: parent.width
                    height: 44
                    radius: 22
                    color: Qt.rgba(0, 0, 0, 0.34)
                    border.width: 1.5
                    border.color: root.errorMessage !== ""
                        ? root.errorColor
                        : (pwdInput.activeFocus || pwdInput.text.length > 0 ? root.accentColor : Qt.rgba(0.96, 0.96, 0.98, 0.34))

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 6
                        spacing: 6

                        // Inline eye toggle for password visibility
                        Item {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28

                            Canvas {
                                anchors.centerIn: parent
                                width: 18
                                height: 18
                                property bool shown: root.showPassword
                                property color strokeCol: eyeMouse.containsMouse || root.showPassword ? root.accentColor : "#d8d8e4"
                                onShownChanged: requestPaint()
                                onStrokeColChanged: requestPaint()
                                onPaint: {
                                    const ctx = getContext("2d");
                                    ctx.clearRect(0, 0, width, height);
                                    ctx.strokeStyle = strokeCol;
                                    ctx.lineWidth = 1.5;
                                    ctx.lineCap = "round";
                                    ctx.beginPath();
                                    ctx.moveTo(2, 9);
                                    ctx.quadraticCurveTo(9, 3, 16, 9);
                                    ctx.quadraticCurveTo(9, 15, 2, 9);
                                    ctx.stroke();
                                    ctx.beginPath();
                                    ctx.arc(9, 9, 2.3, 0, Math.PI * 2);
                                    ctx.stroke();
                                    if (!shown) {
                                        ctx.beginPath();
                                        ctx.moveTo(3, 15);
                                        ctx.lineTo(15, 3);
                                        ctx.stroke();
                                    }
                                }
                            }

                            MouseArea {
                                id: eyeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.showPassword = !root.showPassword
                            }
                        }

                        TextInput {
                            id: pwdInput
                            objectName: "sddm_password_input"
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            focus: true
                            echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                            color: "#f4f4f8"
                            font.family: root.fontUI
                            font.pixelSize: 14
                            clip: true
                            horizontalAlignment: TextInput.AlignHCenter
                            verticalAlignment: TextInput.AlignVCenter
                            KeyNavigation.tab: userInput
                            Keys.onReturnPressed: root.submitLogin()
                            Keys.onEnterPressed: root.submitLogin()

                            Text {
                                anchors.centerIn: parent
                                text: root.isEs ? "Contraseña" : "Password"
                                color: "#c8c8d4"
                                font: parent.font
                                visible: pwdInput.text.length === 0
                            }
                        }

                        // Submit arrow button replacing the old "Login" button
                        Rectangle {
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32
                            radius: 16
                            color: submitMouse.pressed ? Qt.darker(root.accentColor, 1.15) : root.accentColor

                            Canvas {
                                anchors.centerIn: parent
                                width: 16
                                height: 16
                                onPaint: {
                                    const ctx = getContext("2d");
                                    ctx.clearRect(0, 0, width, height);
                                    ctx.strokeStyle = root.accentTextColor;
                                    ctx.lineWidth = 2.0;
                                    ctx.lineCap = "round";
                                    ctx.lineJoin = "round";
                                    ctx.beginPath();
                                    ctx.moveTo(3, 8);
                                    ctx.lineTo(12.5, 8);
                                    ctx.moveTo(8.5, 4);
                                    ctx.lineTo(12.5, 8);
                                    ctx.lineTo(8.5, 12);
                                    ctx.stroke();
                                }
                            }

                            MouseArea {
                                id: submitMouse
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.submitLogin()
                            }
                        }
                    }
                }

                // Error feedback
                Text {
                    visible: root.errorMessage.length > 0
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: root.errorMessage
                    color: root.errorColor
                    font.family: root.fontUI
                    font.pixelSize: 12
                    font.bold: true
                }
            }
        }

        // Footer group anchored to bottom: small session selector + power buttons
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: leftPanel.compactH ? 22 : 34
            width: Math.min(340, parent.width * 0.80)
            spacing: leftPanel.compactH ? 14 : 18

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: (root.isEs ? "Sesión: " : "Session: ") + root.currentSessionName
                color: sessionMouse.containsMouse ? root.accentColor : "#e4e4ee"
                font.family: root.fontMono
                font.pixelSize: 12

                MouseArea {
                    id: sessionMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.cycleSession()
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 26

                Repeater {
                    model: [
                        { id: "suspend", label: root.isEs ? "Suspender" : "Suspend",  enabled: root.canSuspend },
                        { id: "reboot",  label: root.isEs ? "Reiniciar" : "Reboot",   enabled: root.canReboot },
                        { id: "power",   label: root.isEs ? "Apagar"    : "Power off", enabled: root.canPowerOff }
                    ]

                    Column {
                        id: pwrCol
                        required property var modelData
                        spacing: 5
                        opacity: pwrCol.modelData.enabled ? 1.0 : 0.4

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 38
                            height: 38
                            radius: 19
                            color: pwrMouse.containsMouse
                                ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.22)
                                : Qt.rgba(0, 0, 0, 0.26)
                            border.width: 1
                            border.color: pwrMouse.containsMouse ? root.accentColor : Qt.rgba(0.96, 0.96, 0.98, 0.35)

                            Canvas {
                                anchors.centerIn: parent
                                width: 18
                                height: 18
                                property color strokeCol: pwrMouse.containsMouse ? root.accentColor : "#f4f4f8"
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
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: pwrCol.modelData.label
                            color: "#e4e4ee"
                            font.family: root.fontUI
                            font.pixelSize: 12
                        }
                    }
                }
            }
        }
    }

    Component.onCompleted: Qt.callLater(function() { pwdInput.forceActiveFocus(); })
}
