pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../"
import "../../components"
import "../../services"

// ============================================================
// Twili LockContent — Standalone Lock Screen UI (Zero FBOs)
// Can be hosted inside WlSessionLockSurface or a regular Window for testing.
// ============================================================

Rectangle {
    id: surfaceRoot
    color: Theme.background

    property bool locked: true
    property string userName: Quickshell.env("USER") || ""
    property string cacheDir: Quickshell.env("XDG_CACHE_HOME") || ((Quickshell.env("HOME") || "") ? ((Quickshell.env("HOME") || "") + "/.cache") : "")
    property string lockWallpaperPath: cacheDir ? ("file://" + cacheDir + "/twili/lock_wallpaper_blurred.png") : ""
    property bool isVideoWallpaper: /\.(mp4|webm|mkv)$/i.test(Theme.wallpaperPath || "")
    property bool isGifWallpaper: /\.gif$/i.test(Theme.wallpaperPath || "")
    property string sharpWallpaperPath: {
        const p = Theme.wallpaperPath || "";
        if (p !== "" && !/\.(mp4|webm|mkv|gif)$/i.test(p)) return "file://" + p;
        return cacheDir ? ("file://" + cacheDir + "/twili/lock_wallpaper.png") : surfaceRoot.lockWallpaperPath;
    }

    property string passwordText: ""
    property string errorMessage: ""
    property bool authenticating: false
    property bool capsLockOn: false
    property string dividerState: "idle" // "idle" | "auth" | "error"

    property string weatherTemp: ""
    property string weatherCond: ""
    property string kbLayout: ""

    property string hoursStr: String(new Date().getHours()).padStart(2, "0")
    property string minsStr: String(new Date().getMinutes()).padStart(2, "0")
    property string dateStr: ""

    property var activePlayer: null
    property bool isPlaying: false

    readonly property alias passwordInput: pwdField

    signal passwordEdited(string text)
    signal passwordSubmitted()
    signal capsLockToggled()

    function triggerShake(): void {
        shakeAnim.restart();
    }

    function focusPassword(): void {
        Qt.callLater(function() { pwdField.forceActiveFocus(); });
    }

    // 1. Sharp Base Wallpaper (~62% right side visible clean)
    Image {
        id: sharpBg
        property int fallbackStep: 0
        anchors.fill: parent
        source: {
            if (fallbackStep === 0) return surfaceRoot.sharpWallpaperPath;
            if (fallbackStep === 1 && surfaceRoot.cacheDir) return "file://" + surfaceRoot.cacheDir + "/twili/lock_wallpaper.png";
            return surfaceRoot.lockWallpaperPath;
        }
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
        cache: false
        onStatusChanged: {
            if (status === Image.Error && fallbackStep < 2) fallbackStep += 1;
        }
    }

    // Live wallpaper (video / gif) on the right side when locked
    AnimatedImage {
        anchors.fill: parent
        visible: surfaceRoot.isGifWallpaper
        playing: surfaceRoot.locked && surfaceRoot.isGifWallpaper
        source: surfaceRoot.isGifWallpaper ? ("file://" + Theme.wallpaperPath) : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }

    Loader {
        anchors.fill: parent
        active: surfaceRoot.locked && surfaceRoot.isVideoWallpaper
        sourceComponent: Component {
            Item {
                Component.onCompleted: {
                    const src = ("file://" + Theme.wallpaperPath).replace(/"/g, '\\"');
                    const qmlStr = 'import QtQuick; import QtMultimedia; Item { anchors.fill: parent; MediaPlayer { source: "'
                        + src + '"; loops: MediaPlayer.Infinite; videoOutput: vo; Component.onCompleted: play() } VideoOutput { id: vo; anchors.fill: parent; fillMode: VideoOutput.PreserveAspectCrop } }';
                    try { Qt.createQmlObject(qmlStr, this, "LockLiveVideo"); } catch (e) {}
                }
            }
        }
    }

    // 2. Left Frosted Split Panel (~38%) with pixel-aligned pre-blurred crop
    Item {
        id: leftPanel
        width: Math.max(400, parent.width * 0.38)
        height: parent.height
        clip: true

        Image {
            x: 0
            y: 0
            width: surfaceRoot.width
            height: surfaceRoot.height
            source: surfaceRoot.lockWallpaperPath
            fillMode: Image.PreserveAspectCrop
            asynchronous: false
            cache: false
        }

        Rectangle {
            anchors.fill: parent
            color: "#0e0e14"
            opacity: 0.46
        }

        Rectangle {
            width: 1
            height: parent.height
            anchors.right: parent.right
            color: surfaceRoot.dividerState === "error"
                ? Theme.error
                : (surfaceRoot.dividerState === "auth" ? Theme.accent : Qt.rgba(0.96, 0.96, 0.98, 0.14))
            Behavior on color { ColorAnimation { duration: 150 } }
        }

        // 3. Pure Floating Split-Glass Column (explicit horizontalCenter so nothing drifts)
        Column {
            anchors.centerIn: parent
            width: Math.min(340, parent.width * 0.82)
            spacing: 22

            // Hero Clock + Date + Weather (floating)
            Column {
                width: parent.width
                spacing: 6

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 4

                    Text {
                        anchors.baseline: minsText.baseline
                        text: surfaceRoot.hoursStr
                        font.family: Theme.fontMono
                        font.pixelSize: 80
                        font.bold: true
                        color: "#f4f4f8"
                    }
                    Text {
                        anchors.baseline: minsText.baseline
                        text: ":"
                        font.family: Theme.fontMono
                        font.pixelSize: 72
                        font.weight: Font.Light
                        color: "#c8c8d4"
                    }
                    Text {
                        id: minsText
                        text: surfaceRoot.minsStr
                        font.family: Theme.fontMono
                        font.pixelSize: 80
                        font.weight: Font.Light
                        color: Theme.accent
                    }
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: surfaceRoot.dateStr
                    font.family: Theme.fontDisplay
                    font.pixelSize: 13
                    color: "#dcdce6"
                }

                Text {
                    visible: surfaceRoot.weatherTemp !== ""
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: surfaceRoot.weatherTemp + (surfaceRoot.weatherCond ? (" · " + surfaceRoot.weatherCond) : "")
                    font.family: Theme.fontDisplay
                    font.pixelSize: 12
                    color: "#f0f0f6"
                }
            }

            // Identity + Minimalist PAM Input (floating)
            Column {
                id: authBlock
                width: parent.width
                spacing: 12

                property real shakeOffset: 0
                transform: Translate { x: authBlock.shakeOffset }

                SequentialAnimation {
                    id: shakeAnim
                    NumberAnimation { target: authBlock; property: "shakeOffset"; to: -8; duration: 30 }
                    NumberAnimation { target: authBlock; property: "shakeOffset"; to: 8; duration: 30 }
                    NumberAnimation { target: authBlock; property: "shakeOffset"; to: -5; duration: 30 }
                    NumberAnimation { target: authBlock; property: "shakeOffset"; to: 0; duration: 30 }
                }

                // 64x64 circular avatar
                Avatar {
                    anchors.horizontalCenter: parent.horizontalCenter
                    size: 64
                    borderWidth: 1.5
                    fallbackText: surfaceRoot.userName.slice(0, 1).toUpperCase()
                    fallbackBg: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: surfaceRoot.userName
                    font.family: Theme.fontDisplay
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                    color: "#f4f4f8"
                }

                // Translucent password pill (centered dots, no placeholder noise)
                Rectangle {
                    width: parent.width
                    height: 40
                    radius: 20
                    color: Qt.rgba(0, 0, 0, 0.28)
                    border.width: 1.5
                    border.color: surfaceRoot.errorMessage !== ""
                        ? Theme.error
                        : (pwdField.text.length > 0 ? Theme.accent : Qt.rgba(0.96, 0.96, 0.98, 0.30))

                    TextInput {
                        id: pwdField
                        objectName: "lock_password_input"
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        horizontalAlignment: TextInput.AlignHCenter
                        verticalAlignment: TextInput.AlignVCenter
                        echoMode: TextInput.Password
                        text: surfaceRoot.passwordText
                        font.family: Theme.fontDisplay
                        font.pixelSize: 14
                        color: "#f4f4f8"
                        clip: true
                        focus: true
                        enabled: !surfaceRoot.authenticating
                        onTextEdited: surfaceRoot.passwordEdited(text)
                        onAccepted: surfaceRoot.passwordSubmitted()
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_CapsLock) {
                                surfaceRoot.capsLockToggled();
                            }
                        }

                        Connections {
                            target: surfaceRoot
                            function onPasswordTextChanged(): void {
                                if (pwdField.text !== surfaceRoot.passwordText) {
                                    pwdField.text = surfaceRoot.passwordText;
                                }
                            }
                        }

                        Component.onCompleted: Qt.callLater(function() { pwdField.forceActiveFocus(); })
                    }
                }

                Text {
                    visible: surfaceRoot.capsLockOn || surfaceRoot.errorMessage !== ""
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: surfaceRoot.errorMessage !== "" ? surfaceRoot.errorMessage : "Caps Lock activo"
                    font.family: Theme.fontDisplay
                    font.pixelSize: 11
                    color: surfaceRoot.errorMessage !== "" ? Theme.error : Theme.accent
                }
            }

            // Compact Floating MPRIS Media (no box)
            Column {
                visible: surfaceRoot.activePlayer !== null && ((surfaceRoot.activePlayer.trackTitle || "") !== "" || surfaceRoot.isPlaying)
                width: parent.width
                spacing: 8

                RowLayout {
                    width: parent.width
                    spacing: 10

                    Rectangle {
                        Layout.preferredWidth: 40
                        Layout.preferredHeight: 40
                        radius: 8
                        color: Qt.rgba(0.96, 0.96, 0.98, 0.08)
                        clip: true

                        Image {
                            anchors.fill: parent
                            source: (surfaceRoot.activePlayer && surfaceRoot.activePlayer.trackArtUrl) ? surfaceRoot.activePlayer.trackArtUrl : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            Layout.fillWidth: true
                            text: (surfaceRoot.activePlayer && surfaceRoot.activePlayer.trackTitle) ? surfaceRoot.activePlayer.trackTitle : ""
                            font.family: Theme.fontDisplay
                            font.pixelSize: 12
                            font.bold: true
                            color: "#f4f4f8"
                            elide: Text.ElideRight
                        }
                        Text {
                            Layout.fillWidth: true
                            text: (surfaceRoot.activePlayer && surfaceRoot.activePlayer.trackArtist) ? surfaceRoot.activePlayer.trackArtist : ""
                            font.family: Theme.fontDisplay
                            font.pixelSize: 11
                            color: "#dcdce6"
                            elide: Text.ElideRight
                        }
                    }

                    RowLayout {
                        spacing: 8
                        Text {
                            text: "⏮"
                            font.pixelSize: 13
                            color: "#dcdce6"
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: if (surfaceRoot.activePlayer && surfaceRoot.activePlayer.canGoPrevious) surfaceRoot.activePlayer.previous()
                            }
                        }
                        Text {
                            text: surfaceRoot.isPlaying ? "⏸" : "▶"
                            font.pixelSize: 14
                            color: Theme.accent
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: if (surfaceRoot.activePlayer && surfaceRoot.activePlayer.canTogglePlaying) surfaceRoot.activePlayer.togglePlaying()
                            }
                        }
                        Text {
                            text: "⏭"
                            font.pixelSize: 13
                            color: "#dcdce6"
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: if (surfaceRoot.activePlayer && surfaceRoot.activePlayer.canGoNext) surfaceRoot.activePlayer.next()
                            }
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 2
                    radius: 1
                    color: Qt.rgba(0.96, 0.96, 0.98, 0.14)

                    Rectangle {
                        height: parent.height
                        radius: 1
                        color: Theme.accent
                        width: {
                            if (!surfaceRoot.activePlayer || !surfaceRoot.activePlayer.length || surfaceRoot.activePlayer.length <= 0) return 0;
                            const ratio = Math.max(0, Math.min(1, (surfaceRoot.activePlayer.position || 0) / surfaceRoot.activePlayer.length));
                            return parent.width * ratio;
                        }
                    }
                }
            }

            // Single-line telemetry (no box)
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                font.family: Theme.fontMono
                font.pixelSize: 11
                color: "#dcdce6"
                text: {
                    const parts = [];
                    if (BatteryService.hasBattery) parts.push((BatteryService.isCharging ? "⚡" : "") + BatteryService.batteryPercent + "%");
                    parts.push(NotificationService.count + (NotificationService.count === 1 ? " notif" : " notifs"));
                    if (surfaceRoot.kbLayout !== "") parts.push(surfaceRoot.kbLayout);
                    return parts.join(" · ");
                }
            }

            // Bottom Power Controls (Suspend, Reboot, Shutdown)
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 24

                Repeater {
                    model: [
                        { id: "suspend", label: "Suspender", cmd: ["systemctl", "suspend"] },
                        { id: "reboot",  label: "Reiniciar", cmd: ["systemctl", "reboot"] },
                        { id: "power",   label: "Apagar",    cmd: ["systemctl", "poweroff"] }
                    ]

                    delegate: Column {
                        id: pwrItem
                        required property var modelData
                        spacing: 5

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 36
                            height: 36
                            radius: 18
                            color: pwrMouse.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : Qt.rgba(0, 0, 0, 0.22)
                            border.width: 1
                            border.color: pwrMouse.containsMouse ? Theme.accent : Qt.rgba(0.96, 0.96, 0.98, 0.35)

                            Canvas {
                                anchors.centerIn: parent
                                width: 18
                                height: 18
                                property color strokeCol: pwrMouse.containsMouse ? Theme.accent : "#f4f4f8"
                                onStrokeColChanged: requestPaint()
                                onPaint: {
                                    const ctx = getContext("2d");
                                    ctx.clearRect(0, 0, width, height);
                                    ctx.strokeStyle = strokeCol;
                                    ctx.lineWidth = 1.7;
                                    ctx.lineCap = "round";
                                    const kind = pwrItem.modelData.id;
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
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Quickshell.execDetached(pwrItem.modelData.cmd)
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: pwrItem.modelData.label
                            font.family: Theme.fontDisplay
                            font.pixelSize: 10
                            color: "#dcdce6"
                        }
                    }
                }
            }
        }
    }
}
