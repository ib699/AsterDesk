import QtQuick
import QtQuick.Layouts
import "."

ColumnLayout {
    id: details
    required property var groups
    property string message: ""
    spacing: 12

    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.border }

    SettingText {
        visible: details.message.length > 0
        text: details.message
        subdued: true
        Layout.fillWidth: true
    }

    GridLayout {
        id: detailGrid
        Layout.fillWidth: true
        columns: details.width >= 600 && details.groups.length > 1 ? 2 : 1
        columnSpacing: 22
        rowSpacing: 14
        uniformCellWidths: true

        Repeater {
            model: details.groups
            delegate: ColumnLayout {
                id: group
                required property int index
                required property var modelData
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                Layout.columnSpan: index === details.groups.length - 1 && details.groups.length % detailGrid.columns ? detailGrid.columns : 1
                spacing: 7
                SettingText { text: group.modelData.title; font.weight: Font.DemiBold; color: Theme.accent }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    rowSpacing: 6
                    columnSpacing: 18
                    Repeater {
                        model: group.modelData.fields.reduce((items, field) => items.concat(field), [])
                        delegate: TextEdit {
                            required property int index
                            required property string modelData
                            readonly property bool isValue: index % 2 === 1
                            Layout.fillWidth: isValue
                            Layout.alignment: Qt.AlignTop
                            text: modelData
                            textFormat: TextEdit.PlainText
                            readOnly: true
                            selectByMouse: isValue
                            activeFocusOnTab: isValue
                            wrapMode: TextEdit.Wrap
                            color: isValue ? Theme.text : Theme.muted
                            selectionColor: Theme.accent
                            selectedTextColor: Theme.accentText
                            font.family: Theme.uiFont
                            font.pixelSize: 13
                        }
                    }
                }
            }
        }
    }
}
