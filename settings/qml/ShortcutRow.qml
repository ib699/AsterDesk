import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "."

RowLayout {
    id: row
    required property string action
    required property string sequence
    property bool changed: false
    property bool selecting: false
    property bool chosen: false
    signal editRequested()
    signal selectionRequested()
    signal undoRequested()

    spacing: 6

    AbstractButton {
        id: actionButton
        Layout.fillWidth: true
        Layout.minimumHeight: 43
        enabled: row.enabled
        leftPadding: 8
        rightPadding: 8
        hoverEnabled: true
        Accessible.name: row.action + ", " + row.sequence + (row.changed ? ", edited" : "")
        Accessible.description: row.selecting ? "Select shortcut" : "Edit shortcut"
        Accessible.checkable: row.selecting
        Accessible.checked: row.chosen
        onClicked: if (row.selecting) row.selectionRequested(); else row.editRequested()

        background: Rectangle {
            radius: 9
            color: actionButton.hovered || row.chosen || actionButton.visualFocus ? Theme.raised : "transparent"
            border.width: actionButton.visualFocus ? 1 : 0
            border.color: Theme.accent
            Behavior on color { ColorAnimation { duration: 100 } }
        }
        contentItem: RowLayout {
            spacing: 9
            Rectangle {
                visible: row.selecting
                implicitWidth: 17
                implicitHeight: 17
                radius: 4
                color: row.chosen ? Theme.accent : Theme.backdrop
                border.width: 1
                border.color: row.chosen ? Theme.accent : Theme.border
                SettingText {
                    visible: row.chosen
                    text: "✓"
                    anchors.centerIn: parent
                    font.pixelSize: 12
                    color: Theme.accentText
                }
            }
            SettingText {
                Layout.fillWidth: true
                text: row.action
                font.weight: Font.Medium
                font.pixelSize: 14
                wrapMode: Text.Wrap
            }
            ShortcutKeys {
                sequence: row.sequence
                highlighted: row.changed
            }
            SettingText {
                visible: !row.selecting
                text: "›"
                subdued: true
                font.pixelSize: 18
            }
        }
    }
    SettingButton {
        visible: row.changed && !row.selecting
        text: "↶"
        quiet: true
        implicitWidth: 33
        implicitHeight: 32
        leftPadding: 6
        rightPadding: 6
        font.pixelSize: 17
        Accessible.name: "Undo edit for " + row.action
        onClicked: row.undoRequested()
    }
}
