import QtQuick
import QtQuick.Layouts
import "."

PageScroll {
    id: page
    required property var app
    property var snapshot: null
    property var automount: null
    property string loadError: ""
    property string driveNotice: ""
    property bool driveError: false
    property string automountError: ""
    property string busyPath: ""
    property string busyAction: ""
    readonly property var mounted: snapshot?.mounted_drives || []
    readonly property var available: snapshot?.available || []
    readonly property bool occupied: snapshot?.occupied === true
    readonly property string mountFolder: snapshot?.target || "~/media"

    function load() {
        reader.run(["usb", "list"], (ok, output, error) => {
            const result = ok ? app.json(output, null) : null
            loadError = result ? "" : error || "Could not read the USB drives."
            if (result) snapshot = result
        })
        autoReader.run(["usb", "automount-status"], (ok, output) => {
            automount = ok ? app.json(output, null) : null
        })
    }

    function changeDrive(action, drive) {
        if (writer.running) return
        driveNotice = ""
        busyPath = drive.path
        busyAction = action
        writer.run(["usb", action, "--device", drive.path], (ok, _, error) => {
            busyPath = ""
            busyAction = ""
            driveError = !ok
            driveNotice = ok ? (drive.label || drive.path) + (action === "mount" ? " mounted." : " unmounted.")
                : error || "The drive operation failed."
            load()
        })
    }

    function setAutomount(enabled) {
        automountError = ""
        const previous = automount
        // The switch is bound to the last confirmed state.
        automount = Object.assign({}, automount, { enabled })
        writer.run(["usb", "automount", enabled ? "on" : "off"], (ok, _, error) => {
            if (!ok) {
                automount = previous
                automountError = error || "Could not change automatic mounting."
            }
            load()
        })
    }

    Command { id: reader; helper: app.helper }
    Command { id: autoReader; helper: app.helper }
    Command { id: writer; helper: app.helper }
    Component.onCompleted: load()
    Timer {
        repeat: true
        running: page.visible && app.windowVisible
        interval: 4500
        onTriggered: if (!writer.running) page.load()
    }

    SettingCard {
        Layout.fillWidth: true
        SettingRow {
            label: "Removable storage"
            detail: loadError || (!snapshot ? "Checking for USB drives…"
                : mounted.length + " mounted  ·  " + available.length + " available")
            SettingButton {
                text: "Refresh"
                enabled: !reader.running && !writer.running
                onClicked: page.load()
            }
        }
        SettingText {
            visible: driveNotice.length > 0
            Layout.fillWidth: true
            text: driveNotice
            color: driveError ? Theme.danger : Theme.accent
        }
        SettingText {
            visible: !!snapshot && !loadError && mounted.length === 0 && available.length === 0
            Layout.fillWidth: true
            subdued: true
            text: "Plug in a USB drive to access it here."
        }
    }

    Repeater {
        model: [
            { title: "Mounted drives", mounted: true, drives: page.mounted },
            { title: "Available drives", mounted: false, drives: page.available }
        ]
        delegate: SettingCard {
            id: group
            required property var modelData
            visible: modelData.drives.length > 0
            Layout.fillWidth: true
            SettingRow {
                label: group.modelData.title
                detail: group.modelData.mounted ? "Unmount mounted filesystems before unplugging the drive."
                    : page.occupied ? "Unmount the drive at " + page.mountFolder + " or clear that folder to mount another drive."
                    : "Manual mounts open at " + page.mountFolder + "."
            }
            Repeater {
                model: group.modelData.drives
                delegate: SettingRow {
                    id: drive
                    required property var modelData
                    label: modelData.label || modelData.path
                    detail: [modelData.size, modelData.fstype, modelData.location || modelData.path].filter(Boolean).join("  ·  ")
                    SettingButton {
                        visible: group.modelData.mounted
                        text: "Open folder"
                        enabled: !writer.running && !page.loadError
                        onClicked: {
                            if (!Qt.openUrlExternally(app.fileUrl(drive.modelData.location)))
                                app.report("Could not open the mount folder.", true)
                        }
                    }
                    SettingButton {
                        Layout.preferredWidth: Theme.actionWidth
                        text: page.busyPath === drive.modelData.path && writer.running
                            ? page.busyAction === "mount" ? "Mounting…" : "Unmounting…"
                            : group.modelData.mounted ? "Unmount" : "Mount"
                        primary: !group.modelData.mounted
                        enabled: !writer.running && !page.loadError && (group.modelData.mounted || !page.occupied)
                        onClicked: page.changeDrive(group.modelData.mounted ? "unmount" : "mount", drive.modelData)
                    }
                }
            }
        }
    }

    SettingCard {
        Layout.fillWidth: true
        SettingRow {
            label: "Automatic mounting"
            detail: !automount ? "Checking whether automatic mounting is available…"
                : !automount.available ? "Install udiskie to mount drives as soon as they’re plugged in."
                : "Mount USB drives as soon as they’re plugged in."
            SettingSwitch {
                checked: !!automount?.enabled
                enabled: (!!automount?.available || !!automount?.enabled) && !writer.running
                Accessible.name: "Automatic USB mounting"
                onToggled: page.setAutomount(checked)
            }
        }
        SettingText {
            visible: automountError.length > 0
            Layout.fillWidth: true
            text: automountError
            color: Theme.danger
        }
    }
}
