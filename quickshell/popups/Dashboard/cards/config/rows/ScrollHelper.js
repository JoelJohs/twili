.pragma library

function findFlickable(item) {
    var p = item ? item.parent : null;
    while (p) {
        if (p.contentY !== undefined && p.contentHeight !== undefined && p.height !== undefined) {
            return p;
        }
        p = p.parent;
    }
    return null;
}

function ensureVisible(item, margin) {
    if (!item) return false;
    var flick = findFlickable(item);
    if (!flick || !flick.contentItem) return false;
    var pad = margin !== undefined ? margin : 16;
    var pos = item.mapToItem(flick.contentItem, 0, 0);
    var top = pos.y - pad;
    var bottom = pos.y + item.height + pad;
    var maxY = Math.max(0, flick.contentHeight - flick.height);
    if (top < flick.contentY) {
        flick.contentY = Math.max(0, top);
    } else if (bottom > flick.contentY + flick.height) {
        flick.contentY = Math.min(maxY, bottom - flick.height);
    }
    return true;
}
