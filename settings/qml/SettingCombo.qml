import QtQuick
import QtQuick.Controls
import "."

ComboBox {
    id: control
    hoverEnabled: true
    implicitHeight: 40
    implicitWidth: Theme.controlWidth
    leftPadding: 13
    rightPadding: 27
    font.family: Theme.uiFont
    font.pixelSize: 13
    contentItem: Text {
        text: control.displayText
        color: control.enabled ? Theme.text : Theme.faint
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
        font: control.font
    }
    indicator: Text {
        x: control.width - 22
        y: (control.height - height) / 2
        text: "⌄"
        color: Theme.muted
        font.pixelSize: 17
    }
    delegate: ItemDelegate {
        id: option
        required property int index
        width: ListView.view.width
        text: control.textAt(index)
        highlighted: control.highlightedIndex === index
        contentItem: Text {
            text: option.text
            color: option.highlighted ? Theme.accent : Theme.text
            font.family: Theme.uiFont
            font.pixelSize: 13
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: 7
            color: option.highlighted ? Theme.raised : "transparent"
        }
    }
    background: Rectangle {
        radius: 10
        border.width: 1
        border.color: control.activeFocus ? Theme.accent : Theme.border
        color: control.hovered ? Theme.raised : Theme.backdrop
    }
    popup: Popup {
        y: control.height + 5
        width: control.width
        padding: 5
        implicitHeight: Math.min(contentItem.implicitHeight + 10, 250)
        contentItem: ListView {
            clip: true
            implicitHeight: contentHeight
            model: control.popup.visible ? control.delegateModel : null
            currentIndex: control.highlightedIndex
            ScrollIndicator.vertical: ScrollIndicator {}
        }
        background: Rectangle { radius: 11; color: Theme.surface; border.color: Theme.border; border.width: 1 }
        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 110 }
        }
    }
}
