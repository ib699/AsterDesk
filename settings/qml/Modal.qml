import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "."

FocusScope {
    id: modal
    property bool opened: false
    property string heading: ""
    property string description: ""
    property string acceptText: "Continue"
    property string cancelText: "Cancel"
    property string mode: "confirm"
    property int seconds: 0
    property var callback
    property string draft: ""
    readonly property bool validShortcut: /^(?:(?:ALT|CTRL|SHIFT|SUPER)\s*\+\s*)*[A-Za-z0-9_]+$/i.test(draft.trim())
    property bool secondaryVisible: false
    property string secondaryText: "Skip"
    property var secondaryCallback
    z: 15
    visible: opened || opacity > 0
    opacity: opened ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 125 } }

    function show(title, detail, action, fn, type, cancelLabel) {
        if (opened) return false
        heading = title
        description = detail
        acceptText = action
        cancelText = cancelLabel || "Cancel"
        callback = fn
        mode = type || "confirm"
        draft = ""
        input.clear()
        seconds = 0
        secondaryVisible = false
        opened = true
        if (mode === "password") input.forceActiveFocus()
        else modal.forceActiveFocus()
        return true
    }
    function finish(accepted) {
        if (!opened) return
        const fn = callback
        const value = mode === "password" ? input.text : draft
        callback = null
        opened = false
        input.clear()
        if (fn) Qt.callLater(() => fn(accepted, value))
    }
    function keyName(event) {
        const common = {
            [Qt.Key_Return]: "Return", [Qt.Key_Enter]: "KP_Enter", [Qt.Key_Space]: "space",
            [Qt.Key_Tab]: "Tab", [Qt.Key_Backtab]: "Tab", [Qt.Key_Backspace]: "BackSpace",
            [Qt.Key_Delete]: "Delete", [Qt.Key_Insert]: "Insert", [Qt.Key_Home]: "Home",
            [Qt.Key_End]: "End", [Qt.Key_PageUp]: "Prior", [Qt.Key_PageDown]: "Next",
            [Qt.Key_Left]: "Left", [Qt.Key_Right]: "Right", [Qt.Key_Up]: "Up", [Qt.Key_Down]: "Down",
            [Qt.Key_Print]: "Print", [Qt.Key_Comma]: "comma", [Qt.Key_Period]: "period",
            [Qt.Key_Minus]: "minus", [Qt.Key_Plus]: "plus", [Qt.Key_Equal]: "equal",
            [Qt.Key_Slash]: "slash", [Qt.Key_Backslash]: "backslash", [Qt.Key_BracketLeft]: "bracketleft",
            [Qt.Key_BracketRight]: "bracketright", [Qt.Key_Semicolon]: "semicolon",
            [Qt.Key_Apostrophe]: "apostrophe", [Qt.Key_QuoteLeft]: "grave",
            [Qt.Key_VolumeUp]: "XF86AudioRaiseVolume", [Qt.Key_VolumeDown]: "XF86AudioLowerVolume",
            [Qt.Key_VolumeMute]: "XF86AudioMute", [Qt.Key_MonBrightnessUp]: "XF86MonBrightnessUp",
            [Qt.Key_MonBrightnessDown]: "XF86MonBrightnessDown"
        }
        if (common[event.key]) return common[event.key]
        if (event.key >= Qt.Key_F1 && event.key <= Qt.Key_F35) return "F" + (event.key - Qt.Key_F1 + 1)
        if (event.key >= Qt.Key_A && event.key <= Qt.Key_Z) return String.fromCharCode(event.key).toLowerCase()
        if (event.key >= Qt.Key_0 && event.key <= Qt.Key_9) return String.fromCharCode(event.key)
        return ""
    }
    Keys.onPressed: event => {
        if (!opened) return
        if (event.key === Qt.Key_Escape) { finish(false); event.accepted = true; return }
        if (mode !== "shortcut" || typedShortcut.activeFocus) return
        event.accepted = true
        const key = keyName(event)
        if (!key || event.isAutoRepeat) return
        let parts = []
        if (event.modifiers & Qt.AltModifier) parts.push("ALT")
        if (event.modifiers & Qt.ControlModifier) parts.push("CTRL")
        if (event.modifiers & Qt.ShiftModifier) parts.push("SHIFT")
        if (event.modifiers & Qt.MetaModifier) parts.push("SUPER")
        parts.push(key)
        draft = parts.join(" + ")
    }
    Rectangle { anchors.fill: parent; color: "#99101519" }
    MouseArea { anchors.fill: parent }
    Rectangle {
        width: Math.min(parent.width - 44, 475)
        implicitHeight: stack.implicitHeight + 46
        x: (parent.width - width) / 2; y: (parent.height - height) / 2 + (modal.opened ? 0 : 14)
        height: implicitHeight
        radius: 23
        color: Theme.surface
        border.width: 1; border.color: Theme.border
        scale: modal.opened ? 1 : .97
        Behavior on y { NumberAnimation { duration: 155; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 155; easing.type: Easing.OutCubic } }
        ColumnLayout {
            id: stack
            width: parent.width - 46; x: 23; y: 23; spacing: 12
            SettingText { text: modal.heading; font.pixelSize: 24; font.weight: Font.DemiBold; Layout.fillWidth: true }
            SettingText { text: modal.description; subdued: true; Layout.fillWidth: true }
            SettingField {
                id: input
                Layout.fillWidth: true; visible: modal.mode === "password"
                placeholderText: "Wi-Fi password"; echoMode: TextInput.Password
                onAccepted: if (text.length) modal.finish(true)
            }
            SettingField {
                id: typedShortcut
                Layout.fillWidth: true
                visible: modal.mode === "shortcut"
                text: modal.draft
                placeholderText: "Record or type a shortcut, e.g. ALT + F10"
                onTextEdited: modal.draft = text
                onAccepted: if (modal.validShortcut) modal.finish(true)
            }
            Rectangle {
                visible: modal.mode === "countdown"; Layout.fillWidth: true; height: 5
                color: Theme.raised; radius: 3
                Rectangle {
                    width: parent.width * Math.min(1, modal.seconds / 10); height: parent.height
                    color: Theme.accent; radius: 3
                    Behavior on width { NumberAnimation { duration: 180 } }
                }
            }
            RowLayout {
                Layout.alignment: Qt.AlignRight
                SettingButton {
                    visible: modal.secondaryVisible
                    text: modal.secondaryText; quiet: true
                    onClicked: {
                        modal.callback = null
                        const next = modal.secondaryCallback
                        modal.opened = false
                        Qt.callLater(next)
                    }
                }
                SettingButton { text: modal.cancelText; onClicked: modal.finish(false) }
                SettingButton {
                    text: modal.acceptText; primary: true
                    enabled: (modal.mode !== "password" || input.text.length > 0) &&
                        (modal.mode !== "shortcut" || modal.validShortcut)
                    onClicked: modal.finish(true)
                }
            }
        }
    }
}
