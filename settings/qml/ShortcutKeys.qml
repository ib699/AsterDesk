import QtQuick
import QtQuick.Layouts
import "Shortcuts.js" as ShortcutData
import "."

RowLayout {
    id: keys
    required property string sequence
    property bool highlighted: false
    spacing: 4

    Repeater {
        model: ShortcutData.keycaps(keys.sequence)
        delegate: Rectangle {
            required property string modelData
            implicitWidth: Math.max(25, caption.implicitWidth + 14)
            implicitHeight: 25
            radius: 6
            color: keys.highlighted ? Theme.raised : Theme.backdrop
            border.width: 1
            border.color: keys.highlighted ? Theme.accent : Theme.border
            SettingText {
                id: caption
                anchors.centerIn: parent
                text: modelData
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: keys.highlighted ? Theme.accent : Theme.text
            }
        }
    }
}
