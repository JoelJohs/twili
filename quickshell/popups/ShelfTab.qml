import QtQuick
import ".."
import "../services"

// File shelf: files dropped on the right island wait here until dragged to another app.
Item {
    id: root
    objectName: "shelf_tab"

    Text {
        anchors.centerIn: parent
        width: parent.width - 32
        visible: ShelfService.urls.length === 0
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: I18n.lang === "es" ? "Suelta archivos aquí y arrástralos después a otra app" : "Drop files here, then drag them into another app"
        font.family: Theme.fontDisplay
        font.pixelSize: Theme.fsBody
        color: Theme.textSecondary
    }

    GridView {
        anchors.fill: parent
        clip: true
        cellWidth: Math.floor(width / 3)
        cellHeight: 104
        interactive: !ShelfService.dragging
        model: ShelfService.urls

        delegate: Item {
            id: cell
            required property string modelData
            readonly property string fileName: decodeURIComponent(modelData.replace(/\/$/, "").split("/").pop())
            readonly property bool isImage: /\.(png|jpe?g|webp|gif|bmp|svg)$/i.test(modelData)
            width: GridView.view.cellWidth
            height: GridView.view.cellHeight

            Rectangle {
                id: card
                anchors { fill: parent; margins: 4 }
                radius: Theme.radiusM
                color: cardHover.hovered ? Theme.surfaceHigh : Theme.itemHover

                Drag.active: dragger.active
                Drag.dragType: Drag.Automatic
                Drag.supportedActions: Qt.CopyAction
                Drag.mimeData: ({ "text/uri-list": cell.modelData + "\r\n" })
                Drag.onDragStarted: ShelfService.dragging = true
                // Qt reports IgnoreAction even after a good drop in another app, so items stay until removed by hand
                Drag.onDragFinished: ShelfService.dragging = false

                HoverHandler { id: cardHover; cursorShape: Qt.OpenHandCursor }
                DragHandler { id: dragger; target: null }

                Image {
                    anchors { top: parent.top; topMargin: 8; horizontalCenter: parent.horizontalCenter }
                    visible: cell.isImage
                    width: parent.width - 16
                    height: 56
                    source: cell.isImage ? cell.modelData : ""
                    sourceSize: Qt.size(200, 120)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                }
                Text {
                    anchors { top: parent.top; topMargin: 14; horizontalCenter: parent.horizontalCenter }
                    visible: !cell.isImage
                    text: cell.modelData.endsWith("/") ? "󰉋" : "󰈔"
                    font.family: Theme.fontIcons
                    font.pixelSize: 36
                    color: Theme.accent
                }
                Text {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 8 }
                    horizontalAlignment: Text.AlignHCenter
                    text: cell.fileName
                    textFormat: Text.PlainText
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.fsCaption
                    color: Theme.textPrimary
                    elide: Text.ElideMiddle
                }

                Text {
                    anchors { top: parent.top; right: parent.right; margins: 6 }
                    visible: cardHover.hovered
                    text: "󰅖"
                    font.family: Theme.fontIcons
                    font.pixelSize: 13
                    color: Theme.textSecondary
                    Accessible.role: Accessible.Button
                    Accessible.name: I18n.lang === "es" ? "Quitar de la bandeja" : "Remove from shelf"
                    Accessible.onPressAction: ShelfService.remove(cell.modelData)
                    TapHandler { onTapped: ShelfService.remove(cell.modelData) }
                }
            }
        }
    }
}
