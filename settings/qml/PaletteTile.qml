import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import "."

Controls.AbstractButton {
    id: tile
    required property var paletteData
    property bool current: false
    property bool chosen: false
    padding: 8
    hoverEnabled: true
    Accessible.name: text + (current ? ", active palette" : chosen ? ", selected palette" : "")

    contentItem: ColumnLayout {
        spacing: 5
        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            Repeater {
                model: [tile.paletteData.background, tile.paletteData.surface, tile.paletteData.color, tile.paletteData.detail]
                delegate: Rectangle {
                    required property string modelData
                    Layout.fillWidth: true
                    implicitHeight: 14
                    radius: 4
                    color: modelData || Theme.surface
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            SettingText {
                text: tile.text
                Layout.fillWidth: true
                font.weight: Font.DemiBold
                font.pixelSize: 13
                wrapMode: Text.NoWrap
                elide: Text.ElideRight
            }
            SettingText {
                text: tile.current ? "Active" : tile.chosen ? "✓" : ""
                visible: text.length > 0
                font.pixelSize: 11
                color: Theme.accent
            }
        }
    }
    background: Rectangle {
        radius: 10
        color: tile.chosen || tile.hovered ? Theme.raised : Theme.backdrop
        border.width: tile.chosen ? 2 : 1
        border.color: tile.chosen || tile.visualFocus ? Theme.accent : Theme.border
        Behavior on color { ColorAnimation { duration: 110 } }
    }
}
