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
    required property bool connected
    required property bool available
    property bool expanded: false
    signal open()
    signal changePower()

    readonly property color tint: connected ? session.green : session.accent
    implicitHeight: 58
    implicitWidth: 186
    radius: 10
    color: Qt.tint(session.surface, Qt.rgba(tint.r, tint.g, tint.b, connected ? 0.13 : 0.04))
    border.color: Qt.rgba(tint.r, tint.g, tint.b, expanded || connected ? 0.55 : 0.24)

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 7
        anchors.rightMargin: 7
        spacing: 5

        Controls.AbstractButton {
            id: browse
            Layout.fillWidth: true
            Layout.fillHeight: true
            padding: 5
            hoverEnabled: true
            Accessible.name: tile.title + " list, " + tile.detail
            onClicked: tile.open()
            background: Rectangle {
                radius: 7
                color: browse.hovered || browse.activeFocus
                    ? Qt.rgba(tile.tint.r, tile.tint.g, tile.tint.b, 0.14) : "transparent"
            }
            contentItem: RowLayout {
                spacing: 7
                Rectangle {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    Layout.alignment: Qt.AlignVCenter
                    radius: 7
                    color: Qt.rgba(tile.tint.r, tile.tint.g, tile.tint.b, tile.powered ? 0.17 : 0.07)
                    Text {
                        anchors.fill: parent
                        text: tile.icon
                        color: tile.powered ? tile.tint : tile.session.muted
                        font.family: tile.session.nerdFont
                        font.pixelSize: 17
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 1
                    Text {
                        Layout.fillWidth: true
                        text: tile.title
                        font.family: tile.session.uiFont
                        font.weight: Font.DemiBold
                        font.pixelSize: 14
                        color: tile.session.fg
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: tile.detail
                        textFormat: Text.PlainText
                        font.family: tile.session.uiFont
                        font.pixelSize: 11
                        color: tile.session.muted
                        elide: Text.ElideRight
                    }
                }
                Text {
                    Layout.alignment: Qt.AlignVCenter
                    text: tile.expanded ? "⌄" : "›"
                    color: tile.tint
                    font.pixelSize: 16
                }
            }
        }

        Controls.Switch {
            id: power
            Layout.alignment: Qt.AlignVCenter
            enabled: tile.available
            checked: tile.powered
            padding: 0
            implicitWidth: 40
            implicitHeight: 31
            Accessible.name: tile.title + " power"
            onClicked: tile.changePower()
            indicator: Rectangle {
                anchors.centerIn: parent
                width: 35
                height: 19
                radius: 10
                opacity: power.enabled ? 1 : 0.55
                color: tile.powered ? tile.tint : tile.session.bg
                border.color: power.activeFocus || power.hovered ? tile.tint : Qt.rgba(tile.session.fg.r, tile.session.fg.g, tile.session.fg.b, 0.22)
                Rectangle {
                    x: tile.powered ? parent.width - width - 3 : 3
                    anchors.verticalCenter: parent.verticalCenter
                    width: 13
                    height: 13
                    radius: 7
                    color: tile.powered ? tile.session.bg : tile.session.muted
                }
            }
        }
    }
}
