pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../../"
import "rows/ScrollHelper.js" as ScrollHelper

// ============================================================
// Twili Shell - ConfigSidebar (Search Box + Registry Navigation)
// ============================================================

Item {
    id: root

    property var pages: []
    property string currentPageId: ""
    property string searchQuery: ""
    property var searchResults: []
    property int selectedResultIndex: 0

    onSelectedResultIndexChanged: {
        if (!root.isSearching) return;
        var item = resRepeater.itemAt(root.selectedResultIndex);
        if (item) ScrollHelper.ensureVisible(item, 8);
    }

    onSearchQueryChanged: {
        resFlick.contentY = 0;
    }

    signal pageSelected(string pageId)
    signal resultActivated(var item)

    readonly property bool isSearching: root.searchQuery.trim() !== ""

    function focusSearch(): void {
        searchInput.forceActiveFocus();
    }

    function clearSearch(): void {
        searchInput.text = "";
        root.searchQuery = "";
        root.selectedResultIndex = 0;
    }

    width: 210
    height: parent ? parent.height : 0

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        // ── Search Box ───────────────────────────────────────────────
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            radius: Theme.radiusM
            color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.06)
            border.color: searchInput.activeFocus ? Theme.accent : "transparent"
            border.width: searchInput.activeFocus ? 1 : 0

            RowLayout {
                anchors { fill: parent; leftMargin: 10; rightMargin: 8 }
                spacing: 6

                Text {
                    text: "󰍉"
                    font.family: Theme.iconFont
                    font.pixelSize: 13
                    color: searchInput.activeFocus ? Theme.accent : Theme.textMuted
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Text {
                        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                        visible: searchInput.text === ""
                        text: I18n.t("cfg_search_placeholder")
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsCaption
                        color: Theme.textMuted
                        elide: Text.ElideRight
                    }

                    TextInput {
                        id: searchInput
                        anchors.fill: parent
                        verticalAlignment: TextInput.AlignVCenter
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fsCaption
                        color: Theme.textPrimary
                        clip: true
                        selectionColor: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
                        activeFocusOnTab: true
                        Accessible.role: Accessible.EditableText
                        Accessible.name: I18n.t("cfg_search_placeholder")

                        onTextChanged: root.searchQuery = text

                        // Intercept Dashboard's Escape Shortcut only when query is non-empty
                        Keys.onShortcutOverride: function(ev) {
                            if (ev.key === Qt.Key_Escape && text !== "") {
                                ev.accepted = true;
                            }
                        }
                        Keys.onEscapePressed: function(ev) {
                            if (text !== "") {
                                root.clearSearch();
                                ev.accepted = true;
                            } else {
                                ev.accepted = false;
                            }
                        }
                        Keys.onDownPressed: function(ev) {
                            if (root.isSearching && root.searchResults.length > 0) {
                                root.selectedResultIndex = Math.min(root.searchResults.length - 1, root.selectedResultIndex + 1);
                                ev.accepted = true;
                            }
                        }
                        Keys.onUpPressed: function(ev) {
                            if (root.isSearching && root.searchResults.length > 0) {
                                root.selectedResultIndex = Math.max(0, root.selectedResultIndex - 1);
                                ev.accepted = true;
                            }
                        }
                        Keys.onReturnPressed: function(ev) {
                            if (root.isSearching && root.searchResults.length > 0 && root.selectedResultIndex < root.searchResults.length) {
                                root.resultActivated(root.searchResults[root.selectedResultIndex]);
                                ev.accepted = true;
                            }
                        }
                        Keys.onEnterPressed: function(ev) {
                            if (root.isSearching && root.searchResults.length > 0 && root.selectedResultIndex < root.searchResults.length) {
                                root.resultActivated(root.searchResults[root.selectedResultIndex]);
                                ev.accepted = true;
                            }
                        }
                    }
                }

                Text {
                    visible: searchInput.text !== ""
                    text: "✕"
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.fsCaption
                    color: Theme.textSecondary
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.clearSearch();
                            searchInput.forceActiveFocus();
                        }
                    }
                }
            }
        }

        // ── Navigation List OR Search Results ────────────────────────
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // Empty search state
            Text {
                visible: root.isSearching && root.searchResults.length === 0
                anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 16; leftMargin: 8; rightMargin: 8 }
                text: I18n.t("cfg_search_empty")
                font.family: Theme.fontDisplay
                font.pixelSize: Theme.fsCaption
                color: Theme.textMuted
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }

            // Search results list
            Flickable {
                id: resFlick
                visible: root.isSearching && root.searchResults.length > 0
                anchors.fill: parent
                contentWidth: width
                contentHeight: resCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: resCol
                    width: parent.width
                    spacing: 4

                    Repeater {
                        id: resRepeater
                        model: root.searchResults

                        delegate: Rectangle {
                            id: resItem
                            required property var modelData
                            required property int index
                            readonly property bool isSel: root.selectedResultIndex === index

                            width: parent.width
                            height: 44
                            radius: Theme.radiusM
                            color: isSel
                                ? Theme.accent
                                : (resHov.hovered ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08) : "transparent")

                            ColumnLayout {
                                anchors { fill: parent; leftMargin: 10; rightMargin: 10; topMargin: 5; bottomMargin: 5 }
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: resItem.modelData.label
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: Theme.fsCaption
                                    font.bold: true
                                    color: resItem.isSel ? Theme.textOnPrimary : Theme.textPrimary
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: resItem.modelData.pageLabel
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: Theme.fsCaption
                                    color: resItem.isSel
                                        ? Qt.rgba(Theme.textOnPrimary.r, Theme.textOnPrimary.g, Theme.textOnPrimary.b, 0.80)
                                        : Theme.textMuted
                                    elide: Text.ElideRight
                                }
                            }

                            HoverHandler { id: resHov; cursorShape: Qt.PointingHandCursor }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.resultActivated(resItem.modelData)
                            }
                        }
                    }
                }
            }

            // Default 7-page menu
            Flickable {
                visible: !root.isSearching
                anchors.fill: parent
                contentWidth: width
                contentHeight: navCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: navCol
                    width: parent.width
                    spacing: 4

                    Repeater {
                        model: root.pages

                        delegate: Rectangle {
                            id: pageItem
                            required property var modelData
                            readonly property bool isSelected: root.currentPageId === modelData.id

                            width: parent.width
                            height: 48
                            radius: Theme.radiusL
                            activeFocusOnTab: true
                            Accessible.role: Accessible.ListItem
                            Accessible.name: modelData.label + (modelData.description ? (" — " + modelData.description) : "")

                            color: isSelected
                                ? Theme.accent
                                : (itemHover.hovered ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08) : "transparent")
                            border.color: (activeFocus && !isSelected) ? Theme.accent : "transparent"
                            border.width: (activeFocus && !isSelected) ? 1 : 0
                            Behavior on color { ColorAnimation { duration: Theme.animFast } }

                            Keys.onReturnPressed: function(ev) { root.pageSelected(pageItem.modelData.id); ev.accepted = true; }
                            Keys.onEnterPressed: function(ev) { root.pageSelected(pageItem.modelData.id); ev.accepted = true; }
                            Keys.onSpacePressed: function(ev) { root.pageSelected(pageItem.modelData.id); ev.accepted = true; }

                            RowLayout {
                                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                                spacing: 10

                                Text {
                                    text: pageItem.modelData.icon
                                    font.family: Theme.iconFont
                                    font.pixelSize: 15
                                    color: pageItem.isSelected ? Theme.textOnPrimary : Theme.textSecondary
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    Text {
                                        Layout.fillWidth: true
                                        text: pageItem.modelData.label
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: Theme.fsLabel
                                        font.bold: true
                                        color: pageItem.isSelected ? Theme.textOnPrimary : Theme.textPrimary
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        visible: (pageItem.modelData.description || "") !== ""
                                        Layout.fillWidth: true
                                        text: pageItem.modelData.description || ""
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: Theme.fsCaption
                                        color: pageItem.isSelected
                                            ? Qt.rgba(Theme.textOnPrimary.r, Theme.textOnPrimary.g, Theme.textOnPrimary.b, 0.80)
                                            : Theme.textMuted
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            HoverHandler { id: itemHover; cursorShape: Qt.PointingHandCursor }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.pageSelected(pageItem.modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }
}
