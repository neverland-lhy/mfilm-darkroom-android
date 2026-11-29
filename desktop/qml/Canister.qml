import QtQuick

/* One film canister, drawn the way the camera's shelf draws it. */
Item {
    id: can
    width: 74
    height: 126
    property var film: ({})
    property bool chosen: false
    property bool favourite: false
    signal picked(int index)
    signal toggledFavourite(string key)

    scale: hover.hovered ? 1.05 : 1.0
    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }

    Canvas {
        id: canvas
        anchors.fill: parent
        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();
            var w = width, h = height;
            var lift = can.chosen ? 0 : 6;
            var l = w * 0.12, r = w * 0.88;
            var top = h * 0.14 + lift, bot = h * 0.96;
            var bg = can.film.bg || "#F1E3C4";
            var band = can.film.band || "#C0642A";
            var accent = can.film.accent || "#8A6E4B";
            var ink = can.film.ink || "#221A12";

            function roundRect(x, y, ww, hh, rr) {
                ctx.beginPath();
                ctx.moveTo(x + rr, y);
                ctx.lineTo(x + ww - rr, y);
                ctx.quadraticCurveTo(x + ww, y, x + ww, y + rr);
                ctx.lineTo(x + ww, y + hh - rr);
                ctx.quadraticCurveTo(x + ww, y + hh, x + ww - rr, y + hh);
                ctx.lineTo(x + rr, y + hh);
                ctx.quadraticCurveTo(x, y + hh, x, y + hh - rr);
                ctx.lineTo(x, y + rr);
                ctx.quadraticCurveTo(x, y, x + rr, y);
                ctx.closePath();
            }

            // the lid
            ctx.fillStyle = "#2A2622";
            roundRect(l + w * 0.11, top - 9, (r - l) - w * 0.22, 12, 4);
            ctx.fill();

            // the body
            ctx.fillStyle = bg;
            roundRect(l, top, r - l, bot - top, w * 0.07);
            ctx.fill();

            ctx.save();
            roundRect(l, top, r - l, bot - top, w * 0.07);
            ctx.clip();
            ctx.fillStyle = accent;
            ctx.fillRect(l, top, r - l, h * 0.10);
            ctx.fillStyle = band;
            ctx.fillRect(l, bot - h * 0.11, r - l, h * 0.11);
            ctx.restore();

            // the lid's light on the body
            ctx.strokeStyle = "rgba(255,255,255,0.25)";
            ctx.lineWidth = Math.max(1, w * 0.012);
            roundRect(l, top, r - l, bot - top, w * 0.07);
            ctx.stroke();

            function contrast(hex) {
                var c = hex.replace("#", "");
                var R = parseInt(c.substring(0, 2), 16), G = parseInt(c.substring(2, 4), 16), B = parseInt(c.substring(4, 6), 16);
                var l = (0.299 * R + 0.587 * G + 0.114 * B) / 255;
                return l > 0.55 ? "#151515" : "#F7F3EA";
            }

            function label(s, cx, baseline, size, color, bold) {
                if (!s) return;
                ctx.fillStyle = color;
                ctx.textAlign = "center";
                var sz = size;
                var limit = w * 0.74;
                do {
                    ctx.font = (bold ? "bold " : "") + Math.round(sz) + "px sans-serif";
                    if (ctx.measureText(s).width <= limit) break;
                    sz -= 1;
                } while (sz > 4);
                ctx.fillText(s, cx, baseline);
            }

            var cx = (l + r) / 2;
            label(can.film.brand || "", cx, top + h * 0.075, h * 0.055, ink, true);
            label(can.film.name || "", cx, top + h * 0.29, h * 0.085, ink, true);
            label(String(can.film.iso || ""), cx, top + h * 0.53, h * 0.17, ink, true);
            label("135-36", cx, bot - h * 0.035, h * 0.05, contrast(band), false);

            if (can.favourite) {
                ctx.fillStyle = "#E0A33E";
                ctx.font = "bold 10px sans-serif";
                ctx.textAlign = "center";
                ctx.fillText("★", w / 2, top - 2);
            }

            if (can.chosen) {
                ctx.strokeStyle = "#E0A33E";
                ctx.lineWidth = 2;
                roundRect(l - 2, top - 12, (r - l) + 4, (bot - top) + 14, w * 0.08);
                ctx.stroke();
                ctx.fillStyle = "#E0A33E";
                ctx.beginPath();
                ctx.arc(w / 2, h - 3, 2.5, 0, Math.PI * 2);
                ctx.fill();
            }
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Connections {
            target: can
            function onChosenChanged() { canvas.requestPaint(); }
            function onFavouriteChanged() { canvas.requestPaint(); }
            function onFilmChanged() { canvas.requestPaint(); }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        onClicked: can.picked(can.film.index)
        onPressAndHold: can.toggledFavourite(can.film.key)
    }
}
