import QtQuick
import QtQuick.Layouts
import "."

PageScroll {
    id: page
    required property var app
    property var catalog: []
    property var saved: []
    property var draft: []
    property bool adding: false
    property string error: ""
    readonly property bool dirty: draft.join(",") !== saved.join(",")
    readonly property bool available: saved.length > 0 && catalog.length > 0
    readonly property var choices: {
        const query = search.text.trim().toLowerCase()
        return catalog.filter(layout => !draft.includes(layout.code)
            && (layout.name.toLowerCase().includes(query) || layout.code.startsWith(query)))
    }

    function nameFor(code) {
        return catalog.find(layout => layout.code === code)?.name || code
    }

    function move(index, offset) {
        const order = draft.slice()
        const code = order.splice(index, 1)[0]
        order.splice(index + offset, 0, code)
        draft = order
    }

    function resetPicker() {
        search.clear()
        picker.currentIndex = -1
        adding = false
    }

    Component.onCompleted: {
        reader.run(["keyboard", "status"], (ok, output, message) => {
            saved = (app.json(output, {}).layouts || "").split(",").filter(Boolean)
            draft = saved.slice()
            if (!ok || !saved.length) error = message || "Could not read the current keyboard layouts."
        })
        loader.run(["keyboard", "list"], (ok, output, message) => {
            catalog = app.rows(output).sort((a, b) => a.name.localeCompare(b.name))
            if (!ok || !catalog.length) error = message || "Could not load the keyboard layout catalog."
        })
    }

    Command { id: reader; helper: app.helper }
    Command { id: loader; helper: app.helper }
    Command { id: writer; helper: app.helper }

    SettingGroup {
        title: "Input sources"

        Repeater {
            model: page.draft
            delegate: ColumnLayout {
                required property string modelData
                required property int index
                Layout.fillWidth: true
                spacing: 0

                Rectangle {
                    Layout.fillWidth: true
                    Layout.leftMargin: Theme.sectionPadding - 1; Layout.rightMargin: Theme.sectionPadding - 1
                    visible: index > 0
                    height: 1
                    color: Theme.border
                }

                SettingRow {
                    Layout.leftMargin: Theme.sectionPadding - 1; Layout.rightMargin: Theme.sectionPadding - 1
                    Layout.topMargin: 7; Layout.bottomMargin: 7
                    label: page.nameFor(modelData)
                    detail: index === 0 ? modelData.toUpperCase() + " · Default" : modelData.toUpperCase()

                    SettingButton {
                        text: "↑"
                        quiet: true
                        enabled: index > 0 && !writer.running
                        Accessible.name: "Move " + page.nameFor(modelData) + " up"
                        onClicked: page.move(index, -1)
                    }
                    SettingButton {
                        text: "↓"
                        quiet: true
                        enabled: index < page.draft.length - 1 && !writer.running
                        Accessible.name: "Move " + page.nameFor(modelData) + " down"
                        onClicked: page.move(index, 1)
                    }
                    SettingButton {
                        text: "Remove"
                        quiet: true
                        danger: true
                        enabled: page.draft.length > 1 && !writer.running
                        Accessible.name: "Remove " + page.nameFor(modelData)
                        onClicked: page.draft = page.draft.filter(code => code !== modelData)
                    }
                }
            }
        }

        SettingLink {
            text: "Add a layout"
            glyph: "󰐕"
            divider: page.draft.length > 0
            visible: !page.adding && page.available
            enabled: page.draft.length < 4 && !writer.running
            value: page.draft.length === 4 ? "4 layouts maximum" : ""
            onClicked: {
                page.adding = true
                search.forceActiveFocus()
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.margins: Theme.sectionPadding - 1
            spacing: 7
            visible: page.adding && page.draft.length < 4

            SettingField {
                id: search
                Layout.fillWidth: true
                placeholderText: "Search layouts"
                Accessible.name: "Search keyboard layouts"
                onTextEdited: picker.currentIndex = -1
            }

            RowLayout {
                Layout.fillWidth: true
                SettingCombo {
                    id: picker
                    Layout.fillWidth: true
                    Layout.minimumWidth: 120
                    model: page.choices
                    textRole: "name"
                    currentIndex: -1
                    displayText: currentIndex >= 0 ? currentText : count ? "Choose a layout" : "No matching layouts"
                    enabled: count > 0
                    Accessible.name: "Choose a keyboard layout"
                }
                SettingButton {
                    text: "Add"
                    primary: true
                    enabled: picker.currentIndex >= 0 && !writer.running
                    onClicked: {
                        const code = page.choices[picker.currentIndex].code
                        page.resetPicker()
                        page.draft = page.draft.concat(code)
                    }
                }
                SettingButton { text: "Cancel"; quiet: true; onClicked: page.resetPicker() }
            }
        }

        SettingText {
            Layout.fillWidth: true
            Layout.margins: Theme.sectionPadding - 1
            visible: !page.saved.length
            text: reader.running ? "Loading layouts…" : "Keyboard layouts are unavailable."
            subdued: true
        }
    }

    SettingText {
        Layout.fillWidth: true
        visible: page.saved.length > 0
        text: "Press Shift+Space or click the bar’s keyboard indicator to switch layouts."
        subdued: true
        font.pixelSize: 12
    }

    SettingText {
        Layout.fillWidth: true
        visible: page.error.length > 0
        color: Theme.danger
        text: page.error
    }

    RowLayout {
        Layout.alignment: Qt.AlignRight
        visible: page.dirty || writer.running
        SettingButton {
            text: "Discard"
            quiet: true
            enabled: !writer.running
            onClicked: {
                page.draft = page.saved.slice()
                page.error = ""
                page.resetPicker()
            }
        }
        SettingButton {
            text: writer.running ? "Applying…" : "Apply layouts"
            primary: true
            enabled: page.available && page.dirty && !writer.running
            onClicked: {
                const order = page.draft.slice()
                page.error = ""
                writer.run(["keyboard", "apply"].concat(order), (ok, output, message) => {
                    if (!ok) {
                        page.error = message || "Could not apply keyboard layouts."
                        return
                    }
                    page.saved = order
                    app.report("Keyboard layouts updated.", false)
                })
            }
        }
    }

    SettingGroup {
        title: "Shortcuts"
        SettingLink {
            text: "Keyboard shortcuts"
            glyph: "󰌌"
            onClicked: app.navigate("keyboard", "shortcuts")
        }
    }
}
