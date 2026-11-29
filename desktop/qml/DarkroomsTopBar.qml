import QtQuick

Item {
    id: root
    property string sourceLabel: "EOS_DIGITAL"
    property int rollCount: 0
    signal gearClicked()

    implicitHeight: 58

    Rectangle {
        anchors.fill: parent
        color: Theme.panel
    }
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        color: Theme.line
    }

    Row {
        x: 26
        anchors.verticalCenter: parent.verticalCenter
        spacing: 10

        Item {
            width: 24
            height: 24
            Canvas {
                anchors.fill: parent
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    ctx.strokeStyle = Theme.amber;
                    ctx.lineWidth = 1.7;
                    ctx.beginPath();
                    for (let i = 0; i < 6; i++) {
                        const a = Math.PI / 6 + i * Math.PI / 3;
                        const x = 12 + 9.2 * Math.cos(a), y = 12 + 9.2 * Math.sin(a);
                        if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
                    }
                    ctx.closePath();
                    ctx.stroke();
                }
            }
            Text {
                anchors.centerIn: parent
                text: "M"
                color: Theme.amber
                font.family: Theme.sans
                font.pixelSize: 9
                font.weight: Font.Bold
            }
        }
        Text {
            text: "M-FILM"
            color: Theme.text
            font.family: Theme.sans
            font.pixelSize: 16
            font.weight: Font.Bold
            font.letterSpacing: 1.4
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            text: "DARKROOM"
            color: Theme.text3
            font.family: Theme.sans
            font.pixelSize: 9
            font.letterSpacing: 2.2
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    Rectangle {
        anchors.centerIn: parent
        width: sourceRow.width + 30
        height: 30
        radius: 15
        color: Theme.panel2
        border.width: 1
        border.color: Theme.line2

        Row {
            id: sourceRow
            anchors.centerIn: parent
            spacing: 7
            Rectangle {
                width: 7
                height: 7
                radius: 4
                color: Theme.green
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                text: root.sourceLabel
                color: Theme.text
                font.family: Theme.sans
                font.pixelSize: 11
                font.weight: Font.DemiBold
                font.letterSpacing: 0.6
            }
            Text {
                text: root.rollCount + " roll" + (root.rollCount === 1 ? "" : "s")
                color: Theme.text2
                font.family: Theme.sans
                font.pixelSize: 11
            }
        }
    }

    Icon {
        anchors.right: parent.right
        anchors.rightMargin: 26
        anchors.verticalCenter: parent.verticalCenter
        name: "gear"
        color: Theme.text2
        size: 20
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.gearClicked()
        }
    }
}
