import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "../../../../"
import "../../../../services"
import "rows"

// ============================================================
// Twili Shell - LockBootPage (Bloqueo e inicio)
// Lockscreen layout preset, SDDM wallpaper picker, and SDDM sync.
// ============================================================

Item {
    id: root

    property bool sddmPickerOpen: false

    Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: contentCol.implicitHeight + 20
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: contentCol
            width: parent.width
            spacing: 12

            // ── 1. Lockscreen Preset ─────────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: lockCol.implicitHeight + 20
                radius: Theme.cornerRadius
                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04)

                ColumnLayout {
                    id: lockCol
                    anchors { fill: parent; margins: 10 }
                    spacing: 2

                    Text {
                        Layout.leftMargin: 10
                        Layout.bottomMargin: 4
                        text: I18n.lang === "es" ? "Pantalla de bloqueo" : "Lock screen"
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsLabel
                        font.bold: true
                        color: Theme.accent
                    }

                    SelectRow {
                        objectName: "lockscreen_preset"
                        label: I18n.lang === "es" ? "Estilo de la pantalla de bloqueo" : "Lock screen style"
                        description: I18n.lang === "es" ? "Se ve la próxima vez que bloquees" : "Shown the next time you lock"
                        currentValue: ConfigService.lockscreenPreset
                        options: [
                            { value: "notch-frame",     label: I18n.lang === "es" ? "Muesca" : "Notch",         icon: "󰍹" },
                            { value: "caelestia-bento", label: I18n.lang === "es" ? "Completo" : "Full",         icon: "󰕰" },
                            { value: "minimal-center",  label: I18n.lang === "es" ? "Minimalista" : "Minimal",   icon: "󰌾" },
                            { value: "side-card",       label: I18n.lang === "es" ? "Lateral" : "Side card",     icon: "󰕮" }
                        ]
                        onSelected: function(v) { ConfigService.setLockscreenPreset(v); }
                    }
                }
            }

            // ── 2. Login Screen (SDDM) ───────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: sddmCol.implicitHeight + 20
                radius: Theme.cornerRadius
                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04)

                ColumnLayout {
                    id: sddmCol
                    anchors { fill: parent; margins: 10 }
                    spacing: 8

                    Text {
                        Layout.leftMargin: 10
                        text: I18n.lang === "es" ? "Pantalla de inicio de sesión" : "Login screen"
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsLabel
                        font.bold: true
                        color: Theme.accent
                    }

                    // Preview + Wallpaper chooser
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 10
                        Layout.rightMargin: 10
                        spacing: 12

                        ClippingRectangle {
                            Layout.preferredWidth: 104
                            Layout.preferredHeight: 58
                            radius: Theme.radiusM
                            color: Theme.surfaceLow

                            Image {
                                anchors.fill: parent
                                source: {
                                    var cacheDir = Quickshell.env("XDG_CACHE_HOME") || ((Quickshell.env("HOME") || "") + "/.cache");
                                    return "file://" + cacheDir + "/twili/sddm_wallpaper_blurred.png";
                                }
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: false
                                sourceSize: Qt.size(208, 116)
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                text: I18n.lang === "es" ? "Fondo de inicio de sesión" : "Login wallpaper"
                                font.family: Theme.fontDisplay
                                font.pixelSize: Theme.fsLabel
                                font.weight: Font.Medium
                                color: Theme.textPrimary
                            }

                            Text {
                                Layout.fillWidth: true
                                text: ConfigService.sddmWallpaperPath
                                    ? ConfigService.sddmWallpaperPath.split("/").pop()
                                    : (I18n.lang === "es" ? "Usa el fondo actual del escritorio" : "Follows current desktop wallpaper")
                                font.family: Theme.fontDisplay
                                font.pixelSize: Theme.fsCaption
                                color: Theme.textMuted
                                elide: Text.ElideRight
                            }
                        }
                    }

                    ButtonRow {
                        objectName: "sddm_wallpaper"
                        label: I18n.lang === "es" ? "Elegir fondo del catálogo" : "Pick wallpaper from library"
                        buttonText: root.sddmPickerOpen ? (I18n.lang === "es" ? "Cerrar" : "Close") : (I18n.lang === "es" ? "Elegir" : "Choose")
                        onTriggered: root.sddmPickerOpen = !root.sddmPickerOpen
                    }

                    ButtonRow {
                        visible: ConfigService.sddmWallpaperPath !== ""
                        label: I18n.lang === "es" ? "Seguir el fondo del escritorio" : "Follow desktop wallpaper"
                        buttonText: I18n.lang === "es" ? "Restablecer" : "Reset"
                        onTriggered: ConfigService.setSddmWallpaper("")
                    }

                    // Inline wallpaper library picker
                    Rectangle {
                        visible: root.sddmPickerOpen
                        Layout.fillWidth: true
                        Layout.leftMargin: 10
                        Layout.rightMargin: 10
                        Layout.preferredHeight: 150
                        radius: Theme.radiusM
                        color: Theme.surfaceContainer

                        ListView {
                            anchors.fill: parent
                            anchors.margins: 6
                            clip: true
                            spacing: 2
                            model: WallpaperService.wallpapers

                            delegate: Rectangle {
                                id: wpRow
                                required property var modelData
                                readonly property bool isSel: ConfigService.sddmWallpaperPath === (modelData.path || "")
                                width: ListView.view ? ListView.view.width : 200
                                height: 28
                                radius: Theme.radiusS
                                color: isSel ? Theme.accent : (wpHov.hovered ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08) : "transparent")

                                Text {
                                    anchors { left: parent.left; right: parent.right; leftMargin: 8; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                    text: wpRow.modelData.name || (wpRow.modelData.path || "").split("/").pop()
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: Theme.fsCaption
                                    color: wpRow.isSel ? Theme.textOnPrimary : Theme.textPrimary
                                    elide: Text.ElideRight
                                }

                                HoverHandler { id: wpHov; cursorShape: Qt.PointingHandCursor }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        ConfigService.setSddmWallpaper(wpRow.modelData.path || "");
                                        root.sddmPickerOpen = false;
                                    }
                                }
                            }
                        }
                    }

                    ButtonRow {
                        objectName: "sddm_sync"
                        label: I18n.lang === "es" ? "Sincronizar pantalla de inicio" : "Sync login screen"
                        description: I18n.lang === "es" ? "Copia el tema, el fondo y tu avatar a SDDM (pedirá contraseña)" : "Copies theme, wallpaper, and avatar to SDDM (asks for password)"
                        buttonText: I18n.lang === "es" ? "Sincronizar" : "Sync"
                        buttonIcon: "󰑓"
                        onTriggered: ConfigService.syncSddmTheme()
                    }
                }
            }
        }
    }
}
