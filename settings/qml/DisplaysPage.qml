import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "."

PageScroll {
    id: page
    required property var app
    title: "Displays"
    subtitle: "Arrange your screens and change their resolution or scale."
    property var displayState: ({monitors: []})
    property string output: ""
    property string arrangement: "extend"
    property string side: "right"
    property string resolution: "auto"
    property string zoomValue: "0"
    property bool dirty: false
    property int remaining: 0
    property real deadline: 0
    readonly property var monitors: displayState.monitors || []
    readonly property var selected: monitors.find(item => item.name === output) || null
    readonly property var layoutValues: ["extend", "mirror", "primary-only", "external-only", "single"]
    readonly property var resolutions: {
        if (!selected) return ["auto"]
        if (arrangement !== "mirror") return ["auto"].concat(selected.modes)
        return ["auto"].concat(selected.modes.filter(mode => monitors.every(item => item.modes.includes(mode))))
    }
    readonly property var ordered: {
        const primary = monitors.find(item => item.name === displayState.primary)
        const external = monitors.filter(item => item !== primary)
        if (!primary) return external
        return side === "left" ? external.concat(primary) : [primary].concat(external)
    }
    function load() {
        reader.run(["displays", "status"], (ok, text, error) => {
            if (!ok) { app.report(error, true); return }
            const result = app.json(text, null)
            if (!result) { app.report("Could not read the display configuration.", true); return }
            displayState = result
            arrangement = layoutValues.includes(result.layout) ? result.layout : "extend"
            side = result.side === "left" ? "left" : "right"
            output = result.monitors.some(item => item.name === result.single) ? result.single :
                result.monitors.some(item => item.name === output) ? output : result.primary || result.monitors[0]?.name || ""
            readChoices()
            dirty = false
        })
    }
    function readChoices() {
        resolution = arrangement === "mirror" ? displayState.mirrorResolution : selected?.resolution || "auto"
        zoomValue = arrangement === "mirror" ? displayState.mirrorZoom : selected?.zoom || "0"
        if (!resolutions.includes(resolution)) resolution = "auto"
        if (zoomValue === "null" || zoomValue === "") zoomValue = "0"
    }
    function select(name) {
        output = name
        readChoices()
    }
    function apply() {
        preview.run(["displays", "preview", arrangement, side, output, resolution, zoomValue],
            (ok, text, error) => {
                countdown.stop()
                if (app.modal.opened && app.modal.mode === "countdown") app.modal.finish(false)
                if (ok) {
                    const result = app.rows(text).find(row => row.kept !== undefined)
                    if (result) app.report(result.kept ? "Display settings saved." : "Previous display settings restored.")
                } else app.report(error || "Could not apply the display configuration.", true)
                load()
            })
    }
    function updateCountdown() {
        remaining = Math.max(0, Math.ceil((deadline - Date.now()) / 1000))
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
            detail: monitors.length ? monitors.length + (monitors.length === 1 ? " display detected" : " displays detected") : "No displays detected"
            SettingButton { text: "Refresh"; enabled: !reader.running && !preview.running; onClicked: load() }
        }
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 125
            radius: 12; color: Theme.backdrop
            RowLayout {
                anchors.centerIn: parent
                width: Math.min(parent.width - 26, ordered.length * 164)
                spacing: 8
                Repeater {
                    model: ordered
                    delegate: Rectangle {
                        id: screen
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 86
                        radius: 11
                        color: modelData.name === output ? Theme.raised : Theme.rail
                        border.color: modelData.name === output ? Theme.accent : Theme.border
                        border.width: modelData.name === output ? 2 : 1
                        ColumnLayout {
                            anchors.centerIn: parent; width: parent.width - 10; spacing: 5
                            SettingText { text: "󰍹"; font.family: Theme.iconFont; font.pixelSize: 23; color: screen.modelData.name === output ? Theme.accent : Theme.muted; Layout.alignment: Qt.AlignHCenter }
                            SettingText { text: screen.modelData.name; font.weight: Font.DemiBold; Layout.alignment: Qt.AlignHCenter }
                            SettingText {
                                text: screen.modelData.name === displayState.primary ? "Primary" : screen.modelData.active ? screen.modelData.mode || "Active" : "Standby"
                                subdued: true; font.pixelSize: 11; Layout.alignment: Qt.AlignHCenter
                            }
                        }
                        TapHandler { onTapped: page.select(screen.modelData.name) }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        Accessible.name: screen.modelData.name
                        Accessible.role: Accessible.Button
                        Accessible.onPressAction: page.select(screen.modelData.name)
                    }
                }
            }
        }
        SettingRow {
            label: "Display layout"
            detail: "Extend, mirror, or use one screen."
            SettingCombo {
                model: ["Extend displays", "Mirror displays", "Primary display only", "External display only", "Selected display only"]
                currentIndex: Math.max(0, layoutValues.indexOf(arrangement))
                onActivated: {
                    arrangement = layoutValues[currentIndex]
                    if (arrangement === "primary-only") output = displayState.primary
                    if (arrangement === "external-only" && output === displayState.primary)
                        output = monitors.find(item => item.name !== displayState.primary)?.name || output
                    page.readChoices()
                    dirty = true
                }
            }
        }
        SettingRow {
            visible: arrangement === "extend" && monitors.length > 1
            label: "External displays"
            SettingCombo {
                model: ["Right of primary", "Left of primary"]
                currentIndex: side === "left" ? 1 : 0
                onActivated: { side = currentIndex === 1 ? "left" : "right"; dirty = true }
            }
        }
    }
    SettingCard {
        visible: selected !== null
        Layout.fillWidth: true
        SettingRow {
            label: selected?.name || "Selected display"
            detail: selected ? [selected.description !== selected.name ? selected.description : "",
                selected.mode, selected.active ? selected.scale + "% current scale" : ""].filter(Boolean).join("  •  ") : ""
        }
        SettingRow {
            label: arrangement === "mirror" ? "Shared resolution" : "Resolution"
            SettingCombo {
                model: resolutions.map(value => value === "auto" ? "Automatic" : value)
                currentIndex: Math.max(0, resolutions.indexOf(resolution))
                onActivated: { resolution = resolutions[currentIndex]; dirty = true }
            }
        }
        SettingRow {
            label: "Scale"
            detail: "Automatic uses the session default for this display."
            SettingField {
                id: zoomField
                Layout.preferredWidth: 200
                text: page.zoomValue === "0" ? "" : page.zoomValue
                placeholderText: "Automatic (50–200%)"
                validator: IntValidator { bottom: 50; top: 200; locale: "C" }
                onTextEdited: { page.zoomValue = text || "0"; dirty = true }
            }
        }
        SettingButton {
            text: preview.running ? "Previewing…" : "Apply display settings"
            primary: true; Layout.alignment: Qt.AlignRight
            enabled: dirty && !preview.running && (zoomValue === "0" || zoomField.acceptableInput)
            onClicked: page.apply()
        }
    }
}
