import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls

Rectangle {
    id: tile
    required property var session
    required property string title
    required property string detail
    required property string icon
    required property bool powered
    required property bool canToggle
    property bool hasDetails: false
    property bool expanded: false
    signal open()
    signal toggle()

    implicitHeight: 60
    radius: 12
    color: Qt.tint(session.bg, Qt.rgba(session.accent.r, session.accent.g, session.accent.b, powered ? 0.105 : 0.045))
    border.color: Qt.rgba(session.accent.r, session.accent.g, session.accent.b, expanded ? 0.53 : powered ? 0.30 : 0.15)
    Behavior on color { ColorAnimation { duration: 140 } }

    RowLayout {
        anchors { fill: parent; margins: 4 }
        spacing: 4

        Controls.AbstractButton {
            id: body
            Layout.fillWidth: true
            Layout.fillHeight: true
            padding: 7
            hoverEnabled: true
            enabled: tile.hasDetails || tile.canToggle
            Accessible.name: tile.hasDetails ? tile.title + ", " + tile.detail + ", details"
                : tile.title + ", " + tile.detail
            Accessible.role: tile.hasDetails ? Accessible.Button : Accessible.CheckBox
            Accessible.checked: !tile.hasDetails && tile.powered
            onClicked: tile.hasDetails ? tile.open() : tile.toggle()

            contentItem: RowLayout {
                spacing: 7
                Rectangle {
                    Layout.preferredWidth: 30
                    Layout.preferredHeight: 30
                    radius: 8
                    color: Qt.tint(tile.session.bg, Qt.rgba(tile.session.accent.r,
                        tile.session.accent.g, tile.session.accent.b, tile.powered ? 0.19 : 0.10))
                    Text {
                        anchors.centerIn: parent
                        text: tile.icon
                        color: tile.powered ? tile.session.accent : tile.session.muted
                        font.family: tile.session.nerdFont
                        font.pixelSize: 17
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        Layout.fillWidth: true
                        text: tile.title
                        color: tile.session.fg
                        font.family: tile.session.uiFont
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: tile.detail
                        textFormat: Text.PlainText
                        color: tile.session.muted
                        font.family: tile.session.uiFont
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }
                Text {
                    visible: tile.hasDetails
                    text: tile.expanded ? "⌄" : "›"
                    color: tile.session.muted
                    font.pixelSize: 14
                }
            }
            background: Rectangle {
                radius: 8
                color: body.enabled && (body.hovered || body.down)
                    ? Qt.rgba(tile.session.fg.r, tile.session.fg.g, tile.session.fg.b, 0.07) : "transparent"
                border.color: body.visualFocus ? tile.session.accent : "transparent"
            }
        }

        Controls.AbstractButton {
            id: power
            Layout.preferredWidth: 41
            Layout.fillHeight: true
            enabled: tile.canToggle
            hoverEnabled: true
            Accessible.role: Accessible.CheckBox
            Accessible.checkable: true
            Accessible.checked: tile.powered
            Accessible.name: "Toggle " + tile.title
            onClicked: tile.toggle()

            background: Rectangle {
                radius: 8
                color: power.enabled && (power.hovered || power.down)
                    ? Qt.rgba(tile.session.fg.r, tile.session.fg.g, tile.session.fg.b, 0.07) : "transparent"
                border.color: power.visualFocus ? tile.session.accent : "transparent"
            }
            Rectangle {
                id: track
                anchors.centerIn: parent
                width: 30
                height: 17
                radius: height / 2
                opacity: power.enabled ? 1 : 0.50
                color: tile.powered ? tile.session.accent : tile.session.bg
                border.color: tile.powered ? tile.session.accent
                    : Qt.rgba(tile.session.fg.r, tile.session.fg.g, tile.session.fg.b, 0.28)
                Rectangle {
                    width: 11
                    height: width
                    radius: width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    x: tile.powered ? track.width - width - 3 : 3
                    color: tile.powered ? tile.session.bg : tile.session.muted
                    Behavior on x { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                }
            }
        }
    }
}
