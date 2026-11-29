pragma Singleton
import QtQuick

/* The colours and faces Darkrooms itself uses (its web app's :root). */
QtObject {
    readonly property color bg: "#0b0a09"
    readonly property color bg2: "#121110"
    readonly property color panel: "#181614"
    readonly property color panel2: "#201d1a"
    readonly property color panel3: "#292521"
    readonly property color line: "#2b2723"
    readonly property color line2: "#3b352f"
    readonly property color text: "#f2ede3"
    readonly property color text2: "#b6ad9f"
    readonly property color text3: "#7b7367"
    readonly property color amber: "#eca834"
    readonly property color amber2: "#f7c45e"
    readonly property color amberD: "#a2731d"
    readonly property color red: "#e5513a"
    readonly property color green: "#7cc27f"

    readonly property string sans: "Barlow"
    readonly property string cond: "Barlow Condensed"
}
