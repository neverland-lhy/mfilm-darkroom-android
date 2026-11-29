import QtQuick
import QtQuick.Controls

/* A full-width button in the darkroom's own colours. */
Button {
    id: root
    property bool primary: false
    implicitHeight: 38

    background: Rectangle {
        color: root.primary ? (root.hovered ? "#402515" : "#33200F")
                            : (root.hovered ? "#2E1B12" : "#241614")
        radius: 4
        border.width: 1
        border.color: root.primary ? "#E0A33E" : "#4A2E20"
    }

    contentItem: Text {
        text: root.text
        color: root.enabled ? (root.primary ? "#E0A33E" : "#F1DFC0") : "#6E5A4C"
        font.pixelSize: 13
        font.bold: root.primary
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
}
