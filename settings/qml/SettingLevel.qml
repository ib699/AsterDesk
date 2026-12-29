import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Layouts
import "."

ColumnLayout {
    id: level
    required property string label
    property real value: 0
    property real minimum: 0
    property real maximum: 100
    property color tint: Theme.accent
    property bool stepButtons: false
    signal moved(real value)
    Layout.fillWidth: true
    spacing: 3

    function adjust(amount) {
        moved(Math.max(minimum, Math.min(maximum, slider.value + amount)))
    }

    RowLayout {
        Layout.fillWidth: true
        SettingText {
            Layout.fillWidth: true
            text: level.label
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }
        SettingText {
            text: Math.round(slider.value) + "%"
            color: level.enabled ? Theme.text : Theme.faint
            horizontalAlignment: Text.AlignRight
            font.pixelSize: 13
            Layout.minimumWidth: 44
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        SettingButton {
            visible: level.stepButtons
            enabled: slider.value > level.minimum
            text: "−"
            quiet: true
            implicitWidth: 32
            implicitHeight: 32
            leftPadding: 0
            rightPadding: 0
            Accessible.name: "Decrease " + level.label.toLowerCase()
            onClicked: level.adjust(-5)
        }

        Controls.Slider {
            id: slider
            Layout.fillWidth: true
            Layout.minimumHeight: 32
            implicitHeight: 32
            hoverEnabled: true
            padding: 3
            from: level.minimum
            to: level.maximum
            value: level.value
            stepSize: 1
            Accessible.name: level.label
            onMoved: level.moved(value)

            background: Rectangle {
                x: slider.leftPadding + slider.handle.width / 2
                y: Math.round((slider.height - height) / 2)
                width: Math.max(0, slider.availableWidth - slider.handle.width)
                height: slider.hovered || slider.pressed ? 6 : 5
                radius: 3
                color: Theme.border
                Rectangle {
                    width: slider.visualPosition * parent.width
                    height: parent.height
                    radius: parent.radius
                    color: level.enabled ? level.tint : Theme.faint
                }
            }
            handle: Rectangle {
                x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
                y: Math.round((slider.height - height) / 2)
                width: 16
                height: width
                radius: width / 2
                color: level.enabled ? Theme.text : Theme.muted
                border.color: slider.visualFocus || slider.pressed ? level.tint : Theme.border
                border.width: slider.visualFocus || slider.pressed ? 2 : 1
            }
        }

        SettingButton {
            visible: level.stepButtons
            enabled: slider.value < level.maximum
            text: "+"
            quiet: true
            implicitWidth: 32
            implicitHeight: 32
            leftPadding: 0
            rightPadding: 0
            Accessible.name: "Increase " + level.label.toLowerCase()
            onClicked: level.adjust(5)
        }
    }
}
