import QtQuick

// Pure 2D Canvas perimeter frame with smooth concave top & bottom notches (zero FBOs)
Canvas {
    id: root

    property color fillColor: "#1a2121"
    property color strokeColor: "#3f4949"
    property real strokeWidth: 1.5
    property real sideMargin: 92
    property real topMargin: 72
    property real bottomMargin: 72
    property real topNotchWidth: Math.min(500, width * 0.36)
    property real topNotchDepth: 103
    property real bottomNotchWidth: Math.min(460, width * 0.36)
    property real bottomNotchDepth: 84
    property real cornerRadius: 34
    property real notchRadius: 34

    onWidthChanged: if (visible) requestPaint()
    onHeightChanged: if (visible) requestPaint()
    onVisibleChanged: if (visible) requestPaint()
    onFillColorChanged: if (visible) requestPaint()
    onStrokeColorChanged: if (visible) requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        const w = width;
        const h = height;
        if (w <= 0 || h <= 0) return;
        ctx.reset();

        const sl = root.sideMargin;
        const sr = w - root.sideMargin;
        const yt = root.topMargin;
        const yb = h - root.bottomMargin;
        const r = Math.min(root.cornerRadius, (sr - sl) * 0.15, (yb - yt) * 0.15);
        const nr = root.notchRadius;
        const cx = w / 2;

        const tl = cx - root.topNotchWidth / 2;
        const tr = cx + root.topNotchWidth / 2;
        const nyt = yt + root.topNotchDepth;

        const bl = cx - root.bottomNotchWidth / 2;
        const br = cx + root.bottomNotchWidth / 2;
        const nyb = yb - root.bottomNotchDepth;

        function traceInnerCutout() {
            ctx.moveTo(sl + r, yt);
            ctx.quadraticCurveTo(sl, yt, sl, yt + r);
            ctx.lineTo(sl, yb - r);
            ctx.quadraticCurveTo(sl, yb, sl + r, yb);

            // Bottom concave flare -> convex notch -> concave flare
            ctx.lineTo(bl - nr, yb);
            ctx.quadraticCurveTo(bl, yb, bl, yb - nr);
            ctx.lineTo(bl, nyb + nr);
            ctx.quadraticCurveTo(bl, nyb, bl + nr, nyb);
            ctx.lineTo(br - nr, nyb);
            ctx.quadraticCurveTo(br, nyb, br, nyb + nr);
            ctx.lineTo(br, yb - nr);
            ctx.quadraticCurveTo(br, yb, br + nr, yb);

            ctx.lineTo(sr - r, yb);
            ctx.quadraticCurveTo(sr, yb, sr, yb - r);
            ctx.lineTo(sr, yt + r);
            ctx.quadraticCurveTo(sr, yt, sr - r, yt);

            // Top concave flare -> convex notch -> concave flare
            ctx.lineTo(tr + nr, yt);
            ctx.quadraticCurveTo(tr, yt, tr, yt + nr);
            ctx.lineTo(tr, nyt - nr);
            ctx.quadraticCurveTo(tr, nyt, tr - nr, nyt);
            ctx.lineTo(tl + nr, nyt);
            ctx.quadraticCurveTo(tl, nyt, tl, nyt - nr);
            ctx.lineTo(tl, yt + nr);
            ctx.quadraticCurveTo(tl, yt, tl - nr, yt);
            ctx.closePath();
        }

        ctx.fillStyle = root.fillColor;
        ctx.beginPath();
        ctx.rect(0, 0, w, h);
        traceInnerCutout();
        ctx.fill("evenodd");

        // Layered inner shadow clipped to the cutout (zero FBOs)
        ctx.save();
        ctx.beginPath();
        traceInnerCutout();
        ctx.clip();
        const shadowLayers = [
            { width: 10, alpha: 0.02 },
            { width: 7,  alpha: 0.05 },
            { width: 4,  alpha: 0.10 },
            { width: 2,  alpha: 0.16 }
        ];
        for (let i = 0; i < shadowLayers.length; i++) {
            ctx.strokeStyle = Qt.rgba(0, 0, 0, shadowLayers[i].alpha);
            ctx.lineWidth = shadowLayers[i].width;
            ctx.beginPath();
            traceInnerCutout();
            ctx.stroke();
        }
        ctx.restore();

        if (root.strokeWidth > 0) {
            ctx.strokeStyle = root.strokeColor;
            ctx.lineWidth = root.strokeWidth;
            ctx.beginPath();
            traceInnerCutout();
            ctx.stroke();
        }
    }
}
