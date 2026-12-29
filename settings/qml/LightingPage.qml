import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "."

PageScroll {
    id: page
    required property var app
    property int brightness: -1
    property bool brightnessLoaded: false
    property var saved: null
    property string mode: "off"
    property int warmth: 45
    readonly property var modes: ["off", "on", "schedule"]
    readonly property bool dirty: !!saved && (mode !== saved.mode || warmth !== saved.warmth
        || start.text !== saved.start || end.text !== saved.end)
    readonly property bool timesValid: /^([01][0-9]|2[0-3]):[0-5][0-9]$/.test(start.text)
        && /^([01][0-9]|2[0-3]):[0-5][0-9]$/.test(end.text) && start.text !== end.text

    function setBrightness(value) {
        brightness = Math.round(value)
        brightnessDelay.restart()
    }

    function refreshBrightness() {
        if (brightnessDelay.running || brightnessWrite.running) return
        brightnessRead.run(["brightness", "status"], (ok, output) => {
            if (!brightnessDelay.running && !brightnessWrite.running) {
                brightness = ok && output.trim() ? Number(output.trim()) : -1
                brightnessLoaded = true
            }
        })
    }

    function loadNightLight(status) {
        mode = status.mode
        warmth = status.warmth
        start.text = status.start
        end.text = status.end
    }

    function readNightLight() {
        nightRead.run(["night-light", "status"], (ok, output) => {
            if (!ok) return
            const status = app.json(output, null)
            if (!status) return
            if (!dirty) loadNightLight(status)
            saved = status
        })
    }

    Command { id: brightnessRead; helper: app.helper }
    Command { id: brightnessWrite; helper: app.helper }
    Command { id: nightRead; helper: app.helper }
    Command { id: nightWrite; helper: app.helper }
    Timer {
        id: brightnessDelay
        interval: 70
        onTriggered: if (!brightnessWrite.run(["brightness", "set", String(page.brightness)], (ok, _, error) => {
            if (!ok) app.report(error || "Could not change brightness.", true)
            page.refreshBrightness()
        })) restart()
    }
    Timer {
        interval: 3000; repeat: true; triggeredOnStart: true
        running: page.visible && app.windowVisible
        onTriggered: {
            page.refreshBrightness()
            if (!nightWrite.running) page.readNightLight()
        }
    }
    FileView {
        path: app.state + "/night-light"
        watchChanges: true
        printErrors: false
        onFileChanged: if (!nightWrite.running) page.readNightLight()
    }

    SettingCard {
        Layout.fillWidth: true
        SettingLevel {
            visible: page.brightness >= 0
            label: "Screen brightness"
            minimum: 1
            value: Math.max(1, page.brightness)
            stepButtons: true
            onMoved: value => page.setBrightness(value)
        }
        SettingRow {
            visible: page.brightness < 0
            label: "Screen brightness"
            detail: page.brightnessLoaded ? "No adjustable backlight was found." : "Reading the current brightness…"
        }
    }

    SettingCard {
        Layout.fillWidth: true
        SettingRow {
            label: "Night Light"
            detail: !app.wayland ? "Available in Hyprland."
                : page.saved?.active ? "Warm colors are on."
                : page.saved?.mode === "schedule" ? "Starts at " + page.saved.start + "."
                : "Warm colors are off."
            SettingCombo {
                enabled: !!page.saved?.available && !nightWrite.running
                model: ["Off", "Always on", "Schedule"]
                currentIndex: page.modes.indexOf(page.mode)
                Accessible.name: "Night Light mode"
                onActivated: index => {
                    page.mode = page.modes[index]
                    if (page.mode !== "schedule" && !page.timesValid) {
                        start.text = page.saved.start
                        end.text = page.saved.end
                    }
                }
            }
        }

        SettingLevel {
            visible: !!page.saved?.available && (page.mode !== "off" || page.saved.active)
            enabled: !nightWrite.running
            label: "Color warmth"
            tint: Theme.yellow
            minimum: 1
            value: page.warmth
            onMoved: value => page.warmth = Math.round(value)
        }
        SettingRow {
            visible: page.mode === "schedule"
            label: "Schedule"
            controlsWidth: Theme.controlWidth
            detail: page.timesValid ? "Times use the 24-hour clock." : "Enter two different times in HH:MM format."
            SettingField {
                id: start
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.minimumWidth: 72
                placeholderText: "Start"
                Accessible.name: "Night Light starts"
                maximumLength: 5
            }
            SettingText { text: "to"; subdued: true }
            SettingField {
                id: end
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.minimumWidth: 72
                placeholderText: "End"
                Accessible.name: "Night Light ends"
                maximumLength: 5
            }
        }
        RowLayout {
            Layout.alignment: Qt.AlignRight
            visible: page.dirty || nightWrite.running
            SettingButton {
                text: "Discard"
                quiet: true
                enabled: !nightWrite.running
                onClicked: page.loadNightLight(page.saved)
            }
            SettingButton {
                text: nightWrite.running ? "Applying…" : "Apply"
                primary: true
                enabled: page.dirty && page.timesValid && !!page.saved?.available && !nightWrite.running
                onClicked: nightWrite.run(["night-light", "set", page.mode, String(page.warmth), start.text, end.text],
                    (ok, _, error) => {
                        if (ok) page.saved = {mode: page.mode, warmth: page.warmth, start: start.text, end: end.text,
                            active: page.mode === "on", available: true}
                        page.readNightLight()
                        app.report(ok ? "Night Light updated." : error, !ok)
                    })
            }
        }
    }
}
