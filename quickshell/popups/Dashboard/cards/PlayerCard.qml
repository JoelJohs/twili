import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import "../../../"
import "../../../services"

// ============================================================
// Twili Shell - Bento PlayerCard
// Immersive album art cover, centered controls, scrubber and 16 CAVA bars.
// Matches Brain_Shell reference layout.
// ============================================================

Rectangle {
    id: root

    radius: Theme.cornerRadius
    color: Theme.cardBackground
    border.color: Theme.cardBorder
    border.width: 1
    clip: true

    readonly property var activePlayer: {
        if (!Mpris.players || !Mpris.players.values) return null;
        for (var i = 0; i < Mpris.players.values.length; i++) {
            var p = Mpris.players.values[i];
            if (p && p.playbackState === MprisPlaybackState.Playing) return p;
        }
        return (Mpris.players.values.length > 0) ? Mpris.players.values[0] : null;
    }

    readonly property bool hasMedia: activePlayer !== null
    readonly property bool isPlaying: hasMedia ? (activePlayer.playbackState === MprisPlaybackState.Playing) : false
    readonly property real trackLength: activePlayer ? (activePlayer.length || 0) : 0
    property real trackPosition: activePlayer ? (activePlayer.position || 0) : 0
    property bool isSeeking: false
    property bool lyricsMode: false
    property var lyricsLines: []
    property string plainLyrics: ""
    property bool lyricsSynced: false
    property bool lyricsLoading: false
    property string _lastLyricsKey: ""

    readonly property string trackTitle: activePlayer?.trackTitle || I18n.t("no_media")
    readonly property string trackArtist: {
        if (!activePlayer) return I18n.t("play_media_hint");
        var a = activePlayer.trackArtists || activePlayer.trackArtist;
        if (!a) return activePlayer.identity || "";
        if (Array.isArray(a)) return a.join(", ");
        return a.toString();
    }
    readonly property string artUrl: activePlayer?.trackArtUrl || ""
    readonly property int activeLyricIndex: {
        if (!root.lyricsSynced || root.lyricsLines.length === 0) return -1;
        var posMs = root.trackPosition * 1000;
        var idx = -1;
        for (var i = 0; i < root.lyricsLines.length; i++) {
            if (root.lyricsLines[i].time_ms <= posMs) idx = i;
            else break;
        }
        return idx;
    }

    function fetchLyricsForTrack(): void {
        if (!root.hasMedia || !root.trackTitle || !root.trackArtist || root.trackTitle === I18n.t("no_media")) {
            root._lastLyricsKey = "";
            root.lyricsLines = [];
            root.plainLyrics = "";
            root.lyricsSynced = false;
            return;
        }
        var key = root.trackArtist + "\0" + root.trackTitle;
        if (key === root._lastLyricsKey) return;
        root._lastLyricsKey = key;
        root.lyricsLoading = true;
        var args = ["twili", "lyrics", "--artist", root.trackArtist, "--title", root.trackTitle];
        if (root.trackLength > 0) {
            args.push("--duration", String(Math.round(root.trackLength)));
        }
        lyricsProc.running = false;
        lyricsProc.command = args;
        lyricsProc.running = true;
    }

    onTrackTitleChanged: root.fetchLyricsForTrack()
    onTrackArtistChanged: root.fetchLyricsForTrack()
    Component.onCompleted: root.fetchLyricsForTrack()

    Process {
        id: lyricsProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.lyricsLoading = false;
                try {
                    var parsed = JSON.parse(text);
                    root.lyricsSynced = Boolean(parsed.synced);
                    root.lyricsLines = Array.isArray(parsed.lines) ? parsed.lines : [];
                    root.plainLyrics = parsed.plain || "";
                } catch (e) {
                    root.lyricsSynced = false;
                    root.lyricsLines = [];
                    root.plainLyrics = "";
                }
            }
        }
    }

    Connections {
        target: root.activePlayer
        function onPositionChanged() {
            if (!root.isSeeking && root.activePlayer) {
                root.trackPosition = root.activePlayer.position || 0;
            }
        }
    }

    Timer {
        interval: (root.lyricsMode && root.lyricsSynced) ? 250 : 1000
        repeat: true
        running: root.visible && root.isPlaying && (root.trackLength > 0) && !root.isSeeking
        onTriggered: {
            if (root.trackLength > 0) {
                var step = (root.lyricsMode && root.lyricsSynced) ? 0.25 : 1.0;
                root.trackPosition = Math.min(root.trackPosition + step, root.trackLength);
            }
        }
    }

    function formatTime(sec: real): string {
        if (!sec || isNaN(sec) || sec <= 0) return "0:00";
        var total = Math.floor(sec);
        var m = Math.floor(total / 60);
        var s = total % 60;
        return m + ":" + (s < 10 ? "0" + s : s);
    }

    // ── Full-Bleed Blurred Cover Art Background ───────────────
    Image {
        id: bgArt
        anchors.fill: parent
        source: root.artUrl
        fillMode: Image.PreserveAspectCrop
        visible: status === Image.Ready && root.artUrl.length > 0
        opacity: 0.35
    }

    // Dark Gradient Overlay for optimal contrast
    Rectangle {
        anchors.fill: parent
        color: root.artUrl.length > 0 ? Qt.rgba(0, 0, 0, 0.45) : "transparent"
    }

    // ── Lyrics View Toggle Button ─────────────────────────────
    Rectangle {
        id: lyricsToggleBtn
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 10
        z: 5
        width: 28
        height: 28
        radius: 14
        color: root.lyricsMode
               ? Theme.accent
               : (lyricsToggleMouse.containsMouse ? Theme.surfaceHigh : Theme.surfaceContainer)
        border.color: root.lyricsMode ? Theme.accent : Theme.cardBorder
        border.width: 1

        Text {
            anchors.centerIn: parent
            font.family: Theme.iconFont
            font.pixelSize: 13
            text: "󰲸"
            color: root.lyricsMode ? Theme.textOnPrimary : Theme.textPrimary
        }

        MouseArea {
            id: lyricsToggleMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.lyricsMode = !root.lyricsMode
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 8

        // Top/Center: Track Title and Artist
        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignHCenter
            Layout.rightMargin: 32
            spacing: 2

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: root.trackTitle
                font.family: Theme.fontDisplay
                font.pixelSize: 15
                font.bold: true
                color: Theme.textPrimary
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: root.trackArtist
                font.family: Theme.fontDisplay
                font.pixelSize: 11
                color: Theme.textSecondary
                elide: Text.ElideRight
            }
        }

        // Center A: Synchronized / Plain Lyrics View
        Rectangle {
            visible: root.lyricsMode
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 10
            color: Theme.surfaceLow
            border.color: Theme.cardBorder
            border.width: 1
            clip: true

            ListView {
                id: lyricsList
                anchors.fill: parent
                anchors.margins: 8
                visible: root.lyricsSynced && root.lyricsLines.length > 0
                clip: true
                spacing: 6
                highlightMoveDuration: 220
                highlightRangeMode: ListView.ApplyRange
                preferredHighlightBegin: height * 0.35
                preferredHighlightEnd: height * 0.55
                currentIndex: root.activeLyricIndex
                model: root.lyricsLines

                delegate: Item {
                    id: lyricRow
                    required property var modelData
                    required property int index
                    readonly property bool isActive: root.activeLyricIndex === lyricRow.index

                    width: lyricsList.width
                    height: lyricText.implicitHeight + 8

                    RowLayout {
                        anchors.fill: parent
                        spacing: 8

                        Rectangle {
                            Layout.preferredWidth: 3
                            Layout.preferredHeight: 16
                            radius: 2
                            color: Theme.accent
                            visible: lyricRow.isActive
                        }

                        Text {
                            id: lyricText
                            Layout.fillWidth: true
                            text: lyricRow.modelData.text || "♪"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 12
                            font.bold: lyricRow.isActive
                            color: lyricRow.isActive ? Theme.textPrimary : Theme.textSecondary
                            opacity: lyricRow.isActive ? 1.0 : 0.55
                            wrapMode: Text.WordWrap
                            scale: lyricRow.isActive ? 1.04 : 1.0
                            transformOrigin: Item.Left

                            Behavior on scale {
                                NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: (root.activePlayer && root.activePlayer.canSeek) ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            if (root.activePlayer && root.activePlayer.canSeek) {
                                var targetSec = lyricRow.modelData.time_ms / 1000.0;
                                root.trackPosition = targetSec;
                                root.activePlayer.position = targetSec;
                            }
                        }
                    }
                }
            }

            Flickable {
                anchors.fill: parent
                anchors.margins: 10
                visible: !root.lyricsSynced && root.plainLyrics.length > 0
                contentWidth: width
                contentHeight: plainText.implicitHeight
                clip: true

                Text {
                    id: plainText
                    width: parent.width
                    text: root.plainLyrics
                    font.family: Theme.fontDisplay
                    font.pixelSize: 12
                    color: Theme.textSecondary
                    wrapMode: Text.WordWrap
                    lineHeight: 1.3
                }
            }

            Text {
                anchors.centerIn: parent
                visible: !root.lyricsSynced && root.plainLyrics.length === 0
                text: root.lyricsLoading ? "Buscando letras..." : "Sin letras disponibles"
                font.family: Theme.fontDisplay
                font.pixelSize: 12
                color: Theme.textSecondary
            }
        }

        // Center B: Media Playback Controls
        RowLayout {
            visible: !root.lyricsMode
            Layout.alignment: Qt.AlignHCenter
            spacing: 16

            // Previous
            Rectangle {
                implicitWidth: 32
                implicitHeight: 32
                radius: 16
                color: prevM.containsMouse ? Qt.rgba(1, 1, 1, 0.15) : "transparent"
                Text {
                    anchors.centerIn: parent
                    font.family: "Symbols Nerd Font"
                    font.pixelSize: 14
                    color: root.hasMedia ? Theme.textPrimary : Theme.textMuted
                    text: "󰒮"
                }
                MouseArea {
                    id: prevM
                    anchors.fill: parent
                    hoverEnabled: root.hasMedia
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (root.activePlayer && root.activePlayer.canGoPrevious) root.activePlayer.previous()
                }
            }

            // Play / Pause Circle
            Rectangle {
                implicitWidth: 40
                implicitHeight: 40
                radius: 20
                color: Qt.rgba(1, 1, 1, 0.2)
                border.color: Qt.rgba(1, 1, 1, 0.3)
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    font.family: "Symbols Nerd Font"
                    font.pixelSize: 18
                    color: Theme.textPrimary
                    text: root.isPlaying ? "󰏤" : "󰐊"
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.activePlayer && root.activePlayer.canControl) {
                            root.activePlayer.playPause();
                        }
                    }
                }
            }

            // Next
            Rectangle {
                implicitWidth: 32
                implicitHeight: 32
                radius: 16
                color: nextM.containsMouse ? Qt.rgba(1, 1, 1, 0.15) : "transparent"
                Text {
                    anchors.centerIn: parent
                    font.family: "Symbols Nerd Font"
                    font.pixelSize: 14
                    color: root.hasMedia ? Theme.textPrimary : Theme.textMuted
                    text: "󰒭"
                }
                MouseArea {
                    id: nextM
                    anchors.fill: parent
                    hoverEnabled: root.hasMedia
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (root.activePlayer && root.activePlayer.canGoNext) root.activePlayer.next()
                }
            }
        }

        // Timeline Progress Scrubber
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: root.formatTime(root.trackPosition)
                font.family: Theme.fontMono
                font.pixelSize: 10
                color: Theme.textMuted
            }

            Rectangle {
                id: scrubBar
                Layout.fillWidth: true
                implicitHeight: 4
                radius: 2
                color: Qt.rgba(Theme.cardBorder.r, Theme.cardBorder.g, Theme.cardBorder.b, 0.35)

                Rectangle {
                    height: parent.height
                    radius: parent.radius
                    color: Theme.accent
                    width: (root.trackLength > 0) ? Math.min(parent.width, Math.max(0, parent.width * (root.trackPosition / root.trackLength))) : 0
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (root.activePlayer && root.activePlayer.canSeek && root.trackLength > 0) {
                            var pct = Math.max(0, Math.min(1, mouse.x / scrubBar.width));
                            var newPos = pct * root.trackLength;
                            root.trackPosition = newPos;
                            root.activePlayer.position = newPos;
                        }
                    }
                }
            }

            Text {
                text: root.formatTime(root.trackLength)
                font.family: Theme.fontMono
                font.pixelSize: 10
                color: Theme.textMuted
            }
        }

        // ── 16 CAVA Spectrum Bars at the Base ─────────────────
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 24
            spacing: 4

            Repeater {
                model: 16
                delegate: Item {
                    required property int index
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Rectangle {
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.max(2, Math.min(10, parent.width - 2))
                        radius: width / 2
                        color: Theme.accent
                        opacity: CavaService.isAudioActive ? 0.9 : 0.2

                        readonly property real rawVal: (CavaService.values && CavaService.values.length > index) ? CavaService.values[index] : 0
                        readonly property real targetH: CavaService.isAudioActive ? Math.max(2, Math.min(parent.height, (rawVal / 100.0) * parent.height)) : 0

                        height: targetH

                        Behavior on height {
                            NumberAnimation { duration: 60; easing.type: Easing.OutQuad }
                        }
                    }
                }
            }
        }
    }
}
