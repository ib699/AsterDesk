import QtQuick
import QtQuick.Controls
import "."

Button {
    id: control
    property bool primary: false
    property bool quiet: false
    property bool danger: false
    hoverEnabled: true
    implicitHeight: 40
    leftPadding: 14
    rightPadding: 14
    font.family: Theme.uiFont
    font.pixelSize: 13
    font.weight: Font.DemiBold
    contentItem: Text {
        text: control.text
        font: control.font
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        color: control.primary ? Theme.accentText : control.danger ? Theme.danger : Theme.text
        opacity: control.enabled ? 1 : .46
    }
    background: Rectangle {
        radius: 11
        color: control.primary ? (control.down ? Theme.mix(Theme.accent, Theme.surface, .14)
            : control.hovered ? Theme.mix(Theme.accent, Theme.text, .12) : Theme.accent)
            : control.down ? Theme.mix(Theme.raised, Theme.accent, .13) : control.hovered ? Theme.raised
            : control.quiet ? "transparent" : Theme.surface
        opacity: control.primary && !control.enabled ? .35 : 1
        border.width: control.visualFocus || (!control.primary && !control.quiet) ? 1 : 0
        border.color: control.visualFocus ? Theme.accent : Theme.border
        Behavior on color { ColorAnimation { duration: 95; easing.type: Easing.OutCubic } }
    }
}
