import QtQuick
import QtQuick.Controls
import "."

TextField {
    id: control
    font.family: Theme.uiFont
    font.pixelSize: 14
    color: Theme.text
    placeholderTextColor: Theme.faint
    selectionColor: Theme.accent
    selectedTextColor: Theme.accentText
    implicitHeight: 40
    leftPadding: 12
    rightPadding: 12
    selectByMouse: true
    background: Rectangle {
        color: Theme.backdrop
        radius: 10
        border.color: control.activeFocus ? Theme.accent : Theme.border
        border.width: 1
    }
}
