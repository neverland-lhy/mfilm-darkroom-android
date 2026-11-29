import QtQuick
import QtQuick.Controls

/* Android's Switch: an amber track and a paper knob. */
Switch {
    id: root
    implicitHeight: 34

    contentItem: Text {
        text: root.text
        color: "#F1DFC0"
        font.pixelSize: 13
        leftPadding: 50
        verticalAlignment: Text.AlignVCenter
    }

    indicator: Rectangle {
        implicitWidth: 40
        implicitHeight: 22
        x: 0
        y: (root.height - height) / 2
        radius: 11
        color: root.checked ? "#E0A33E" : "#3A241C"
        border.width: 1
        border.color: root.checked ? "#E0A33E" : "#5A3A28"

        Rectangle {
            x: root.checked ? parent.width - width - 2 : 2
            y: 2
            width: 18
            height: 18
            radius: 9
            color: root.checked ? "#120B0A" : "#9A7F6B"
            Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        }
    }
}
