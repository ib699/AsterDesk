import QtQuick
import QtQuick.Layouts
import "."

PageScroll {
    id: page
    required property var app
    property var locales: []
    property var saved: null
    property string language: ""
    property string formats: ""
    readonly property var formatOptions: [{value: "", title: "Use the system language"}].concat(locales)
    readonly property bool dirty: !!saved && (language !== saved.language || formats !== saved.formats)
    readonly property var formatLocale: Qt.locale((formats || language || "C").split(".")[0])

    function localeLabel(code) {
        if (code === "C" || code === "C.UTF-8") return "System default"
        const locale = Qt.locale(code.split(".")[0])
        const languageName = locale.nativeLanguageName
        const territory = locale.nativeTerritoryName
        return languageName ? languageName + (territory ? " · " + territory : "") : code
    }

    function reset() {
        language = saved?.language || ""
        formats = saved?.formats || ""
    }

    function update() {
        reader.run(["region", "status"], (ok, output, error) => {
            if (!ok) { app.report(error, true); return }
            saved = app.json(output, null)
            reset()
        })
    }

    Command { id: reader; helper: app.helper }
    Command { id: loader; helper: app.helper }
    Command { id: writer; helper: app.helper }
    Component.onCompleted: {
        update()
        loader.run(["region", "locales"], (ok, output, error) => {
            if (ok) locales = output.trim().split("\n").filter(Boolean)
                .map(code => ({value: code, title: localeLabel(code), detail: code}))
                .sort((left, right) => left.title.localeCompare(right.title))
            else app.report(error, true)
        })
    }

    SettingCard {
        Layout.fillWidth: true
        SettingRow {
            label: "System language"
            detail: page.language
        }
        SettingPicker {
            Layout.fillWidth: true
            label: "Languages"
            options: page.locales
            currentValue: page.language
            placeholder: "Choose a language"
            enabled: page.locales.length > 0 && !writer.running
            onChosen: code => page.language = code
        }
    }

    SettingCard {
        Layout.fillWidth: true
        SettingRow {
            label: "Regional formats"
            detail: "Dates, numbers, and currency"
        }
        SettingPicker {
            Layout.fillWidth: true
            label: "Regional formats"
            options: page.formatOptions
            currentValue: page.formats
            enabled: page.locales.length > 0 && !writer.running
            onChosen: code => page.formats = code
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 3
            spacing: 14
            ColumnLayout {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                spacing: 3
                SettingText { text: "Date preview"; subdued: true; font.pixelSize: 12 }
                SettingText {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignLeft
                    text: new Date().toLocaleDateString(page.formatLocale, Locale.LongFormat)
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                spacing: 3
                SettingText { text: "Number preview"; subdued: true; font.pixelSize: 12 }
                SettingText {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignLeft
                    text: (12345.67).toLocaleString(page.formatLocale, "f", 2)
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: page.dirty || writer.running
            SettingText {
                Layout.fillWidth: true
                text: "Sign out after applying to use the new locale."
                subdued: true
                font.pixelSize: 12
            }
            SettingButton {
                text: "Discard"
                quiet: true
                enabled: !writer.running
                onClicked: page.reset()
            }
            SettingButton {
                primary: true
                text: writer.running ? "Applying…" : "Apply"
                enabled: page.dirty && page.language.length > 0 && !writer.running
                onClicked: writer.run(["region", "apply", page.language, page.formats], (ok, _, error) => {
                    if (ok) page.update()
                    app.report(ok ? "Language and formats updated. Sign out to use the changes." : error, !ok)
                })
            }
        }
    }

    SettingGroup {
        SettingLink {
            text: "Keyboard layouts"
            glyph: "󰌌"
            onClicked: app.navigate("keyboard", "")
        }
    }
}
