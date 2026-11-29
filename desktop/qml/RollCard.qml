import QtQuick

Item {
    id: root
    property var roll: ({})
    property var selected: ({})
    property bool expanded: false
    property int filmIndex: roll.filmIndex !== undefined ? roll.filmIndex : 0
    property real ev: 0
    signal toggleExpanded()
    signal toggleFrame(string path)
    signal selectAll()
    signal selectNone()
    signal filmPicked(int index)

    implicitHeight: expanded ? 560 : 242

    property var film: engine.films.length > filmIndex && filmIndex >= 0 ? engine.films[filmIndex] : null
    property int selectedCount: {
        let n = 0;
        for (let i = 0; i < (roll.frames || []).length; ++i)
            if (selected[roll.frames[i].path]) n++;
        return n;
    }
    property bool allSelected: selectedCount === (roll.frames || []).length && selectedCount > 0

    function month(n) { return ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][n - 1] || ""; }
    function day(s) {
        const m = /^(\d{4})-(\d\d)-(\d\d)/.exec(s || "");
        return m ? Number(m[3]) + " " + month(Number(m[2])) + " " + m[1] : "";
    }
    function mb(bytes) { return bytes ? Math.round(bytes / (1024 * 1024)) + " MB" : ""; }
    function filmName() { return roll.filmName || (film ? film.name : "") || ""; }

    Rectangle {
        anchors.fill: parent
        radius: 14
        color: Theme.panel2
        border.width: 1
        border.color: Theme.line
    }

    // canister
    Canister {
        id: can
        x: 18
        y: 16
        width: 66
        height: 112
        film: root.film ? root.film : ({})
        chosen: false
        favourite: false
    }

    // roll identity
    Column {
        x: 102
        y: 14
        width: parent.width - 380
        spacing: 2
        Text {
            text: "ROLL " + (root.roll.roll || "—") + "  ·  " + root.day(root.roll.loaded)
            color: Theme.text3
            font.family: Theme.sans
            font.pixelSize: 10
            font.letterSpacing: 0.6
        }
        Text {
            text: root.filmName()
            color: Theme.text
            font.family: Theme.sans
            font.pixelSize: 23
            font.weight: Font.DemiBold
            elide: Text.ElideRight
            width: parent.width
        }
        Text {
            text: (root.roll.count || 0) + " of " + (root.roll.exposures || 0) + " exposures · "
                  + root.mb(root.roll.bytes) + " · " + (root.roll.filmProcess || "")
                  + " · ISO " + (root.roll.filmIso || "")
            color: Theme.text2
            font.family: Theme.sans
            font.pixelSize: 11
            elide: Text.ElideRight
            width: parent.width
        }
    }

    // right controls
    Row {
        anchors.right: parent.right
        anchors.rightMargin: 18
        anchors.top: parent.top
        anchors.topMargin: 20
        spacing: 10

        Rectangle {
            visible: !!root.roll.inCamera
            width: 96
            height: 24
            radius: 12
            color: "#2b2114"
            border.width: 1
            border.color: Theme.amberD
            Text {
                anchors.centerIn: parent
                text: "In the camera"
                color: Theme.amber
                font.family: Theme.sans
                font.pixelSize: 10
            }
        }

        Row {
            spacing: 4
            anchors.verticalCenter: parent.verticalCenter
            Text {
                text: "Frames"
                color: Theme.text2
                font.family: Theme.sans
                font.pixelSize: 11
                anchors.verticalCenter: parent.verticalCenter
            }
            Icon {
                name: "chevron"
                color: Theme.text2
                size: 14
                rotation: root.expanded ? 180 : 0
                Behavior on rotation { NumberAnimation { duration: 160 } }
                anchors.verticalCenter: parent.verticalCenter
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggleExpanded()
            }
        }

        Rectangle {
            width: 22
            height: 22
            radius: 7
            color: root.allSelected ? Theme.amber : "transparent"
            border.width: 1
            border.color: root.allSelected ? Theme.amber : Theme.line2
            Icon {
                anchors.centerIn: parent
                name: "check"
                color: Theme.bg
                size: 12
                visible: root.allSelected
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.allSelected ? root.selectNone() : root.selectAll()
            }
        }
    }

    // the strip of frames
    FilmStrip {
        id: strip
        x: 102
        y: 106
        width: parent.width - 120
        height: 56
        frames: root.roll.frames || []
        selected: root.selected
        compact: true
        interactive: false
    }

    // expanded: the frame picker
    Column {
        visible: root.expanded
        x: 18
        y: 176
        width: parent.width - 36
        spacing: 8

        Grid {
            columns: 6
            spacing: 8
            Repeater {
                model: root.roll.frames || []
                delegate: Thumb {
                    width: 126
                    height: 114
                    path: modelData.path
                    number: modelData.number
                    fstop: modelData.fstop || ""
                    time: modelData.time || ""
                    selected: !!root.selected[modelData.path]
                    onClicked: root.toggleFrame(modelData.path)
                }
            }
        }

        Row {
            width: parent.width
            spacing: 8

            MfilmComboBox {
                width: 186
                model: engine.films.map(function (f) { return f.name; })
                currentIndex: root.filmIndex
                onActivated: (index) => root.filmPicked(index)
            }

            Rectangle {
                width: 92
                height: 32
                radius: 8
                color: Theme.panel
                border.width: 1
                border.color: Theme.line2
                Row {
                    anchors.centerIn: parent
                    spacing: 6
                    Text {
                        text: "−"
                        color: Theme.text2
                        font.pixelSize: 15
                        MouseArea { anchors.fill: parent; onClicked: root.ev = Math.round((root.ev - 0.3) * 10) / 10; cursorShape: Qt.PointingHandCursor }
                    }
                    Text {
                        text: "EV " + (root.ev > 0 ? "+" : "") + root.ev.toFixed(1)
                        color: Theme.text
                        font.family: Theme.sans
                        font.pixelSize: 11
                    }
                    Text {
                        text: "+"
                        color: Theme.text2
                        font.pixelSize: 15
                        MouseArea { anchors.fill: parent; onClicked: root.ev = Math.round((root.ev + 0.3) * 10) / 10; cursorShape: Qt.PointingHandCursor }
                    }
                }
            }

            Item { width: Math.max(0, parent.width - 186 - 92 - 230); height: 1 }

            Text {
                text: root.selectedCount + " of " + (root.roll.frames || []).length + " chosen"
                color: Theme.text2
                font.family: Theme.sans
                font.pixelSize: 10
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                text: "All"
                color: Theme.text2
                font.family: Theme.sans
                font.pixelSize: 10
                anchors.verticalCenter: parent.verticalCenter
                MouseArea { anchors.fill: parent; onClicked: root.selectAll(); cursorShape: Qt.PointingHandCursor }
            }
            Text {
                text: "None"
                color: Theme.text2
                font.family: Theme.sans
                font.pixelSize: 10
                anchors.verticalCenter: parent.verticalCenter
                MouseArea { anchors.fill: parent; onClicked: root.selectNone(); cursorShape: Qt.PointingHandCursor }
            }
        }
    }
}
