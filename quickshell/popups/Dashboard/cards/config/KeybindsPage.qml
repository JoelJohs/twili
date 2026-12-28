pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../../../"
import "../../../../services"

// ============================================================
// Twili Shell - KeybindsPage (ConfigView Tab 2: Atajos de Teclado)
// Interactive, functional cheatsheet and search for Hyprland and Twili.
// Features:
// - Pinned sticky header with real-time search and section navigator.
// - 100% verified real Hyprland & Twili keybind catalog (zero duplicates).
// - Interactive execution: clicking any row triggers the real action.
// - Physical key capsules (kbd) with monospace font and chips.
// - Categorized Bento Cards: Apps, Shell, Windows, Workspaces, System.
// ============================================================

Item {
    id: root

    property string searchQuery: ""
    property string selectedCategory: "all"
    readonly property var activeHyprBinds: KeybindsService.activeHyprBinds

    // ── Categories Definition ─────────────────────────────────
    readonly property var categories: [
        { id: "all",        label: I18n.t("cat_all"),        icon: "󰄲" },
        { id: "apps",       label: I18n.t("cat_apps"),       icon: "󰞷" },
        { id: "shell",      label: I18n.t("cat_shell"),      icon: "󰒓" },
        { id: "windows",    label: I18n.t("cat_windows"),    icon: "󰖲" },
        { id: "workspaces", label: I18n.t("cat_workspaces"), icon: "󰒋" },
        { id: "system",     label: I18n.t("cat_system"),     icon: "󰌌" }
    ]

    readonly property var allBinds: KeybindsService.allBinds

    function getMatchingBindsForCategory(catId) {
        var q = root.searchQuery;
        var list = [];
        for (var i = 0; i < root.allBinds.length; i++) {
            var b = root.allBinds[i];
            if (b.category !== catId) continue;
            if (q === "") {
                list.push(b);
            } else {
                var matchName = b.name.toLowerCase().indexOf(q) !== -1;
                var matchDesc = b.desc.toLowerCase().indexOf(q) !== -1;
                var matchKeys = false;
                for (var k = 0; k < b.keys.length; k++) {
                    if (b.keys[k].toLowerCase().indexOf(q) !== -1) {
                        matchKeys = true;
                        break;
                    }
                }
                if (matchName || matchDesc || matchKeys) {
                    list.push(b);
                }
            }
        }
        return list;
    }

    readonly property int totalFilteredCount: {
        var count = 0;
        for (var i = 0; i < categories.length; i++) {
            var cat = categories[i];
            if (cat.id === "all") continue;
            if (root.selectedCategory !== "all" && root.selectedCategory !== cat.id) continue;
            count += getMatchingBindsForCategory(cat.id).length;
        }
        return count;
    }

    function executeBind(cmd) {
        if (!cmd || cmd.length === 0) return;
        Quickshell.execDetached(cmd);
    }

    // ══════════════════════════════════════════════════════════
    // CABECERA FIJA Y NAVEGADOR DE SECCIONES (Sticky Header)
    // ══════════════════════════════════════════════════════════
    Column {
        id: stickyHeader
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
        }
        spacing: 10
        z: 10

        // ── Section Title ─────────────────────────────────────
        RowLayout {
            width: parent.width
            spacing: 8

            Column {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    text: I18n.t("cfg_keybinds")
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.fsTitle
                    font.bold: true
                    color: Theme.textPrimary
                }

                Text {
                    text: I18n.t("keybinds_subtitle")
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.fsCaption
                    color: Theme.textSecondary
                }
            }

            // Interactive hint
            Row {
                spacing: 4
                Layout.alignment: Qt.AlignVCenter

                Text {
                    text: "󰐊"
                    font.family: Theme.iconFont
                    font.pixelSize: 11
                    color: Theme.accent
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: I18n.t("execute_hint")
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.fsCaption
                    color: Theme.textSecondary
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        // ── Search Bar ────────────────────────────────────────
        Rectangle {
            width: parent.width
            height: 38
            radius: Theme.radiusM
            color: Theme.cardBackground
            border.color: searchInput.activeFocus ? Theme.accent : Theme.cardBorder
            border.width: 1

            Behavior on border.color { ColorAnimation { duration: Theme.animFast } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 10
                spacing: 8

                Text {
                    font.family: Theme.iconFont
                    font.pixelSize: 14
                    color: searchInput.activeFocus ? Theme.accent : Theme.textSecondary
                    text: "󰍉"
                }

                TextInput {
                    id: searchInput
                    Layout.fillWidth: true
                    Layout.preferredHeight: 24
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.fsLabel
                    color: Theme.textPrimary
                    clip: true
                    selectByMouse: true
                    verticalAlignment: TextInput.AlignVCenter
                    onTextChanged: root.searchQuery = text.trim().toLowerCase()

                    Text {
                        anchors.fill: parent
                        visible: !searchInput.text && !searchInput.activeFocus
                        text: I18n.t("search_keybinds_placeholder")
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsLabel
                        color: Theme.textSecondary
                        opacity: 0.6
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                // Clear button
                Rectangle {
                    visible: searchInput.text.length > 0
                    Layout.preferredWidth: 20
                    Layout.preferredHeight: 20
                    radius: height / 2
                    color: clearMouse.containsMouse ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12) : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        font.pixelSize: Theme.fsCaption
                        color: Theme.textSecondary
                    }

                    MouseArea {
                        id: clearMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: searchInput.text = ""
                    }
                }

                // Counter badge
                Rectangle {
                    Layout.preferredHeight: 22
                    implicitWidth: countBadgeTxt.implicitWidth + 14
                    radius: height / 2
                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.15)
                    border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3)
                    border.width: 0

                    Text {
                        id: countBadgeTxt
                        anchors.centerIn: parent
                        text: root.totalFilteredCount + " / " + root.allBinds.length
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fsCaption
                        font.bold: true
                        color: Theme.accent
                    }
                }
            }
        }

        // ── Sticky Category Selector Pills (Instant Section Jumper) ──
        RowLayout {
            width: parent.width
            spacing: 5

            Repeater {
                model: root.categories

                delegate: Rectangle {
                    id: catPill
                    required property var modelData
                    required property int index

                    readonly property bool isSelected: root.selectedCategory === catPill.modelData.id

                    Layout.preferredHeight: 28
                    implicitWidth: catPillContent.implicitWidth + 16
                    radius: height / 2

                    color: isSelected
                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                        : (catPillMouse.containsMouse ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08) : "transparent")
                    border.color: isSelected ? Theme.accent : "transparent"
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: Theme.animFast } }

                    RowLayout {
                        id: catPillContent
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                            text: catPill.modelData.icon
                            font.family: Theme.iconFont
                            font.pixelSize: 11
                            color: catPill.isSelected ? Theme.accent : Theme.textPrimary
                            opacity: catPill.isSelected ? 1.0 : (catPillMouse.containsMouse ? 1.0 : 0.8)
                        }

                        Text {
                            text: catPill.modelData.label
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fsCaption
                            font.bold: catPill.isSelected
                            color: catPill.isSelected ? Theme.accent : Theme.textPrimary
                            opacity: catPill.isSelected ? 1.0 : (catPillMouse.containsMouse ? 1.0 : 0.8)
                        }
                    }

                    MouseArea {
                        id: catPillMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.selectedCategory = catPill.modelData.id
                    }
                }
            }

            Item { Layout.fillWidth: true }
        }
    }

    // ══════════════════════════════════════════════════════════
    // ÁREA SCROLLEABLE DE BENTO CARDS (Binds scroller)
    // ══════════════════════════════════════════════════════════
    Flickable {
        id: scroller
        anchors {
            top: stickyHeader.bottom
            topMargin: 10
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        contentWidth: width
        contentHeight: scrollCol.implicitHeight + 20
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: scrollCol
            width: parent.width
            spacing: 12

            // ── Empty State ───────────────────────────────────
            Rectangle {
                visible: root.totalFilteredCount === 0
                width: parent.width
                height: root.totalFilteredCount === 0 ? 120 : 0
                radius: Theme.cornerRadius
                color: Theme.cardBackground
                border.color: Theme.cardBorder
                border.width: 0

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        font.family: Theme.iconFont
                        font.pixelSize: 28
                        color: Theme.textSecondary
                        opacity: 0.6
                        text: "󰍉"
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsLabel
                        color: Theme.textSecondary
                        text: I18n.t("no_keybinds_found")
                    }
                }
            }

            // ── Categorized Bento Cards ───────────────────────
            Repeater {
                model: [
                    { id: "apps",       label: I18n.t("cat_apps"),       icon: "󰞷" },
                    { id: "shell",      label: I18n.t("cat_shell"),      icon: "󰒓" },
                    { id: "windows",    label: I18n.t("cat_windows"),    icon: "󰖲" },
                    { id: "workspaces", label: I18n.t("cat_workspaces"), icon: "󰒋" },
                    { id: "system",     label: I18n.t("cat_system"),     icon: "󰌌" }
                ]

                delegate: Rectangle {
                    id: bentoCard
                    required property var modelData
                    required property int index

                    readonly property var matchingBinds: root.getMatchingBindsForCategory(bentoCard.modelData.id)
                    readonly property bool shouldShow: (root.selectedCategory === "all" || root.selectedCategory === bentoCard.modelData.id) && matchingBinds.length > 0

                    visible: shouldShow
                    width: scrollCol.width
                    height: shouldShow ? (bentoCardCol.implicitHeight + 24) : 0
                    radius: Theme.cornerRadius
                    color: Theme.cardBackground
                    border.color: Theme.cardBorder
                    border.width: 0

                    ColumnLayout {
                        id: bentoCardCol
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        // ── Card Header ──
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Rectangle {
                                Layout.preferredWidth: 26
                                Layout.preferredHeight: 26
                                radius: Theme.radiusS
                                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.15)
                                border.color: Theme.accent
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    font.family: Theme.iconFont
                                    font.pixelSize: 13
                                    color: Theme.accent
                                    text: bentoCard.modelData.icon
                                }
                            }

                            Text {
                                text: bentoCard.modelData.label
                                font.family: Theme.fontDisplay
                                font.pixelSize: Theme.fsBody
                                font.bold: true
                                color: Theme.textPrimary
                            }

                            Item { Layout.fillWidth: true }

                            Rectangle {
                                Layout.preferredHeight: 20
                                implicitWidth: catCountTxt.implicitWidth + 12
                                radius: height / 2
                                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
                                border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3)
                                border.width: 0

                                Text {
                                    id: catCountTxt
                                    anchors.centerIn: parent
                                    text: bentoCard.matchingBinds.length + " " + I18n.t("keybinds_count")
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: Theme.fsCaption
                                    font.bold: true
                                    color: Theme.accent
                                }
                            }
                        }

                        // ── Subtle Divider ──
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Theme.cardBorder
                            opacity: 0.5
                        }

                        // ── Keybind Rows ──
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3

                            Repeater {
                                model: bentoCard.matchingBinds

                                delegate: Rectangle {
                                    id: bindRow
                                    required property var modelData
                                    required property int index

                                    Layout.fillWidth: true
                                    implicitHeight: 44
                                    radius: Theme.radiusM
                                    color: rowMouse.containsMouse
                                        ? (rowMouse.pressed ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18) : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.06))
                                        : "transparent"
                                    border.color: rowMouse.containsMouse ? Theme.cardBorder : "transparent"
                                    border.width: 1

                                    Behavior on color { ColorAnimation { duration: Theme.animFast } }

                                    MouseArea {
                                        id: rowMouse
                                        readonly property bool canRun: bindRow.modelData.cmd && bindRow.modelData.cmd.length > 0
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: canRun ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: {
                                            if (canRun) root.executeBind(bindRow.modelData.cmd);
                                        }
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        spacing: 10

                                        // Action info
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1

                                            RowLayout {
                                                spacing: 6
                                                Text {
                                                    text: bindRow.modelData.name
                                                    font.family: Theme.fontDisplay
                                                    font.pixelSize: Theme.fsLabel
                                                    font.bold: true
                                                    color: rowMouse.containsMouse ? Theme.accent : Theme.textPrimary
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    visible: rowMouse.containsMouse && rowMouse.canRun
                                                    text: "󰐊"
                                                    font.family: Theme.iconFont
                                                    font.pixelSize: 9
                                                    color: Theme.accent
                                                    opacity: 0.8
                                                }
                                            }

                                            Text {
                                                text: bindRow.modelData.desc
                                                font.family: Theme.fontDisplay
                                                font.pixelSize: Theme.fsCaption
                                                color: Theme.textSecondary
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }
                                        }

                                        // ── Physical Keyboard Key Capsules (kbd) ──
                                        RowLayout {
                                            spacing: 4
                                            Layout.alignment: Qt.AlignVCenter

                                            Repeater {
                                                model: bindRow.modelData.keys

                                                delegate: RowLayout {
                                                    id: chipDelegate
                                                    required property string modelData
                                                    required property int index
                                                    spacing: 4

                                                    Text {
                                                        visible: chipDelegate.index > 0
                                                        text: "+"
                                                        font.family: Theme.fontMono
                                                        font.pixelSize: Theme.fsCaption
                                                        font.bold: true
                                                        color: Theme.textSecondary
                                                        opacity: 0.6
                                                    }

                                                    Rectangle {
                                                        implicitHeight: 22
                                                        implicitWidth: keyCapText.implicitWidth + 14
                                                        radius: Theme.radiusS
                                                        color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08)
                                                        border.color: Theme.cardBorder
                                                        border.width: 0

                                                        Text {
                                                            id: keyCapText
                                                            anchors.centerIn: parent
                                                            text: KeybindsService.formatKeyName(chipDelegate.modelData)
                                                            font.family: Theme.fontMono
                                                            font.pixelSize: Theme.fsCaption
                                                            font.bold: true
                                                            color: Theme.accent
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
