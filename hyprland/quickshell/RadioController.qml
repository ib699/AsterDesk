import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: controller
    required property var session
    required property bool visible
    property var wifi: ({ state: "Unavailable", devices: [] })
    property var bluetooth: ({ state: "Unavailable", devices: [] })
    property var credentials: null
    property string feedback: ""
    readonly property bool busy: operation.running

    function script(kind) { return session.project + "/scripts/hardware/radios/" + kind }

    function refresh() {
        if (!wifiStatus.running) wifiStatus.running = true
        if (!blueStatus.running) blueStatus.running = true
    }

    function run(kind, method, identifier) {
        if (operation.running)
            return
        feedback = method === "scan" ? "Scanning…" : "Updating " + (kind === "wifi" ? "Wi-Fi" : "Bluetooth") + "…"
        operation.command = [script(kind), "--settings", method].concat(identifier ? [identifier] : [])
        operation.running = true
    }

    function answer(value) {
        if (credentials && operation.running)
            operation.write(JSON.stringify(value) + "\n")
        credentials = null
    }

    onVisibleChanged: {
        if (visible) {
            feedback = ""
            refresh()
            Quickshell.execDetached([script("wifi"), "warm"])
        } else {
            answer(null)
        }
    }

    Timer { interval: 4500; repeat: true; running: controller.visible; onTriggered: controller.refresh() }

    Process {
        id: wifiStatus
        command: [controller.script("wifi"), "--settings", "status"]
        stdout: StdioCollector {
            onStreamFinished: if (text.trim()) controller.wifi = JSON.parse(text)
        }
    }
    Process {
        id: blueStatus
        command: [controller.script("bluetooth"), "--settings", "status"]
        stdout: StdioCollector {
            onStreamFinished: if (text.trim()) controller.bluetooth = JSON.parse(text)
        }
    }
    Process {
        id: operation
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                if (!line.trim())
                    return
                const request = JSON.parse(line)
                if (request.network) {
                    controller.credentials = request
                    if (!controller.visible)
                        controller.answer(null)
                }
            }
        }
        stderr: StdioCollector { id: errorOutput }
        onExited: exitCode => {
            controller.credentials = null
            controller.feedback = exitCode === 0 ? "" : errorOutput.text.trim() || "The connection action failed."
            if (controller.visible)
                controller.refresh()
        }
    }
}
