import QtQuick

Column {
    id: root
    property string cameraName: "EOS_DIGITAL"
    property int rollCount: 0
    property int photoCount: 0
    property int toDevelop: 0
    property var rawBytes: 0
    property string saveDir: ""
    property var freeBytes: 0
    signal chooseSource()
    signal chooseSave()

    width: 258
    spacing: 14

    function mb(bytes) {
        if (!bytes) return "0 MB";
        const g = bytes / (1024 * 1024 * 1024);
        return g >= 1 ? g.toFixed(1) + " GB" : Math.round(bytes / (1024 * 1024)) + " MB";
    }

    Rectangle {
        width: parent.width
        height: 272
        radius: 14
        color: Theme.panel2
        border.width: 1
        border.color: Theme.line

        Rectangle {
            x: 18
            y: 18
            width: 34
            height: 34
            radius: 9
            color: "#2b2114"
            Icon {
                anchors.centerIn: parent
                name: "camera"
                color: Theme.amber
                size: 19
            }
        }

        Text {
            x: 18
            y: 66
            text: root.cameraName
            color: Theme.text
            font.family: Theme.sans
            font.pixelSize: 20
            font.weight: Font.DemiBold
        }
        Text {
            x: 18
            y: 92
            text: "Memory card"
            color: Theme.text2
            font.family: Theme.sans
            font.pixelSize: 11
        }

        Grid {
            x: 18
            y: 112
            columns: 2
            rowSpacing: 16
            columnSpacing: 40
            Repeater {
                model: [
                    [String(root.rollCount), "ROLLS"],
                    [String(root.photoCount), "PHOTOS"],
                    [String(root.toDevelop), "TO DEVELOP"],
                    [root.mb(root.rawBytes), "RAW DATA"]
                ]
                delegate: Column {
                    spacing: 1
                    Text {
                        text: modelData[0]
                        color: Theme.text
                        font.family: Theme.cond
                        font.pixelSize: 23
                        font.weight: Font.DemiBold
                    }
                    Text {
                        text: modelData[1]
                        color: Theme.text3
                        font.family: Theme.sans
                        font.pixelSize: 8
                        font.letterSpacing: 0.8
                    }
                }
            }
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 14
            height: 32
            radius: 8
            color: Theme.panel
            border.width: 1
            border.color: Theme.line2
            Row {
                anchors.centerIn: parent
                spacing: 6
                Icon { name: "drive"; color: Theme.text2; size: 15; anchors.verticalCenter: parent.verticalCenter }
                Text {
                    text: "Another source"
                    color: Theme.text
                    font.family: Theme.sans
                    font.pixelSize: 11
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.chooseSource()
            }
        }
    }

    Rectangle {
        width: parent.width
        height: 128
        radius: 14
        color: Theme.panel2
        border.width: 1
        border.color: Theme.line

        Text {
            x: 16
            y: 14
            text: "SAVE PICTURES IN"
            color: Theme.text3
            font.family: Theme.sans
            font.pixelSize: 8
            font.letterSpacing: 1.2
        }

        Rectangle {
            x: 14
            y: 32
            width: parent.width - 28
            height: 30
            radius: 7
            color: Theme.panel
            border.width: 1
            border.color: Theme.line2
            Row {
                anchors.fill: parent
                anchors.leftMargin: 9
                anchors.rightMargin: 9
                spacing: 6
                Icon { name: "folder"; color: Theme.text2; size: 14; anchors.verticalCenter: parent.verticalCenter }
                Text {
                    width: parent.width - 40
                    text: root.saveDir
                    color: Theme.text
                    font.family: Theme.sans
                    font.pixelSize: 10
                    elide: Text.ElideMiddle
                    anchors.verticalCenter: parent.verticalCenter
                }
                Icon { name: "chevron"; color: Theme.text3; size: 12; anchors.verticalCenter: parent.verticalCenter }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.chooseSave()
            }
        }

        Text {
            x: 16
            y: 72
            text: root.mb(root.freeBytes) + " free"
            color: Theme.text2
            font.family: Theme.sans
            font.pixelSize: 10
        }
        Text {
            x: 16
            y: 94
            text: "Folders like Oct1024 Vision2383"
            color: Theme.text3
            font.family: Theme.sans
            font.pixelSize: 9
        }
    }
}
