import QtQuick
import "root:/design"
import "root:/services"

Item {
    id: row

    required property int index
    required property int nid
    required property string body
    required property bool leaving

    property var sheet: null
    readonly property alias edit: edit
    readonly property alias ink: veil
    readonly property bool current: row.sheet.at === row.index
    readonly property real textY: 2
    property real fold: 0
    property string was: ""
    property bool ready: false

    height: (edit.height + row.textY * 2) * (1 - row.fold)

    Component.onCompleted: {
        edit.text = row.body;
        row.was = row.body;
        row.ready = true;
        if (row.body !== "") {
            edit.opacity = 0;
            wake.interval = 1 + row.sheet.delayFor(row.index);
            wake.start();
        }
        if (row.current) edit.forceActiveFocus();
    }
    onCurrentChanged: if (row.current) edit.forceActiveFocus()
    onLeavingChanged: if (row.leaving) out.start()

    Timer { id: wake; onTriggered: { veil.rise(); edit.opacity = 1; } }

    function save() {
        saver.stop();
        if (row.ready && !row.leaving) row.sheet.save(row.index, edit.text);
    }
    Timer { id: saver; interval: 500; onTriggered: row.save() }

    SequentialAnimation {
        id: out
        ScriptAction {
            script: {
                edit.deselect();
                veil.inkW = Math.max(12, edit.contentWidth);
                veil.inkH = edit.contentHeight;
            }
        }
        NumberAnimation { target: veil; property: "melt"; from: 0.001; to: 1; duration: 820; easing.type: Easing.Linear }
        ScriptAction {
            script: {
                for (let i = 0; i < veil.cells; i++) {
                    const p = veil.pearl(i);
                    row.sheet.spill(row, edit.x + p.x - veil.pad, edit.y + p.y - veil.pad, p.z, i);
                }
                veil.visible = false;
                edit.opacity = 0;
            }
        }
        NumberAnimation { target: row; property: "fold"; to: 1; duration: 460; easing.type: Easing.InOutCubic }
        ScriptAction { script: row.sheet.gone(row.nid) }
    }

    BlackGlass {
        id: bead
        x: 24 - width / 2
        y: row.textY + veil.lineH / 2 - height / 2
        width: 14
        height: 14
        rad: 7
        tint: row.sheet.tone
        lampK: 1
        lamp: Qt.vector4d(7, 10, 0, 1)
        opacity: row.nid > 0 && !row.leaving && palm.hovered ? 1 : 0
        visible: opacity > 0.01
        scale: tap.pressed ? 0.8 : 0.7 + 0.3 * opacity
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.InOutSine } }
    }
    MouseArea {
        id: tap
        width: 44
        height: row.height
        enabled: row.nid > 0 && !row.leaving
        cursorShape: Qt.PointingHandCursor
        onClicked: row.sheet.dissolve(row.index)
    }
    HoverHandler { id: palm }

    TextEdit {
        id: edit
        x: 44
        y: row.textY
        width: row.width - 44 - 36
        color: Qt.rgba(0.95, 0.965, 1, 0.96)
        selectionColor: Colors.alpha(row.sheet.tone, 0.45)
        selectedTextColor: "white"
        font.family: Fonts.pen
        font.pixelSize: 30
        font.features: ({ "calt": 0, "liga": 0, "clig": 0 })
        wrapMode: TextEdit.Wrap
        textFormat: TextEdit.PlainText
        selectByMouse: true
        readOnly: row.leaving
        cursorDelegate: Item {}
        onActiveFocusChanged: if (activeFocus) row.sheet.at = row.index

        onTextChanged: {
            if (!row.ready) return;
            if (wake.running) { wake.stop(); edit.opacity = 1; }
            const diff = veil.changed(row.was, edit.text);
            row.was = edit.text;
            saver.restart();
            row.sheet.touched(row, edit.x + edit.cursorRectangle.x, edit.y + edit.cursorRectangle.y + veil.lineH / 2, diff);
        }

        Keys.onPressed: (event) => {
            const ctrl = event.modifiers & Qt.ControlModifier;
            const shift = event.modifiers & Qt.ShiftModifier;
            event.accepted = true;
            if (event.key === Qt.Key_Escape) row.sheet.close();
            else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !shift) row.sheet.enter(row.index);
            else if (event.key === Qt.Key_Delete && shift || event.key === Qt.Key_D && ctrl) row.sheet.dissolve(row.index);
            else if (event.key === Qt.Key_Z && ctrl && !shift && !edit.canUndo) row.sheet.revive();
            else if (event.key === Qt.Key_Backspace && edit.text === "") { if (!event.isAutoRepeat) row.sheet.blank(row.index); }
            else if (event.key === Qt.Key_Up && edit.cursorRectangle.y < 4) row.sheet.go(row.index, -1);
            else if (event.key === Qt.Key_Down && edit.cursorRectangle.y + edit.cursorRectangle.height > edit.contentHeight - 4) row.sheet.go(row.index, 1);
            else event.accepted = false;
        }
    }

    Text {
        x: edit.x
        y: edit.y
        text: I18n.t("notes.hint")
        color: Qt.rgba(1, 1, 1, 0.26)
        font: edit.font
        opacity: edit.text === "" && row.sheet.rows === 1 ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.InOutSine } }
    }

    InkVeil {
        id: veil
        x: edit.x
        y: edit.y
        width: edit.width
        height: edit.height
        edit: edit
        tone: row.sheet.tone
        lineH: Math.max(20, edit.cursorRectangle.height)
    }
}
