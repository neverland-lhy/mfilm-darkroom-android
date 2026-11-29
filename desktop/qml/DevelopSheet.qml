import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

/* The darkroom while a roll develops: a strip of film, each finished print
 * rising out of the developer one at a time. */
Item {
    id: root
    property var prints: []
    property bool busy: false
    property int progress: 0
    signal closed()

    z: 100

    Rectangle {
        anchors.fill: parent
        color: "#120B0A"
        opacity: 0.96
    }

    // the safelight, a soft red pool behind the strip
    Rectangle {
        width: Math.min(parent.width * 0.8, parent.height * 1.1)
        height: width
        radius: width / 2
        anchors.centerIn: parent
        color: "#3A0D09"
        opacity: 0.35
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 36
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: "THE DARKROOM · DEVELOPING"
                color: "#E0A33E"
                font.pixelSize: 16
                font.letterSpacing: 3
                font.bold: true
            }
            Item { Layout.fillWidth: true }
            Text {
                text: root.prints.length + " print" + (root.prints.length === 1 ? "" : "s")
                color: "#9A7F6B"
                font.pixelSize: 12
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: "#0B0706"
            border.width: 1
            border.color: "#3A2014"

            // sprocket holes along the top and bottom of the strip
            Canvas {
                anchors.fill: parent
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    ctx.fillStyle = "#241610";
                    const w = width, h = height, step = 34;
                    for (let x = 10; x < w; x += step) {
                        ctx.fillRect(x, 6, 16, 10);
                        ctx.fillRect(x, h - 16, 16, 10);
                    }
                }
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
            }

            Flickable {
                id: strip
                anchors.fill: parent
                anchors.margins: 26
                contentWidth: row.width
                contentHeight: height
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Row {
                    id: row
                    spacing: 18
                    height: parent.height

                    Repeater {
                        model: root.prints
                        delegate: Item {
                            width: 280
                            height: strip.height

                            Rectangle {
                                id: cell
                                width: 250
                                height: 167
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 20
                                color: "#1A100C"
                                border.width: 1
                                border.color: "#5A3A24"

                                Item {
                                    id: window
                                    anchors.fill: parent
                                    anchors.margins: 5
                                    clip: true

                                    Image {
                                        id: photo
                                        anchors.fill: parent
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        cache: false
                                        sourceSize.width: 320
                                        sourceSize.height: 240
                                        source: modelData.path ? "file://" + modelData.path : ""
                                        opacity: 0
                                        scale: 0.94
                                        Behavior on opacity { NumberAnimation { duration: 550; easing.type: Easing.OutCubic } }
                                        Behavior on scale { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
                                    }

                                    // the print rising out of the developer: the veil
                                    // shrinks from the top, revealing the bottom first
                                    Rectangle {
                                        id: veil
                                        anchors.top: parent.top
                                        width: parent.width
                                        height: parent.height
                                        color: "#120B0A"
                                        NumberAnimation on height {
                                            from: 157
                                            to: 0
                                            duration: 1250
                                            easing.type: Easing.OutCubic
                                            running: true
                                        }
                                    }

                                    Component.onCompleted: {
                                        photo.opacity = 1;
                                        photo.scale = 1;
                                    }
                                }

                                // a thin amber line at the print's edge
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    height: 2
                                    color: "#E0A33E"
                                    opacity: 0.5
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 200
                                text: modelData.name
                                color: "#F1DFC0"
                                font.pixelSize: 11
                                elide: Text.ElideMiddle
                                width: 240
                                horizontalAlignment: Text.AlignHCenter
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 220
                                text: "frame " + (index + 1)
                                color: "#9A7F6B"
                                font.pixelSize: 10
                            }
                        }
                    }

                    // the frame still in the developer
                    Item {
                        width: root.busy ? 280 : 0
                        height: strip.height
                        visible: root.busy

                        Rectangle {
                            width: 250
                            height: 167
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 20
                            color: "#160D09"
                            border.width: 1
                            border.color: "#E0A33E"

                            SequentialAnimation on opacity {
                                running: root.busy
                                loops: Animation.Infinite
                                NumberAnimation { from: 0.55; to: 1.0; duration: 800; easing.type: Easing.InOutSine }
                                NumberAnimation { from: 1.0; to: 0.55; duration: 800; easing.type: Easing.InOutSine }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: "DEVELOPING…"
                                color: "#E0A33E"
                                font.pixelSize: 12
                                font.letterSpacing: 2
                            }
                        }
                    }
                }
            }
        }

        ProgressBar {
            Layout.fillWidth: true
            Layout.preferredHeight: 6
            from: 0
            to: 1000
            value: root.progress
            visible: root.busy
            palette { highlight: "#E0A33E"; base: "#241614"; window: "#120B0A"; windowText: "#F1DFC0" }
        }

        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                text: root.busy
                      ? "The prints come out of the developer one at a time."
                      : (root.prints.length > 0 ? "The roll is developed. The prints are in the strip."
                                                : "No prints yet.")
                color: "#9A7F6B"
                font.pixelSize: 13
            }
            MfilmButton {
                width: 120
                text: "Close"
                enabled: !root.busy
                onClicked: root.closed()
            }
        }
    }
}
