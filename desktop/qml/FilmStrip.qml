import QtQuick

Item {
    id: root
    property var frames: []
    property var selected: ({})
    property bool compact: true
    property bool interactive: false
    property int cellWidth: compact ? 64 : 112
    property int cellHeight: compact ? 44 : 78
    signal frameClicked(string path)

    implicitHeight: cellHeight + 14

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        border.width: 1
        border.color: Theme.line
    }

    Canvas {
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.fillStyle = "#2b2723";
            const w = width, h = height, step = 22;
            for (let x = 8; x < w; x += step) {
                ctx.fillRect(x, 3, 8, 4);
                ctx.fillRect(x, h - 7, 8, 4);
            }
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
    }

    Row {
        x: 5
        y: 7
        spacing: 3

        Repeater {
            model: root.frames
            delegate: Thumb {
                width: root.cellWidth
                height: root.cellHeight
                compact: root.compact
                path: modelData.path
                number: modelData.number
                fstop: modelData.fstop || ""
                time: modelData.time || ""
                selected: !!root.selected[modelData.path]
                onClicked: if (root.interactive) root.frameClicked(modelData.path)
            }
        }

        Repeater {
            model: Math.max(0, Math.floor((root.width - 10) / (root.cellWidth + 3)) - root.frames.length)
            delegate: Rectangle {
                width: root.cellWidth
                height: root.cellHeight
                color: "transparent"
                border.width: 1
                border.color: Theme.line2
            }
        }
    }
}
