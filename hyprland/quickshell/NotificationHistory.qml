import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls

ColumnLayout {
    id: history
    required property var session
    readonly property var notifications: session.notifications
    spacing: 9

    RowLayout {
        Layout.fillWidth: true
        Text {
            Layout.fillWidth: true
            text: "Notifications"
            color: history.session.fg
            font.family: history.session.uiFont
            font.pixelSize: 18
            font.weight: Font.Bold
        }

        Controls.Switch {
            id: dnd
            text: "Do Not Disturb"
            checked: history.notifications.doNotDisturb
            onToggled: history.notifications.doNotDisturb = checked
            padding: 0
            spacing: 8
            rightPadding: track.width + spacing
            implicitHeight: 32
            hoverEnabled: true

            contentItem: Text {
                text: dnd.text
                color: dnd.checked ? history.session.fg : history.session.muted
                font.family: history.session.uiFont
                font.pixelSize: 12
                font.weight: Font.DemiBold
                verticalAlignment: Text.AlignVCenter
            }

            indicator: Rectangle {
                id: track
                x: dnd.width - width
                anchors.verticalCenter: parent.verticalCenter
                width: 38
                height: 22
                radius: height / 2
                color: dnd.checked ? history.session.accent : history.session.surface
                border.color: dnd.visualFocus || dnd.hovered ? history.session.accent
                    : Qt.rgba(history.session.fg.r, history.session.fg.g, history.session.fg.b, 0.26)
                border.width: dnd.visualFocus ? 2 : 1
                Behavior on color { ColorAnimation { duration: 120 } }

                Rectangle {
                    width: 14
                    height: width
                    radius: width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    x: dnd.checked ? track.width - width - 4 : 4
                    color: dnd.checked ? history.session.bg : history.session.fg
                    Behavior on x {
                        NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                    }
                }
            }
        }
    }

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        Text {
            anchors.centerIn: parent
            visible: list.count === 0
            text: "No notifications"
            color: history.session.muted
            font.family: history.session.uiFont
            font.pixelSize: 14
        }

        ListView {
            id: list
            anchors.fill: parent
            model: history.notifications.history
            spacing: 7
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Controls.ScrollBar.vertical: Controls.ScrollBar {}

            delegate: NotificationCard {
                required property var modelData
                width: list.width - (list.contentHeight > list.height ? 8 : 0)
                session: history.session
                notice: modelData
            }
        }
    }
}
