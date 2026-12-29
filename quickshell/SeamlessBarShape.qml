import QtQuick
import "."

// ============================================================
// Twili Shell - SeamlessBarShape (Brain_Shell Visual Engine)
// 2D Canvas rendering seamless organic curves (notches + Bézier flares).
// ============================================================

Canvas {
    id: root
    anchors.fill: parent

    property int leftWidth: Theme.lNotchMinWidth
    property int centerWidth: Theme.cNotchMinWidth
    property int rightWidth: Theme.rNotchMinWidth

    property int notchHeight: Theme.notchHeight
    property int leftHeight: Theme.notchHeight
    property int centerHeight: Theme.notchHeight
    property int rightHeight: Theme.notchHeight
    property int radius: Theme.notchRadius
    property int topBorderWidth: Theme.borderWidth
    property color color: Theme.barBackground
    property color borderColor: Theme.barBorderColor
    property real borderWidth: Theme.borderStroke
    property bool fullChassis: true

    function _paint(): void {
        if (visible && width > 0 && height > 0) requestPaint();
    }

    onVisibleChanged: _paint()
    onWidthChanged: _paint()
    onHeightChanged: _paint()
    onLeftWidthChanged: _paint()
    onLeftHeightChanged: _paint()
    onCenterWidthChanged: _paint()
    onCenterHeightChanged: _paint()
    onRightWidthChanged: _paint()
    onRightHeightChanged: _paint()
    onColorChanged: _paint()
    onBorderColorChanged: _paint()

    onPaint: {
        var ctx = getContext("2d");
        ctx.reset();

        var leftW = root.leftWidth;
        var centerW = root.centerWidth;
        var rightW = root.rightWidth;

        var r = root.radius;
        var h = root.notchHeight;
        var lh = root.leftHeight;
        var ch = root.centerHeight;
        var rh = root.rightHeight;
        var b = root.topBorderWidth;
        // Island corners shrink with the island so it can collapse flat into the frame
        var lr = Math.max(0, Math.min(r, (lh - b) / 2));
        var cr = Math.max(0, Math.min(r, (ch - b) / 2));
        var rr = Math.max(0, Math.min(r, (rh - b) / 2));
        var w = width;
        var H = height;

        if (w <= 0 || H <= 0) return;

        var centerStart = (w / 2) - (centerW / 2);
        var centerEnd = (w / 2) + (centerW / 2);
        var rightStart = w - rightW;

        if (root.fullChassis && H > 100) {
            // ═════════════════════════════════════════════════════════
            // UNIFIED SCREEN CHASSIS (Continuous Single-Piece Frame)
            // Encapsulates notches + perimeter border in one 2D pass
            // ═════════════════════════════════════════════════════════
            ctx.beginPath();

            // 1. Outer screen boundary (Clockwise)
            ctx.moveTo(0, 0);
            ctx.lineTo(w, 0);
            ctx.lineTo(w, H);
            ctx.lineTo(0, H);
            ctx.closePath();

            // 2. Inner workspace cutout (Counter-Clockwise)
            ctx.moveTo(b, lh + r);
            ctx.lineTo(b, H - (b + r));
            ctx.arcTo(b, H - b, b + r, H - b, r);
            ctx.lineTo(w - (b + r), H - b);
            ctx.arcTo(w - b, H - b, w - b, H - (b + r), r);
            ctx.lineTo(w - b, rh + r);
            ctx.arcTo(w - b, rh, w - (b + r), rh, r);
            ctx.lineTo(rightStart + rr, rh);
            ctx.arcTo(rightStart, rh, rightStart, rh - rr, rr);
            ctx.lineTo(rightStart, b + rr);
            ctx.arcTo(rightStart, b, rightStart - rr, b, rr);
            ctx.lineTo(centerEnd + cr, b);
            ctx.arcTo(centerEnd, b, centerEnd, b + cr, cr);
            ctx.lineTo(centerEnd, ch - cr);
            ctx.arcTo(centerEnd, ch, centerEnd - cr, ch, cr);
            ctx.lineTo(centerStart + cr, ch);
            ctx.arcTo(centerStart, ch, centerStart, ch - cr, cr);
            ctx.lineTo(centerStart, b + cr);
            ctx.arcTo(centerStart, b, centerStart - cr, b, cr);
            ctx.lineTo(leftW + lr, b);
            ctx.arcTo(leftW, b, leftW, b + lr, lr);
            ctx.lineTo(leftW, lh - lr);
            ctx.arcTo(leftW, lh, leftW - lr, lh, lr);
            ctx.lineTo(b + r, lh);
            ctx.arcTo(b, lh, b, lh + r, r);
            ctx.closePath();

            // 2. Liquid Crystal Sheen / Volume Gradient Fill
            if (root.color.a < 1.0) {
                const maxNotchH = Math.max(lh, Math.max(ch, rh));
                const fillGrad = ctx.createLinearGradient(0, 0, 0, Math.max(maxNotchH, 50));
                const baseR = root.color.r;
                const baseG = root.color.g;
                const baseB = root.color.b;
                const baseA = root.color.a;
                // Upper refractive sheen (optical refraction from overhead ambient light)
                const sheenR = Math.min(1.0, baseR + (1.0 - baseR) * 0.10);
                const sheenG = Math.min(1.0, baseG + (1.0 - baseG) * 0.10);
                const sheenB = Math.min(1.0, baseB + (1.0 - baseB) * 0.10);
                const sheenA = Math.min(1.0, baseA * 1.05);
                fillGrad.addColorStop(0.0, Qt.rgba(sheenR, sheenG, sheenB, sheenA));
                fillGrad.addColorStop(0.35, Qt.rgba(sheenR, sheenG, sheenB, baseA));
                fillGrad.addColorStop(1.0, root.color);
                ctx.fillStyle = fillGrad;
            } else {
                ctx.fillStyle = root.color;
            }
            ctx.fill();

            // 3. 1px Perimeter Inner Contour Stroke (Crystal Specular Highlight)
            if (root.borderWidth > 0 && root.borderColor.a > 0) {
                ctx.beginPath();
                ctx.moveTo(b, lh + r);
                ctx.lineTo(b, H - (b + r));
                ctx.arcTo(b, H - b, b + r, H - b, r);
                ctx.lineTo(w - (b + r), H - b);
                ctx.arcTo(w - b, H - b, w - b, H - (b + r), r);
                ctx.lineTo(w - b, rh + r);
                ctx.arcTo(w - b, rh, w - (b + r), rh, r);
                ctx.lineTo(rightStart + rr, rh);
                ctx.arcTo(rightStart, rh, rightStart, rh - rr, rr);
                ctx.lineTo(rightStart, b + rr);
                ctx.arcTo(rightStart, b, rightStart - rr, b, rr);
                ctx.lineTo(centerEnd + cr, b);
                ctx.arcTo(centerEnd, b, centerEnd, b + cr, cr);
                ctx.lineTo(centerEnd, ch - cr);
                ctx.arcTo(centerEnd, ch, centerEnd - cr, ch, cr);
                ctx.lineTo(centerStart + cr, ch);
                ctx.arcTo(centerStart, ch, centerStart, ch - cr, cr);
                ctx.lineTo(centerStart, b + cr);
                ctx.arcTo(centerStart, b, centerStart - cr, b, cr);
                ctx.lineTo(leftW + lr, b);
                ctx.arcTo(leftW, b, leftW, b + lr, lr);
                ctx.lineTo(leftW, lh - lr);
                ctx.arcTo(leftW, lh, leftW - lr, lh, lr);
                ctx.lineTo(b + r, lh);
                ctx.arcTo(b, lh, b, lh + r, r);
                ctx.closePath();

                const maxH = Math.max(lh, Math.max(ch, rh));
                const strokeGrad = ctx.createLinearGradient(0, 0, 0, Math.max(maxH, 50));
                const bA = root.borderColor.a;
                // Specular refraction along the top edge and bottom notch curves
                strokeGrad.addColorStop(0.0, Qt.rgba(1.0, 1.0, 1.0, Math.min(1.0, bA * 1.5)));
                strokeGrad.addColorStop(0.5, Qt.rgba(1.0, 1.0, 1.0, bA));
                strokeGrad.addColorStop(1.0, Qt.rgba(1.0, 1.0, 1.0, bA * 0.70));
                ctx.strokeStyle = strokeGrad;
                ctx.lineWidth = root.borderWidth;
                ctx.stroke();
            }
            return;
        }

        ctx.beginPath();
        ctx.fillStyle = root.color;

        // 1. LEFT NOTCH
        ctx.moveTo(0, lh);
        ctx.lineTo(leftW - r, lh);
        ctx.arcTo(leftW, lh, leftW, lh - r, r);
        ctx.lineTo(leftW, b + r);
        ctx.arcTo(leftW, b, leftW + r, b, r);

        // 2. GAP 1 (Left → Center)
        ctx.lineTo(centerStart - r, b);

        // 3. CENTER NOTCH
        ctx.arcTo(centerStart, b, centerStart, b + r, r);
        ctx.lineTo(centerStart, ch - r);
        ctx.arcTo(centerStart, ch, centerStart + r, ch, r);
        ctx.lineTo(centerEnd - r, ch);
        ctx.arcTo(centerEnd, ch, centerEnd, ch - r, r);
        ctx.lineTo(centerEnd, b + r);
        ctx.arcTo(centerEnd, b, centerEnd + r, b, r);

        // 4. GAP 2 (Center → Right)
        ctx.lineTo(rightStart - r, b);

        // 5. RIGHT NOTCH
        ctx.arcTo(rightStart, b, rightStart, b + r, r);
        ctx.lineTo(rightStart, rh - r);
        ctx.arcTo(rightStart, rh, rightStart + r, rh, r);
        ctx.lineTo(w, rh);

        // 6. CLOSE LOOP
        ctx.lineTo(w, 0);
        ctx.lineTo(0, 0);
        ctx.lineTo(0, lh);

        if (root.color.a < 1.0) {
            const maxNotchH = Math.max(lh, Math.max(ch, rh));
            const fillGrad = ctx.createLinearGradient(0, 0, 0, Math.max(maxNotchH, 50));
            const baseR = root.color.r;
            const baseG = root.color.g;
            const baseB = root.color.b;
            const baseA = root.color.a;
            const sheenR = Math.min(1.0, baseR + (1.0 - baseR) * 0.10);
            const sheenG = Math.min(1.0, baseG + (1.0 - baseG) * 0.10);
            const sheenB = Math.min(1.0, baseB + (1.0 - baseB) * 0.10);
            const sheenA = Math.min(1.0, baseA * 1.05);
            fillGrad.addColorStop(0.0, Qt.rgba(sheenR, sheenG, sheenB, sheenA));
            fillGrad.addColorStop(0.35, Qt.rgba(sheenR, sheenG, sheenB, baseA));
            fillGrad.addColorStop(1.0, root.color);
            ctx.fillStyle = fillGrad;
        } else {
            ctx.fillStyle = root.color;
        }
        ctx.fill();

        // 7. Subtle 1px stroke contour with specular highlight
        if (root.borderWidth > 0 && root.borderColor.a > 0) {
            const maxH = Math.max(lh, Math.max(ch, rh));
            const strokeGrad = ctx.createLinearGradient(0, 0, 0, Math.max(maxH, 50));
            const bA = root.borderColor.a;
            strokeGrad.addColorStop(0.0, Qt.rgba(1.0, 1.0, 1.0, Math.min(1.0, bA * 1.5)));
            strokeGrad.addColorStop(0.5, Qt.rgba(1.0, 1.0, 1.0, bA));
            strokeGrad.addColorStop(1.0, Qt.rgba(1.0, 1.0, 1.0, bA * 0.70));
            ctx.strokeStyle = strokeGrad;
            ctx.lineWidth = root.borderWidth;
            ctx.stroke();
        }
    }
}
