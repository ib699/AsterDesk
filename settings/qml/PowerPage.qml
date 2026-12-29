import QtQuick
import QtQuick.Layouts
import "."

PageScroll {
    id: page
    required property var app
    property var records: []
    property bool loaded: false
    property string loadError: ""
    property string draftProfile: ""
    property var draftIdle: null
    property bool customIdle: false
    property var draftLockMinutes: null
    property bool customLock: false
    readonly property int selectorWidth: Math.min(Theme.controlWidth, Math.round(columnWidth * .39))
    readonly property var batteries: records.filter(row => row.kind === "battery")
    readonly property var settings: records.find(row => row.kind === "settings") || {}
    readonly property var profiles: records.filter(row => row.kind === "profile").map(row => row.name)
    readonly property string profile: draftProfile || settings.profile || ""
    readonly property string idle: draftIdle ?? settings.idle ?? ""
    readonly property var idlePresets: ["0", "60", "120", "300", "600", "900", "1800", "3600"]
    readonly property bool usingCustom: customIdle || (idle !== "" && !idlePresets.includes(idle))
    readonly property string lockMinutes: draftLockMinutes ?? settings.lockMinutes ?? "0"
    readonly property var lockPresets: ["0", "1", "2", "5", "10", "15", "30", "60"]
    readonly property bool usingCustomLock: customLock || !lockPresets.includes(lockMinutes)

    function load() {
        reader.run(["power", "status"], (ok, output, error) => {
            loadError = ok ? "" : error || "Could not read the power settings."
            if (ok) {
                records = app.rows(output)
                loaded = true
            }
        })
    }

    function apply(action, value, feedback) {
        writer.run(["power", action, value], (ok, _, error) => {
            app.report(ok ? feedback : error, !ok)
            if (!ok) return
            if (action === "profile") draftProfile = ""
            else if (action === "lock-idle") { draftLockMinutes = null; customLock = false }
            else { draftIdle = null; customIdle = false }
            load()
        })
    }

    function duration(seconds) {
        const value = Number(seconds)
        if (value === 0) return "Never"
        if (value % 3600 === 0) return value / 3600 + (value === 3600 ? " hour" : " hours")
        const hours = Math.floor(value / 3600)
        const minutes = Math.floor(value / 60) % 60
        const remainder = value % 60
        return [hours ? hours + " hr" : "", minutes ? minutes + " min" : "",
            remainder ? remainder + " sec" : ""].filter(Boolean).join(" ")
    }

    function batteryState(battery) {
        const state = battery.status || "Status unavailable"
        if (battery.minutes === "") return state
        const time = Number(battery.minutes) === 0 ? "Less than 1 min" : duration(Number(battery.minutes) * 60)
        return state + "  ·  " + time + (state === "Charging" ? " to full" : " remaining")
    }

    function profileDescription(value) {
        return ({
            "power-saver": "Reduces power use to extend battery life.",
            "low-power": "Reduces power use to extend battery life.",
            "quiet": "Favors quieter operation.",
            "cool": "Favors lower operating temperatures.",
            "balanced": "Balances performance and power use.",
            "balanced-performance": "Favors responsiveness while balancing power use.",
            "performance": "Favors speed and may use more power."
        })[value] || ""
    }

    Command { id: reader; helper: app.helper }
    Command { id: writer; helper: app.helper }
    Component.onCompleted: load()
    Timer {
        repeat: true
        running: page.visible && app.windowVisible
        interval: 30000
        onTriggered: if (!writer.running) page.load()
    }

    SettingCard {
        Layout.fillWidth: true
        SettingRow {
            label: "Battery"
            detail: loadError || (!loaded ? "Reading battery and power settings…"
                : batteries.length === 0 ? "No battery detected." : "")
            SettingButton {
                text: "Refresh"
                enabled: !reader.running && !writer.running
                onClicked: page.load()
            }
        }
        Repeater {
            model: batteries
            delegate: ColumnLayout {
                id: battery
                required property var modelData
                Layout.fillWidth: true
                spacing: 7
                SettingRow {
                    label: battery.modelData.name
                    detail: page.batteryState(battery.modelData)
                    SettingText {
                        visible: !!battery.modelData.percent
                        text: battery.modelData.percent + "%"
                        font.pixelSize: 24
                        font.weight: Font.DemiBold
                        color: Theme.accent
                    }
                }
                Rectangle {
                    visible: !!battery.modelData.percent
                    Layout.fillWidth: true
                    implicitHeight: 5
                    radius: 3
                    color: Theme.backdrop
                    Rectangle {
                        height: parent.height
                        width: parent.width * Math.max(0, Math.min(1, Number(battery.modelData.percent) / 100))
                        radius: 3
                        color: Theme.accent
                    }
                }
                SettingText {
                    visible: !!battery.modelData.health
                    text: "Battery health: " + battery.modelData.health + "% of original capacity"
                    subdued: true
                    font.pixelSize: 12
                    Layout.fillWidth: true
                }
            }
        }
    }

    SettingCard {
        Layout.fillWidth: true
        SettingRow {
            label: "Power profile"
            detail: !loaded ? "Reading available profiles…" : settings.source === "managed"
                ? "Managed by " + settings.manager : profiles.length ? "Active: " + app.label(settings.profile || "unknown")
                : "No switchable profile is available on this system."
            SettingCombo {
                visible: profiles.length > 0
                enabled: !writer.running
                Layout.preferredWidth: page.selectorWidth
                Accessible.name: "Power profile"
                model: profiles.map(app.label)
                currentIndex: profiles.indexOf(profile)
                onActivated: page.draftProfile = profiles[currentIndex]
            }
            SettingButton {
                visible: profiles.length > 0
                Layout.preferredWidth: Theme.actionWidth
                text: "Apply profile"
                primary: true
                enabled: !reader.running && !writer.running && profiles.includes(profile) && profile !== settings.profile
                onClicked: page.apply("profile", profile, "Power profile updated.")
            }
        }
        SettingText {
            visible: profiles.length > 0 && text.length > 0
            text: page.profileDescription(profile)
            subdued: true
            Layout.fillWidth: true
        }
    }

    SettingCard {
        visible: app.wayland
        Layout.fillWidth: true
        SettingRow {
            label: "Automatically lock after"
            detail: !loaded ? "Reading the automatic lock timer…"
                : settings.lockMinutes === "0" ? "Automatic locking is off."
                : "Locks after " + page.duration(Number(settings.lockMinutes) * 60) + " of inactivity."
            SettingCombo {
                enabled: loaded && !writer.running
                Layout.preferredWidth: page.selectorWidth
                Accessible.name: "Automatic lock delay"
                model: lockPresets.map(minutes => page.duration(Number(minutes) * 60)).concat("Custom…")
                currentIndex: usingCustomLock ? lockPresets.length : lockPresets.indexOf(lockMinutes)
                onActivated: index => {
                    page.customLock = index === page.lockPresets.length
                    if (!page.customLock) page.draftLockMinutes = page.lockPresets[index]
                    else if (page.lockMinutes === "0") page.draftLockMinutes = ""
                    if (page.customLock) lockField.forceActiveFocus()
                }
            }
            SettingButton {
                Layout.preferredWidth: Theme.actionWidth
                text: "Apply lock timer"
                primary: true
                enabled: loaded && !reader.running && !writer.running && lockMinutes !== ""
                    && String(Number(lockMinutes)) !== settings.lockMinutes
                    && (!usingCustomLock || lockField.acceptableInput)
                onClicked: page.apply("lock-idle", String(Number(lockMinutes)),
                    lockMinutes === "0" ? "Automatic locking turned off." : "Automatic lock timer updated.")
            }
        }
        SettingRow {
            visible: usingCustomLock
            label: "Custom lock delay"
            actionInset: Theme.actionWidth + Theme.actionGap
            detail: "Enter 1 to 1440 minutes."
            SettingField {
                id: lockField
                Layout.preferredWidth: page.selectorWidth
                text: lockMinutes
                enabled: !writer.running
                Accessible.name: "Custom lock delay in minutes"
                placeholderText: "Minutes"
                validator: IntValidator { bottom: 1; top: 1440; locale: "C" }
                onTextEdited: page.draftLockMinutes = text
            }
        }
    }

    SettingCard {
        Layout.fillWidth: true
        SettingRow {
            label: "Turn off display after"
            detail: !loaded || settings.idle === "" ? "When the desktop is idle."
                : settings.idle === "0" ? "Active: Never" : "Active: " + page.duration(settings.idle)
            SettingCombo {
                id: timeout
                enabled: loaded && !writer.running
                Layout.preferredWidth: page.selectorWidth
                Accessible.name: "Display idle timeout"
                model: idlePresets.map(page.duration).concat("Custom…")
                currentIndex: usingCustom ? idlePresets.length : idlePresets.indexOf(idle)
                onActivated: {
                    page.customIdle = currentIndex === idlePresets.length
                    if (!page.customIdle) page.draftIdle = idlePresets[currentIndex]
                }
            }
            SettingButton {
                Layout.preferredWidth: Theme.actionWidth
                text: "Apply timeout"
                primary: true
                enabled: loaded && !reader.running && !writer.running && idle !== "" && idle !== settings.idle &&
                    (!usingCustom || customSeconds.acceptableInput)
                onClicked: page.apply("idle", String(Number(idle)), "Display idle timeout updated.")
            }
        }
        SettingRow {
            visible: usingCustom
            label: "Custom idle timeout"
            actionInset: Theme.actionWidth + Theme.actionGap
            detail: "Enter seconds. Use the Never preset to keep the screen on."
            SettingField {
                id: customSeconds
                Layout.preferredWidth: page.selectorWidth
                text: idle === "0" && page.draftIdle === null ? "" : idle
                enabled: !writer.running
                Accessible.name: "Custom idle timeout in seconds"
                placeholderText: "Seconds"
                validator: IntValidator { bottom: 1; top: 65535; locale: "C" }
                onTextEdited: page.draftIdle = text
            }
        }
    }
}
