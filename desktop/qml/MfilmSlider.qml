import QtQuick

/* A slider drawn by the darkroom itself, not by the system Qt style: the
 * amber fill, the dim rail, the paper knob. */
Item {
    id: root
    property string label: ""
    property int from: 0
    property int to: 100
    property int value: 0
    property int stepSize: 1
    property bool signed: false
    property bool degrees: false
    property bool tenths: false
    property int offset: 0
    property string suffix: ""
    signal moved(int value)

    implicitHeight: 48

    function shown() {
        if (degrees) {
            const v = value / 10;
            return (v > 0 ? "+" : "") + v.toFixed(1) + "°";
        }
        if (tenths) {
            const v = value / 10;
            return (v > 0 ? "+" : "") + v.toFixed(1);
        }
        return (signed && value > 0 ? "+" : "") + (value + offset) + suffix;
    }

    function setValue(v) {
        const lo = Math.min(from, to), hi = Math.max(from, to);
        let nv = Math.max(lo, Math.min(hi, v));
        if (stepSize > 1) nv = Math.round(nv / stepSize) * stepSize;
        if (nv !== value) {
            value = nv;
            moved(nv);
        }
    }

    function setFromX(x) {
        const t = Math.max(0, Math.min(1, x / Math.max(1, bar.width)));
        setValue(from + t * (to - from));
    }

    Text {
        id: head
        text: root.label + "   " + root.shown()
        color: "#DDBB90"
        font.pixelSize: 11
        font.letterSpacing: 0.7
    }

    Item {
        id: bar
        y: 22
        width: parent.width
        height: 24

        Rectangle {
            id: track
            y: 10
            width: parent.width
            height: 4
            radius: 2
            color: "#3A241C"
        }

        Rectangle {
            id: fill
            y: 10
            height: 4
            radius: 2
            color: "#E0A33E"
            width: root.to === root.from ? 0
                   : Math.max(0, Math.min(1, (root.value - root.from) / (root.to - root.from))) * parent.width
        }

        Rectangle {
            id: knob
            x: Math.max(0, Math.min(parent.width - width, fill.width - width / 2))
            y: 2
            width: 16
            height: 20
            radius: 8
            color: "#DDBB90"
            border.width: 1
            border.color: "#E0A33E"
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onPressed: (mouse) => root.setFromX(mouse.x)
            onPositionChanged: (mouse) => { if (pressed) root.setFromX(mouse.x); }
        }

        WheelHandler {
            onWheel: (event) => root.setValue(root.value + (event.angleDelta.y > 0 ? root.stepSize : -root.stepSize))
        }
    }
}
