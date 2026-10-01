import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

ShellRoot {
    id: root

    property var themeColors: ({})

    readonly property string colorsPath: {
        const xdg = Quickshell.env("XDG_CONFIG_HOME");
        if (xdg && xdg.length > 0) return xdg + "/quickshell/theme/colors.json";
        const home = Quickshell.env("HOME");
        if (home && home.length > 0) return home + "/.config/quickshell/theme/colors.json";
        return Quickshell.shellDir + "/theme/colors.json";
    }

    FileView {
        id: colorFile
        path: root.colorsPath
        watchChanges: true

        function reloadColors() {
            try {
                const raw = text();
                if (raw && raw.length > 0) {
                    root.themeColors = JSON.parse(raw);
                }
            } catch (e) {
                console.warn("Error parsing colors.json:", e);
            }
        }

        onFileChanged: {
            reload();
            reloadColors();
        }
        onLoaded: reloadColors()
    }

    Component.onCompleted: colorFile.reloadColors()

    PanelWindow {
        id: testWidget
        anchors {
            top: true
            right: true
        }
        margins {
            top: 24
            right: 24
        }
        implicitWidth: 320
        implicitHeight: 110
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            radius: 12
            color: root.themeColors.background || "#1a1520"
            border.color: root.themeColors.outline || "#7c757e"
            border.width: 2

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 8

                Text {
                    text: "Quickshell Theme Test"
                    color: root.themeColors.on_surface || "#ffffff"
                    font.bold: true
                    font.pixelSize: 13
                    Layout.alignment: Qt.AlignHCenter
                }

                RowLayout {
                    spacing: 12
                    Layout.alignment: Qt.AlignHCenter

                    Rectangle {
                        implicitWidth: 120
                        implicitHeight: 44
                        radius: 6
                        color: root.themeColors.background || "#000000"
                        border.color: root.themeColors.outline || "#ffffff"
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: root.themeColors.background || "N/A"
                            color: root.themeColors.on_surface || "#ffffff"
                            font.pixelSize: 11
                            font.bold: true
                        }
                    }

                    Rectangle {
                        implicitWidth: 120
                        implicitHeight: 44
                        radius: 6
                        color: root.themeColors.primary || "#7c4dff"

                        Text {
                            anchors.centerIn: parent
                            text: root.themeColors.primary || "N/A"
                            color: root.themeColors.on_primary || "#000000"
                            font.pixelSize: 11
                            font.bold: true
                        }
                    }
                }
            }
        }
    }
}
