import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "."

PageScroll {
    id: page
    required property var app
    required property string section
    title: ({ usb: "USB drives", power: "Power", pointer: "Mouse & touchpad" })[section]
    subtitle: ({
        usb: "Mount removable storage and safely eject drives before unplugging.",
        power: "Check battery health, choose a power profile, and set your display timeout.",
        pointer: "Tune pointer speed, natural scrolling, and tap to click."
    })[section]
    property var usb: ({available: [], mounted_drives: []})
    property var autoMount: ({})
    property var power: []
    property string profile: ""
    property string idle: ""
    property var pointer: ({})
    property int speed: 40
    property int scroll: 0
    property int tap: 0
    readonly property var powerSettings: power.find(row => row.kind === "settings") || {}
    readonly property var profileChoices: power.filter(row => row.kind === "profile").map(row => row.name)
    readonly property var batteries: power.filter(row => row.kind === "battery")

    function load(preserveEdits) {
        reader.run([section, section === "usb" ? "list" : "status"], (ok, output, error) => {
            if (!ok) { app.report(error, true); return }
            if (section === "usb") usb = app.json(output, {available: [], mounted_drives: []})
            if (section === "power") {
                const profileEdited = profile !== (powerSettings.profile || "")
                const idleEdited = idle !== (powerSettings.idle || "")
                power = app.rows(output)
                if (!preserveEdits || !profileEdited) profile = powerSettings.profile || ""
                if (!preserveEdits || !idleEdited) idle = powerSettings.idle || "0"
            }
            if (section === "pointer") {
                pointer = app.json(output, {})
                speed = pointer.speed ?? 40
                scroll = pointer.scroll ?? 0
                tap = pointer.tap ?? 0
            }
        })
        if (section === "usb")
            autoReader.run(["usb", "automount-status"], (ok, output) => { if (ok) autoMount = app.json(output, {}) })
    }
    function run(action, args, feedback) {
        writer.run([section, action].concat(args || []), (ok, output, error) => {
            app.report(ok ? feedback || output.trim() : error, !ok)
            load()
        })
    }
    function time(minutes) {
        if (minutes === "") return ""
        const n = Number(minutes)
        return (n >= 60 ? Math.floor(n / 60) + " hr " : "") + n % 60 + " min"
    }
    Command { id: reader; helper: app.helper }
    Command { id: autoReader; helper: app.helper }
    Command { id: writer; helper: app.helper }
    Component.onCompleted: load()
    Timer {
        repeat: true
        running: (section === "usb" || section === "power") && visible && app.windowVisible
        interval: section === "usb" ? 4500 : 30000
        onTriggered: if (!writer.running) page.load(true)
    }

    SettingCard {
        visible: section === "usb"
        Layout.fillWidth: true
        SettingRow {
            label: "Removable storage"
            detail: usb.target ? "Manual mounts appear at " + usb.target : ""
            SettingButton { text: "Refresh"; onClicked: page.load(); enabled: !reader.running && !writer.running }
        }
        SettingText {
            visible: usb.available.length === 0 && usb.mounted_drives.length === 0
            text: "No removable drives detected."
            subdued: true; Layout.fillWidth: true
        }
        Repeater {
            model: usb.mounted_drives.concat(usb.available)
            delegate: SettingRow {
                required property var modelData
                label: modelData.label || modelData.path
                detail: [modelData.size, modelData.fstype, modelData.location || modelData.path].join("  •  ")
                SettingButton {
                    text: modelData.location ? "Unmount" : "Mount"
                    primary: !modelData.location
                    enabled: !writer.running && (!!modelData.location || !usb.occupied)
                    onClicked: page.run(modelData.location ? "unmount" : "mount", ["--device", modelData.path])
                }
            }
        }
    }
    SettingCard {
        visible: section === "usb"
        Layout.fillWidth: true
        SettingRow {
            label: "Automatically mount USB drives"
            detail: autoMount.available ? "Mount USB drives when you plug them in." : "Automatic mounting requires udiskie."
            SettingButton {
                text: autoMount.enabled ? "Disable" : "Enable"
                enabled: (!!autoMount.available || !!autoMount.enabled) && !writer.running
                onClicked: page.run("automount", [autoMount.enabled ? "off" : "on"], "USB automount updated.")
            }
        }
    }
    Repeater {
        model: section === "power" ? batteries : []
        delegate: SettingCard {
            required property var modelData
            Layout.fillWidth: true
            SettingRow {
                label: modelData.name
                detail: [modelData.status, modelData.health ? modelData.health + "% battery health" : "",
                    page.time(modelData.minutes) ? page.time(modelData.minutes) + " " + (modelData.status === "Charging" ? "to full" : "remaining") : ""].filter(Boolean).join("  •  ")
                SettingText { text: modelData.percent ? modelData.percent + "%" : ""; color: Theme.accent; font.pixelSize: 26; font.weight: Font.DemiBold }
            }
            Rectangle {
                Layout.fillWidth: true; height: 6; radius: 3; color: Theme.backdrop
                Rectangle { height: parent.height; width: parent.width * Math.min(1, Number(modelData.percent) / 100); radius: 3; color: Theme.accent }
            }
        }
    }
    SettingCard {
        visible: section === "power"
        Layout.fillWidth: true
        SettingRow {
            label: "Power profile"
            detail: powerSettings.source === "managed" ? "Managed by " + powerSettings.manager :
                profileChoices.length ? "Choose a profile provided by your system." : "No switchable profile is available on this system."
            SettingButton { text: "Refresh"; onClicked: page.load(); enabled: !reader.running && !writer.running }
        }
        SettingRow {
            visible: profileChoices.length > 0
            label: "Performance mode"
            SettingCombo {
                model: profileChoices.map(app.label)
                currentIndex: profileChoices.indexOf(profile)
                onActivated: profile = profileChoices[currentIndex]
            }
            SettingButton {
                text: "Apply"; primary: true
                enabled: !!profile && profile !== powerSettings.profile && !writer.running
                onClicked: page.run("profile", [profile], "Power profile updated.")
            }
        }
        SettingRow {
            label: "Turn off display after"
            detail: "Enter the idle time in seconds. Use 0 to keep the display on."
            SettingField {
                id: idleInput
                Layout.preferredWidth: 105
                text: idle
                validator: IntValidator { bottom: 0; top: 65535; locale: "C" }
                onTextEdited: idle = text
            }
            SettingButton {
                text: "Apply"; primary: true
                enabled: idleInput.acceptableInput && idle !== powerSettings.idle && !writer.running
                onClicked: page.run("idle", [idle], "Display idle timeout updated.")
            }
        }
    }
    SettingCard {
        visible: section === "pointer"
        Layout.fillWidth: true
        SettingRow {
            label: "Pointer speed"
            detail: pointer.speed === null ? "No adjustable pointer detected." : "Current adjustment: " + speed + "%"
        }
        Slider {
            Layout.fillWidth: true
            from: -100; to: 100; stepSize: 1
            value: speed
            enabled: pointer.speed !== null
            onMoved: speed = Math.round(value)
        }
        SettingRow {
            visible: pointer.scroll !== null && pointer.scroll !== undefined
            label: "Natural scrolling"
            detail: "Follow the direction your fingers move."
            Switch { checked: scroll === 1; onToggled: scroll = checked ? 1 : 0 }
        }
        SettingRow {
            visible: pointer.tap !== null && pointer.tap !== undefined
            label: "Tap to click"
            detail: "Tap the touchpad instead of pressing it."
            Switch { checked: tap === 1; onToggled: tap = checked ? 1 : 0 }
        }
        RowLayout {
            Layout.fillWidth: true
            SettingButton { text: "Refresh"; enabled: !reader.running && !writer.running; onClicked: page.load() }
            Item { Layout.fillWidth: true }
            SettingButton {
                text: "Apply pointer settings"; primary: true
                enabled: !writer.running && pointer.speed !== undefined && pointer.speed !== null &&
                    (speed !== pointer.speed || (pointer.scroll !== null && scroll !== pointer.scroll) ||
                     (pointer.tap !== null && tap !== pointer.tap))
                onClicked: page.run("apply", [String(speed), pointer.scroll === null ? "null" : String(scroll), pointer.tap === null ? "null" : String(tap)], "Pointer settings updated.")
            }
        }
    }
}
