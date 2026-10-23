import QtQuick
import Quickshell
import "./twili/theme"
import "./twili/services"
import "./twili/bar"
import "./twili/panels"

ShellRoot {
    id: root

    // Instantiate TopBar and PopupDismiss per connected screen (ScreenFrame retired in Spec 007)
    Variants {
        model: Quickshell.screens
        delegate: Component {
            Scope {
                required property var modelData

                TopBar {
                    id: topBar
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
