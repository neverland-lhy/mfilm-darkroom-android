import QtQuick

Item {
    id: root
    property string path: ""
    property int number: 0
    property string fstop: ""
    property string time: ""
    property bool compact: false
    property bool selected: false
    property bool showLabel: !compact
    property int longEdge: 360
    signal clicked()

    implicitWidth: compact ? 64 : 128
    implicitHeight: compact ? 44 : 112

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        border.width: 1
        border.color: root.selected ? Theme.amber : Theme.line

        Image {
            id: image
            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180 } }
        }

        Text {
            anchors.centerIn: parent
            visible: !image.source
            text: root.number > 0 ? String(root.number).padStart(2, "0") : ""
            color: Theme.text3
            font.family: Theme.cond
            font.pixelSize: 11
        }

        Rectangle {
            visible: root.selected
            width: 16
            height: 16
            radius: 8
            color: Theme.amber
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 4
            Icon {
                anchors.centerIn: parent
                name: "check"
                color: Theme.bg
                size: 10
            }
        }

        Rectangle {
            visible: root.showLabel
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 20
            color: "#cc0b0a09"
            Row {
                anchors.left: parent.left
                anchors.leftMargin: 5
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5
                Text {
                    text: root.number > 0 ? String(root.number).padStart(2, "0") : ""
                    color: Theme.amber
                    font.family: Theme.cond
                    font.pixelSize: 10
                }
                Text {
                    text: root.fstop + (root.time ? "  " + root.time : "")
                    color: Theme.text2
                    font.family: Theme.sans
                    font.pixelSize: 9
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }

    Component.onCompleted: load()
    onPathChanged: load()

    function load() {
        if (!root.path) return;
        const thumb = engine.thumbnail(root.path, root.longEdge);
        if (thumb) image.source = "file://" + thumb;
    }
}
