pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import Quickshell.Services.Mpris
import ".."
import "../services"
import "lock"

// ============================================================
// Twili LockScreen — Split-Glass Bento HUD (Zero FBOs)
// ============================================================

Scope {
    id: root
    signal shakeRequested()

    readonly property string userName: Quickshell.env("USER") || ""
    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string cacheDir: Quickshell.env("XDG_CACHE_HOME") || (homeDir ? (homeDir + "/.cache") : "")
    readonly property string lockWallpaperPath: cacheDir ? ("file://" + cacheDir + "/twili/lock_wallpaper_blurred.png") : ""
    readonly property bool isVideoWallpaper: /\.(mp4|webm|mkv)$/i.test(Theme.wallpaperPath || "")
    readonly property bool isGifWallpaper: /\.gif$/i.test(Theme.wallpaperPath || "")
    readonly property string sharpWallpaperPath: {
        const p = Theme.wallpaperPath || "";
        if (p !== "" && !/\.(mp4|webm|mkv|gif)$/i.test(p)) return "file://" + p;
        return cacheDir ? ("file://" + cacheDir + "/twili/lock_wallpaper.png") : root.lockWallpaperPath;
    }

    property string passwordText: ""
    property string errorMessage: ""
    property bool authenticating: false
    property string _pendingPassword: ""
    property bool capsLockOn: false
    property string dividerState: "idle" // "idle" | "auth" | "error"

    property string weatherTemp: ""
    property string weatherCond: ""
    property string kbLayout: ""

    property date nowDate: new Date()
    readonly property string hoursStr: String(nowDate.getHours()).padStart(2, "0")
    readonly property string minsStr: String(nowDate.getMinutes()).padStart(2, "0")
    readonly property string dateStr: {
        if (I18n.lang === "en") {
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

    readonly property var activePlayer: {
        if (!Mpris.players || !Mpris.players.values) return null;
        for (let i = 0; i < Mpris.players.values.length; i++) {
            const p = Mpris.players.values[i];
            if (p && p.playbackState === MprisPlaybackState.Playing) return p;
        }
        return Mpris.players.values.length > 0 ? Mpris.players.values[0] : null;
    }
    readonly property bool isPlaying: activePlayer ? (activePlayer.playbackState === MprisPlaybackState.Playing) : false

    function lock(): void {
        if (sessionLock.locked) return;
        root.passwordText = "";
        root.errorMessage = "";
        root.authenticating = false;
        root._pendingPassword = "";
        root.dividerState = "idle";
        root.nowDate = new Date();
        Theme.screenLocked = true;
        weatherView.reload();
        kbProc.running = true;
        sessionLock.locked = true;
    }

    function unlock(): void {
        pam.abort();
        sessionLock.locked = false;
        Theme.screenLocked = false;
        root.passwordText = "";
        root.errorMessage = "";
        root.authenticating = false;
        root._pendingPassword = "";
        root.dividerState = "idle";
    }

    function submitPassword(): void {
        if (root.authenticating) return;
        if (root.passwordText.length === 0) return;
        root.errorMessage = "";
        root.authenticating = true;
        root.dividerState = "auth";
        root._pendingPassword = root.passwordText;
        if (pam.active) {
            if (pam.responseRequired) {
                pam.respond(root._pendingPassword);
                root._pendingPassword = "";
            }
        } else if (!pam.start()) {
            root.authenticating = false;
            root.dividerState = "error";
            root.errorMessage = I18n.t("lock_pam_start_error");
            root._pendingPassword = "";
            dividerResetTimer.restart();
        }
    }

    Timer {
        interval: 1000
        running: sessionLock.locked
        repeat: true
        onTriggered: root.nowDate = new Date()
    }

    Timer {
        interval: 1000
        running: sessionLock.locked && root.isPlaying && root.activePlayer !== null
        repeat: true
        onTriggered: {
            if (root.activePlayer && root.activePlayer.positionChanged) {
                root.activePlayer.positionChanged();
            }
        }
    }

    Timer {
        id: dividerResetTimer
        interval: 600
        repeat: false
        onTriggered: root.dividerState = "idle"
    }

    FileView {
        id: weatherView
        path: root.cacheDir + "/twili/weather.json"
        onLoaded: {
            try {
                const data = JSON.parse(weatherView.text());
                root.weatherTemp = data.temp || "";
                root.weatherCond = data.condition || "";
            } catch (e) {
                root.weatherTemp = "";
            }
        }
        onLoadFailed: weatherRefreshProc.running = true
    }

    Process {
        id: weatherRefreshProc
        command: ["sh", "-c", "SCRIPT=\"${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/scripts/weather.sh\"; [ -x \"$SCRIPT\" ] && \"$SCRIPT\" >/dev/null 2>&1"]
        onExited: code => {
            if (code === 0) weatherView.reload();
        }
    }

    Process {
        id: kbProc
        command: ["sh", "-c", "hyprctl devices -j 2>/dev/null | jq -r '.keyboards[] | select(.main==true) | .active_keymap' | head -n1"]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = text.trim();
                if (/latin\s*american/i.test(raw)) root.kbLayout = "LATAM";
                else if (/spanish/i.test(raw)) root.kbLayout = "ES";
                else if (/english.*us/i.test(raw)) root.kbLayout = "US";
                else root.kbLayout = raw ? raw.split(" ")[0].slice(0, 8) : "";
            }
        }
    }

    PamContext {
        id: pam
        config: "login"
        user: root.userName

        onPamMessage: {
            if (pam.responseRequired && root._pendingPassword !== "") {
                pam.respond(root._pendingPassword);
                root._pendingPassword = "";
            }
        }

        onResponseRequiredChanged: {
            if (pam.responseRequired && root._pendingPassword !== "") {
                pam.respond(root._pendingPassword);
                root._pendingPassword = "";
            }
        }

        onCompleted: result => {
            root.authenticating = false;
            root._pendingPassword = "";
            if (result === PamResult.Success) {
                sessionLock.locked = false;
                Theme.screenLocked = false;
                root.passwordText = "";
                root.errorMessage = "";
                root.dividerState = "idle";
            } else {
                root.errorMessage = pam.message !== "" ? pam.message : I18n.t("lock_wrong_password");
                root.passwordText = "";
                root.dividerState = "error";
                dividerResetTimer.restart();
                root.shakeRequested();
            }
        }

        onError: err => {
            root.authenticating = false;
            root._pendingPassword = "";
            root.errorMessage = I18n.t("lock_pam_error") + ": " + PamError.toString(err);
            root.dividerState = "error";
            dividerResetTimer.restart();
            root.shakeRequested();
        }
    }

    // WlSessionLock.onLockedChanged does not report false on unlock (Quickshell 0.3.2); Theme.screenLocked does
    Connections {
        target: Theme
        function onScreenLockedChanged(): void {
            ShellState.screenLocked = Theme.screenLocked;
            Quickshell.execDetached(["twili", "wallpaper", Theme.screenLocked ? "pause" : "resume"]);
        }
    }

    WlSessionLock {
        id: sessionLock

        WlSessionLockSurface {
            id: lockSurface

            LockContent {
                id: lockContent
                anchors.fill: parent
                locked: sessionLock.locked
                userName: root.userName
                cacheDir: root.cacheDir
                lockWallpaperPath: root.lockWallpaperPath
                isVideoWallpaper: root.isVideoWallpaper
                isGifWallpaper: root.isGifWallpaper
                sharpWallpaperPath: root.sharpWallpaperPath
                passwordText: root.passwordText
                errorMessage: root.errorMessage
                authenticating: root.authenticating
                capsLockOn: root.capsLockOn
                dividerState: root.dividerState
                weatherTemp: root.weatherTemp
                weatherCond: root.weatherCond
                kbLayout: root.kbLayout
                hoursStr: root.hoursStr
                minsStr: root.minsStr
                dateStr: root.dateStr
                activePlayer: root.activePlayer
                isPlaying: root.isPlaying
                onPasswordEdited: function(txt) { root.passwordText = txt; }
                onPasswordSubmitted: root.submitPassword()
                onCapsLockToggled: root.capsLockOn = !root.capsLockOn
            }

            Connections {
                target: root
                function onShakeRequested(): void { lockContent.triggerShake(); }
            }
        }
    }
}
