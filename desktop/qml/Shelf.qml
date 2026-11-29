import QtQuick

/* The camera's shelf: a row of canisters you drag, flick or wheel through. */
Item {
    id: shelf
    property var films: []
    property int chosen: -1
    property var favourites: []
    property int cellWidth: 150
    property int cellHeight: 255
    property int cellSpacing: 16
    signal picked(int index)
    signal toggledFavourite(string key)

    Flickable {
        id: flick
        anchors.fill: parent
        clip: true
        contentWidth: row.width
        contentHeight: height
        boundsBehavior: Flickable.StopAtBounds
        flickDeceleration: 1800

        Row {
            id: row
            spacing: shelf.cellSpacing
            Repeater {
                model: shelf.films
                delegate: Canister {
                    width: shelf.cellWidth
                    height: shelf.cellHeight
                    film: modelData
                    chosen: modelData.index === shelf.chosen
                    favourite: shelf.favourites.indexOf(modelData.key) >= 0
                    onPicked: (index) => shelf.picked(index)
                    onToggledFavourite: (key) => shelf.toggledFavourite(key)
                }
            }
        }

        WheelHandler {
            onWheel: (event) => {
                const max = Math.max(0, flick.contentWidth - flick.width);
                flick.contentX = Math.max(0, Math.min(max, flick.contentX - event.angleDelta.y));
            }
        }
    }

    NumberAnimation {
        id: scrollAnim
        target: flick
        property: "contentX"
        duration: 220
        easing.type: Easing.OutCubic
    }

    function centerOn(index) {
        for (let i = 0; i < row.children.length; ++i) {
            const c = row.children[i];
            if (c.film && c.film.index === index) {
                const max = Math.max(0, flick.contentWidth - flick.width);
                const to = Math.max(0, Math.min(max, c.x - (flick.width - c.width) / 2));
                scrollAnim.stop();
                scrollAnim.from = flick.contentX;
                scrollAnim.to = to;
                scrollAnim.start();
                return;
            }
        }
    }

    onChosenChanged: centerOn(chosen)
    onFilmsChanged: centerOn(chosen)
}
