import QtQuick

Item {
    id: icon
    required property var session

    implicitWidth: 20
    implicitHeight: 20
    readonly property color ink: session.charging ? session.fg
        : session.charge <= 10 ? session.red
        : session.charge <= 20 ? session.yellow : session.fg

    Rectangle {
        width: 3
        height: 2
        radius: 1
        anchors { horizontalCenter: casing.horizontalCenter; bottom: casing.top }
        color: icon.ink
    }
    Rectangle {
        id: casing
        width: 9
        height: 12
        radius: 2
        anchors { centerIn: parent; verticalCenterOffset: 1 }
        color: "transparent"
        border.width: 1
        border.color: icon.ink

        Rectangle {
            visible: !icon.session.charging
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 2 }
            height: Math.round((casing.height - 4) * Math.min(100, Math.max(0, icon.session.charge)) / 100)
            radius: 1
            color: icon.ink
            Behavior on height { NumberAnimation { duration: 120 } }
        }
        Text {
            visible: icon.session.charging
            anchors.centerIn: parent
            text: ""
            font.family: icon.session.nerdFont
            font.pixelSize: 9
            color: icon.ink
        }
    }
}
