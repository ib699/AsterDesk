import QtQuick
import QtQuick.Controls
import "."

Switch {
    id: control
    implicitWidth: 86
    implicitHeight: 36
    padding: 0
    hoverEnabled: true

    contentItem: SettingText {
        text: control.checked ? "On" : "Off"
        font.pixelSize: 13
        color: control.enabled ? Theme.text : Theme.faint
        verticalAlignment: Text.AlignVCenter
        rightPadding: 48
    }

    indicator: Rectangle {
        x: control.width - width
        y: Math.round((control.height - height) / 2)
        width: 42
        height: 24
        radius: height / 2
        color: control.checked ? Theme.accent : control.hovered ? Theme.raised : Theme.backdrop
        border.color: control.visualFocus ? Theme.accent : Theme.border
        border.width: control.visualFocus ? 2 : 1
        opacity: control.enabled ? 1 : .55
        Behavior on color { ColorAnimation { duration: 110 } }

        Rectangle {
            width: 16
            height: width
            radius: width / 2
            x: control.checked ? parent.width - width - 4 : 4
            anchors.verticalCenter: parent.verticalCenter
            color: control.checked ? Theme.accentText : Theme.muted
            Behavior on x { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
        }
    }
    background: Item {}
}
