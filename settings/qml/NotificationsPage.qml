import QtQuick
import QtQuick.Layouts
import "."

PageScroll {
    id: page
    required property var app
    property var preferences: null
    readonly property var durations: [2, 4, 6, 10]

    function update() {
        if (!app.wayland || writer.running) return
        reader.run(["notifications", "status"], (ok, output) => {
            page.preferences = ok ? app.json(output, null) : null
        })
    }

    function change(action, value) {
        writer.run(["notifications", action, String(value)], (ok, _, error) => {
            if (!ok) app.report(error || "The notification service is unavailable.", true)
            page.update()
        })
    }

    Command { id: reader; helper: app.helper }
    Command { id: writer; helper: app.helper }
    Timer {
        interval: 2000; repeat: true; triggeredOnStart: true
        running: page.visible && app.wayland && app.windowVisible
        onTriggered: page.update()
    }
    SettingCard {
        Layout.fillWidth: true
        SettingRow {
            label: "Do Not Disturb"
            detail: "Silence banners while keeping notifications in the calendar."
            SettingSwitch {
                checked: !!page.preferences?.doNotDisturb
                enabled: !!page.preferences && !writer.running
                Accessible.name: "Do Not Disturb"
                onToggled: page.change("setDnd", checked)
            }
        }
        SettingRow {
            label: "Notification banners"
            detail: "Show new notifications at the top of your screen."
            SettingSwitch {
                checked: !!page.preferences?.banners
                enabled: !!page.preferences && !writer.running
                Accessible.name: "Notification banners"
                onToggled: page.change("setBanners", checked)
            }
        }
        SettingRow {
            label: "Banner duration"
            SettingCombo {
                model: page.durations.map(seconds => seconds + " seconds")
                currentIndex: page.durations.indexOf(page.preferences?.seconds)
                enabled: !!page.preferences?.banners && !writer.running
                Accessible.name: "Notification banner duration"
                onActivated: index => page.change("setDuration", page.durations[index])
            }
        }
        SettingText {
            visible: !page.preferences
            Layout.fillWidth: true
            subdued: true
            text: app.wayland ? "Waiting for the AsterDesk notification service." : "These controls are available in the Hyprland session."
        }
    }
}
