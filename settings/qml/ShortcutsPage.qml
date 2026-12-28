import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Shortcuts.js" as ShortcutData
import "."

PageScroll {
    id: page
    required property var app
    title: "Keyboard shortcuts"
    subtitle: app.wayland ? "Edit the shortcuts for your Hyprland session." : "Edit DWM shortcuts and rebuild AsterDesk from here."
    property var shortcuts: []
    property var edits: ({})
    property var checked: ({})
    property var expanded: ({})
    property string base: ""
    property string fingerprint: ""
    property var batch: []
    property string payload: ""
    readonly property var categories: [...new Set(shortcuts.map(row => row.category))]
    readonly property int pending: Object.keys(edits).length
    readonly property var selected: shortcuts.filter(row => checked[row.id])

    function withValue(object, key, value) {
        const result = Object.assign({}, object)
        if (value) result[key] = value
        else delete result[key]
        return result
    }
    function load() {
        reader.run(["shortcuts", "list"], (ok, output, error) => {
            if (!ok) { app.report(error, true); return }
            const split = output.indexOf("\n")
            fingerprint = output.slice(0, split)
            base = output.slice(split + 1)
            shortcuts = app.wayland ? ShortcutData.hyprRows(base) : ShortcutData.dwmRows(base)
            if (!shortcuts.length) app.report("No keyboard shortcuts could be read from the configuration.", true)
        })
    }
    function matching(category) {
        const query = filter.text.trim().toLowerCase()
        return shortcuts.filter(row => row.category === category && (!query ||
            [row.category, row.label, edits[row.id] || row.key].some(value => value.toLowerCase().includes(query))))
    }
    function record(rows) {
        batch = rows.slice()
        next()
    }
    function next() {
        if (!batch.length) return
        const row = batch[0]
        const multiple = batch.length > 1
        app.modal.show("Edit shortcut", row.label + "\nCurrent: " + (edits[row.id] || row.key), "Assign",
            (accepted, value) => {
                if (!accepted) { batch = []; return }
                const newKey = ShortcutData.normalized(value)
                if (newKey === row.key) {
                    edits = withValue(edits, row.id, "")
                } else {
                    const conflict = shortcuts.find(other => other.id !== row.id &&
                        ShortcutData.normalized(edits[other.id] || other.key).toLowerCase() === newKey.toLowerCase())
                    if (conflict) {
                        app.modal.show("Shortcut already in use", newKey + " is assigned to " + conflict.label + ".",
                            "Try another", retry => { if (retry) next(); else batch = [] })
                        return
                    }
                    edits = withValue(edits, row.id, newKey)
                }
                batch = batch.slice(1)
                next()
            }, "shortcut", multiple ? "Stop" : "Cancel")
        if (multiple) {
            app.modal.secondaryVisible = true
            app.modal.secondaryCallback = () => { batch = batch.slice(1); next() }
        }
    }
    function apply() {
        const updated = app.wayland ? Object.entries(edits).map(entry => entry.join("\t")).join("\n")
            : ShortcutData.renderDwm(base, shortcuts, edits)
        payload = updated.replace(/\n$/, "") + "\n__ASTERDESK_END__\n"
        writer.run(["shortcuts", "apply", fingerprint], (ok, _, error) => {
            if (!ok) { app.report(error || "Could not apply the shortcuts.", true); return }
            edits = {}; checked = {}; load()
            if (app.wayland) app.report("Hyprland shortcuts applied.")
            else app.modal.show("Restart to use your shortcuts", "AsterDesk rebuilt successfully. Save your work before rebooting.",
                "Reboot", accepted => {
                    if (accepted) reboot.run(["system", "reboot"], (done, _, details) => { if (!done) app.report(details, true) })
                }, "confirm", "Later")
        })
    }
    Component.onCompleted: load()
    Command { id: reader; helper: app.helper }
    Command {
        id: writer
        helper: app.helper
        onMessage: line => { if (app.json(line, {}).ready) writer.write(page.payload) }
    }
    Command { id: reboot; helper: app.helper }

    RowLayout {
        Layout.fillWidth: true
        SettingField { id: filter; Layout.fillWidth: true; placeholderText: "Search shortcuts" }
        SettingButton { text: selected.length ? "Edit selected (" + selected.length + ")" : "Edit selected"; enabled: selected.length > 0 && !writer.running; onClicked: page.record(selected) }
        SettingButton {
            text: writer.running ? "Applying…" : app.wayland ? "Apply shortcuts" : "Apply & rebuild"
            primary: true; enabled: pending > 0 && !writer.running
            onClicked: page.apply()
        }
    }
    SettingText {
        visible: pending > 0; Layout.fillWidth: true; color: Theme.accent
        text: pending + (pending === 1 ? " unsaved edit" : " unsaved edits")
    }
    Repeater {
        model: categories
        delegate: SettingCard {
            id: group
            required property string modelData
            readonly property var members: page.matching(modelData)
            readonly property bool unfolded: !!expanded[modelData] || filter.text.trim().length > 0
            visible: members.length > 0
            Layout.fillWidth: true
            SettingRow {
                label: group.modelData
                detail: group.members.length + (group.members.length === 1 ? " shortcut" : " shortcuts")
                SettingButton {
                    text: group.unfolded ? "Collapse" : "Expand"
                    enabled: !filter.text.trim()
                    onClicked: expanded = withValue(expanded, group.modelData, !group.unfolded)
                }
            }
            Repeater {
                model: group.unfolded ? group.members : []
                delegate: RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    CheckBox {
                        checked: !!page.checked[modelData.id]
                        Accessible.name: "Select " + modelData.label
                        onToggled: page.checked = withValue(page.checked, modelData.id, checked)
                    }
                    SettingText { Layout.fillWidth: true; text: modelData.label }
                    SettingText {
                        text: edits[modelData.id] || modelData.key
                        color: edits[modelData.id] ? Theme.accent : Theme.muted
                        font.family: Theme.iconFont; font.pixelSize: 12
                    }
                    SettingButton { text: "Edit"; quiet: true; enabled: !writer.running; onClicked: page.record([modelData]) }
                }
            }
        }
    }
}
