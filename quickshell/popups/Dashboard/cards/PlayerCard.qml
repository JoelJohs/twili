import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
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

    readonly property string trackTitle: activePlayer?.trackTitle || I18n.t("no_media")
    readonly property string trackArtist: {
        if (!activePlayer) return I18n.t("play_media_hint");
        var a = activePlayer.trackArtists || activePlayer.trackArtist;
        if (!a) return activePlayer.identity || "";
        if (Array.isArray(a)) return a.join(", ");
        return a.toString();
    }
    readonly property string artUrl: activePlayer?.trackArtUrl || ""

    Connections {
        target: root.activePlayer
        function onPositionChanged() {
            if (!root.isSeeking && root.activePlayer) {
                root.trackPosition = root.activePlayer.position || 0;
            }
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.visible && root.isPlaying && (root.trackLength > 0) && !root.isSeeking
        onTriggered: {
            if (root.trackLength > 0) {
                root.trackPosition = Math.min(root.trackPosition + 1.0, root.trackLength);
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

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 8

        // Top/Center: Track Title and Artist
        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignHCenter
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

        // Center: Media Playback Controls
        RowLayout {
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
