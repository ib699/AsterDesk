import QtQuick
import QtQuick.Layouts
import "."

PageScroll {
    id: page
    required property var app
    property var clock: null
    property var zones: []
    property string selectedZone: ""
    readonly property string dateValue: dateInput.text.trim() || clock?.date || ""
    readonly property string timeValue: timeInput.text.trim() || clock?.time || ""
    readonly property bool automatic: clock?.automatic === "yes"
    readonly property string currentDate: clock ? Qt.formatDate(new Date(clock.date + "T12:00"), "dddd, d MMMM yyyy") : ""

    function zoneLabel(zone) {
        return zone.slice(zone.lastIndexOf("/") + 1).replace(/_/g, " ")
    }

    function update() {
        if (!writer.running) reader.run(["clock", "status"], (ok, output, error) => {
            if (ok) page.clock = app.json(output, null)
            else if (!page.clock) app.report(error || "Could not read the system clock.", true)
        })
    }

    function change(args, message, done) {
        writer.run(["clock"].concat(args), (ok, _, error) => {
            if (ok && done) done()
            app.report(ok ? message : error, !ok)
            page.update()
        })
    }

    Command { id: reader; helper: app.helper }
    Command { id: loader; helper: app.helper }
    Command { id: writer; helper: app.helper }
    Component.onCompleted: loader.run(["clock", "zones"], (ok, output, error) => {
        if (ok) zones = output.trim().split("\n").filter(Boolean).map(zone => ({
            value: zone,
            title: zoneLabel(zone),
            detail: zone.replace(/_/g, " ").replace(/\//g, " / ")
        }))
        else app.report(error || "Could not load time zones.", true)
    })
    Timer {
        interval: 6000; repeat: true; triggeredOnStart: true
        running: page.visible && app.windowVisible
        onTriggered: page.update()
    }

    SettingCard {
        Layout.fillWidth: true
        RowLayout {
            Layout.fillWidth: true
            spacing: 14

            SettingText {
                text: page.clock?.time || "—:—"
                font.pixelSize: 38
                font.weight: Font.DemiBold
                color: Theme.accent
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                SettingText {
                    Layout.fillWidth: true
                    text: page.currentDate || "Local time"
                    font.weight: Font.DemiBold
                }
                SettingText {
                    Layout.fillWidth: true
                    text: page.clock?.zone ? page.clock.zone.replace(/_/g, " ").replace(/\//g, " / ") : ""
                    subdued: true
                    font.pixelSize: 12
                }
            }
        }
    }

    SettingCard {
        Layout.fillWidth: true
        SettingRow {
            label: "Set time automatically"
            detail: page.automatic ? (page.clock.synced === "yes"
                ? "Synchronized with a time server." : "Waiting for a time server.")
                : page.clock?.supportsAutomatic === "no" ? "No time synchronization service is available." : ""
            SettingSwitch {
                checked: page.automatic
                enabled: page.clock?.supportsAutomatic === "yes" && !writer.running
                Accessible.name: "Set time automatically"
                onToggled: page.change(["automatic", checked ? "yes" : "no"], "Clock synchronization updated.")
            }
        }

        RowLayout {
            visible: page.clock?.automatic === "no"
            Layout.fillWidth: true
            spacing: Theme.actionGap
            ColumnLayout {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                spacing: 4
                SettingText { text: "Date"; subdued: true; font.pixelSize: 12 }
                SettingField {
                    id: dateInput
                    Layout.fillWidth: true
                    placeholderText: page.clock?.date || "YYYY-MM-DD"
                    Accessible.name: "Date in YYYY-MM-DD format"
                    maximumLength: 10
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                spacing: 4
                SettingText { text: "Time"; subdued: true; font.pixelSize: 12 }
                SettingField {
                    id: timeInput
                    Layout.fillWidth: true
                    placeholderText: page.clock?.time || "HH:MM"
                    Accessible.name: "Time in HH:MM format"
                    maximumLength: 5
                }
            }
            SettingButton {
                Layout.alignment: Qt.AlignBottom
                Layout.preferredWidth: Theme.actionWidth
                text: "Set clock"
                primary: true
                enabled: !writer.running && (!!dateInput.text || !!timeInput.text)
                    && /^\d{4}-\d{2}-\d{2}$/.test(page.dateValue) && /^\d{2}:\d{2}$/.test(page.timeValue)
                onClicked: page.change(["time", page.dateValue, page.timeValue], "System clock updated.", () => {
                    dateInput.clear()
                    timeInput.clear()
                })
            }
        }
    }

    SettingCard {
        Layout.fillWidth: true
        SettingRow { label: "Time zone" }
        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.actionGap
            SettingPicker {
                Layout.fillWidth: true
                label: "Time zones"
                options: page.zones
                currentValue: page.selectedZone || page.clock?.zone || ""
                placeholder: page.clock?.zone ? page.zoneLabel(page.clock.zone) : "Choose a time zone"
                enabled: page.zones.length > 0 && !writer.running
                onChosen: zone => page.selectedZone = zone
            }
            SettingButton {
                Layout.preferredWidth: Theme.actionWidth
                text: "Apply"
                primary: true
                enabled: !!page.selectedZone && page.selectedZone !== page.clock?.zone && !writer.running
                onClicked: page.change(["zone", page.selectedZone], "Time zone updated.", () => page.selectedZone = "")
            }
        }
    }
}
