import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: controls
    required property string project
    readonly property string preferences: (Quickshell.env("XDG_STATE_HOME")
        || Quickshell.env("HOME") + "/.local/state") + "/AsterDesk"
    property var lighting: ({})
    property var radios: ({})
    property string error: ""
    readonly property bool nightBusy: lightingChange.running
    readonly property bool airplaneBusy: radiosChange.running

    function refreshNightLight() {
        if (!lightingChange.running && !lightingRead.running) lightingRead.running = true
    }

    function refreshAirplane() {
        if (!radiosChange.running && !radiosRead.running) radiosRead.running = true
    }

    function toggleNightLight() {
        error = ""
        if (!lightingChange.running) lightingChange.running = true
    }

    function toggleAirplane() {
        error = ""
        if (!radiosChange.running) radiosChange.running = true
    }

    function parse(text) {
        try { return JSON.parse(text) } catch (_) { return {} }
    }

    Process {
        id: lightingRead
        command: [controls.project + "/scripts/hardware/night-light.sh", "status"]
        stdout: StdioCollector {
            onStreamFinished: if (text.length) controls.lighting = controls.parse(text)
        }
    }
    Process {
        id: lightingSync
        command: [controls.project + "/scripts/hardware/night-light.sh", "sync"]
    }
    Process {
        id: lightingChange
        command: [controls.project + "/scripts/hardware/night-light.sh", "toggle"]
        stderr: StdioCollector { id: lightingError }
        onExited: code => {
            if (code) controls.error = lightingError.text.trim() || "Could not change Night Light."
            controls.refreshNightLight()
        }
    }
    Process {
        id: radiosRead
        command: [controls.project + "/scripts/hardware/airplane.sh", "status"]
        stdout: StdioCollector {
            onStreamFinished: if (text.length) controls.radios = controls.parse(text)
        }
    }
    Process {
        id: radiosChange
        command: [controls.project + "/scripts/hardware/airplane.sh", "toggle"]
        stderr: StdioCollector { id: radioError }
        onExited: code => {
            if (code) controls.error = radioError.text.trim() || "Could not change Airplane Mode."
            controls.refreshAirplane()
        }
    }
    Timer {
        id: synchronize
        interval: 30000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: controls.restoreNightLight()
    }
    function restoreNightLight() {
        if (!lightingChange.running && !lightingSync.running) lightingSync.running = true
        refreshNightLight()
    }
    FileView {
        path: controls.preferences + "/night-light"
        watchChanges: true
        printErrors: false
        onFileChanged: controls.refreshNightLight()
    }
}
