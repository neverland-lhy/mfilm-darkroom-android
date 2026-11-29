import QtQuick
import QtQuick.Controls

Item {
    id: root
    property var rolls: []
    property string saveDir: ""
    property var freeBytes: 0
    property int pictures: 0
    property int quality: 95
    property int exposure: 0        // tenths of a stop
    property bool fullSize: true
    property bool stamp: false
    property bool skip: true
    signal start()
    signal close()
    signal chooseSave()

    visible: false

    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: 0.55
        MouseArea { anchors.fill: parent; onClicked: root.close() }
    }

    Rectangle {
        width: 450
        height: parent.height
        anchors.right: parent.right
        color: Theme.panel
        border.width: 1
        border.color: Theme.line

        Column {
            anchors.fill: parent
            anchors.margins: 22
            spacing: 16

            Item {
                width: parent.width
                height: 38
                Text {
                    text: "Develop"
                    color: Theme.text
                    font.family: Theme.sans
                    font.pixelSize: 25
                    font.weight: Font.DemiBold
                }
                Icon {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    name: "close"
                    color: Theme.text2
                    size: 20
                    MouseArea { anchors.fill: parent; onClicked: root.close(); cursorShape: Qt.PointingHandCursor }
                }
            }

            ScrollView {
                width: parent.width
                height: parent.height - 150
                contentWidth: availableWidth
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                Column {
                    width: parent.width
                    spacing: 14

                    Text { text: "ROLLS"; color: Theme.text3; font.family: Theme.sans; font.pixelSize: 9; font.letterSpacing: 1.4 }

                    Repeater {
                        model: root.rolls
                        delegate: Rectangle {
                            width: parent.width
                            height: 58
                            radius: 10
                            color: Theme.panel2
                            border.width: 1
                            border.color: Theme.line

                            Canister {
                                x: 10
                                y: 8
                                width: 28
                                height: 42
                                film: modelData.filmIndex !== undefined && modelData.filmIndex >= 0 && modelData.filmIndex < engine.films.length
                                      ? engine.films[modelData.filmIndex] : ({})
                                chosen: false
                                favourite: false
                            }
                            Column {
                                x: 48
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1
                                Text {
                                    text: modelData.filmName || ""
                                    color: Theme.text
                                    font.family: Theme.sans
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                }
                                Text {
                                    text: "Roll " + (modelData.roll || "") + " · " + (modelData.count || 0) + " photos"
                                    color: Theme.text2
                                    font.family: Theme.sans
                                    font.pixelSize: 9
                                }
                            }
                            Icon {
                                anchors.right: parent.right
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                name: "chevron"
                                color: Theme.text3
                                size: 12
                            }
                        }
                    }

                    Text { text: "SAVE IN"; color: Theme.text3; font.family: Theme.sans; font.pixelSize: 9; font.letterSpacing: 1.4 }
                    Rectangle {
                        width: parent.width
                        height: 34
                        radius: 8
                        color: Theme.panel2
                        border.width: 1
                        border.color: Theme.line2
                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 7
                            Icon { name: "folder"; color: Theme.text2; size: 15; anchors.verticalCenter: parent.verticalCenter }
                            Text {
                                width: parent.width - 50
                                text: root.saveDir
                                color: Theme.text
                                font.family: Theme.sans
                                font.pixelSize: 10
                                elide: Text.ElideMiddle
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Icon { name: "chevron"; color: Theme.text3; size: 12; anchors.verticalCenter: parent.verticalCenter }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.chooseSave() }
                    }
                    Text {
                        text: root.freeBytes ? (root.freeBytes / (1024 * 1024 * 1024)).toFixed(1) + " GB free" : ""
                        color: Theme.text3
                        font.family: Theme.sans
                        font.pixelSize: 9
                    }

                    Text { text: "PICTURE"; color: Theme.text3; font.family: Theme.sans; font.pixelSize: 9; font.letterSpacing: 1.4 }

                    Text { text: "Size"; color: Theme.text; font.family: Theme.sans; font.pixelSize: 12; font.weight: Font.DemiBold }
                    Text {
                        text: root.fullSize ? "5184 × 3456, every pixel of the RAW" : "2592 × 1728, about 3 times faster"
                        color: Theme.text2
                        font.family: Theme.sans
                        font.pixelSize: 9
                        wrapMode: Text.Wrap
                        width: parent.width
                    }
                    Row {
                        width: parent.width
                        height: 30
                        Rectangle {
                            width: parent.width / 2
                            height: 30
                            radius: 8
                            color: root.fullSize ? Theme.amber : Theme.panel2
                            border.width: 1
                            border.color: root.fullSize ? Theme.amber : Theme.line2
                            Text { anchors.centerIn: parent; text: "Full size"; color: root.fullSize ? Theme.bg : Theme.text2; font.family: Theme.sans; font.pixelSize: 10 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.fullSize = true }
                        }
                        Rectangle {
                            width: parent.width / 2
                            height: 30
                            radius: 8
                            color: !root.fullSize ? Theme.amber : Theme.panel2
                            border.width: 1
                            border.color: !root.fullSize ? Theme.amber : Theme.line2
                            Text { anchors.centerIn: parent; text: "Half size"; color: !root.fullSize ? Theme.bg : Theme.text2; font.family: Theme.sans; font.pixelSize: 10 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.fullSize = false }
                        }
                    }

                    Text { text: "JPEG quality"; color: Theme.text; font.family: Theme.sans; font.pixelSize: 12; font.weight: Font.DemiBold }
                    Text { text: "Chroma kept in full (4:4:4). 95 is a good place to stop"; color: Theme.text2; font.family: Theme.sans; font.pixelSize: 9; wrapMode: Text.Wrap; width: parent.width }
                    MfilmSlider {
                        width: parent.width
                        label: "Quality"
                        from: 80
                        to: 100
                        value: root.quality
                        onMoved: root.quality = value
                    }

                    Text { text: "Exposure"; color: Theme.text; font.family: Theme.sans; font.pixelSize: 12; font.weight: Font.DemiBold }
                    Text { text: "Brighter or darker than the camera judged, in stops"; color: Theme.text2; font.family: Theme.sans; font.pixelSize: 9; wrapMode: Text.Wrap; width: parent.width }
                    MfilmSlider {
                        width: parent.width
                        label: "EV"
                        from: -15
                        to: 15
                        value: root.exposure
                        tenths: true
                        onMoved: root.exposure = value
                    }

                    Row {
                        width: parent.width
                        Text { width: parent.width - 56; text: "Date on the picture"; color: Theme.text; font.family: Theme.sans; font.pixelSize: 12; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
                        MfilmSwitch { checked: root.stamp; onToggled: root.stamp = checked; anchors.verticalCenter: parent.verticalCenter }
                    }
                    Text { text: "Printed small in the corner, like a film camera's back"; color: Theme.text2; font.family: Theme.sans; font.pixelSize: 9; wrapMode: Text.Wrap; width: parent.width }

                    Row {
                        width: parent.width
                        Text { width: parent.width - 56; text: "Skip pictures already developed"; color: Theme.text; font.family: Theme.sans; font.pixelSize: 12; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
                        MfilmSwitch { checked: root.skip; onToggled: root.skip = checked; anchors.verticalCenter: parent.verticalCenter }
                    }
                    Text { text: "Frames found in the roll's folder are left alone"; color: Theme.text2; font.family: Theme.sans; font.pixelSize: 9; wrapMode: Text.Wrap; width: parent.width }
                }
            }

            Item {
                width: parent.width
                height: 46
                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.pictures + " pictures to develop"
                    color: Theme.text2
                    font.family: Theme.sans
                    font.pixelSize: 10
                }
                Rectangle {
                    anchors.right: parent.right
                    width: 160
                    height: 40
                    radius: 10
                    color: Theme.amber
                    Row {
                        anchors.centerIn: parent
                        spacing: 7
                        Icon { name: "gear"; color: Theme.bg; size: 15; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: "Start developing"; color: Theme.bg; font.family: Theme.sans; font.pixelSize: 11; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.start() }
                }
            }
        }
    }
}
