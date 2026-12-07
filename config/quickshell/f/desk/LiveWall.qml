import Quickshell
import Quickshell.Wayland
import QtQuick
import QtMultimedia
import "root:/services"

Scope {
    id: root

    property var screenOverride: null
    readonly property url source: Qt.resolvedUrl("../assets/livewall.mp4")

    Variants {
        model: root.screenOverride ? [root.screenOverride] : Quickshell.screens

        PanelWindow {
            id: win

            required property var modelData
            screen: modelData

            WlrLayershell.namespace: "qs-livewall"
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            anchors { top: true; bottom: true; left: true; right: true }
            exclusiveZone: -1
            color: "transparent"
            mask: Region {}

            readonly property bool seen: Stage.free(win.modelData.name) && !Stage.gaming

            MediaPlayer {
                id: player
                source: root.source
                loops: MediaPlayer.Infinite
                videoOutput: out
                Component.onCompleted: if (win.seen) player.play()
                onMediaStatusChanged: if (mediaStatus === MediaPlayer.LoadedMedia && win.seen) player.play()
            }

            onSeenChanged: win.seen ? player.play() : player.pause()

            VideoOutput {
                id: out
                anchors.fill: parent
                fillMode: VideoOutput.PreserveAspectCrop
                opacity: shown.ready ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 900; easing.type: Easing.InOutCubic } }
            }

            QtObject {
                id: shown
                property bool ready: false
            }

            Timer {
                id: settle
                interval: 350
                onTriggered: shown.ready = true
            }

            Connections {
                target: out.videoSink
                function onVideoFrameChanged() {
                    if (!shown.ready && !settle.running)
                        settle.start();
                }
            }
        }
    }
}
