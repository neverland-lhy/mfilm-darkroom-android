import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs

ApplicationWindow {
    id: window
    width: 1200
    height: 750
    minimumWidth: 1100
    minimumHeight: 700
    visible: true
    color: Theme.bg
    title: "Darkrooms"

    property var rolls: []
    property var selected: ({})
    property string expandedLog: ""
    property string filter: "new"
    property string libraryDir: ""
    property string saveDir: engine.picturesDir
    property string cameraName: "EOS_DIGITAL"
    property bool drawerOpen: false
    property string screen: "library"
    property var developQueue: []
    property int developAt: 0
    property int developedCount: 0
    property int totalToDevelop: 0
    property int elapsed: 0
    property string currentThumb: ""
    property var currentRoll: ({})
    property int currentFrameNo: 0
    property string stage: "Loading the negative"
    property string detail: "Reading the RAW file"
    property var prints: []
    property bool autoDevelop: startupDevelop
    property bool autoDrawer: startupDrawer

    function localPath(u) {
        let s = u.toString();
        if (s.startsWith("file://")) s = decodeURIComponent(s.substring(7));
        return s;
    }

    function baseName(p) {
        const i = Math.max(p.lastIndexOf("/"), p.lastIndexOf("\\"));
        return i >= 0 ? p.substring(i + 1) : p;
    }

    function dirName(p) {
        const i = Math.max(p.lastIndexOf("/"), p.lastIndexOf("\\"));
        return i > 0 ? p.substring(0, i) : p;
    }

    function loadLibrary(dir) {
        libraryDir = dir;
        const found = engine.scanRolls(dir);
        const sel = {};
        let next = [];
        for (let i = 0; i < found.length; ++i) {
            const r = Object.assign({}, found[i]);
            if (i === 0) r.inCamera = true;
            next.push(r);
            for (let k = 0; k < r.frames.length; ++k) sel[r.frames[k].path] = true;
        }
        rolls = next;
        selected = sel;
        expandedLog = next.length > 0 ? next[0].log : "";
    }

    function loadFile(file) {
        libraryDir = dirName(file);
        let filmIndex = -1;
        for (let i = 0; i < engine.films.length; ++i)
            if (engine.films[i].key === engine.startupFilm) { filmIndex = i; break; }
        if (filmIndex < 0) {
            for (let i = 0; i < engine.films.length; ++i)
                if (engine.films[i].key === "portra400") { filmIndex = i; break; }
        }
        const film = filmIndex >= 0 ? engine.films[filmIndex] : null;
        const frame = { path: file, name: baseName(file), number: 1, exists: true, fstop: "", time: "" };
        rolls = [{
            log: "", roll: "000", film: film ? film.key : "", filmIndex: filmIndex,
            filmName: film ? film.name : "", filmProcess: film ? film.process : "",
            filmIso: film ? film.iso : 0, loaded: "", exposures: 1, count: 1,
            bytes: 0, frames: [frame], inCamera: true
        }];
        const sel = {}; sel[file] = true; selected = sel;
        expandedLog = "";
    }

    function selectedFrames() {
        let out = [];
        for (let i = 0; i < rolls.length; ++i)
            for (let k = 0; k < rolls[i].frames.length; ++k) {
                const f = rolls[i].frames[k];
                if (selected[f.path]) out.push({ path: f.path, filmIndex: rolls[i].filmIndex, roll: rolls[i], no: f.number });
            }
        return out;
    }

    function selectedCount() {
        return selectedFrames().length;
    }

    function selectedRolls() {
        return rolls.filter(function (r) {
            return r.frames.some(function (f) { return !!selected[f.path]; });
        });
    }

    function toggleFrame(path) {
        const next = Object.assign({}, selected);
        if (next[path]) delete next[path]; else next[path] = true;
        selected = next;
    }

    function setRoll(roll, on) {
        const next = Object.assign({}, selected);
        for (let i = 0; i < roll.frames.length; ++i) {
            if (on) next[roll.frames[i].path] = true;
            else delete next[roll.frames[i].path];
        }
        selected = next;
    }

    function selectAll() {
        const next = {};
        for (let i = 0; i < rolls.length; ++i)
            for (let k = 0; k < rolls[i].frames.length; ++k)
                next[rolls[i].frames[k].path] = true;
        selected = next;
    }

    function clearSelection() { selected = ({}); }

    function changeFilm(roll, index) {
        if (index < 0 || index >= engine.films.length) return;
        const next = rolls.slice();
        const at = next.indexOf(roll);
        if (at < 0) return;
        next[at] = Object.assign({}, roll, {
            filmIndex: index,
            film: engine.films[index].key,
            filmName: engine.films[index].name,
            filmProcess: engine.films[index].process,
            filmIso: engine.films[index].iso
        });
        rolls = next;
    }

    function monthName(loaded) {
        const m = /^(\d{4})-(\d\d)-(\d\d)/.exec(loaded || "");
        if (!m) return "Roll";
        return ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][Number(m[2]) - 1] + String(m[3]).padStart(2, "0");
    }

    function folderFor(roll) {
        const film = (roll.filmName || "Film").replace(/\s+/g, "");
        return monthName(roll.loaded) + " " + film;
    }

    function startDeveloping() {
        const frames = selectedFrames();
        if (frames.length === 0) return;
        engine.setExposure(drawer.exposure / 10);
        let queue = [];
        for (let i = 0; i < frames.length; ++i) {
            const f = frames[i];
            const outDir = saveDir + "/" + folderFor(f.roll);
            engine.ensureDir(outDir);
            let stem = baseName(f.path);
            stem = stem.replace(/\.[^.]+$/, "");
            const out = outDir + "/" + stem + ".jpg";
            if (drawer.skip && engine.fileExists(out)) continue;
            queue.push({ path: f.path, out: out, filmIndex: f.filmIndex, roll: f.roll, no: f.no });
        }
        drawerOpen = false;
        if (queue.length === 0) {
            prints = [];
            screen = "lights";
            return;
        }
        developQueue = queue;
        developAt = 0;
        developedCount = 0;
        totalToDevelop = queue.length;
        prints = [];
        elapsed = 0;
        screen = "developing";
        stage = "Loading the negative";
        detail = "Reading the RAW file";
        devTimer.start();
        developNext();
    }

    function developNext() {
        if (developAt >= developQueue.length) {
            finishDevelopment();
            return;
        }
        const job = developQueue[developAt];
        currentRoll = job.roll;
        currentFrameNo = job.no;
        currentThumb = engine.thumbnail(job.path, 1600);
        stage = "Loading the negative";
        detail = "Reading the RAW file";
        engine.develop(job.path, job.out, job.filmIndex, drawer.fullSize ? 3 : 2,
                       drawer.stamp, 0, 0, 50, 50, 50, 0, 100, false, drawer.quality, "");
    }

    function finishDevelopment() {
        devTimer.stop();
        screen = "lights";
    }

    function developmentFinished(ok, path, error) {
        if (ok) {
            prints = prints.concat([{ path: path, roll: currentRoll, filmName: currentRoll.filmName }]);
            developedCount = developedCount + 1;
        } else {
            log("develop · " + error);
        }
        developAt = developAt + 1;
        if (developAt < developQueue.length) developNext();
        else finishDevelopment();
    }

    function log(line) { console.log(line); }

    function rollCount() { return rolls.length; }
    function photoCount() {
        let n = 0;
        for (let i = 0; i < rolls.length; ++i) n += rolls[i].frames.length;
        return n;
    }
    function rawBytes() {
        let n = 0;
        for (let i = 0; i < rolls.length; ++i) n += Number(rolls[i].bytes || 0);
        return n;
    }

    Timer {
        id: devTimer
        interval: 1000
        repeat: true
        onTriggered: {
            elapsed = elapsed + 1;
            const p = engine.progress;
            if (p < 120) { stage = "Loading the negative"; detail = "Reading the RAW file"; }
            else if (p < 220) { stage = "Exposing"; detail = "Finding the exposure the film would have caught"; }
            else if (p < 420) { stage = "Softening"; detail = "Light spreading through the emulsion"; }
            else if (p < 520) { stage = "Halation"; detail = "A red glow around the brightest lights"; }
            else if (p < 800) { stage = "Developing the colour"; detail = "Taking the picture through the film's own colour"; }
            else if (p < 920) { stage = "Growing the grain"; detail = "Silver crystals, one by one"; }
            else { stage = "Fixing"; detail = "Writing the finished print"; }
        }
    }

    Connections {
        target: engine
        function onDeveloped(ok, path, error) {
            if (window.screen === "developing") window.developmentFinished(ok, path, error);
        }
        function onLogMessage(text) { window.log(text); }
    }

    Component.onCompleted: {
        if (engine.startupLibrary.length > 0) loadLibrary(engine.startupLibrary);
        else if (engine.startupRoll.length > 0) loadLibrary(dirName(engine.startupRoll));
        else if (engine.startupFile.length > 0) loadFile(engine.startupFile);
        if (autoDrawer) drawerOpen = true;
        if (autoDevelop) Qt.callLater(startDeveloping);
    }

    FolderDialog {
        id: sourceDialog
        title: "Choose a card or a folder of rolls"
        onAccepted: loadLibrary(localPath(selectedFolder))
    }

    FolderDialog {
        id: saveDialog
        title: "Save pictures in"
        currentFolder: "file://" + saveDir
        onAccepted: saveDir = localPath(selectedFolder)
    }

    DarkroomsTopBar {
        id: top
        width: parent.width
        rollCount: window.rollCount()
        sourceLabel: window.cameraName
        onGearClicked: sourceDialog.open()
    }

    Item {
        id: libraryView
        visible: window.screen === "library"
        anchors.top: top.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom

        Row {
            x: 28
            y: 20
            spacing: 22

            Sidebar {
                cameraName: window.cameraName
                rollCount: window.rollCount()
                photoCount: window.photoCount()
                toDevelop: window.selectedCount()
                rawBytes: window.rawBytes()
                saveDir: window.saveDir
                freeBytes: engine.freeBytes(window.saveDir)
                onChooseSource: sourceDialog.open()
                onChooseSave: saveDialog.open()
            }

            Item {
                width: window.width - 28 - 258 - 22 - 28
                height: parent.height - 20

                Row {
                    id: heading
                    width: parent.width
                    height: 34
                    Text {
                        text: "Film rolls"
                        color: Theme.text
                        font.family: Theme.sans
                        font.pixelSize: 26
                        font.weight: Font.DemiBold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Item { width: Math.max(0, parent.width - 420); height: 1 }
                    Row {
                        spacing: 4
                        anchors.verticalCenter: parent.verticalCenter
                        Repeater {
                            model: [["new", "To develop"], ["all", "All"], ["done", "Developed"]]
                            delegate: Rectangle {
                                width: tabText.implicitWidth + 24
                                height: 30
                                radius: 15
                                color: window.filter === modelData[0] ? Theme.amber : Theme.panel2
                                border.width: 1
                                border.color: window.filter === modelData[0] ? Theme.amber : Theme.line
                                Text {
                                    id: tabText
                                    anchors.centerIn: parent
                                    text: modelData[1]
                                    color: window.filter === modelData[0] ? Theme.bg : Theme.text2
                                    font.family: Theme.sans
                                    font.pixelSize: 11
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: window.filter = modelData[0]
                                }
                            }
                        }
                    }
                    Text {
                        text: "Select all"
                        color: Theme.text2
                        font.family: Theme.sans
                        font.pixelSize: 11
                        anchors.verticalCenter: parent.verticalCenter
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: window.selectAll()
                        }
                    }
                }

                ScrollView {
                    id: rollScroll
                    anchors.top: heading.bottom
                    anchors.topMargin: 10
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    contentWidth: availableWidth
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                    Column {
                        width: rollScroll.availableWidth
                        spacing: 14
                        Repeater {
                            model: window.rolls
                            delegate: RollCard {
                                width: parent.width
                                roll: modelData
                                selected: window.selected
                                expanded: window.expandedLog === modelData.log
                                onToggleExpanded: window.expandedLog = window.expandedLog === modelData.log ? "" : modelData.log
                                onToggleFrame: (path) => window.toggleFrame(path)
                                onSelectAll: window.setRoll(modelData, true)
                                onSelectNone: window.setRoll(modelData, false)
                                onFilmPicked: (index) => window.changeFilm(modelData, index)
                            }
                        }
                        Item { width: 1; height: 70 }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: window.rolls.length === 0
                    text: "No rolls here yet.\nChoose the card or a folder of rolls."
                    color: Theme.text3
                    font.family: Theme.sans
                    font.pixelSize: 14
                    horizontalAlignment: Text.AlignHCenter
                    lineHeight: 1.5
                }
            }
        }
    }

    Rectangle {
        visible: window.screen === "library" && window.selectedCount() > 0
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 16
        width: 430
        height: 62
        radius: 18
        color: Theme.panel2
        border.width: 1
        border.color: Theme.line2

        Row {
            anchors.fill: parent
            anchors.leftMargin: 18
            anchors.rightMargin: 14
            spacing: 14

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1
                Text {
                    text: window.selectedRolls().length + " rolls · " + window.selectedCount() + " photos"
                    color: Theme.text
                    font.family: Theme.sans
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }
                Text {
                    text: window.selectedCount() + " to develop"
                    color: Theme.text2
                    font.family: Theme.sans
                    font.pixelSize: 10
                }
            }

            Item { width: 20; height: 1 }

            Text {
                text: "Clear"
                color: Theme.text2
                font.family: Theme.sans
                font.pixelSize: 11
                anchors.verticalCenter: parent.verticalCenter
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: window.clearSelection()
                }
            }

            Rectangle {
                width: 132
                height: 40
                radius: 11
                color: Theme.amber
                anchors.verticalCenter: parent.verticalCenter
                Row {
                    anchors.centerIn: parent
                    spacing: 7
                    Icon { name: "gear"; color: Theme.bg; size: 16; anchors.verticalCenter: parent.verticalCenter }
                    Text {
                        text: "Develop…"
                        color: Theme.bg
                        font.family: Theme.sans
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: window.drawerOpen = true
                }
            }
        }
    }

    DevelopDrawer {
        id: drawer
        anchors.fill: parent
        visible: window.drawerOpen && window.screen === "library"
        rolls: window.selectedRolls()
        saveDir: window.saveDir
        freeBytes: engine.freeBytes(window.saveDir)
        pictures: window.selectedCount()
        onStart: window.startDeveloping()
        onClose: window.drawerOpen = false
        onChooseSave: saveDialog.open()
    }

    DevelopingView {
        id: developing
        anchors.top: top.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        visible: window.screen === "developing"
        rollLabel: "ROLL " + (window.currentRoll.roll || "")
        filmName: window.currentRoll.filmName || ""
        frameLabel: "Frame " + (window.currentFrameNo || 0) + " of " + (window.currentRoll.count || 0)
        prints: window.prints
        currentThumb: window.currentThumb
        developed: window.developedCount
        total: window.totalToDevelop
        elapsed: window.elapsed
        stage: window.stage
        detail: window.detail
        busy: true
        onStop: {
            devTimer.stop();
            window.screen = "library";
        }
    }

    LightsOnView {
        id: lights
        anchors.top: top.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        visible: window.screen === "lights"
        prints: window.prints
        rolls: window.selectedRolls()
        saveDir: window.saveDir
        elapsed: window.elapsed
        onShowFolder: Qt.openUrlExternally("file://" + window.saveDir)
        onDevelopMore: window.screen = "library"
    }
}
