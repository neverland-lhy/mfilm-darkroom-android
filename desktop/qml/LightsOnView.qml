import QtQuick

Item {
    id: root
    property var prints: []
    property var rolls: []
    property string saveDir: ""
    property int elapsed: 0
    signal showFolder()
    signal developMore()

    function dur(s) {
        s = Math.max(0, Math.round(s));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }

    Rectangle { anchors.fill: parent; color: Theme.bg2 }

    // hanging prints
    Item {
        x: 36
        y: 10
        width: parent.width - 72
        height: 100
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 1; color: "#5b3a2b" }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 7
            Repeater {
                model: root.prints
                delegate: Item {
                    width: 66
                    height: 90
                    Rectangle {
                        anchors.centerIn: parent
                        width: 62
                        height: 46
                        color: "#f1e6d4"
                        border.width: 1
                        border.color: "#6b4b36"
                        Image {
                            anchors.fill: parent
                            anchors.margins: 3
                            source: modelData.path ? "file://" + modelData.path : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: false
                        }
                    }
                    Rectangle { width: 8; height: 18; radius: 2; anchors.horizontalCenter: parent.horizontalCenter; y: 6; color: "#c9a577" }
                }
            }
        }
    }

    // the contact sheet strip
    Rectangle {
        x: 40
        y: 300
        width: 720
        height: 154
        radius: 8
        color: "#f1e6d4"
        border.width: 1
        border.color: "#c9b79e"

        Text {
            x: 18
            y: 8
            text: "KODAK VISION 2383  ·  ECP  ·  DEVELOPED"
            color: "#5a3a2a"
            font.family: Theme.sans
            font.pixelSize: 6
            font.letterSpacing: 0.8
        }

        Rectangle {
            x: 12
            y: 24
            width: parent.width - 24
            height: parent.height - 38
            color: "#0b0a09"

            Row {
                x: 3
                y: 6
                spacing: 2
                Repeater {
                    model: root.prints.slice(0, 6)
                    delegate: Image {
                        width: 111
                        height: 96
                        source: modelData.path ? "file://" + modelData.path : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                    }
                }
            }
        }

        Row {
            x: 18
            y: parent.height + 10
            spacing: 8
            Repeater {
                model: root.rolls
                delegate: Rectangle {
                    width: tabLabel.implicitWidth + 22
                    height: 26
                    radius: 13
                    color: index === 0 ? Theme.amber : "transparent"
                    border.width: 1
                    border.color: index === 0 ? Theme.amber : Theme.line2
                    Text {
                        id: tabLabel
                        anchors.centerIn: parent
                        text: (modelData.filmName || "Roll") + " " + (modelData.roll || "")
                        color: index === 0 ? Theme.bg : Theme.text2
                        font.family: Theme.sans
                        font.pixelSize: 10
                    }
                }
            }
        }
    }

    // right panel
    Item {
        x: 790
        y: 150
        width: parent.width - 830
        height: 430

        Text { text: "DEVELOPED"; color: Theme.amber; font.family: Theme.sans; font.pixelSize: 9; font.letterSpacing: 2 }
        Text { y: 18; text: "Lights on"; color: Theme.text; font.family: Theme.sans; font.pixelSize: 36; font.weight: Font.DemiBold }
        Text {
            y: 70
            text: root.prints.length + " prints in " + root.dur(root.elapsed) + " · " + root.rolls.length + " roll" + (root.rolls.length === 1 ? "" : "s")
            color: Theme.text2
            font.family: Theme.sans
            font.pixelSize: 11
        }

        Column {
            y: 106
            width: parent.width
            spacing: 8
            Repeater {
                model: root.rolls
                delegate: Rectangle {
                    width: parent.width
                    height: 46
                    radius: 9
                    color: Theme.panel2
                    border.width: 1
                    border.color: Theme.line
                    Canister {
                        x: 8; y: 6; width: 22; height: 34
                        film: modelData.filmIndex >= 0 && modelData.filmIndex < engine.films.length ? engine.films[modelData.filmIndex] : ({})
                        chosen: false; favourite: false
                    }
                    Column {
                        x: 38
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1
                        Text { text: modelData.filmName || ""; color: Theme.text; font.family: Theme.sans; font.pixelSize: 11; font.weight: Font.DemiBold }
                        Text { text: (modelData.count || 0) + " prints · contact sheet"; color: Theme.text2; font.family: Theme.sans; font.pixelSize: 9 }
                    }
                    Rectangle {
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: 26; height: 26; radius: 7
                        color: Theme.panel
                        Icon { anchors.centerIn: parent; name: "folder"; color: Theme.text2; size: 14 }
                    }
                }
            }
        }

        Row {
            y: 320
            spacing: 8
            Rectangle {
                width: 148; height: 40; radius: 10; color: Theme.amber
                Row {
                    anchors.centerIn: parent
                    spacing: 7
                    Icon { name: "folder"; color: Theme.bg; size: 15 }
                    Text { text: "Show in folder"; color: Theme.bg; font.family: Theme.sans; font.pixelSize: 10; font.weight: Font.DemiBold }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.showFolder() }
            }
            Rectangle {
                width: 128; height: 40; radius: 10; color: Theme.panel2
                border.width: 1; border.color: Theme.line2
                Row {
                    anchors.centerIn: parent
                    spacing: 7
                    Icon { name: "plus"; color: Theme.text2; size: 14 }
                    Text { text: "Develop more"; color: Theme.text; font.family: Theme.sans; font.pixelSize: 10 }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.developMore() }
            }
        }
    }
}
