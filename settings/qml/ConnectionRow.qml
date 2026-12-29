import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import "."

Rectangle {
    id: row
    default property alias details: body.data
    required property string name
    required property string symbol
    required property string description
    property string status: ""
    property string action: ""
    property bool connected: false
    property bool expanded: false
    property bool busy: false
    signal toggleRequested()
    signal actionRequested()

    implicitHeight: stack.implicitHeight + 2 * Theme.sectionPadding
    radius: 13
    color: row.expanded || summary.hovered ? Theme.raised : Theme.surface
    border.width: 1
    border.color: row.expanded || summary.visualFocus ? Theme.accent : Theme.border
    Behavior on color { ColorAnimation { duration: 125 } }

    ColumnLayout {
        id: stack
        x: Theme.sectionPadding
        y: Theme.sectionPadding
        width: parent.width - 2 * Theme.sectionPadding
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Controls.AbstractButton {
                id: summary
                Layout.fillWidth: true
                Layout.minimumWidth: 90
                padding: 0
                hoverEnabled: true
                Accessible.name: row.name + (row.status ? ", " + row.status : "") + (row.expanded ? ", hide details" : ", show details")
                onClicked: row.toggleRequested()
                contentItem: RowLayout {
                    spacing: 10
                    Rectangle {
                        Layout.preferredWidth: 35; Layout.preferredHeight: 35
                        radius: 10
                        color: Theme.backdrop
                        SettingText {
                            anchors.centerIn: parent
                            text: row.symbol
                            font.family: Theme.iconFont
                            font.pixelSize: 17
                            color: row.connected ? Theme.accent : Theme.muted
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        SettingText {
                            Layout.fillWidth: true
                            text: row.name
                            font.weight: Font.DemiBold
                            font.pixelSize: 15
                            wrapMode: Text.NoWrap
                            elide: Text.ElideRight
                        }
                        SettingText {
                            Layout.fillWidth: true
                            visible: text.length > 0
                            text: row.description
                            subdued: true
                            font.pixelSize: 12
                            wrapMode: Text.NoWrap
                            elide: Text.ElideRight
                        }
                    }
                    SettingText {
                        visible: row.status.length > 0 && row.width > 440
                        text: row.status
                        font.pixelSize: 12
                        color: row.connected ? Theme.accent : Theme.muted
                    }
                    SettingText {
                        text: row.expanded ? "⌄" : "›"
                        color: Theme.muted
                        font.pixelSize: 18
                    }
                }
                background: Item {}
            }
            SettingButton {
                Layout.preferredWidth: Theme.actionWidth
                visible: row.action.length > 0
                enabled: !row.busy
                text: row.action
                primary: !row.connected
                Accessible.name: row.action + " " + row.name
                onClicked: row.actionRequested()
            }
        }

        ColumnLayout {
            id: body
            visible: row.expanded
            Layout.fillWidth: true
            spacing: 10
        }
    }
}
