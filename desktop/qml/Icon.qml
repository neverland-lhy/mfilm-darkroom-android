import QtQuick

/* Small line icons, drawn rather than borrowed from a font. */
Item {
    id: root
    property string name: ""
    property color color: Theme.text2
    property int size: 18
    implicitWidth: size
    implicitHeight: size

    Canvas {
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const s = width, u = s / 24;
            ctx.strokeStyle = root.color;
            ctx.fillStyle = root.color;
            ctx.lineWidth = 1.7 * u;
            ctx.lineCap = "round";
            ctx.lineJoin = "round";
            function line(x1, y1, x2, y2) { ctx.beginPath(); ctx.moveTo(x1*u, y1*u); ctx.lineTo(x2*u, y2*u); ctx.stroke(); }
            switch (root.name) {
            case "gear":
                ctx.beginPath(); ctx.arc(12*u, 12*u, 3.2*u, 0, Math.PI * 2); ctx.stroke();
                for (let i = 0; i < 8; i++) {
                    const a = i * Math.PI / 4;
                    line(12 + 6.2 * Math.cos(a), 12 + 6.2 * Math.sin(a), 12 + 8.4 * Math.cos(a), 12 + 8.4 * Math.sin(a));
                }
                ctx.beginPath(); ctx.arc(12*u, 12*u, 6.2*u, 0, Math.PI * 2); ctx.stroke();
                break;
            case "sun":
                ctx.beginPath(); ctx.arc(12*u, 12*u, 4.4*u, 0, Math.PI * 2); ctx.stroke();
                for (let i = 0; i < 8; i++) {
                    const a = i * Math.PI / 4;
                    line(12 + 7.2 * Math.cos(a), 12 + 7.2 * Math.sin(a), 12 + 9.4 * Math.cos(a), 12 + 9.4 * Math.sin(a));
                }
                break;
            case "folder":
                ctx.beginPath();
                ctx.moveTo(3*u, 7*u); ctx.lineTo(9*u, 7*u); ctx.lineTo(11*u, 9*u);
                ctx.lineTo(21*u, 9*u); ctx.lineTo(21*u, 19*u); ctx.lineTo(3*u, 19*u); ctx.closePath(); ctx.stroke();
                break;
            case "check":
                ctx.beginPath(); ctx.moveTo(5*u, 12.5*u); ctx.lineTo(10*u, 17*u); ctx.lineTo(19*u, 7*u); ctx.stroke();
                break;
            case "chevron":
                ctx.beginPath(); ctx.moveTo(7*u, 10*u); ctx.lineTo(12*u, 15*u); ctx.lineTo(17*u, 10*u); ctx.stroke();
                break;
            case "close":
                line(7, 7, 17, 17); line(17, 7, 7, 17);
                break;
            case "plus":
                line(12, 6, 12, 18); line(6, 12, 18, 12);
                break;
            case "stop":
                ctx.strokeRect(7*u, 7*u, 10*u, 10*u);
                break;
            case "camera":
                ctx.strokeRect(3*u, 7*u, 18*u, 12*u);
                ctx.beginPath(); ctx.arc(12*u, 13*u, 4*u, 0, Math.PI * 2); ctx.stroke();
                line(8, 7, 10, 4); line(10, 4, 14, 4); line(14, 4, 16, 7);
                break;
            case "film":
                ctx.strokeRect(3*u, 6*u, 18*u, 12*u);
                for (let x = 5; x < 21; x += 3) { ctx.fillRect(x*u, 8*u, 1.2*u, 1.2*u); ctx.fillRect(x*u, 15*u, 1.2*u, 1.2*u); }
                break;
            case "grid":
                ctx.strokeRect(4*u, 4*u, 7*u, 7*u); ctx.strokeRect(13*u, 4*u, 7*u, 7*u);
                ctx.strokeRect(4*u, 13*u, 7*u, 7*u); ctx.strokeRect(13*u, 13*u, 7*u, 7*u);
                break;
            case "drive":
                ctx.strokeRect(4*u, 4*u, 16*u, 7*u); ctx.strokeRect(4*u, 13*u, 16*u, 7*u);
                ctx.beginPath(); ctx.arc(16*u, 7.5*u, 1*u, 0, Math.PI * 2); ctx.fill();
                break;
            default:
                break;
            }
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
    }

    Connections {
        target: root
        function onNameChanged() { /* repaint */ }
        function onColorChanged() { /* repaint */ }
    }
}
