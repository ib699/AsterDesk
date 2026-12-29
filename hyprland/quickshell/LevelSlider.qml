import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls

RowLayout {
    id: level
    required property var session
    required property string caption
    required property string icon
    required property real value
    required property bool available
    property bool clickableIcon: false
    property color accent: session.accent
    signal levelMoved(real value)
    signal iconClicked()

    spacing: 8

    Item {
        Layout.preferredWidth: 29
        Layout.preferredHeight: 32

        Text {
            visible: !level.clickableIcon
            anchors.centerIn: parent
            text: level.icon
            color: level.accent
            opacity: level.available ? 1 : 0.55
            font.family: level.session.nerdFont
            font.pixelSize: 17
        }
        QuickControl {
            visible: level.clickableIcon
            anchors.fill: parent
            session: level.session
            symbol: level.icon
            enabled: level.available
            Accessible.name: "Toggle " + level.caption.toLowerCase() + " mute"
            onClicked: level.iconClicked()
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2
        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                text: level.caption
                font.family: level.session.uiFont
                font.pixelSize: 13
                font.weight: Font.DemiBold
                color: level.session.fg
            }
            Text {
                text: level.available ? Math.round(slider.value * 100) + "%" : "Unavailable"
                font.family: level.session.uiFont
                font.pixelSize: 12
                color: level.session.muted
            }
        }

        Controls.Slider {
            id: slider
            Layout.fillWidth: true
            enabled: level.available
            value: level.value
            from: 0
            to: 1
            stepSize: 0.01
            Accessible.name: level.caption
            padding: 3
            implicitHeight: 19
            onMoved: level.levelMoved(value)

            background: Rectangle {
                x: slider.leftPadding
                y: (slider.height - height) / 2
                width: slider.availableWidth
                height: 5
                radius: 3
                color: Qt.tint(level.session.bg, Qt.rgba(level.session.fg.r, level.session.fg.g, level.session.fg.b, 0.16))
                Rectangle {
                    width: slider.visualPosition * parent.width
                    height: parent.height
                    radius: parent.radius
                    color: level.accent
                }
            }
            handle: Rectangle {
                x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
                y: (slider.height - height) / 2
                width: 13
                height: 13
                radius: 7
                color: level.session.fg
                border.color: level.accent
            }
        }
    }
}
