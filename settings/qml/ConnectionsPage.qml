import QtQuick
import QtQuick.Layouts
import "."

PageScroll {
    id: page
    required property var app
    subtitle: overview ? "" : wifiPage ? "Select a connection to see its addresses and network details."
        : "Select a device to see its pairing details."
    readonly property string subsection: app.page === "connections" ? app.detail : ""
    readonly property bool overview: subsection === ""
    readonly property string radio: subsection === "bluetooth" ? "bluetooth" : "wifi"
    property var statuses: ({wifi: {state: "", devices: []}, bluetooth: {state: "", devices: []}})
    property var profiles: []
    property string selectedKey: ""
    property string pendingAction: ""
    property string refreshError: ""
    property var extra: ({})
    property string loadedTarget: ""
    property string detailsError: ""

    readonly property bool wifiPage: radio === "wifi"
    readonly property var status: statuses[radio]
    readonly property var entries: wifiPage ? wifiEntries() : (status.devices || []).map(row => Object.assign({}, row, {
        kind: "bluetooth", key: "bluetooth:" + row.id
    }))
    readonly property var selected: entries.find(row => row.key === selectedKey)
    readonly property string detailTarget: !selected ? "" : selected.kind === "bluetooth" ? selected.key
        : selected.connected && selected.device ? "network:" + selected.device : ""
    readonly property var groups: [
        {title: wifiPage ? "Active connections" : "Connected devices", entries: entries.filter(row => row.connected)},
        {title: wifiPage ? "Nearby Wi-Fi networks" : "Paired devices",
            entries: entries.filter(row => !row.connected && (wifiPage ? !row.savedOnly : row.paired))},
        {title: wifiPage ? "Saved networks" : "Available devices",
            entries: entries.filter(row => !row.connected && (wifiPage ? row.savedOnly : !row.paired))}
    ]

    function wifiEntries() {
        const saved = profiles.filter(row => row.kind === "profile")
        const rows = new Map()
        const matchedProfiles = new Set()
        for (const row of statuses.wifi.devices || []) {
            const group = row.device + "/" + row.name
            const current = rows.get(group)
            if (!current || row.connected || (!current.connected && row.signal > current.signal)) rows.set(group, row)
        }
        const networks = Array.from(rows.values()).map(row => {
            const profile = saved.find(item => row.connected && item.ssid === row.name && item.device === row.device)
                || saved.find(item => item.ssid === row.name && !item.device)
            if (profile) matchedProfiles.add(profile.id)
            return Object.assign({}, row, {kind: "wifi", key: "wifi:" + row.device + "/" + row.name, profile})
        }).sort((a, b) => (b.signal || 0) - (a.signal || 0))
        for (const row of saved) {
            if (matchedProfiles.has(row.id)) continue
            networks.push(Object.assign({}, row, { kind: "wifi", key: "profile:" + row.id, name: row.ssid || row.name,
                savedOnly: true, connected: !!row.device, profile: row }))
        }
        return profiles.filter(row => row.kind === "ethernet").map(row => Object.assign({}, row, {
            key: "ethernet:" + row.id, connected: true
        })).concat(networks)
    }

    function adapterSummary(kind) {
        const value = statuses[kind]
        const connected = value.devices.filter(row => row.connected)
        if (kind === "wifi") {
            if (connected.length) return connected[0].name
            if (profiles.some(row => row.kind === "ethernet")) return "Ethernet connected"
            if (value.state === "On") return "Not connected"
        } else if (connected.length) {
            return connected.length === 1 ? connected[0].name : connected.length + " devices connected"
        }
        return value.state || "Checking…"
    }

    function readAdapter(kind, reader) {
        reader.run(["connections", kind, "status"], (ok, output, error) => {
            const next = app.json(output, null)
            if (ok && next) {
                statuses = Object.assign({}, statuses, { [kind]: next })
                if (radio === kind && !overview) inspect()
            } else if (radio === kind) refreshError = error || "Could not read the adapter."
        })
    }

    function reload() {
        refreshError = ""
        if (wifiPage || overview) {
            readAdapter("wifi", readWifi)
            readProfiles.run(["connections", "profiles"], (ok, output, error) => {
                if (ok) {
                    profiles = app.rows(output)
                    if (wifiPage && !overview) inspect()
                } else if (wifiPage) refreshError = error || "Could not read NetworkManager profiles."
            })
        }
        if (!wifiPage || overview) readAdapter("bluetooth", readBluetooth)
    }

    function inspect() {
        const target = detailTarget
        if (overview || !target || details.running) return
        const bluetooth = target.startsWith("bluetooth:")
        const command = bluetooth ? "bluetooth-details" : "network-details"
        detailsError = ""
        details.run(["connections", command, target.slice(target.indexOf(":") + 1)], (ok, output, error) => {
            if (detailTarget !== target) { Qt.callLater(inspect); return }
            loadedTarget = target
            extra = ok ? app.json(output, {}) : {}
            detailsError = ok ? "" : error || "Details are unavailable."
        })
    }

    function describe(row) {
        if (row.kind === "ethernet") return "Wired network  ·  " + row.device
        if (row.kind === "bluetooth") return row.id
        return [row.signal !== undefined ? row.signal + "% signal" : "", securityOf(row), row.frequency || ""]
            .filter(Boolean).join("  ·  ") || "Saved Wi-Fi profile"
    }

    function securityOf(row) {
        if (row.security && row.security !== "--") return row.security
        return row.secured === false ? "Open network" : row.secured ? "Secured" : ""
    }

    function detailGroups(row) {
        const live = row.key === selectedKey && loadedTarget === detailTarget ? extra : {}
        const group = (title, fields) => ({title, fields: fields.filter(field => field[1])})
        if (row.kind === "bluetooth") {
            return [group("Device details", [
                ["Bluetooth address", row.id], ["Paired", row.paired ? "Yes" : "No"],
                ["Trusted", live.trusted], ["Battery", live.battery ? live.battery + "%" : ""],
                ["Device type", live.type ? app.label(live.type) : ""]
            ])]
        }
        const info = group("Connection", [
            ["Network name", row.kind === "wifi" ? row.name : ""], ["Adapter", row.device],
            ["Device MAC", live.mac], ["Access point (BSSID)", row.kind === "wifi" && !row.savedOnly ? row.id.split("/").pop().replace(/_/g, ":") : ""],
            ["Security", securityOf(row)], ["Frequency", row.frequency],
            ["Signal strength", row.signal !== undefined ? row.signal + "%" : ""], ["MTU", live.mtu]
        ])
        const ipv4 = group("IPv4", [
            ["IP address", live.ipv4], ["Subnet", live.subnet], ["Subnet mask", live.subnetMask],
            ["Default gateway", live.gateway4], ["DNS servers", live.dns4]
        ])
        const ipv6 = group("IPv6", [
            ["IP address / prefix", live.ipv6], ["Default gateway", live.gateway6], ["DNS servers", live.dns6]
        ])
        return [ipv4, ipv6, info].filter(section => section.fields.length)
    }

    function doAction(args, working) {
        if (operation.running) return
        pendingAction = working
        operation.run(args, (ok, _, error) => {
            pendingAction = ""
            if (!ok) app.report(error, true)
            reload()
        })
    }

    function radioAction(method, identifier, working) {
        const args = ["connections", radio, method]
        if (identifier) args.push(identifier)
        doAction(args, working)
    }

    function changeConnection(row) {
        if (row.kind === "ethernet") return
        if (row.savedOnly && !row.connected) doAction(["connections", "activate", row.id], "Connecting…")
        else radioAction(row.connected ? "disconnect" : "connect",
            row.savedOnly ? row.device : row.id, row.connected ? "Disconnecting…" : "Connecting…")
    }

    function forget(row) {
        const wifi = row.kind === "wifi"
        app.modal.show(wifi ? "Forget this network?" : "Unpair this device?",
            wifi ? "The saved Wi-Fi profile for " + row.name + " will be removed."
                : "You’ll need to pair " + row.name + " again to reconnect.",
            wifi ? "Forget network" : "Unpair", accepted => {
                if (accepted) doAction(["connections", wifi ? "forget" : "unpair", wifi ? row.profile.id : row.id], "Removing…")
            })
    }

    onSubsectionChanged: {
        selectedKey = ""
        Qt.callLater(scrollToTop)
        if (app.page === "connections") reload()
    }
    onDetailTargetChanged: {
        loadedTarget = ""
        extra = {}
        detailsError = ""
        Qt.callLater(inspect)
    }
    onVisibleChanged: if (visible && status.state) reload()
    Component.onCompleted: reload()

    Command { id: readWifi; helper: app.helper }
    Command { id: readBluetooth; helper: app.helper }
    Command { id: readProfiles; helper: app.helper }
    Command { id: details; helper: app.helper }
    Command {
        id: operation
        helper: app.helper
        onMessage: line => {
            const request = app.json(line, null)
            if (request && request.network && !app.modal.show("Connect to " + request.network,
                "Enter the Wi-Fi password.", "Connect",
                (accepted, value) => operation.write((accepted ? value : "") + "\n"), "password"))
                operation.write("\n")
        }
    }

    SettingGroup {
        visible: page.overview
        title: "Network and devices"
        SettingLink {
            text: "Wi-Fi & Ethernet"
            glyph: "󰖩"
            value: page.adapterSummary("wifi")
            onClicked: app.navigate("connections", "network")
        }
        SettingLink {
            text: "Bluetooth"
            glyph: "󰂯"
            value: page.adapterSummary("bluetooth")
            divider: true
            onClicked: app.navigate("connections", "bluetooth")
        }
    }

    SettingCard {
        visible: !page.overview
        Layout.fillWidth: true
        SettingRow {
            label: wifiPage ? "Wi-Fi" : "Bluetooth"
            detail: pendingAction || refreshError || (status.state === "On" ? "On" : status.state === "Off" ? "Off"
                : status.state ? "No adapter available" : "Reading adapter…")
            SettingButton {
                text: status.state === "On" ? "Turn off" : "Turn on"
                enabled: !operation.running && (status.state === "On" || status.state === "Off")
                onClicked: page.radioAction("toggle-power", "", "Changing adapter state…")
            }
            SettingButton {
                text: wifiPage ? "Refresh Wi-Fi" : "Scan for devices"
                enabled: !operation.running && status.state === "On"
                onClicked: page.radioAction("scan", "", wifiPage ? "Scanning Wi-Fi networks…" : "Scanning for Bluetooth devices…")
            }
        }
    }

    Repeater {
        model: page.overview ? [] : page.groups
        delegate: ColumnLayout {
            id: section
            required property var modelData
            visible: modelData.entries.length > 0
            Layout.fillWidth: true
            spacing: 7

            SettingText {
                text: section.modelData.title
                font.pixelSize: 18
                font.weight: Font.DemiBold
                Layout.topMargin: 3
                Layout.bottomMargin: 2
            }

            Repeater {
                model: section.modelData.entries
                delegate: ConnectionRow {
                    id: connection
                    required property var modelData
                    Layout.fillWidth: true
                    name: modelData.name
                    description: page.describe(modelData)
                    symbol: modelData.kind === "ethernet" ? "󰈀" : modelData.kind === "bluetooth" ? "󰂯" : "󰖩"
                    status: connected ? "Connected" : modelData.paired ? "Paired" : modelData.profile ? "Saved" : ""
                    connected: !!modelData.connected
                    expanded: page.selectedKey === modelData.key
                    busy: operation.running || page.status.state !== "On"
                    action: modelData.kind === "ethernet" ? "" : connected ? "Disconnect"
                        : modelData.kind === "bluetooth" && !modelData.paired ? "Pair & connect" : "Connect"
                    onToggleRequested: page.selectedKey = expanded ? "" : modelData.key
                    onActionRequested: page.changeConnection(modelData)
                    Loader {
                        Layout.fillWidth: true
                        active: connection.expanded
                        sourceComponent: ConnectionDetails {
                            groups: page.detailGroups(connection.modelData)
                            message: page.detailsError || (page.detailTarget &&
                                page.loadedTarget !== page.detailTarget ? "Reading details…"
                                : connection.modelData.kind === "wifi" && !connection.connected
                                    ? "IP details appear after you connect."
                                    : connection.connected && connection.modelData.kind !== "bluetooth" &&
                                        !page.extra.ipv4 && !page.extra.ipv6 ? "No IP address assigned." : "")
                        }
                    }
                    SettingButton {
                        visible: !!connection.modelData.profile || !!connection.modelData.paired
                        enabled: !operation.running
                        Layout.alignment: Qt.AlignRight
                        text: connection.modelData.kind === "wifi" ? "Forget network" : "Unpair device"
                        danger: true
                        quiet: true
                        onClicked: page.forget(connection.modelData)
                    }
                }
            }
        }
    }

    SettingText {
        visible: !page.overview && entries.length === 0 && status.state.length > 0
        Layout.fillWidth: true
        subdued: true
        text: status.state === "Off" ? "Turn on " + (wifiPage ? "Wi-Fi" : "Bluetooth") + " to discover nearby connections."
            : status.state === "On" ? "No connections found. Try scanning again." : "No connections are available."
    }
    SettingGroup {
        visible: !page.overview
        title: "Advanced"
        SettingLink {
            text: wifiPage ? "Network settings" : "Bluetooth settings"
            glyph: "󰒓"
            detail: wifiPage ? "Edit saved profiles, IP settings, or VPNs." : "Open Blueman to manage adapters and devices."
            enabled: !operation.running
            onClicked: page.doAction(["connections", wifiPage ? "network-manager" : "bluetooth-manager"], "Opening settings…")
        }
    }
}
