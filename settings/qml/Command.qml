import QtQuick
import Quickshell.Io

Process {
    id: process
    required property string helper
    property var completion: null
    signal message(string line)

    function run(args, callback) {
        if (running) return false
        completion = callback || null
        collected = ""
        command = [helper].concat(args)
        running = true
        return true
    }
    property string collected: ""
    stdinEnabled: true
    stdout: SplitParser {
        onRead: line => {
            process.collected += line + "\n"
            process.message(line)
        }
    }
    stderr: StdioCollector { id: errors }
    onExited: code => {
        var callback = completion
        completion = null
        if (callback) callback(code === 0, collected, errors.text.trim())
    }
}
