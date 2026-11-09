import QtQuick
import Quickshell
import "."

// ============================================================
// Twili Shell - ScreenBorder (Encapsulation Frame)
// Perimeter chassis is now rendered seamlessly as one continuous piece
// by Bar.qml's SeamlessBarShape (Brain_Shell Visual Engine).
// This eliminates layer desynchronization, 1px gaps, and corner clipping.
// ============================================================

Scope {
    id: root
    required property ShellScreen screen
}
