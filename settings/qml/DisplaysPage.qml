import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "."

PageScroll {
    id: page
    required property var app
    subtitle: "Arrange your screens and adjust resolution and scale."
    property var displayState: ({monitors: []})
    property string loadError: ""
    property string output: ""
    property string arrangement: "extend"
    property string side: "right"
    property string singleOutput: ""
    property var drafts: ({})
    property var mirrorDraft: null
    property real deadline: 0
    readonly property var monitors: displayState.monitors || []
    readonly property var selected: monitors.find(item => item.name === output) || null
    readonly property var layoutValues: ["extend", "mirror", "primary-only", "external-only", "single"]
    readonly property var modes: arrangement === "mirror" && selected
        ? selected.modes.filter(mode => monitors.every(item => item.modes.includes(mode))) : selected?.modes || []
    readonly property var resolutions: ["auto"].concat(modes)
    readonly property var ordered: {
        const primary = monitors.find(item => item.name === displayState.primary)
        const external = monitors.filter(item => item !== primary)
        if (!primary) return external
        return arrangement === "extend" && side === "left" ? external.concat(primary) : [primary].concat(external)
    }
    readonly property string primaryOutput: displayState.primary || monitors[0]?.name || ""
    readonly property string targetOutput: {
        if (arrangement === "primary-only") return primaryOutput
        if (arrangement === "external-only")
            return monitors.find(item => !item.builtin && item.name === singleOutput)?.name
                || monitors.find(item => !item.builtin)?.name || primaryOutput
        if (arrangement === "single") return singleOutput || primaryOutput
        return output || primaryOutput
    }
    readonly property var selection: arrangement === "mirror" ? mirrorDraft || savedMirror()
        : drafts[output] || savedOutput(selected)
    readonly property bool dirty: monitors.length > 0 &&
        (arrangement !== displayState.layout ||
         (arrangement === "extend" && monitors.length > 1 && side !== displayState.side) ||
         ((arrangement === "single" || arrangement === "external-only") && targetOutput !== displayState.single) ||
         (arrangement === "mirror" ? !!mirrorDraft : Object.keys(drafts).length > 0))
    readonly property bool controlsEnabled: monitors.length > 0 && !preview.running && !reader.running && !loadError
    readonly property bool selectedEnabled: selected !== null && isEnabled(selected)
    readonly property bool mirrorUnavailable: arrangement === "mirror" && (monitors.length < 2 || modes.length === 0)
    readonly property bool canApply: dirty && controlsEnabled && !mirrorUnavailable && (arrangement === "mirror"
        ? page.validZoom(selection.zoom) : Object.values(drafts).every(choice => page.validZoom(choice.zoom)))

    function savedOutput(item) {
        const mode = item?.resolution || "auto"
        return { resolution: item?.modes.includes(mode) ? mode : "auto", zoom: item?.zoom === "null" ? "0" : item?.zoom || "0" }
    }
    function savedMirror() {
        const mode = displayState.mirrorResolution || "auto"
        return { resolution: resolutions.includes(mode) ? mode : "auto", zoom: displayState.mirrorZoom === "null"
            ? "100" : displayState.mirrorZoom || "100" }
    }

    function load() {
        reader.run(["displays", "status"], (ok, text, error) => {
            const result = ok ? app.json(text, null) : null
            if (!result) { loadError = error || "Could not read the display configuration."; return }
            loadError = ""
            displayState = result
            reset()
        })
    }

    function reset() {
        const saved = displayState
        arrangement = layoutValues.includes(saved.layout) ? saved.layout : "extend"
        side = saved.side === "left" ? "left" : "right"
        singleOutput = monitors.some(item => item.name === saved.single) ? saved.single : ""
        if (arrangement === "single" || arrangement === "external-only") output = targetOutput
        else if (!selected) output = primaryOutput
        drafts = {}
        mirrorDraft = null
    }

    function isEnabled(monitor) {
        return arrangement === "extend" || arrangement === "mirror" || monitor.name === targetOutput
    }
    function select(name) {
        const monitor = monitors.find(item => item.name === name)
        if (!monitor) return
        output = name
        if (arrangement === "single" || (arrangement === "external-only" && !monitor.builtin)) singleOutput = name
    }
    function setLayout(index) {
        arrangement = layoutValues[index]
        if (arrangement === "single" || arrangement === "external-only") {
            singleOutput = output
            output = targetOutput
        } else if (arrangement === "primary-only") output = primaryOutput
    }

    function edit(resolution, zoom) {
        const choice = { resolution, zoom }
        const current = arrangement === "mirror" ? savedMirror() : savedOutput(selected)
        const unchanged = choice.resolution === current.resolution && choice.zoom === current.zoom
        if (arrangement === "mirror") {
            mirrorDraft = unchanged ? null : choice
        } else {
            const pending = Object.assign({}, drafts)
            if (unchanged) delete pending[output]
            else pending[output] = choice
            drafts = pending
        }
    }

    function validZoom(zoom) {
        return zoom === "0" || (/^[1-9]\d{1,2}$/.test(zoom) && Number(zoom) >= 50 && Number(zoom) <= 200)
    }

    function apply() {
        const target = monitors.find(item => item.name === targetOutput)
        if (!target) return
        const value = arrangement === "mirror" ? selection : drafts[targetOutput] || savedOutput(target)
        const args = ["displays", "preview", arrangement, side, targetOutput, value.resolution, value.zoom]
        if (arrangement !== "mirror") {
            for (const name of Object.keys(drafts)) {
                if (name !== targetOutput) args.push(name, drafts[name].resolution, drafts[name].zoom)
            }
        }
        preview.run(args, (ok, text, error) => {
            countdown.stop()
            if (app.modal.opened && app.modal.mode === "countdown") app.modal.finish(false)
            if (!ok) { app.report(error || "Could not apply the display configuration.", true); return }
            const result = app.rows(text).find(row => row.kept !== undefined)
            if (result) app.report(result.kept ? "Display settings saved." : "Previous display settings restored.")
            load()
        })
    }

    function updateCountdown() {
        const remaining = Math.max(0, Math.ceil((deadline - Date.now()) / 1000))
        app.modal.seconds = remaining
        if (!remaining) { countdown.stop(); app.modal.finish(false) }
    }

    Command { id: reader; helper: app.helper }
    Command {
        id: preview
        helper: app.helper
        onMessage: line => {
            const result = app.json(line, {})
            if (!result.ready) return
            deadline = Date.now() + 10000
            if (app.modal.show("Keep these display settings?", "The previous layout will return automatically after 10 seconds.",
                "Keep changes", accepted => {
                    countdown.stop()
                    if (preview.running) preview.write((accepted ? "keep" : "revert") + "\n")
                }, "countdown", "Revert now")) {
                page.updateCountdown()
                countdown.start()
            } else preview.write("revert\n")
        }
    }
    Timer { id: countdown; interval: 120; repeat: true; onTriggered: page.updateCountdown() }
    Component.onCompleted: load()

    SettingCard {
        Layout.fillWidth: true
        SettingRow {
            label: "Screen arrangement"
            detail: page.loadError || (reader.running ? "Reading connected displays…" : page.arrangement === "mirror"
                ? (monitors.length < 2 ? "Connect another display to mirror." : "Screens show the same content.")
                : page.dirty ? "Unsaved changes" : "Select a screen to change its settings.")
            SettingButton {
                text: "Refresh"
                visible: !page.dirty
                enabled: !reader.running && !preview.running
                onClicked: page.load()
            }
            SettingButton {
                text: "Discard changes"
                quiet: true
                visible: page.dirty
                enabled: !preview.running
                onClicked: page.reset()
            }
            SettingButton {
                text: preview.running ? "Previewing…" : "Apply changes"
                primary: true
                visible: page.dirty
                enabled: page.canApply
                onClicked: page.apply()
            }
        }

        DisplayMap {
            id: diagram
            Layout.fillWidth: true
            enabled: page.controlsEnabled
            monitors: page.ordered
            selected: page.output
            primary: page.primaryOutput
            isEnabled: page.isEnabled
            emptyText: reader.running ? "Reading displays…" : "No displays detected."
            onDisplaySelected: name => page.select(name)
        }

        SettingText {
            visible: diagram.hasUnknownSizes
            text: "Some displays don’t report their physical size. Their outlines show the aspect ratio."
            subdued: true
            font.pixelSize: 12
            Layout.fillWidth: true
        }

        SettingRow {
            visible: monitors.length > 0
            label: "Display layout"
            detail: mirrorUnavailable && monitors.length > 1 ? "These displays have no shared resolution." : ""
            SettingCombo {
                model: ["Extend displays", "Mirror displays", "Primary display only", "External display only", "Selected display only"]
                currentIndex: layoutValues.indexOf(arrangement)
                enabled: page.controlsEnabled
                Accessible.name: "Display layout"
                onActivated: page.setLayout(currentIndex)
            }
        }

        SettingRow {
            visible: arrangement === "extend" && monitors.length > 1
            label: "External displays"
            SettingCombo {
                model: ["Right of primary", "Left of primary"]
                currentIndex: side === "left" ? 1 : 0
                enabled: page.controlsEnabled
                Accessible.name: "External display position"
                onActivated: page.side = currentIndex === 1 ? "left" : "right"
            }
        }
    }

    SettingCard {
        visible: selected !== null
        Layout.fillWidth: true
        SettingRow {
            label: arrangement === "mirror" ? "Mirrored displays" : selected?.name || "Selected display"
            detail: selected ? [selected.description !== selected.name ? selected.description : "",
                diagram.inches(selected), selected.active ? selected.mode : "",
                selectedEnabled ? "" : "Off in this layout"].filter(Boolean).join("  ·  ") : ""
            SettingCombo {
                visible: monitors.length > 1
                model: monitors.map(item => item.name)
                currentIndex: monitors.findIndex(item => item.name === output)
                enabled: page.controlsEnabled
                Accessible.name: "Selected display"
                onActivated: page.select(currentText)
            }
        }
        SettingRow {
            label: arrangement === "mirror" ? "Shared resolution" : "Resolution"
            SettingCombo {
                model: resolutions.map(value => value === "auto" ? "Automatic" : value)
                currentIndex: Math.max(0, resolutions.indexOf(selection.resolution))
                enabled: page.controlsEnabled && page.selectedEnabled && !page.mirrorUnavailable
                Accessible.name: "Display resolution"
                onActivated: page.edit(resolutions[currentIndex], page.selection.zoom)
            }
        }
        SettingRow {
            label: "Scale"
            detail: selected?.active ? "Current: " + selected.scale + "%. Leave blank to use Automatic." : "Enter 50–200% or leave blank for Automatic."
            SettingField {
                Layout.preferredWidth: 200
                text: page.selection.zoom === "0" ? "" : page.selection.zoom
                placeholderText: "Automatic"
                validator: IntValidator { bottom: 50; top: 200; locale: "C" }
                enabled: page.controlsEnabled && page.selectedEnabled && !page.mirrorUnavailable
                Accessible.name: "Display scaling percentage"
                onTextEdited: page.edit(page.selection.resolution, text || "0")
            }
        }
    }

}
