// qmllint disable unqualified
import QtQuick
import QtQuick.Layouts
import QtQuick.Window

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
    property string timeStr: Qt.formatTime(new Date(), "HH : mm")
    property string dateStr: Qt.formatDate(new Date(), "dddd, d 'de' MMMM")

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
            root.timeStr = Qt.formatTime(now, "HH : mm");
            root.dateStr = Qt.formatDate(now, "dddd, d 'de' MMMM");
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
        anchors.fill: parent
        source: root.bgIsVideo ? root.bgFallback : root.bgSource
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: status === Image.Ready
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

    // ── Notch-Frame Perimeter Canvas (Inverted Radius Cutouts) ─
    Canvas {
        id: notchFrameCanvas
        visible: root.layoutPreset === "notch-frame"
        anchors.fill: parent

        onWidthChanged: if (visible) requestPaint()
        onHeightChanged: if (visible) requestPaint()
        onVisibleChanged: if (visible) requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            const w = width;
            const h = height;
            if (w <= 0 || h <= 0) return;
            ctx.reset();

            const pad = 18;
            const r = 22;
            const topW = Math.min(360, w * 0.34);
            const topH = 92;
            const botW = Math.min(450, w * 0.40);
            const botH = 166;
            const cx = w / 2;

            // Outer frame filled with SurfaceColor using even-odd cutout
            ctx.fillStyle = Qt.rgba(root.surfaceColor.r, root.surfaceColor.g, root.surfaceColor.b, 0.94);
            ctx.beginPath();
            ctx.rect(0, 0, w, h);

            // Inner viewport path with top & bottom notch protrusions (counter-clockwise)
            const x1 = pad;
            const x2 = w - pad;
            const y1 = pad;
            const y2 = h - pad;
            const tl = cx - topW / 2;
            const tr = cx + topW / 2;
            const bl = cx - botW / 2;
            const br = cx + botW / 2;

            ctx.moveTo(x1 + r, y1);
            ctx.lineTo(x1, y1 + r);
            ctx.lineTo(x1, y2 - r);
            ctx.quadraticCurveTo(x1, y2, x1 + r, y2);
            // Bottom notch protrusion
            ctx.lineTo(bl - r, y2);
            ctx.quadraticCurveTo(bl, y2, bl, y2 - r);
            ctx.lineTo(bl, y2 - botH + r);
            ctx.quadraticCurveTo(bl, y2 - botH, bl + r, y2 - botH);
            ctx.lineTo(br - r, y2 - botH);
            ctx.quadraticCurveTo(br, y2 - botH, br, y2 - botH + r);
            ctx.lineTo(br, y2 - r);
            ctx.quadraticCurveTo(br, y2, br + r, y2);
            ctx.lineTo(x2 - r, y2);
            ctx.quadraticCurveTo(x2, y2, x2, y2 - r);
            ctx.lineTo(x2, y1 + r);
            ctx.quadraticCurveTo(x2, y1, x2 - r, y1);
            // Top notch protrusion
            ctx.lineTo(tr + r, y1);
            ctx.quadraticCurveTo(tr, y1, tr, y1 + r);
            ctx.lineTo(tr, y1 + topH - r);
            ctx.quadraticCurveTo(tr, y1 + topH, tr - r, y1 + topH);
            ctx.lineTo(tl + r, y1 + topH);
            ctx.quadraticCurveTo(tl, y1 + topH, tl, y1 + topH - r);
            ctx.lineTo(tl, y1 + r);
            ctx.quadraticCurveTo(tl, y1, tl - r, y1);
            ctx.closePath();

            ctx.fill("evenodd");
        }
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
        anchors.topMargin: root.layoutPreset === "side-card" ? 80 : 22
        anchors.verticalCenter: root.layoutPreset === "minimal-center" ? parent.verticalCenter : undefined
        anchors.verticalCenterOffset: root.layoutPreset === "minimal-center" ? -90 : 0
        spacing: 2

        Text {
            anchors.horizontalCenter: root.layoutPreset === "side-card" ? undefined : parent.horizontalCenter
            text: root.timeStr
            font.family: root.fontUI
            font.pixelSize: 44
            font.bold: true
            color: root.textColor
        }

        Text {
            anchors.horizontalCenter: root.layoutPreset === "side-card" ? undefined : parent.horizontalCenter
            text: root.dateStr
            font.family: root.fontUI
            font.pixelSize: 12
            color: root.subtextColor
        }
    }

    // ── Login Box (Avatar + Greeting + Password) ──────────────
    ColumnLayout {
        width: 320
        anchors.horizontalCenter: root.layoutPreset === "side-card" ? undefined : parent.horizontalCenter
        anchors.left: root.layoutPreset === "side-card" ? parent.left : undefined
        anchors.leftMargin: root.layoutPreset === "side-card" ? 40 : 0
        anchors.bottom: root.layoutPreset === "minimal-center" ? undefined : parent.bottom
        anchors.bottomMargin: root.layoutPreset === "side-card" ? 180 : 28
        anchors.verticalCenter: root.layoutPreset === "minimal-center" ? parent.verticalCenter : undefined
        anchors.verticalCenterOffset: root.layoutPreset === "minimal-center" ? 55 : 0
        spacing: 8

        RowLayout {
            Layout.alignment: root.layoutPreset === "side-card" ? Qt.AlignLeft : Qt.AlignHCenter
            spacing: 10

            Rectangle {
                Layout.preferredWidth: 42
                Layout.preferredHeight: 42
                radius: 21
                color: root.surfaceHighColor
                border.color: root.accentColor
                border.width: 2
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
                    font.pixelSize: 16
                    font.bold: true
                    color: root.accentColor
                }
            }

            ColumnLayout {
                spacing: 1
                Text {
                    text: "Welcome back, " + root.currentUser
                    font.family: root.fontUI
                    font.pixelSize: 13
                    font.bold: true
                    color: root.textColor
                }
                Text {
                    text: "Logging in to " + root.currentSessionName
                    font.family: root.fontMono
                    font.pixelSize: 10
                    color: root.subtextColor
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 42
            radius: 12
            color: root.surfaceHighColor
            border.color: root.errorMessage !== "" ? root.errorColor : (pwdInput.activeFocus ? root.accentColor : root.borderColor)
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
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
                        visible: !pwdInput.text
                        text: "Introduce tu contraseña..."
                        font.family: root.fontUI
                        font.pixelSize: 12
                        color: root.subtextColor
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    radius: 8
                    color: root.accentColor

                    Text {
                        anchors.centerIn: parent
                        text: "→"
                        font.pixelSize: 13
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

    // ── Bottom-Left: Session & User Switcher ──────────────────
    Row {
        anchors { left: parent.left; bottom: parent.bottom; margins: 26 }
        spacing: 8

        Rectangle {
            width: sessTxt.implicitWidth + 18
            height: 26
            radius: 8
            color: root.surfaceHighColor
            border.color: root.borderColor
            border.width: 1

            Text {
                id: sessTxt
                anchors.centerIn: parent
                text: "Sesión: " + root.currentSessionName
                font.family: root.fontMono
                font.pixelSize: 10
                color: root.textColor
            }

            MouseArea {
                anchors.fill: parent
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
            width: usrTxt.implicitWidth + 18
            height: 26
            radius: 8
            color: root.surfaceHighColor
            border.color: root.borderColor
            border.width: 1

            Text {
                id: usrTxt
                anchors.centerIn: parent
                text: "Usuario: " + root.currentUser
                font.family: root.fontMono
                font.pixelSize: 10
                color: root.subtextColor
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (typeof userModel !== "undefined" && userModel && userModel.rowCount() > 0) {
                        root.userIndex = (root.userIndex + 1) % userModel.rowCount();
                    }
                }
            }
        }
    }

    // ── Bottom-Right: Power Controls ──────────────────────────
    Row {
        anchors { right: parent.right; bottom: parent.bottom; margins: 26 }
        spacing: 8

        Repeater {
            model: [
                { id: "suspend", label: "Suspender" },
                { id: "reboot",  label: "Reiniciar" },
                { id: "power",   label: "Apagar"    }
            ]

            delegate: Rectangle {
                id: pwrBtn
                required property var modelData
                width: pwrLbl.implicitWidth + 16
                height: 26
                radius: 8
                color: pwrMouse.containsMouse ? root.accentColor : root.surfaceHighColor
                border.color: root.borderColor
                border.width: 1

                Text {
                    id: pwrLbl
                    anchors.centerIn: parent
                    text: pwrBtn.modelData.label
                    font.family: root.fontUI
                    font.pixelSize: 10
                    color: pwrMouse.containsMouse ? root.bgColor : root.textColor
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
