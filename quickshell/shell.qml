import QtQuick
import Quickshell
import "./twili/theme"
import "./twili/services"
import "./twili/bar"
import "./twili/frame"

ShellRoot {
    id: root

    // Instantiate TopBar and ScreenFrame per connected screen
    Variants {
        model: Quickshell.screens
        delegate: Component {
            Scope {
                required property var modelData

                TopBar {
                    screen: modelData
                }

                ScreenFrame {
                    screen: modelData
                }
            }
        }
    }
}
