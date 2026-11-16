pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io

// ============================================================
// Twili Shell Dedicated Emoji & Nerd Font Glyph Picker
// - Centered modal overlay invoked via SUPER + . or `twili glyphs`.
// - Loads data/glyphs.json once via FileView (zero polling) with safe fallback.
// - Instant filtering by category, name, or bilingual keywords.
// ============================================================

PanelWindow {
    id: root

    readonly property string iconFont: "Symbols Nerd Font"
    readonly property string catalogPath: {
        const url = Qt.resolvedUrl("data/glyphs.json").toString();
        return url.startsWith("file://") ? url.slice(7) : url;
    }

    WlrLayershell.namespace: "twili:glyphpicker"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: root.pickerVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: root.pickerVisible

    mask: Region {
        item: root.pickerVisible ? backdropArea : null
    }

    property bool pickerVisible: false
    property string activeCategory: "arrows"
    property string searchQuery: ""
    property int selectedIndex: 0

    property var dynamicIslandRef: null
    property var quickSettingsRef: null
    property var launcherRef: null

    readonly property var fallbackCategories: [
        {
            id: "arrows",
            label: "Flechas y UI",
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

    function open(): void {
        if (root.dynamicIslandRef && root.dynamicIslandRef.currentState === "expanded") {
            root.dynamicIslandRef.collapseToIdle();
        }
        if (root.quickSettingsRef && root.quickSettingsRef.quickSettingsVisible) {
            root.quickSettingsRef.close();
        }
        if (root.launcherRef && root.launcherRef.launcherVisible) {
            root.launcherRef.close();
        }
        catalogView.reload();
        root.pickerVisible = true;
        root.searchQuery = "";
        root.selectedIndex = 0;
        glyphSearchInput.text = "";
        glyphSearchInput.forceActiveFocus();
    }

    function close(): void {
        root.pickerVisible = false;
        root.searchQuery = "";
    }

    function toggle(): void {
        if (root.pickerVisible) root.close();
        else root.open();
    }

    function copyGlyph(glyphChar: string, name: string): void {
        Quickshell.execDetached([
            "bash", "-c",
            "printf '%s' " + JSON.stringify(glyphChar) + " | wl-copy 2>/dev/null || printf '%s' " + JSON.stringify(glyphChar) + " | wl-copy -n"
        ]);
        if (root.dynamicIslandRef && root.dynamicIslandRef.triggerToast) {
            root.dynamicIslandRef.triggerToast(glyphChar, "Glifo Copiado", name || glyphChar);
        }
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

    // ── IPC Handler ───────────────────────────────────────────
    IpcHandler {
        target: "glyphpicker"
        function toggle(): void { root.toggle(); }
        function open(): void { root.open(); }
        function close(): void { root.close(); }
    }

    // ── Full-Screen Backdrop Area for Outside Clicks ──────────
    MouseArea {
        id: backdropArea
        anchors.fill: parent
        onClicked: root.close()
    }

    // ── Centered Modal Card ───────────────────────────────────
    Rectangle {
        id: pickerCard
        anchors.centerIn: parent
        width: 540
        height: 410
        radius: 16
        clip: true

        color: Theme.surfaceContainer
        border.color: Theme.islandSurfaceBorder
        border.width: 1

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            // Top Header: Title
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    font.family: root.iconFont
                    font.pixelSize: 16
                    color: Theme.accent
                    text: "󰀻"
                }

                Text {
                    text: "Selector de Glifos"
                    color: Theme.textPrimary
                    font.pixelSize: 13
                    font.bold: true
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: root.activeList.length + " glifos"
                    color: Theme.textMuted
                    font.pixelSize: 10
                }
            }

            // Dynamic Category Tabs
            ListView {
                Layout.fillWidth: true
                Layout.preferredHeight: 28
                orientation: ListView.Horizontal
                spacing: 6
                clip: true
                model: root.categories

                delegate: Rectangle {
                    id: catTab
                    required property var modelData
                    readonly property bool isSel: root.activeCategory === catTab.modelData.id && root.searchQuery.trim() === ""

                    width: catLbl.implicitWidth + 18
                    height: 26
                    radius: 8
                    color: isSel ? Theme.accent : (catMouse.containsMouse ? Theme.itemHover : Theme.surfaceLow)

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
                        }
                    }
                }
            }

            // Search Bar
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 38
                radius: 10
                color: Theme.islandSurface
                border.color: glyphSearchInput.activeFocus ? Theme.accent : Theme.islandSurfaceBorder
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    Text {
                        font.family: root.iconFont
                        font.pixelSize: 14
                        color: Theme.textMuted
                        text: "󰍉"
                    }

                    TextInput {
                        id: glyphSearchInput
                        Layout.fillWidth: true
                        color: Theme.textPrimary
                        font.pixelSize: 12
                        selectByMouse: true
                        focus: true
                        clip: true

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !glyphSearchInput.text && !glyphSearchInput.inputMethodComposing
                            text: "Buscar por categoría, nombre o palabra clave (ES/EN)..."
                            color: Theme.textMuted
                            font.pixelSize: 12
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
                        Keys.onDownPressed: {
                            if (root.selectedIndex + 7 < root.activeList.length) root.selectedIndex += 7;
                        }
                        Keys.onUpPressed: {
                            if (root.selectedIndex - 7 >= 0) root.selectedIndex -= 7;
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

            // Grid View of Glyphs
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 10
                color: Theme.islandSurface
                border.color: Theme.islandSurfaceBorder
                border.width: 1
                clip: true

                GridView {
                    id: glyphGrid
                    anchors.fill: parent
                    anchors.margins: 6
                    cellWidth: 72
                    cellHeight: 64
                    model: root.activeList

                    delegate: Rectangle {
                        id: glyphCell
                        required property var modelData
                        required property int index

                        width: 66
                        height: 58
                        radius: 8
                        color: (glyphCell.index === root.selectedIndex) ? Theme.itemSelected : (itemMouse.containsMouse ? Theme.itemHover : "transparent")
                        border.color: (glyphCell.index === root.selectedIndex) ? Theme.accent : "transparent"
                        border.width: 1

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 2

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                font.family: (glyphCell.modelData.catId === "dev" || glyphCell.modelData.catId === "media") ? root.iconFont : "sans-serif"
                                font.pixelSize: 22
                                color: Theme.textPrimary
                                text: glyphCell.modelData.char
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.maximumWidth: 60
                                text: glyphCell.modelData.name
                                color: Theme.textMuted
                                font.pixelSize: 8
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
                        text: "Sin glifos coincidentes"
                        color: Theme.textMuted
                        font.pixelSize: 12
                    }
                }
            }
        }
    }
}
