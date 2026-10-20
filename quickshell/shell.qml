import QtQuick
import Quickshell
import "./twili/theme"
import "./twili/services"
import "./twili/bar"
import "./twili/frame"
import "./twili/panels"

ShellRoot {
    id: root

    // Instantiate TopBar, ScreenFrame, and PopupDismiss per connected screen
    Variants {
        model: Quickshell.screens
        delegate: Component {
            Scope {
                required property var modelData

                TopBar {
                    id: topBar
                    screen: modelData
                }

                ScreenFrame {
                    screen: modelData
                }

                PopupDismiss {
                    screen: modelData
                    active: topBar.isExpanded
                    onDismissRequested: topBar.close()
                }
            }
        }
    }
}
