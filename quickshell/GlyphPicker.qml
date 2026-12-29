import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "."

// ============================================================
// Twili Shell - GlyphPicker (3rd Tab in Right Notifications Panel)
// Born inside rightNotch via Bar.qml (no separate window/card).
// - Opens with focus directly on search input.
// - Keys: type to search, Arrows to navigate, Enter to copy & close, Esc to close.
// ============================================================

Item {
    id: root
    objectName: "glyph_panel"

    property bool active: false
    readonly property string iconFont: "Symbols Nerd Font"
    property string searchQuery: ""
    property string activeCategory: "arrows"
    property int selectedIndex: 0
    readonly property int gridCols: 5
    readonly property string catalogPath: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/quickshell/glyphs.json"

    onActiveChanged: {
        if (root.active) {
            root.searchQuery = "";
            glyphSearchInput.text = "";
            root.selectedIndex = 0;
            Qt.callLater(function() {
                if (root.active) glyphSearchInput.forceActiveFocus();
            });
        } else {
            root.searchQuery = "";
            glyphSearchInput.text = "";
        }
    }

    readonly property var fallbackCategories: [
        {
            id: "arrows",
            label: I18n.lang === "es" ? "Flechas y UI" : "Arrows & UI",
            icon: "→",
            items: [
                { char: "→", name: "Flecha derecha", keys: "arrow right flecha" },
                { char: "⇒", name: "Implica doble", keys: "implies arrow" },
                { char: "✓", name: "Verificación", keys: "check ok" },
                { char: "✗", name: "Cruz", keys: "cross error" }
            ]
        }
    ]
    property var categories: fallbackCategories

    FileView {
        id: catalogView
        path: root.catalogPath
        onLoaded: {
            try {
                const parsed = JSON.parse(catalogView.text());
                if (parsed && Array.isArray(parsed.categories) && parsed.categories.length > 0) {
                    root.categories = parsed.categories;
                    let hasActive = false;
                    for (let i = 0; i < parsed.categories.length; i++) {
                        if (parsed.categories[i].id === root.activeCategory) {
                            hasActive = true;
                            break;
                        }
                    }
                    if (!hasActive) root.activeCategory = parsed.categories[0].id;
                }
            } catch (e) {
                root.categories = root.fallbackCategories;
            }
        }
    }

    function close(): void {
        Popups.close("notifications");
    }

    function copyGlyph(glyphChar: string, name: string): void {
        Quickshell.execDetached([
            "bash", "-c",
            "printf '%s' \"$1\" | wl-copy 2>/dev/null || printf '%s' \"$1\" | wl-copy -n",
            "--", glyphChar
        ]);
        Quickshell.execDetached(["notify-send", "-a", "Twili", "-t", "1800", I18n.lang === "es" ? "Glifo copiado" : "Glyph copied", name || glyphChar]);
        root.close();
    }

    readonly property var activeList: {
        const q = root.searchQuery.trim().toLowerCase();
        const cats = root.categories || [];
        const baseList = [];

        for (let i = 0; i < cats.length; i++) {
            const cat = cats[i];
            if (!q && cat.id !== root.activeCategory) continue;
            const items = cat.items || [];
            for (let j = 0; j < items.length; j++) {
                const item = items[j];
                if (!q) {
                    baseList.push({ char: item.char, name: item.name, keys: item.keys, catId: cat.id });
                } else if (
                    item.char.indexOf(q) !== -1 ||
                    (item.name || "").toLowerCase().indexOf(q) !== -1 ||
                    (item.keys || "").toLowerCase().indexOf(q) !== -1 ||
                    (cat.label || "").toLowerCase().indexOf(q) !== -1
                ) {
                    baseList.push({ char: item.char, name: item.name, keys: item.keys, catId: cat.id });
                }
            }
        }
        return baseList;
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        // Search Bar
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 34
            radius: Theme.radiusM
            color: Theme.cardBackground
            border.color: glyphSearchInput.activeFocus ? Theme.accent : Theme.islandSurfaceBorder
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8

                Text {
                    font.family: root.iconFont
                    font.pixelSize: 13
                    color: Theme.textMuted
                    text: "󰍉"
                }

                TextInput {
                    id: glyphSearchInput
                    objectName: "glyph_search_input"
                    Layout.fillWidth: true
                    color: Theme.textPrimary
                    font.pixelSize: Theme.fsLabel
                    selectByMouse: true
                    focus: true
                    clip: true
                    Accessible.role: Accessible.EditableText
                    Accessible.name: I18n.lang === "es" ? "Buscar glifos" : "Search glyphs"

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !glyphSearchInput.text && !glyphSearchInput.inputMethodComposing
                        text: I18n.lang === "es" ? "Buscar glifo o símbolo…" : "Search glyph or symbol…"
                        color: Theme.textMuted
                        font.pixelSize: Theme.fsLabel
                    }

                    onTextChanged: {
                        root.searchQuery = text;
                        root.selectedIndex = 0;
                    }

                    Keys.onEscapePressed: root.close()
                    Keys.onReturnPressed: {
                        if (root.activeList.length > 0 && root.selectedIndex >= 0 && root.selectedIndex < root.activeList.length) {
                            const sel = root.activeList[root.selectedIndex];
                            root.copyGlyph(sel.char, sel.name);
                        }
                    }
                    Keys.onEnterPressed: {
                        if (root.activeList.length > 0 && root.selectedIndex >= 0 && root.selectedIndex < root.activeList.length) {
                            const sel = root.activeList[root.selectedIndex];
                            root.copyGlyph(sel.char, sel.name);
                        }
                    }
                    Keys.onDownPressed: {
                        if (root.selectedIndex + root.gridCols < root.activeList.length) root.selectedIndex += root.gridCols;
                    }
                    Keys.onUpPressed: {
                        if (root.selectedIndex - root.gridCols >= 0) root.selectedIndex -= root.gridCols;
                    }
                    Keys.onRightPressed: {
                        if (root.selectedIndex + 1 < root.activeList.length) root.selectedIndex += 1;
                    }
                    Keys.onLeftPressed: {
                        if (root.selectedIndex - 1 >= 0) root.selectedIndex -= 1;
                    }
                }
            }
        }

        // Dynamic Category Tabs
        ListView {
            Layout.fillWidth: true
            Layout.preferredHeight: 26
            orientation: ListView.Horizontal
            spacing: 6
            clip: true
            model: root.categories

            delegate: Rectangle {
                id: catTab
                required property var modelData
                readonly property bool isSel: root.activeCategory === catTab.modelData.id && root.searchQuery.trim() === ""

                width: catLbl.implicitWidth + 16
                height: 24
                radius: Theme.radiusM
                color: isSel ? Theme.accent : (catMouse.containsMouse ? Theme.itemHover : Theme.cardBackground)

                Text {
                    id: catLbl
                    anchors.centerIn: parent
                    text: (catTab.modelData.icon ? (catTab.modelData.icon + " ") : "") + catTab.modelData.label
                    font.family: root.iconFont
                    font.pixelSize: 11
                    font.bold: catTab.isSel
                    color: catTab.isSel ? Theme.textOnPrimary : Theme.textSecondary
                }

                MouseArea {
                    id: catMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.activeCategory = catTab.modelData.id;
                        root.selectedIndex = 0;
                        glyphSearchInput.forceActiveFocus();
                    }
                }
            }
        }

        // Grid View of Glyphs
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            GridView {
                id: glyphGrid
                anchors.fill: parent
                cellWidth: Math.max(60, Math.floor(width / root.gridCols))
                cellHeight: 60
                model: root.activeList

                delegate: Rectangle {
                    id: glyphCell
                    required property var modelData
                    required property int index

                    width: glyphGrid.cellWidth - 4
                    height: 54
                    radius: Theme.radiusM
                    color: (glyphCell.index === root.selectedIndex) ? Theme.itemSelected : (itemMouse.containsMouse ? Theme.itemHover : "transparent")
                    border.color: (glyphCell.index === root.selectedIndex) ? Theme.accent : "transparent"
                    border.width: (glyphCell.index === root.selectedIndex) ? 1 : 0

                    ColumnLayout {
                        anchors.centerIn: parent
                        width: parent.width - 6
                        spacing: 2

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            font.family: (glyphCell.modelData.catId === "dev" || glyphCell.modelData.catId === "media") ? root.iconFont : "sans-serif"
                            font.pixelSize: 20
                            color: Theme.textPrimary
                            text: glyphCell.modelData.char
                        }

                        Text {
                            Layout.fillWidth: true
                            text: glyphCell.modelData.name
                            color: Theme.textMuted
                            font.pixelSize: Theme.fsCaption
                            elide: Text.ElideRight
                            horizontalAlignment: Text.AlignHCenter
                        }
                    }

                    MouseArea {
                        id: itemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.selectedIndex = glyphCell.index;
                            root.copyGlyph(glyphCell.modelData.char, glyphCell.modelData.name);
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: root.activeList.length === 0
                    text: I18n.lang === "es" ? "Sin glifos coincidentes" : "No matching glyphs"
                    color: Theme.textMuted
                    font.pixelSize: Theme.fsLabel
                }
            }
        }
    }
}
