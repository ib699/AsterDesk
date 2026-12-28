import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "."

PageScroll {
    id: page
    required property var app
    subtitle: "Adjust pointer speed, scrolling, and tapping."
    property var saved: null
    property string readError: ""
    property int speed: 40
    property int scroll: 0
    property int tap: 0
    readonly property bool editable: !!saved && !reader.running && !writer.running && !readError
    readonly property bool hasSpeed: saved?.speed != null
    readonly property bool hasScroll: saved?.scroll != null
    readonly property bool hasTap: saved?.tap != null
    readonly property bool dirty: (hasSpeed && speed !== saved.speed) || (hasScroll && scroll !== saved.scroll) ||
        (hasTap && tap !== saved.tap)

    function reset() {
        speed = saved?.speed ?? 40
        scroll = saved?.scroll ?? 0
        tap = saved?.tap ?? 0
    }

    function load() {
        reader.run(["pointer", "status"], (ok, output, error) => {
            const result = ok ? app.json(output, null) : null
            readError = result ? "" : error || "Could not read the pointer settings."
            if (result) { saved = result; reset() }
        })
    }

    function apply() {
        writer.run(["pointer", "apply", hasSpeed ? String(speed) : "null",
            hasScroll ? String(scroll) : "null", hasTap ? String(tap) : "null"], (ok, _, error) => {
            app.report(ok ? "Pointer and touchpad settings saved." : error, !ok)
            if (ok) load()
        })
    }

    Command { id: reader; helper: app.helper }
    Command { id: writer; helper: app.helper }
    Component.onCompleted: load()

    SettingCard {
        Layout.fillWidth: true
        SettingRow {
            label: "Pointer speed"
            detail: readError || (reader.running ? "Reading pointer settings…" : hasSpeed
                ? "Adjust how far the pointer moves with your mouse or touchpad." : "No adjustable pointer detected.")
            SettingText {
                visible: hasSpeed
                text: (page.speed > 0 ? "+" : "") + page.speed + "%"
                color: Theme.accent
                font.weight: Font.DemiBold
            }
            SettingButton {
                text: "Use default speed"
                quiet: true
                visible: hasSpeed
                enabled: page.editable && page.speed !== 40
                onClicked: page.speed = 40
            }
        }
        Slider {
            id: speedSlider
            visible: hasSpeed
            Layout.fillWidth: true
            implicitHeight: 27
            padding: 0
            from: -100; to: 100; stepSize: 1
            value: page.speed
            enabled: page.editable
            Accessible.name: "Pointer speed"
            onMoved: page.speed = Math.round(value)

            background: Rectangle {
                x: speedSlider.leftPadding
                y: Math.round((speedSlider.height - height) / 2)
                width: speedSlider.availableWidth
                height: 6
                radius: 3
                color: Theme.backdrop
                Rectangle {
                    x: Math.min(.5, speedSlider.visualPosition) * parent.width
                    width: Math.abs(speedSlider.visualPosition - .5) * parent.width
                    height: parent.height
                    radius: 3
                    color: Theme.accent
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: 1
                    height: parent.height
                    color: Theme.muted
                }
            }
            handle: Rectangle {
                x: speedSlider.leftPadding + speedSlider.visualPosition * (speedSlider.availableWidth - width)
                y: Math.round((speedSlider.height - height) / 2)
                width: 18
                height: width
                radius: width / 2
                color: speedSlider.pressed ? Theme.text : Theme.accent
                border.width: speedSlider.visualFocus ? 2 : 1
                border.color: speedSlider.visualFocus ? Theme.text : Theme.border
            }
        }
        RowLayout {
            visible: hasSpeed
            Layout.fillWidth: true
            SettingText { text: "Slower"; subdued: true; font.pixelSize: 12 }
            Item { Layout.fillWidth: true }
            SettingText { text: "Faster"; subdued: true; font.pixelSize: 12 }
        }
    }

    SettingCard {
        Layout.fillWidth: true
        SettingRow {
            label: "Touchpad"
            detail: hasScroll || hasTap ? "" : !saved ? "Waiting for touchpad settings…" : "No configurable touchpad settings found."
        }
        SettingRow {
            visible: hasScroll
            label: "Natural scrolling"
            detail: "Move the page in the same direction as your fingers."
            SettingSwitch {
                checked: page.scroll === 1
                enabled: page.editable
                Accessible.name: "Natural scrolling"
                onToggled: page.scroll = checked ? 1 : 0
            }
        }
        SettingRow {
            visible: hasTap
            label: "Tap to click"
            detail: "Tap the touchpad lightly to click."
            SettingSwitch {
                checked: page.tap === 1
                enabled: page.editable
                Accessible.name: "Tap to click"
                onToggled: page.tap = checked ? 1 : 0
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        SettingButton {
            text: "Refresh"
            enabled: !reader.running && !writer.running && !page.dirty
            onClicked: page.load()
        }
        SettingText {
            visible: page.dirty
            text: "Unsaved changes"
            subdued: true
            Layout.fillWidth: true
        }
        Item { visible: !page.dirty; Layout.fillWidth: true }
        SettingButton {
            text: "Discard changes"
            quiet: true
            visible: page.dirty
            enabled: !writer.running
            onClicked: page.reset()
        }
        SettingButton {
            text: writer.running ? "Applying…" : "Apply changes"
            primary: true
            enabled: page.editable && page.dirty
            onClicked: page.apply()
        }
    }
}
