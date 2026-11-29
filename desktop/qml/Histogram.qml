import QtQuick

/* The preview's tones, as bars: 64 bins of luma, the clipped ends in red. */
Canvas {
    id: root
    property var bins: []
    onBinsChanged: requestPaint()
    onWidthChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const n = bins.length;
        if (n === 0) return;
        let max = 1, total = 0;
        for (let i = 0; i < n; ++i) {
            if (bins[i] > max) max = bins[i];
            total += bins[i];
        }
        const w = width, h = height;
        const step = w / n;
        ctx.fillStyle = "#9A7F6B";
        for (let i = 0; i < n; ++i) {
            let bh = h * bins[i] / max;
            if (bh < 1 && bins[i] > 0) bh = 1;
            ctx.fillRect(i * step, h - bh, Math.max(1, step - 1), bh);
        }
        const pile = Math.max(1, total / 50);
        ctx.fillStyle = "#C4553D";
        if (bins[0] > pile) ctx.fillRect(0, 0, Math.max(2, step), h);
        if (bins[n - 1] > pile) ctx.fillRect(w - Math.max(2, step), 0, Math.max(2, step), h);
    }
}
