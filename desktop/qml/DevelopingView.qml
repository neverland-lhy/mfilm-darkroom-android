import QtQuick

Item {
    id: root
    property string rollLabel: ""
    property string filmName: ""
    property string frameLabel: ""
    property var prints: []
    property string currentThumb: ""
    property int developed: 0
    property int total: 0
    property int elapsed: 0
    property string stage: "Loading the negative"
    property string detail: "Reading the RAW file"
    property bool busy: false
    signal stop()

    function dur(s) {
        s = Math.max(0, Math.round(s));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }

    Canvas {
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const g = ctx.createRadialGradient(width * 0.42, height * 0.5, 20,
                                               width * 0.42, height * 0.5, Math.max(width, height) * 0.72);
            g.addColorStop(0, "#5e1c12");
            g.addColorStop(0.35, "#3a100b");
            g.addColorStop(0.7, "#1a0806");
            g.addColorStop(1, "#0b0504");
            ctx.fillStyle = g;
            ctx.fillRect(0, 0, width, height);
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
    }

    // the wire with the finished prints
    Item {
        id: wire
        x: 36
        y: 16
        width: parent.width - 72
        height: 92

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 1
            color: "#5b3a2b"
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8
            Repeater {
                model: root.prints
                delegate: Item {
                    width: 66
                    height: 84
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
                    Rectangle {
                        width: 8
                        height: 18
                        radius: 2
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 6
                        color: "#c9a577"
                    }
                }
            }
        }
    }

    // the developing tray
    Rectangle {
        x: 70
        y: 150
        width: 570
        height: 410
        radius: 26
        color: "#160806"
        border.width: 1
        border.color: "#6a2c21"

        Rectangle {
            anchors.fill: parent
            anchors.margins: 12
            radius: 20
            color: "transparent"
            border.width: 1
            border.color: "#3a160f"
        }

        Rectangle {
            id: paper
            anchors.centerIn: parent
            width: 470
            height: 330
            color: "#efe4d2"

            Image {
                id: current
                anchors.fill: parent
                anchors.margins: 18
                source: root.currentThumb ? "file://" + root.currentThumb : ""
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                cache: false
            }

            Rectangle {
                width: 94
                height: 66
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 28
                color: "#f1e6d4"
                border.width: 1
                border.color: "#7a5a42"
                Image {
                    anchors.fill: parent
                    anchors.margins: 4
                    source: root.currentThumb ? "file://" + root.currentThumb : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14
            text: "DEVELOPER"
            color: "#8c4a37"
            font.family: Theme.sans
            font.pixelSize: 9
            font.letterSpacing: 3
        }
    }

    // the right-hand readout
    Item {
        x: 700
        y: 82
        width: parent.width - 740
        height: 540

        Text {
            text: root.rollLabel
            color: "#c06a52"
            font.family: Theme.sans
            font.pixelSize: 10
            font.letterSpacing: 2
        }
        Text {
            y: 18
            width: parent.width
            text: root.filmName
            color: "#f6e8d8"
            font.family: Theme.sans
            font.pixelSize: 31
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Text {
            y: 62
            text: root.frameLabel
            color: "#b08a78"
            font.family: Theme.sans
            font.pixelSize: 12
        }

        Canvas {
            id: dial
            x: -4
            y: 104
            width: 190
            height: 190
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const c = 95, r = 80;
                ctx.strokeStyle = "#3a1a13";
                ctx.lineWidth = 1;
                ctx.beginPath(); ctx.arc(c, c, r, 0, Math.PI * 2); ctx.stroke();
                for (let i = 0; i < 60; i++) {
                    const a = (i * 6 - 90) * Math.PI / 180;
                    const major = i % 5 === 0;
                    const r1 = r - (major ? 13 : 8), r2 = r - 2;
                    ctx.strokeStyle = major ? "#c76b4d" : "#5a2a20";
                    ctx.beginPath();
                    ctx.moveTo(c + r1 * Math.cos(a), c + r1 * Math.sin(a));
                    ctx.lineTo(c + r2 * Math.cos(a), c + r2 * Math.sin(a));
                    ctx.stroke();
                }
                const t = Math.min(1, root.elapsed / 30);
                ctx.strokeStyle = "#eca834";
                ctx.lineWidth = 3;
                ctx.beginPath();
                ctx.arc(c, c, r - 22, -Math.PI / 2, -Math.PI / 2 + t * Math.PI * 2);
                ctx.stroke();
            }
            onWidthChanged: requestPaint()
            Connections { target: root; function onElapsedChanged() { dial.requestPaint(); } }
        }
        Text {
            x: 95 - width / 2
            y: 182
            width: 95
            horizontalAlignment: Text.AlignHCenter
            text: root.dur(root.elapsed)
            color: "#f6e8d8"
            font.family: Theme.cond
            font.pixelSize: 28
            font.weight: Font.DemiBold
        }
        Text {
            x: 95 - width / 2
            y: 214
            width: 95
            horizontalAlignment: Text.AlignHCenter
            text: "ELAPSED"
            color: "#a06a58"
            font.family: Theme.sans
            font.pixelSize: 8
            font.letterSpacing: 2
        }

        Text {
            x: 210
            y: 120
            text: root.busy ? "Printing" : "Finishing"
            color: "#f6e8d8"
            font.family: Theme.sans
            font.pixelSize: 21
            font.weight: Font.DemiBold
        }
        Text {
            x: 210
            y: 152
            width: parent.width - 210
            text: "Frame " + String(root.developed + 1).padStart(2, "0") + " · " + root.detail
            color: "#b08a78"
            font.family: Theme.sans
            font.pixelSize: 11
            wrapMode: Text.Wrap
        }

        Row {
            x: 0
            y: 250
            spacing: 28
            Repeater {
                model: [[String(root.developed) + "/" + String(root.total), "DEVELOPED"],
                        [root.dur(Math.max(0, root.total - root.developed) * 5), "LEFT"],
                        ["2", "AT ONCE"]]
                delegate: Column {
                    spacing: 1
                    Text { text: modelData[0]; color: "#f6e8d8"; font.family: Theme.cond; font.pixelSize: 22; font.weight: Font.DemiBold }
                    Text { text: modelData[1]; color: "#a06a58"; font.family: Theme.sans; font.pixelSize: 8; font.letterSpacing: 1.2 }
                }
            }
        }

        Rectangle {
            x: 0
            y: 314
            width: 86
            height: 30
            radius: 8
            color: "#2a120d"
            border.width: 1
            border.color: "#5a2a20"
            Row {
                anchors.centerIn: parent
                spacing: 6
                Icon { name: "stop"; color: "#d98064"; size: 12; anchors.verticalCenter: parent.verticalCenter }
                Text { text: "Stop"; color: "#e0a08a"; font.family: Theme.sans; font.pixelSize: 10; anchors.verticalCenter: parent.verticalCenter }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.stop() }
        }
    }

    Row {
        x: 200
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 30
        spacing: 10
        Rectangle {
            width: stageText.implicitWidth + 28
            height: 34
            radius: 17
            color: "#2a120d"
            border.width: 1
            border.color: "#5a2a20"
            Text {
                id: stageText
                anchors.centerIn: parent
                text: "No. " + String(root.developed + 1).padStart(2, "0") + "  " + root.stage
                color: "#e0a08a"
                font.family: Theme.sans
                font.pixelSize: 10
            }
        }
        Rectangle {
            width: 190
            height: 34
            radius: 17
            color: "#1d0c09"
            border.width: 1
            border.color: "#3a1a13"
            Text {
                anchors.centerIn: parent
                text: "No. " + String(Math.max(0, root.developed)).padStart(2, "0") + "  Loading the negative"
                color: "#9a6a58"
                font.family: Theme.sans
                font.pixelSize: 10
            }
        }
    }
}
