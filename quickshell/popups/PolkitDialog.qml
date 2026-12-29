import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import ".."
import "../services"

// ============================================================
// Twili Shell - PolkitDialog (In-Notch Center Island Auth Prompt, 41.1)
// Born directly from centerNotch via Bar.qml (no separate window/card).
// Security:
// - Password never leaves pwInput except directly to flow.submit(secret).
// - Field is cleared immediately on submit, cancel, failure, close and destruction.
// - No logging, no IPC, no global secret properties.
// ============================================================

Item {
    id: root
    objectName: "polkit_panel"

    property var flow: PolkitService.flow
    property bool active: PolkitService.active

    property bool verifying: false
    property bool showPassword: false
    property bool showDetails: false
    property string errorText: ""

    readonly property int preferredHeight: Math.min(460, mainCol.implicitHeight + 28)

    readonly property string identityLabel: {
        if (!root.flow) return Quickshell.env("USER") || "";
        var id = root.flow.selectedIdentity;
        if (id) {
            if (id.displayName && String(id.displayName).trim() !== "") return String(id.displayName);
            if (id.username && String(id.username).trim() !== "") return String(id.username);
        }
        return Quickshell.env("USER") || "";
    }

    readonly property string resolvedIcon: {
        if (!root.flow || !root.flow.iconName) return "";
        return Quickshell.iconPath(String(root.flow.iconName), true) || "";
    }

    readonly property string programLabel: {
        if (!root.flow || !root.flow.actionId) return "";
        var parts = String(root.flow.actionId).split(".");
        if (parts.length >= 2) {
            var name = parts[parts.length - 2];
            if (name && name !== "policykit" && name !== "freedesktop") {
                return name.charAt(0).toUpperCase() + name.slice(1);
            }
        }
        return "";
    }

    readonly property bool isEchoVisible: root.showPassword || Boolean(root.flow && root.flow.responseVisible)
    readonly property bool canSubmit: root.active && !root.verifying && root.flow !== null && Boolean(root.flow.isResponseRequired)

    function clearInput(): void {
        pwInput.text = "";
    }

    function resetState(): void {
        root.verifying = false;
        root.showPassword = false;
        root.showDetails = false;
        root.errorText = "";
        root.clearInput();
        if (root.active) {
            Qt.callLater(function() {
                if (root.active) pwInput.forceActiveFocus();
            });
        }
    }

    function submitResponse(): void {
        if (!root.canSubmit) return;
        var secret = pwInput.text;
        // Clear input immediately before sending so secret is never retained in UI memory
        pwInput.text = "";
        root.verifying = true;
        root.errorText = "";
        root.flow.submit(secret);
    }

    function cancelFlow(): void {
        root.clearInput();
        root.verifying = false;
        root.errorText = "";
        if (root.flow && typeof root.flow.cancelAuthenticationRequest === "function") {
            root.flow.cancelAuthenticationRequest();
        }
    }

    onFlowChanged: root.resetState()

    onActiveChanged: {
        if (root.active) {
            root.resetState();
        } else {
            root.clearInput();
            root.verifying = false;
            root.errorText = "";
        }
    }

    Component.onDestruction: root.clearInput()

    // Escape must still cancel even while pwInput is disabled during verification (42.2)
    Shortcut {
        enabled: root.active
        sequence: "Escape"
        onActivated: root.cancelFlow()
    }

    Connections {
        target: root.flow
        ignoreUnknownSignals: true

        function onAuthenticationFailed() {
            root.verifying = false;
            root.clearInput();
            root.errorText = I18n.lang === "es"
                ? "Contraseña incorrecta. Inténtalo de nuevo."
                : "Incorrect password. Try again.";
            Qt.callLater(function() {
                if (root.active) pwInput.forceActiveFocus();
            });
        }

        function onAuthenticationSucceeded() {
            root.verifying = false;
            root.clearInput();
            root.errorText = "";
        }

        function onAuthenticationRequestCancelled() {
            root.verifying = false;
            root.clearInput();
            root.errorText = "";
        }

        function onIsResponseRequiredChanged() {
            if (root.flow && root.flow.isResponseRequired) {
                root.verifying = false;
                Qt.callLater(function() {
                    if (root.active) pwInput.forceActiveFocus();
                });
            }
        }
    }

    ColumnLayout {
        id: mainCol
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 18
        anchors.rightMargin: 18
        anchors.topMargin: 14
        spacing: 10

        // ── Header: Program icon + title + user badge ────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Rectangle {
                Layout.preferredWidth: 32
                Layout.preferredHeight: 32
                radius: Theme.radiusM
                color: Theme.cardBackground

                IconImage {
                    anchors.centerIn: parent
                    width: 20
                    height: 20
                    visible: root.resolvedIcon !== ""
                    source: root.resolvedIcon
                }

                Text {
                    anchors.centerIn: parent
                    visible: root.resolvedIcon === ""
                    text: "󰌾"
                    font.family: Theme.iconFont
                    font.pixelSize: 16
                    color: Theme.accent
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    Layout.fillWidth: true
                    text: root.programLabel !== ""
                        ? (root.programLabel + " · " + (I18n.lang === "es" ? "Permiso requerido" : "Permission required"))
                        : (I18n.lang === "es" ? "Autenticación requerida" : "Authentication required")
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.fsTitle
                    font.bold: true
                    color: Theme.textPrimary
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    visible: root.identityLabel !== ""
                    text: (I18n.lang === "es" ? "Usuario: " : "User: ") + root.identityLabel
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.fsCaption
                    color: Theme.textSecondary
                    elide: Text.ElideRight
                }
            }
        }

        // ── Request Message (full plain text, scrollable past 6 lines, no ellipsis) ──
        Item {
            id: msgContainer
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(msgTxt.implicitHeight, 120)
            visible: msgTxt.text !== ""

            readonly property bool overflows: msgFlick.contentHeight > msgFlick.height

            Flickable {
                id: msgFlick
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.rightMargin: msgContainer.overflows ? 10 : 0
                contentWidth: width
                contentHeight: msgTxt.implicitHeight
                clip: true
                interactive: msgContainer.overflows
                boundsBehavior: Flickable.StopAtBounds

                Text {
                    id: msgTxt
                    objectName: "polkit_message"
                    width: msgFlick.width
                    text: (root.flow && root.flow.message) ? String(root.flow.message) : ""
                    textFormat: Text.PlainText
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.fsBody
                    color: Theme.textPrimary
                    wrapMode: Text.WordWrap
                }
            }

            // Visible scrollbar indicator whenever the message overflows (43.1)
            Rectangle {
                id: msgScrollTrack
                objectName: "polkit_message_scrollbar"
                visible: msgContainer.overflows
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                width: 4
                radius: width / 2
                color: Qt.rgba(Theme.textSecondary.r, Theme.textSecondary.g, Theme.textSecondary.b, 0.18)

                Rectangle {
                    id: msgScrollThumb
                    anchors.left: parent.left
                    anchors.right: parent.right
                    radius: width / 2
                    color: Qt.rgba(Theme.textSecondary.r, Theme.textSecondary.g, Theme.textSecondary.b, 0.65)
                    height: Math.max(24, Math.min(parent.height, msgFlick.visibleArea.heightRatio * parent.height))
                    y: Math.max(0, Math.min(parent.height - height, msgFlick.visibleArea.yPosition * parent.height))
                }
            }
        }

        // ── Supplementary message (info or error from PAM/polkit, plain text) ──
        Text {
            objectName: "polkit_supplementary"
            Layout.fillWidth: true
            visible: Boolean(root.flow && root.flow.supplementaryMessage && String(root.flow.supplementaryMessage).trim() !== "")
            text: (root.flow && root.flow.supplementaryMessage) ? String(root.flow.supplementaryMessage) : ""
            textFormat: Text.PlainText
            font.family: Theme.fontDisplay
            font.pixelSize: Theme.fsCaption
            color: (root.flow && root.flow.supplementaryIsError) ? Theme.error : Theme.textSecondary
            wrapMode: Text.WordWrap
        }

        // ── Password / Response Field ────────────────────────
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 38
            radius: Theme.radiusM
            color: Theme.cardBackground
            border.width: 1
            border.color: root.errorText !== ""
                ? Theme.error
                : (pwInput.activeFocus ? Theme.accent : Theme.islandSurfaceBorder)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 8
                spacing: 8

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Text {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        visible: pwInput.text === ""
                        text: {
                            if (root.flow && root.flow.inputPrompt && String(root.flow.inputPrompt).trim() !== "") {
                                return String(root.flow.inputPrompt).replace(/:\s*$/, "");
                            }
                            return I18n.lang === "es" ? "Contraseña" : "Password";
                        }
                        textFormat: Text.PlainText
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsLabel
                        color: Theme.textMuted
                        elide: Text.ElideRight
                    }

                    TextInput {
                        id: pwInput
                        objectName: "polkit_password_input"
                        anchors.fill: parent
                        verticalAlignment: TextInput.AlignVCenter
                        enabled: !root.verifying
                        color: Theme.textPrimary
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsLabel
                        echoMode: root.isEchoVisible ? TextInput.Normal : TextInput.Password
                        selectByMouse: true
                        clip: true
                        focus: true
                        Accessible.role: Accessible.EditableText
                        Accessible.name: I18n.lang === "es" ? "Contraseña de autorización" : "Authorization password"

                        onTextChanged: {
                            if (text !== "" && root.errorText !== "") root.errorText = "";
                        }

                        Keys.onReturnPressed: function(ev) {
                            root.submitResponse();
                            ev.accepted = true;
                        }
                        Keys.onEnterPressed: function(ev) {
                            root.submitResponse();
                            ev.accepted = true;
                        }
                        Keys.onEscapePressed: function(ev) {
                            root.cancelFlow();
                            ev.accepted = true;
                        }
                    }
                }

                // Eye toggle (hidden when polkit explicitly marks responseVisible)
                Rectangle {
                    visible: !(root.flow && root.flow.responseVisible)
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 26
                    radius: height / 2
                    color: eyeHover.hovered ? Theme.itemHover : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: root.showPassword ? "󰈈" : "󰈉"
                        font.family: Theme.iconFont
                        font.pixelSize: 14
                        color: root.showPassword ? Theme.accent : Theme.textSecondary
                    }

                    HoverHandler { id: eyeHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.showPassword = !root.showPassword;
                            pwInput.forceActiveFocus();
                        }
                    }
                }
            }
        }

        // ── Inline Error Text ────────────────────────────────
        Text {
            objectName: "polkit_error_text"
            Layout.fillWidth: true
            visible: root.errorText !== ""
            text: root.errorText
            font.family: Theme.fontDisplay
            font.pixelSize: Theme.fsCaption
            font.weight: Font.Medium
            color: Theme.error
            wrapMode: Text.WordWrap
        }

        // ── Collapsible Details (actionId) ───────────────────
        ColumnLayout {
            Layout.fillWidth: true
            visible: Boolean(root.flow && root.flow.actionId && String(root.flow.actionId).trim() !== "")
            spacing: 4

            Item {
                Layout.fillWidth: true
                implicitHeight: 20

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.showDetails ? "▾" : "▸"
                        font.pixelSize: Theme.fsCaption
                        color: Theme.textSecondary
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: I18n.lang === "es" ? "Detalles" : "Details"
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsCaption
                        color: Theme.textSecondary
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.showDetails = !root.showDetails
                }
            }

            Rectangle {
                visible: root.showDetails
                Layout.fillWidth: true
                implicitHeight: actionIdTxt.implicitHeight + 10
                radius: Theme.radiusS
                color: Theme.surfaceLow

                Text {
                    id: actionIdTxt
                    objectName: "polkit_action_id"
                    anchors.fill: parent
                    anchors.margins: 5
                    text: (root.flow && root.flow.actionId) ? String(root.flow.actionId) : ""
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fsCaption
                    color: Theme.textSecondary
                    wrapMode: Text.WrapAnywhere
                }
            }
        }

        // ── Action Buttons: Cancel & Authorize ───────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Item { Layout.fillWidth: true }

            Rectangle {
                Layout.preferredWidth: Math.max(88, cancelLbl.implicitWidth + 24)
                Layout.preferredHeight: 34
                radius: Theme.radiusM
                Accessible.role: Accessible.Button
                Accessible.name: cancelLbl.text
                color: cancelHover.hovered ? Theme.surfaceHigh : Theme.cardBackground

                Text {
                    id: cancelLbl
                    anchors.centerIn: parent
                    text: I18n.lang === "es" ? "Cancelar" : "Cancel"
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.fsLabel
                    font.weight: Font.Medium
                    color: Theme.textPrimary
                }

                HoverHandler { id: cancelHover; cursorShape: Qt.PointingHandCursor }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.cancelFlow()
                }
            }

            Rectangle {
                Layout.preferredWidth: Math.max(100, authLbl.implicitWidth + 24)
                Layout.preferredHeight: 34
                radius: Theme.radiusM
                Accessible.role: Accessible.Button
                Accessible.name: authLbl.text
                opacity: root.canSubmit ? 1.0 : 0.55
                color: root.canSubmit && authHover.hovered ? Qt.lighter(Theme.accent, 1.08) : Theme.accent

                Text {
                    id: authLbl
                    anchors.centerIn: parent
                    text: root.verifying
                        ? (I18n.lang === "es" ? "Comprobando…" : "Checking…")
                        : (I18n.lang === "es" ? "Autorizar" : "Authorize")
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.fsLabel
                    font.bold: true
                    color: Theme.textOnPrimary
                }

                HoverHandler { id: authHover; enabled: root.canSubmit; cursorShape: root.canSubmit ? Qt.PointingHandCursor : Qt.ArrowCursor }
                MouseArea {
                    anchors.fill: parent
                    enabled: root.canSubmit
                    cursorShape: root.canSubmit ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.submitResponse()
                }
            }
        }
    }
}
