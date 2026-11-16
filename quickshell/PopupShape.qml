import QtQuick
import "."

// ============================================================
// Twili Shell - PopupShape (Brain_Shell Organic Melting Canvas)
// Renders popup backgrounds that seamlessly melt into the screen
// perimeter chassis (top, bottom, left, right, bottom-right).
// ============================================================

Canvas {
    id: root
    anchors.fill: parent

    property string attachedEdge: "top"
    property color color: Theme.islandSurface
    property color borderColor: Theme.islandSurfaceBorder
    property real borderWidth: Theme.borderStroke

    // Normal corner radius for edges away from the frame
    property int radius: Theme.cornerRadius

    // Flare dimensions for the outward concave melt
    property int flareWidth: Theme.cornerRadius
    property int flareHeight: Theme.cornerRadius

    // Screen perimeter chassis thickness (b) so flares emerge seamlessly from the inner frame line
    property int frameBorderWidth: Theme.borderWidth

    function _paint(): void {
        if (visible && width > 0 && height > 0) requestPaint();
    }

    onVisibleChanged: _paint()
    onWidthChanged: _paint()
    onHeightChanged: _paint()
    onAttachedEdgeChanged: _paint()
    onColorChanged: _paint()
    onBorderColorChanged: _paint()
    onFlareWidthChanged: _paint()
    onFlareHeightChanged: _paint()
    onFrameBorderWidthChanged: _paint()

    onPaint: {
        var ctx = getContext("2d");
        ctx.reset();

        var w = width;
        var h = height;
        var r = radius;
        var fw = flareWidth;
        var fh = flareHeight;
        var b = frameBorderWidth;

        if (w <= 0 || h <= 0) return;

        ctx.beginPath();
        ctx.fillStyle = root.color;

        switch (root.attachedEdge) {
        case "left":
            // Body flush against the left screen border (x = 0).
            // Concave flare starts from the inner chassis border (x = b)
            ctx.moveTo(0, 0);
            ctx.lineTo(b, 0);
            ctx.quadraticCurveTo(b, fh, b + fw, fh);
            ctx.lineTo(w - r, fh);
            ctx.arcTo(w, fh, w, fh + r, r);
            ctx.lineTo(w, h - fh - r);
            ctx.arcTo(w, h - fh, w - r, h - fh, r);
            ctx.lineTo(b + fw, h - fh);
            ctx.quadraticCurveTo(b, h - fh, b, h);
            ctx.lineTo(0, h);
            ctx.closePath();
            break;

        case "right":
            // Body flush against the right screen border (x = w).
            // Smooth concave flare melting organically into the frame.
            ctx.moveTo(w, 0);
            ctx.quadraticCurveTo(w, fh, w - fw, fh);
            ctx.lineTo(r, fh);
            ctx.arcTo(0, fh, 0, fh + r, r);
            ctx.lineTo(0, h - fh - r);
            ctx.arcTo(0, h - fh, r, h - fh, r);
            ctx.lineTo(w - fw, h - fh);
            ctx.quadraticCurveTo(w, h - fh, w, h);
            ctx.closePath();
            break;

        case "top":
            // Body inset by fw on Left/Right. Flare stretches horizontally by fw, vertically by fh.
            ctx.moveTo(0, 0);
            ctx.quadraticCurveTo(fw, 0, fw, fh);
            ctx.lineTo(fw, h - r);
            ctx.arcTo(fw, h, fw + r, h, r);
            ctx.lineTo(w - fw - r, h);
            ctx.arcTo(w - fw, h, w - fw, h - r, r);
            ctx.lineTo(w - fw, fh);
            ctx.quadraticCurveTo(w - fw, 0, w, 0);
            ctx.closePath();
            break;

        case "bottom":
            // Body inset by fw on Left/Right.
            ctx.moveTo(0, h);
            ctx.quadraticCurveTo(fw, h, fw, h - fh);
            ctx.lineTo(fw, r);
            ctx.arcTo(fw, 0, fw + r, 0, r);
            ctx.lineTo(w - fw - r, 0);
            ctx.arcTo(w - fw, 0, w - fw, r, r);
            ctx.lineTo(w - fw, h - fh);
            ctx.quadraticCurveTo(w - fw, h, w, h);
            ctx.closePath();
            break;

        case "bottom-right":
            ctx.moveTo(fw + r, fh);
            ctx.lineTo(w - fw, fh);
            ctx.quadraticCurveTo(w, fh, w, 0);
            ctx.lineTo(w, h);
            ctx.lineTo(0, h);
            ctx.quadraticCurveTo(fw, h, fw, h - fh);
            ctx.lineTo(fw, fh + r);
            ctx.arcTo(fw, fh, fw + r, fh, r);
            ctx.closePath();
            break;

        default:
            ctx.roundedRect(0, 0, w, h, r, r);
            break;
        }

        ctx.fill();

        // 1px Inner specular perimeter contour stroke
        if (root.borderWidth > 0 && root.borderColor.a > 0) {
            ctx.beginPath();
            ctx.strokeStyle = root.borderColor;
            ctx.lineWidth = root.borderWidth;

            switch (root.attachedEdge) {
            case "right":
                // Stroke contour ONLY on exposed edges (never along the melting flares or screen edge)
                ctx.moveTo(w - fw, fh);
                ctx.lineTo(r, fh);
                ctx.arcTo(0, fh, 0, fh + r, r);
                ctx.lineTo(0, h - fh - r);
                ctx.arcTo(0, h - fh, r, h - fh, r);
                ctx.lineTo(w - fw, h - fh);
                ctx.stroke();
                break;

            case "left":
                // Stroke contour ONLY on exposed edges
                ctx.moveTo(fw, fh);
                ctx.lineTo(w - r, fh);
                ctx.arcTo(w, fh, w, fh + r, r);
                ctx.lineTo(w, h - fh - r);
                ctx.arcTo(w, h - fh, w - r, h - fh, r);
                ctx.lineTo(fw, h - fh);
                ctx.stroke();
                break;

            case "top":
                ctx.moveTo(0, 0);
                ctx.quadraticCurveTo(fw, 0, fw, fh);
                ctx.lineTo(fw, h - r);
                ctx.arcTo(fw, h, fw + r, h, r);
                ctx.lineTo(w - fw - r, h);
                ctx.arcTo(w - fw, h, w - fw, h - r, r);
                ctx.lineTo(w - fw, fh);
                ctx.quadraticCurveTo(w - fw, 0, w, 0);
                ctx.stroke();
                break;

            case "bottom":
                ctx.moveTo(0, h);
                ctx.quadraticCurveTo(fw, h, fw, h - fh);
                ctx.lineTo(fw, r);
                ctx.arcTo(fw, 0, fw + r, 0, r);
                ctx.lineTo(w - fw - r, 0);
                ctx.arcTo(w - fw, 0, w - fw, r, r);
                ctx.lineTo(w - fw, h - fh);
                ctx.quadraticCurveTo(w - fw, h, w, h);
                ctx.stroke();
                break;

            default:
                ctx.stroke();
                break;
            }
        }
    }
}
