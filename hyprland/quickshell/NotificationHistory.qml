import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls

ColumnLayout {
    id: history
    required property var session
    readonly property var notifications: session.notifications
    signal closeRequested()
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

        ActionButton {
            session: history.session
            text: "×"
            Accessible.name: "Close calendar and notifications"
            onClicked: history.closeRequested()
        }
    }

    ActionButton {
        Layout.fillWidth: true
        session: history.session
        text: "Do Not Disturb"
        checkable: true
        checked: history.notifications.doNotDisturb
        selected: checked
        onToggled: history.notifications.doNotDisturb = checked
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
