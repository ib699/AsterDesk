import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Shortcuts.js" as ShortcutData
import "."

Item {
    id: page
    required property var app

    property var shortcuts: []
    property var edits: ({})
    property var checked: ({})
    property string category: ""
    property bool selecting: false
    property string base: ""
    property string fingerprint: ""
    property string loadError: ""
    property string saveError: ""
    property var batch: []
    property int batchSize: 0
    property string payload: ""

    readonly property string editedCategory: "@edited"
    readonly property int pending: Object.keys(edits).length
    readonly property var selected: shortcuts.filter(row => checked[row.id])
    readonly property var categories: [...new Set(shortcuts.map(row => row.category))]
    readonly property bool compact: width < 655
    readonly property string query: filter.text.trim()
    readonly property var filtered: shortcuts.filter(row => {
        if (category === editedCategory && !edits[row.id]) return false
        if (category !== "" && category !== editedCategory && row.category !== category) return false
        return !query || ShortcutData.matches(row, keyFor(row), query)
    })
    readonly property var results: {
        let ordered = []
        for (const name of categories) {
            const group = filtered.filter(row => row.category === name)
            if (!group.length) continue
            if (!category || category === editedCategory) ordered.push({heading: name})
            ordered = ordered.concat(group)
        }
        return ordered
    }
    readonly property var filters: [
        { id: "", label: "All shortcuts", count: shortcuts.length },
        { id: editedCategory, label: "Edited", count: pending }
    ].concat(categories.map(name => ({
        id: name, label: name, count: shortcuts.filter(row => row.category === name).length
    })))

    function keyFor(row) { return edits[row.id] || row.key }

    function withValue(object, key, value) {
        const result = Object.assign({}, object)
        if (value) result[key] = value
        else delete result[key]
        return result
    }

    function chooseCategory(id) {
        category = id
        list.positionViewAtBeginning()
    }

    function load() {
        reader.run(["shortcuts", "list"], (ok, output, error) => {
            const split = output.indexOf("\n")
            if (!ok || split < 0) { loadError = error || "Could not read the shortcuts."; return }
            const source = output.slice(split + 1)
            const bindings = app.wayland ? ShortcutData.hyprRows(source) : ShortcutData.dwmRows(source)
            if (!bindings.length) { loadError = "No shortcuts were found in the configuration."; return }
            loadError = ""
            fingerprint = output.slice(0, split)
            base = source
            shortcuts = bindings
        })
    }

    function discard() {
        edits = {}
        saveError = ""
        if (category === editedCategory) chooseCategory("")
        load()
    }

    function toggleSelection(row) { checked = withValue(checked, row.id, !checked[row.id]) }
    function selectShown() {
        const next = Object.assign({}, checked)
        for (const row of filtered) next[row.id] = true
        checked = next
    }
    function toggleSelecting() {
        selecting = !selecting
        if (!selecting) checked = {}
    }

    function record(rows) {
        if (!rows.length || writer.running) return
        batch = rows.slice()
        batchSize = batch.length
        next()
    }

    function conflict(row, value) {
        const key = ShortcutData.normalized(value).toLowerCase()
        return shortcuts.find(other => other.id !== row.id &&
            ShortcutData.normalized(keyFor(other)).toLowerCase() === key)
    }

    function undo(row) {
        const other = conflict(row, row.key)
        if (other) {
            app.report("Undo the edit for “" + other.label + "” first. It uses this shortcut.", true)
            return
        }
        edits = withValue(edits, row.id, "")
        saveError = ""
    }

    function next() {
        if (!batch.length) return
        const row = batch[0]
        const multiple = batchSize > 1
        if (!app.modal.show("Edit shortcut", row.label, "Assign shortcut", (accepted, value) => {
            if (!accepted) { batch = []; return }
            const newKey = ShortcutData.normalized(value)
            const unchanged = newKey.toLowerCase() === ShortcutData.normalized(row.key).toLowerCase()
            edits = withValue(edits, row.id, unchanged ? "" : newKey)
            saveError = ""
            batch = batch.slice(1)
            next()
        }, "shortcut", multiple ? "Stop editing" : "Cancel")) return

        app.modal.shortcutCurrent = keyFor(row)
        app.modal.shortcutProgress = multiple ? (batchSize - batch.length + 1) + " of " + batchSize : ""
        app.modal.shortcutCheck = value => {
            const key = ShortcutData.normalized(value)
            if (key.toLowerCase() === ShortcutData.normalized(keyFor(row)).toLowerCase()) return ""
            const other = conflict(row, value)
            return other ? "Already assigned to “" + other.label + "”." : ""
        }
        if (multiple) {
            app.modal.secondaryVisible = true
            app.modal.secondaryCallback = () => { batch = batch.slice(1); next() }
        }
    }

    function apply() {
        if (!pending || writer.running) return
        const updated = app.wayland ? Object.entries(edits).map(entry => entry.join("\t")).join("\n")
            : ShortcutData.renderDwm(base, shortcuts, edits)
        payload = updated.replace(/\n$/, "") + "\n__ASTERDESK_END__\n"
        saveError = ""
        writer.run(["shortcuts", "apply", fingerprint], (ok, _, error) => {
            if (!ok) {
                saveError = (error || "Could not apply the shortcuts.").split("\n")[0]
                if (error.includes("\n"))
                    app.modal.show("Could not build shortcuts", error.trim().split("\n").slice(-6).join("\n"),
                        "Close", () => {})
                return
            }
            edits = {}
            checked = {}
            selecting = false
            if (category === editedCategory) chooseCategory("")
            load()
            if (app.wayland) app.report("Hyprland shortcuts applied.")
            else app.modal.show("Reload DWM", "The new shortcuts are built and ready. Reload DWM to apply them to this session.",
                "Reload DWM", accepted => {
                    if (accepted) wmReload.run(["system", "reload-dwm"], (done, _, details) =>
                        app.report(done ? "DWM reload requested." : details, !done))
                }, "confirm", "Later")
        })
    }

    Component.onCompleted: load()
    Shortcut {
        sequences: [StandardKey.Find]
        enabled: page.visible && !app.modal.opened
        onActivated: filter.forceActiveFocus()
    }
    Command { id: reader; helper: app.helper }
    Command {
        id: writer
        helper: app.helper
        onMessage: line => { if (app.json(line, {}).ready) writer.write(page.payload) }
    }
    Command { id: wmReload; helper: app.helper }

    ColumnLayout {
        anchors { top: parent.top; bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
        anchors.topMargin: Theme.pagePadding
        anchors.bottomMargin: 23
        anchors.horizontalCenterOffset: (Theme.pagePadding - Theme.pageRightPadding) / 2
        width: Math.min(parent.width - Theme.pagePadding - Theme.pageRightPadding, Theme.pageWidth)
        spacing: 13

        RowLayout {
            Layout.fillWidth: true
            spacing: 7
            SettingField {
                id: filter
                Layout.fillWidth: true
                placeholderText: "Search actions or keys"
                Accessible.name: "Search keyboard shortcuts"
                onTextChanged: list.positionViewAtBeginning()
            }
            SettingButton {
                text: "Clear"
                visible: page.query.length > 0
                quiet: true
                onClicked: { filter.clear(); filter.forceActiveFocus() }
            }
            SettingButton {
                text: page.selecting ? "Done selecting" : "Select multiple"
                primary: page.selecting
                enabled: !writer.running && page.shortcuts.length > 0
                onClicked: page.toggleSelecting()
            }
        }
        SettingCombo {
            visible: page.compact
            Layout.fillWidth: true
            Accessible.name: "Shortcut category"
            model: page.filters.map(item => item.label + " (" + item.count + ")")
            currentIndex: page.filters.findIndex(item => item.id === page.category)
            onActivated: page.chooseCategory(page.filters[currentIndex].id)
        }
        SettingCard {
            Layout.fillWidth: true
            visible: page.selecting
            SettingRow {
                label: page.selected.length + " selected"
                SettingButton {
                    text: "Select shown"
                    quiet: true
                    enabled: !writer.running && page.filtered.some(row => !page.checked[row.id])
                    onClicked: page.selectShown()
                }
                SettingButton {
                    text: "Clear selection"
                    quiet: true
                    enabled: !writer.running && page.selected.length > 0
                    onClicked: page.checked = {}
                }
                SettingButton {
                    text: "Edit selected"
                    primary: true
                    enabled: !writer.running && page.selected.length > 0
                    onClicked: page.record(page.selected)
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 14

            Rectangle {
                visible: !page.compact
                Layout.preferredWidth: 177
                Layout.fillHeight: true
                radius: 13
                color: Theme.rail
                border.color: Theme.border
                border.width: 1
                ListView {
                    anchors.fill: parent
                    anchors.margins: 6
                    clip: true
                    spacing: 1
                    model: page.filters
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                    delegate: AbstractButton {
                        id: section
                        required property var modelData
                        readonly property bool chosen: page.category === modelData.id
                        width: ListView.view.width
                        height: 38
                        padding: 7
                        hoverEnabled: true
                        Accessible.name: modelData.label + ", " + modelData.count + " shortcuts"
                        Accessible.selected: chosen
                        onClicked: page.chooseCategory(modelData.id)
                        background: Rectangle {
                            radius: 8
                            color: section.chosen || section.hovered ? Theme.raised : "transparent"
                            border.width: section.visualFocus ? 1 : 0
                            border.color: Theme.accent
                        }
                        contentItem: RowLayout {
                            spacing: 3
                            SettingText {
                                text: section.modelData.label
                                wrapMode: Text.NoWrap
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                                color: section.chosen ? Theme.accent : Theme.text
                                font.weight: section.chosen ? Font.DemiBold : Font.Normal
                                font.pixelSize: 13
                            }
                            SettingText { text: section.modelData.count; subdued: true; font.pixelSize: 12 }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 13
                color: Theme.surface
                border.color: Theme.border
                border.width: 1

                ListView {
                    id: list
                    anchors.fill: parent
                    anchors.margins: 7
                    clip: true
                    spacing: 2
                    model: page.results
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                    delegate: Loader {
                        id: entry
                        required property var modelData
                        width: ListView.view.width - 7
                        sourceComponent: modelData.heading ? heading : shortcut
                        Component {
                            id: heading
                            SettingText {
                                text: entry.modelData.heading
                                leftPadding: 8
                                topPadding: 8
                                bottomPadding: 4
                                color: Theme.muted
                                font.weight: Font.DemiBold
                                font.pixelSize: 12
                            }
                        }
                        Component {
                            id: shortcut
                            ShortcutRow {
                                action: entry.modelData.label
                                sequence: page.keyFor(entry.modelData)
                                changed: !!page.edits[entry.modelData.id]
                                selecting: page.selecting
                                chosen: !!page.checked[entry.modelData.id]
                                enabled: !writer.running
                                onSelectionRequested: page.toggleSelection(entry.modelData)
                                onEditRequested: page.record([entry.modelData])
                                onUndoRequested: page.undo(entry.modelData)
                            }
                        }
                    }
                }
                ColumnLayout {
                    visible: page.filtered.length === 0
                    anchors.centerIn: parent
                    width: parent.width - 40
                    spacing: 8
                    SettingText {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: page.loadError || (reader.running && !page.shortcuts.length ? "Reading shortcuts…"
                            : page.query ? "No shortcuts match your search."
                            : page.category === page.editedCategory ? "No pending edits." : "No shortcuts available.")
                        subdued: true
                    }
                    SettingButton {
                        text: page.loadError ? "Try again" : "Clear search"
                        visible: !!page.loadError || !!page.query
                        Layout.alignment: Qt.AlignHCenter
                        enabled: !reader.running
                        onClicked: if (page.loadError) page.load(); else filter.clear()
                    }
                }
            }
        }

        SettingText {
            visible: page.saveError.length > 0
            text: page.saveError
            Layout.fillWidth: true
            color: Theme.danger
        }
        RowLayout {
            Layout.fillWidth: true
            SettingText {
                Layout.fillWidth: true
                text: page.pending ? page.pending + (page.pending === 1 ? " unsaved edit" : " unsaved edits")
                    : page.filtered.length + (page.filtered.length === 1 ? " shortcut" : " shortcuts")
                color: page.pending ? Theme.accent : Theme.muted
            }
            SettingButton {
                text: "Discard edits"
                quiet: true
                visible: page.pending > 0
                enabled: !writer.running
                onClicked: app.modal.show("Discard shortcut edits?", "Your saved shortcuts will stay as they are.",
                    "Discard edits", accepted => { if (accepted) page.discard() })
            }
            SettingButton {
                text: writer.running ? (app.wayland ? "Applying…" : "Rebuilding…")
                    : app.wayland ? "Apply shortcuts" : "Apply & rebuild"
                primary: true
                enabled: page.pending > 0 && !writer.running && !reader.running
                onClicked: page.apply()
            }
        }
    }
}
