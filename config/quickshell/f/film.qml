import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtMultimedia

ShellRoot {
    id: root

    readonly property string video: Quickshell.env("FILM_VIDEO") || ""
    readonly property string stageFile: Quickshell.env("FILM_STAGE") || ""
    readonly property string credit: Quickshell.env("FILM_CREDIT") || ""
    readonly property string screenName: Quickshell.env("FILM_SCREEN") || ""
    readonly property bool teaser: Quickshell.env("FILM_KIND") === "teaser"
    readonly property bool ru: (Quickshell.env("FILM_LANG") || "").indexOf("ru") === 0
    readonly property var words: ({
        load:    root.ru ? "скачиваю обновление" : "downloading the update",
        install: root.ru ? "устанавливаю" : "installing",
        done:    root.ru ? "обновление установлено" : "update installed",
        fail:    root.ru ? "обновление прервалось, смотри окно обновления" : "the update failed, see the update window"
    })

    property bool shown: true
    property string stage: "load"

    function leave() {
        if (!root.shown)
            return;
        root.shown = false;
        quit.start();
    }

    Timer { id: quit; interval: 1100; onTriggered: Qt.quit() }

    FileView {
        id: stageView
        path: root.stageFile
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const s = text().trim();
            if (s !== "")
                root.stage = s;
        }
    }

    Timer {
        interval: 700
        running: root.stageFile !== ""
        repeat: true
        onTriggered: stageView.reload()
    }

    PanelWindow {
        id: win

        screen: Quickshell.screens.find((s) => s.name === root.screenName) || Quickshell.screens[0]

        WlrLayershell.namespace: "qs-film"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: Quickshell.env("FILM_NOFOCUS") ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive

        anchors { top: true; bottom: true; left: true; right: true }
        exclusiveZone: -1
        color: "transparent"

        Item {
            id: stageItem
            anchors.fill: parent
            focus: true
            opacity: 0
            Keys.onPressed: (ev) => { ev.accepted = true; if (root.teaser && ev.key === Qt.Key_Escape) root.leave(); }

            states: State {
                name: "on"; when: root.shown
                PropertyChanges { target: stageItem; opacity: 1 }
            }
            transitions: Transition {
                NumberAnimation { property: "opacity"; duration: 1000; easing.type: Easing.InOutCubic }
            }

            Rectangle { anchors.fill: parent; color: "black" }

            MediaPlayer {
                id: player
                source: root.video !== "" ? "file://" + root.video : ""
                videoOutput: out
                audioOutput: AudioOutput { volume: root.teaser ? stageItem.opacity : 1.0 }
                onMediaStatusChanged: {
                    if (mediaStatus === MediaPlayer.LoadedMedia)
                        startDelay.start();
                    else if (mediaStatus === MediaPlayer.EndOfMedia)
                        root.leave();
                    else if (mediaStatus === MediaPlayer.InvalidMedia)
                        root.leave();
                }
            }

            Timer { id: startDelay; interval: 700; onTriggered: player.play() }

            VideoOutput {
                id: out
                anchors.fill: parent
                fillMode: VideoOutput.PreserveAspectFit
            }

            Item {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 60

                Rectangle {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    height: 2
                    width: player.duration > 0 ? parent.width * player.position / player.duration : 0
                    color: Qt.rgba(1, 1, 1, 0.35)
                }

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 28
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.credit !== "" ? "♪  " + root.credit : ""
                    color: "white"
                    opacity: 0.5
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 12
                }

                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 28
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.teaser && opacity > 0
                    text: root.ru ? "Esc закрыть" : "Esc to close"
                    color: "white"
                    opacity: player.position < 6000 ? 0.5 : 0
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 12
                    Behavior on opacity { NumberAnimation { duration: 900; easing.type: Easing.InOutSine } }
                }

                Row {
                    visible: !root.teaser
                    anchors.right: parent.right
                    anchors.rightMargin: 28
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 6; height: 6; radius: 3
                        color: root.stage === "done" ? "#8fd694" : root.stage === "fail" ? "#e8817a" : "white"
                        opacity: root.stage === "done" || root.stage === "fail" ? 0.9 : pulse.value
                        QtObject { id: pulse; property real value: 0.3 }
                        SequentialAnimation {
                            running: root.stage !== "done" && root.stage !== "fail"
                            loops: Animation.Infinite
                            NumberAnimation { target: pulse; property: "value"; to: 0.9; duration: 800; easing.type: Easing.InOutSine }
                            NumberAnimation { target: pulse; property: "value"; to: 0.3; duration: 800; easing.type: Easing.InOutSine }
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.words[root.stage] || ""
                        color: "white"
                        opacity: 0.5
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 12
                    }
                }
            }
        }
    }
}
