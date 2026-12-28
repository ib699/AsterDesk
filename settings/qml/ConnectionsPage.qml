import QtQuick
import QtQuick.Layouts
import "."

PageScroll {
    id: page
    required property var app
    title: "Connections"
    subtitle: "Manage Wi-Fi, wired networks, and Bluetooth devices."
    property string radio: "wifi"
    property var status: ({state: "", devices: []})
    property var profiles: []
    property string selectedKey: ""
    readonly property var selected: entries.find(row => row.id === selectedKey) || null
    property var extra: ({})
    readonly property var entries: {
        const nearby = status.devices || []
        if (radio === "bluetooth") return nearby
        const seen = new Set(nearby.map(row => row.name))
        const saved = profiles.filter(row => row.kind === "profile" && !seen.has(row.ssid))
            .map(row => ({ id: row.id, name: row.ssid || row.name, savedOnly: true, connected: !!row.device, device: row.device }))
        return nearby.concat(saved)
    }
    readonly property var savedProfile: selected && radio === "wifi"
        ? profiles.find(row => row.kind === "profile" && (row.id === selected.id ||
            (row.ssid === selected.name && (!row.device || row.device === selected.device)))) : null

    function reload() {
        const kind = radio
        readStatus.run(["connections", kind, "status"], (ok, output, error) => {
            if (radio === kind) {
                status = app.json(output, {state: "Unavailable", devices: []})
                inspect()
                if (!ok) app.report(error, true)
            } else Qt.callLater(reload)
        })
        if (radio === "wifi") readProfiles.run(["connections", "profiles"], (_, output) => { profiles = app.rows(output) })
    }

    function inspect() {
        extra = {}
        if (!selected) return
        const id = selected.id
        const kind = radio
        if (radio === "wifi" && !selected.connected) return
        if (radio === "wifi" && !selected.device) return
        details.run(["connections", kind + "-details", kind === "wifi" ? selected.device : id],
            (ok, output) => {
                if (ok && radio === kind && selectedKey === id)
                    extra = app.rows(output)[0] || {}
                else if (radio !== kind || selectedKey !== id) Qt.callLater(inspect)
            })
    }

    function activate(method, identifier) {
        let args = ["connections", radio, method]
        if (identifier) args.push(identifier)
        doAction(args)
    }
    function doAction(args) {
        operation.run(args, (ok, _, error) => {
            if (!ok) app.report(error, true)
            reload()
        })
    }

    onRadioChanged: {
        selectedKey = ""
        status = { state: "", devices: [] }
        reload()
    }
    onSelectedKeyChanged: inspect()
    Component.onCompleted: reload()
    Command { id: readStatus; helper: app.helper }
    Command { id: readProfiles; helper: app.helper }
    Command { id: details; helper: app.helper }
    Command {
        id: operation
        helper: app.helper
        onMessage: line => {
            const request = app.json(line, null)
            if (request && request.network && !app.modal.show("Connect to " + request.network,
                "Enter the password for this Wi-Fi network.", "Connect",
                (accepted, value) => operation.write((accepted ? value : "") + "\n"), "password"))
                operation.write("\n")
        }
    }

    RowLayout {
        Layout.fillWidth: true
        SettingButton { text: "Wi-Fi & Ethernet"; primary: radio === "wifi"; onClicked: radio = "wifi" }
        SettingButton { text: "Bluetooth"; primary: radio === "bluetooth"; onClicked: radio = "bluetooth" }
        Item { Layout.fillWidth: true }
        SettingButton {
            text: radio === "wifi" ? "Network settings" : "Bluetooth settings"
            onClicked: page.doAction(["connections", radio === "wifi" ? "network-manager" : "bluetooth-manager"])
        }
    }

    SettingCard {
        Layout.fillWidth: true
        SettingRow {
            label: radio === "wifi" ? "Wi-Fi" : "Bluetooth"
            detail: operation.running ? "Updating connections…" : status.state || "Reading adapter…"
            SettingButton {
                text: status.state === "On" ? "Turn off" : "Turn on"
                enabled: !operation.running && (status.state === "On" || status.state === "Off")
                onClicked: page.activate("toggle-power")
            }
            SettingButton {
                text: radio === "wifi" ? "Refresh Wi-Fi" : "Scan for devices"
                primary: true
                enabled: !operation.running && status.state === "On"
                onClicked: page.activate("scan")
            }
        }
    }

    SettingCard {
        visible: selected !== null
        Layout.fillWidth: true
        SettingText { text: selected?.name || ""; font.pixelSize: 21; font.weight: Font.DemiBold; Layout.fillWidth: true }
        SettingText {
            Layout.fillWidth: true; subdued: true
            text: {
                const row = selected
                if (!row) return ""
                if (radio === "bluetooth")
                    return [row.id, row.connected ? "Connected" : row.paired ? "Paired" : "Available",
                        extra.trusted === "yes" ? "Trusted" : "", extra.battery ? extra.battery + "% battery" : ""].filter(Boolean).join("  •  ")
                return [row.connected ? "Connected" : row.savedOnly || savedProfile ? "Saved" : "Available",
                    row.signal !== undefined ? row.signal + "% signal" : "",
                    row.secured !== undefined ? (row.secured ? "Secured" : "Open network") : ""].filter(Boolean).join("  •  ")
            }
        }
        SettingText {
            Layout.fillWidth: true; subdued: true
            visible: text.length > 0
            text: [extra.address ? "IP address  " + extra.address.replace(/\n/g, ", ") : "",
                   extra.gateway ? "Gateway  " + extra.gateway.replace(/\n/g, ", ") : "",
                   extra.dns ? "DNS  " + extra.dns.replace(/\n/g, ", ") : ""].filter(Boolean).join("\n")
        }
        RowLayout {
            Layout.fillWidth: true
            SettingButton {
                primary: true
                text: selected?.connected ? "Disconnect" : radio === "bluetooth" && !selected?.paired ? "Pair & connect" : "Connect"
                enabled: selected !== null && !operation.running && status.state === "On"
                onClicked: {
                    if (selected.savedOnly && !selected.connected) page.doAction(["connections", "activate", selected.id])
                    else page.activate(selected.connected ? "disconnect" : "connect",
                        selected.savedOnly ? selected.device : selected.id)
                }
            }
            SettingButton {
                danger: true
                text: radio === "wifi" ? "Forget network" : "Unpair device"
                visible: radio === "wifi" ? !!savedProfile : !!selected?.paired
                enabled: !operation.running
                onClicked: {
                    const kind = radio, name = selected.name, id = radio === "wifi" ? savedProfile.id : selected.id
                    app.modal.show(text + "?", "You’ll need to " + (kind === "wifi" ? "enter the password" : "pair the device") + " again to reconnect to " + name + ".",
                        kind === "wifi" ? "Forget" : "Unpair", accepted => {
                            if (accepted) page.doAction(["connections", kind === "wifi" ? "forget" : "unpair", id])
                        })
                }
            }
        }
    }

    SettingCard {
        visible: entries.length > 0
        Layout.fillWidth: true
        SettingText {
            text: radio === "wifi" ? "Available & saved networks" : "Bluetooth devices"
            Layout.fillWidth: true; font.pixelSize: 18; font.weight: Font.DemiBold
        }
        Repeater {
            model: entries
            delegate: SettingRow {
                required property var modelData
                label: modelData.name
                detail: modelData.connected ? "Connected" : radio === "wifi"
                    ? (modelData.savedOnly ? "Saved profile" : modelData.signal + "% signal")
                    : (modelData.paired ? "Paired" : modelData.id)
                SettingButton {
                    text: selectedKey === modelData.id ? "Selected" : "Details"
                    enabled: selectedKey !== modelData.id
                    onClicked: selectedKey = modelData.id
                }
            }
        }
    }
    SettingText {
        visible: entries.length === 0
        Layout.fillWidth: true; subdued: true
        text: status.state === "On" ? "No devices or networks found." : status.state === "Off" ? "Turn on the adapter to look for connections." : ""
    }
    Repeater {
        model: radio === "wifi" ? profiles.filter(row => row.kind === "ethernet") : []
        delegate: SettingCard {
            required property var modelData
            Layout.fillWidth: true
            SettingText { text: "Ethernet · " + modelData.name; font.pixelSize: 18; font.weight: Font.DemiBold; Layout.fillWidth: true }
            SettingText {
                Layout.fillWidth: true; subdued: true
                text: [modelData.device, modelData.address, modelData.gateway, modelData.dns].filter(Boolean).join("\n")
            }
        }
    }
}
