import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "."

SettingButton {
    id: picker
    required property string label
    required property var options
    property string currentValue: ""
    property string placeholder: "Choose"
    signal chosen(string value)
    readonly property var current: options.find(option => option.value === currentValue)
    readonly property var matches: {
        const words = search.text.toLowerCase().trim().split(/\s+/).filter(Boolean)
        if (!words.length) return options
        return options.filter(option => {
            const text = [option.title, option.detail, option.value].filter(Boolean).join(" ").toLowerCase()
            return words.every(word => text.includes(word))
        })
    }

    text: current?.title || placeholder
    Accessible.name: label + ", " + text
    onClicked: popup.open()
    onVisibleChanged: if (!visible) popup.close()

    function choose(option) {
        if (!option) return
        popup.close()
        chosen(option.value)
        forceActiveFocus()
    }

    contentItem: RowLayout {
        spacing: 8
        SettingText {
            Layout.fillWidth: true
            text: picker.text
            horizontalAlignment: Text.AlignLeft
            verticalAlignment: Text.AlignVCenter
            font.pixelSize: 13
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
        }
        SettingText {
            text: "⌄"
            subdued: true
            font.pixelSize: 16
        }
    }

    Popup {
        id: popup
        y: picker.height + 6
        width: picker.width
        height: 310
        modal: true
        dim: false
        padding: 7
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        onOpened: {
            search.clear()
            results.currentIndex = Math.max(0, picker.matches.findIndex(option => option.value === picker.currentValue))
            results.positionViewAtIndex(results.currentIndex, ListView.Contain)
            search.forceActiveFocus()
        }

        enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 90 } }
        background: Rectangle { radius: 13; color: Theme.surface; border.color: Theme.border; border.width: 1 }
        contentItem: ColumnLayout {
            spacing: 6
            SettingField {
                id: search
                Layout.fillWidth: true
                placeholderText: "Filter " + picker.label.toLowerCase()
                Accessible.name: placeholderText
                onTextEdited: {
                    results.currentIndex = 0
                    results.positionViewAtBeginning()
                }
                onAccepted: picker.choose(picker.matches[results.currentIndex])
                Keys.onDownPressed: {
                    results.incrementCurrentIndex()
                    results.positionViewAtIndex(results.currentIndex, ListView.Contain)
                }
                Keys.onUpPressed: {
                    results.decrementCurrentIndex()
                    results.positionViewAtIndex(results.currentIndex, ListView.Contain)
                }
            }
            ListView {
                id: results
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: picker.matches
                keyNavigationEnabled: false
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {}
                delegate: ItemDelegate {
                    id: row
                    required property var modelData
                    required property int index
                    width: ListView.view.width - 4
                    height: modelData.detail ? 42 : 34
                    highlighted: results.currentIndex === index
                    Accessible.name: [modelData.title, modelData.detail].filter(Boolean).join(", ")
                    onClicked: picker.choose(modelData)
                    contentItem: ColumnLayout {
                        spacing: 0
                        SettingText {
                            Layout.fillWidth: true
                            text: row.modelData.title
                            horizontalAlignment: Text.AlignLeft
                            color: row.modelData.value === picker.currentValue ? Theme.accent : Theme.text
                            font.pixelSize: 13
                            wrapMode: Text.NoWrap
                            elide: Text.ElideRight
                        }
                        SettingText {
                            Layout.fillWidth: true
                            visible: !!row.modelData.detail
                            text: row.modelData.detail || ""
                            subdued: true
                            font.pixelSize: 11
                            wrapMode: Text.NoWrap
                            elide: Text.ElideRight
                        }
                    }
                    background: Rectangle {
                        radius: 7
                        color: row.highlighted || row.hovered ? Theme.raised : "transparent"
                    }
                }
                SettingText {
                    visible: results.count === 0
                    anchors.centerIn: parent
                    text: "No matches"
                    subdued: true
                }
            }
        }
    }
}
