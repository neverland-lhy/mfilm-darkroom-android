import QtQuick
import QtQuick.Controls

/* A combo box in the darkroom's own colours, not the system style's. */
ComboBox {
    id: root
    implicitHeight: 32

    background: Rectangle {
        color: root.pressed ? "#2E1B12" : "#241614"
        radius: 3
        border.width: 1
        border.color: "#3A241C"
    }

    contentItem: Text {
        leftPadding: 10
        rightPadding: 26
        text: root.displayText
        color: "#F1DFC0"
        font.pixelSize: 12
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    indicator: Text {
        x: root.width - 22
        y: (root.height - height) / 2
        text: "▾"
        color: "#E0A33E"
        font.pixelSize: 12
    }

    delegate: ItemDelegate {
        id: item
        required property var modelData
        width: root.width
        highlighted: root.highlightedIndex === index

        contentItem: Text {
            text: item.modelData
            color: "#F1DFC0"
            font.pixelSize: 12
            leftPadding: 10
            verticalAlignment: Text.AlignVCenter
        }

        background: Rectangle {
            color: item.highlighted ? "#2A1A12" : "#1E1210"
        }
    }

    popup: Popup {
        y: root.height
        width: root.width
        padding: 0

        contentItem: ListView {
            clip: true
            implicitHeight: contentHeight
            model: root.popup.visible ? root.delegateModel : null
            currentIndex: root.highlightedIndex

            ScrollIndicator.vertical: ScrollIndicator { }
        }

        background: Rectangle {
            color: "#1E1210"
            border.width: 1
            border.color: "#3A241C"
        }
    }
}
