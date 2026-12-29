import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "."

AbstractButton {
    id: link
    property string glyph: ""
    property string detail: ""
    property string value: ""
    property bool divider: false
    Layout.fillWidth: true
    implicitHeight: Math.max(54, contentItem.implicitHeight + 16)
    padding: Theme.sectionPadding - 1
    topPadding: 8
    bottomPadding: 8
    hoverEnabled: true
    Accessible.name: [text, value].filter(Boolean).join(", ")
    Accessible.description: detail

    contentItem: RowLayout {
        spacing: 11
        SettingText {
            text: link.glyph
            visible: text.length > 0
            font.family: Theme.iconFont
            font.pixelSize: 18
            color: Theme.accent
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3
            SettingText { text: link.text; font.weight: Font.DemiBold; Layout.fillWidth: true }
            SettingText {
                visible: text.length > 0
                text: link.detail
                subdued: true
                font.pixelSize: 12
                Layout.fillWidth: true
            }
        }
        SettingText {
            visible: text.length > 0
            text: link.value
            subdued: true
            font.pixelSize: 13
            horizontalAlignment: Text.AlignRight
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
            Layout.maximumWidth: link.width * .34
        }
        SettingText { text: "›"; subdued: true; font.pixelSize: 19 }
    }

    background: Item {
        Rectangle {
            anchors { fill: parent; margins: 4 }
            radius: 8
            color: link.down ? Theme.mix(Theme.raised, Theme.accent, .13)
                : link.hovered || link.visualFocus ? Theme.raised : "transparent"
            border.width: link.visualFocus ? 1 : 0
            border.color: Theme.accent
            Behavior on color { ColorAnimation { duration: 95; easing.type: Easing.OutCubic } }
        }
        Rectangle {
            visible: link.divider
            anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: Theme.sectionPadding - 1; rightMargin: Theme.sectionPadding - 1 }
            height: 1
            color: Theme.border
        }
    }
}
