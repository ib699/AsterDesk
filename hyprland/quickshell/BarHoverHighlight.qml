import QtQuick

Rectangle {
    required property Item target
    required property bool hovered

    anchors.centerIn: target
    width: target.width + 6
    height: target.height - 8
    radius: height / 2
    opacity: hovered ? 1 : 0
    z: -1

    Behavior on opacity { NumberAnimation { duration: 95; easing.type: Easing.OutCubic } }
}
