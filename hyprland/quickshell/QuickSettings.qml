import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: panel
    required property var session

    readonly property var radios: session.radios
    property int brightness: -1
    property string confirm: ""
    readonly property int listHeight: Math.max(50, Math.min(245, screen.height - 410))

    anchors { top: true; right: true }
    margins { top: session.popupTop; right: 8 }
    implicitWidth: Math.min(455, screen.width - 18)
    implicitHeight: Math.min(content.implicitHeight + 30, screen.height - margins.top - 10)
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    WlrLayershell.namespace: "asterdesk-quick"
    color: "transparent"

    function close() { session.popupOutput = "" }
    function select(section) {
        session.section = session.section === section ? "" : section
        confirm = ""
    }
    function launch(name) {
        session.command(name)
        close()
    }
    function radioLink(key) {
        return radios[key].devices.find(item => item.connected && !item.wired)?.name || ""
    }


    Process {
        id: brightnessRead
        command: ["brightnessctl", "-c", "backlight", "-m"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const percent = text.trim().split(",")[3]
                if (percent)
                    panel.brightness = parseInt(percent, 10)
            }
        }
    }
    Timer { interval: 5000; repeat: true; running: true; onTriggered: if (!brightnessRead.running) brightnessRead.running = true }
    Timer {
        id: brightnessWrite
        interval: 65
        onTriggered: Quickshell.execDetached(["brightnessctl", "-q", "-c", "backlight", "set", panel.brightness + "%"])
    }

    Rectangle {
        anchors.fill: parent
        radius: 13
        color: panel.session.bg
        border.color: Qt.rgba(panel.session.fg.r, panel.session.fg.g, panel.session.fg.b, 0.20)
    }

    Controls.ScrollView {
        id: scroll
        anchors.fill: parent
        anchors.margins: 15
        contentWidth: availableWidth
        clip: true
        Controls.ScrollBar.horizontal.policy: Controls.ScrollBar.AlwaysOff

        ColumnLayout {
            id: content
            width: scroll.availableWidth
            spacing: 11
            focus: true
            Keys.onEscapePressed: panel.close()

            RowLayout {
                Layout.fillWidth: true
                spacing: 9
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        text: Quickshell.env("ASTERDESK_HOST") || "AsterDesk"
                        color: panel.session.fg
                        font.family: panel.session.uiFont
                        font.pixelSize: 22
                        font.weight: Font.Bold
                    }
                    Text {
                        text: Quickshell.env("ASTERDESK_OS") || "Linux"
                        color: panel.session.muted
                        font.family: panel.session.uiFont
                        font.pixelSize: 13
                    }
                }
                Item { Layout.fillWidth: true }
                StatusReadout {
                    visible: panel.session.hasBattery
                    Layout.fillWidth: false
                    session: panel.session
                    icon: panel.session.charging ? "" : ""
                    value: panel.session.charge + "%"
                    iconSize: 19
                    ink: panel.session.charge <= 20 ? panel.session.yellow : panel.session.green
                }
                ActionButton { session: panel.session; text: "×"; implicitWidth: 34; Layout.alignment: Qt.AlignRight; onClicked: panel.close() }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: ["wifi", "bluetooth"]
                    delegate: RadioTile {
                        id: radio
                        required property string modelData
                        readonly property string radioState: panel.radios[modelData].state
                        readonly property string deviceName: panel.radioLink(modelData)
                        session: panel.session
                        Layout.fillWidth: true
                        Layout.preferredWidth: 180
                        title: modelData === "wifi" ? "Wi-Fi" : "Bluetooth"
                        detail: deviceName || (radioState === "On" ? "Disconnected"
                            : radioState === "Unavailable" ? "Unavailable" : radioState)
                        icon: modelData === "wifi" ? (powered ? "" : "󰤭") : (powered ? "" : "󰂲")
                        powered: radioState === "On"
                        connected: deviceName.length > 0
                        available: !panel.radios.busy && ["On", "Off"].includes(radioState)
                        expanded: panel.session.section === modelData
                        onOpen: panel.select(modelData)
                        onChangePower: panel.radios.run(modelData, "toggle-power", "")
                    }
                }
            }

            Rectangle {
                visible: radioList.active
                Layout.fillWidth: true
                implicitHeight: radioList.implicitHeight + 18
                radius: 11
                color: Qt.rgba(panel.session.fg.r, panel.session.fg.g, panel.session.fg.b, 0.045)
                border.color: Qt.rgba(panel.session.fg.r, panel.session.fg.g, panel.session.fg.b, 0.12)

                Loader {
                    id: radioList
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 9 }
                    active: ["wifi", "bluetooth"].includes(panel.session.section)
                    sourceComponent: RadioList {
                        session: panel.session
                        controller: panel.radios
                        kind: panel.session.section
                        maxHeight: panel.listHeight
                    }
                }
            }

            ColumnLayout {
                visible: panel.radios.credentials !== null
                Layout.fillWidth: true
                spacing: 6
                Text {
                    Layout.fillWidth: true
                    text: "Password for " + (panel.radios.credentials?.network || "")
                    color: panel.session.fg
                    font.family: panel.session.uiFont
                    font.pixelSize: 14
                    textFormat: Text.PlainText
                }
                Controls.TextField {
                    id: password
                    Layout.fillWidth: true
                    echoMode: showPassword.checked ? TextInput.Normal : TextInput.Password
                    placeholderText: "Wi-Fi password"
                    color: panel.session.fg
                    onAccepted: if (join.enabled) join.clicked()
                    onVisibleChanged: {
                        text = ""
                        if (visible) forceActiveFocus()
                    }
                    background: Rectangle { radius: 7; color: panel.session.surface; border.color: panel.session.accent }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Controls.CheckBox {
                        id: showPassword
                        Layout.fillWidth: true
                        text: "Show password"
                        palette.windowText: panel.session.fg
                    }
                    ActionButton { session: panel.session; text: "Cancel"; onClicked: panel.radios.answer(null) }
                    ActionButton {
                        id: join
                        session: panel.session; text: "Connect"; primary: true
                        enabled: password.text.length > 0 && (panel.radios.credentials?.security !== "wpa-psk"
                            || (password.text.length >= 8 && password.text.length <= 63)
                            || /^[a-fA-F0-9]{64}$/.test(password.text))
                        onClicked: {
                            panel.radios.answer(password.text)
                            password.text = ""
                        }
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                visible: text.length > 0
                text: panel.radios.feedback
                color: panel.session.muted
                font.family: panel.session.uiFont
                font.pixelSize: 12
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: levels.implicitHeight + 20
                radius: 11
                color: Qt.rgba(panel.session.fg.r, panel.session.fg.g, panel.session.fg.b, 0.06)
                border.color: Qt.rgba(panel.session.fg.r, panel.session.fg.g, panel.session.fg.b, 0.12)

                ColumnLayout {
                    id: levels
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                    spacing: 7
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        LevelSlider {
                            Layout.fillWidth: true
                            session: panel.session
                            caption: "Volume"
                            icon: panel.session.volumeMuted ? "󰖁" : ""
                            value: panel.session.volume
                            available: panel.session.volumeAvailable
                            clickableIcon: true
                            onLevelMoved: value => panel.session.setVolume(value)
                            onIconClicked: panel.session.toggleMute()
                        }
                        ActionButton {
                            session: panel.session
                            text: panel.session.section === "audio" ? "⌄" : "›"
                            implicitWidth: 32
                            selected: panel.session.section === "audio"
                            Accessible.name: "Sound output"
                            onClicked: panel.select("audio")
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: panel.session.section === "audio"
                        spacing: 5
                        Text {
                            Layout.fillWidth: true
                            text: "Sound output"
                            color: panel.session.muted
                            font.family: panel.session.uiFont
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }
                        Controls.ComboBox {
                            id: outputPicker
                            Layout.fillWidth: true
                            visible: count > 0
                            model: panel.session.audioOutputs
                            currentIndex: panel.session.audioOutputs.indexOf(panel.session.output)
                            displayText: panel.session.output?.nickname || panel.session.output?.description || "Choose an output"
                            Accessible.name: "Sound output"
                            font.family: panel.session.uiFont
                            palette.base: panel.session.surface
                            palette.button: panel.session.surface
                            palette.buttonText: panel.session.fg
                            palette.text: panel.session.fg
                            palette.highlight: panel.session.accent
                            palette.highlightedText: panel.session.bg
                            background: Rectangle {
                                implicitHeight: 36
                                radius: 7
                                color: panel.session.surface
                                border.color: outputPicker.activeFocus || outputPicker.hovered
                                    ? panel.session.accent
                                    : Qt.rgba(panel.session.fg.r, panel.session.fg.g, panel.session.fg.b, 0.14)
                            }
                            indicator: Text {
                                x: outputPicker.width - width - 10
                                y: (outputPicker.height - height) / 2
                                text: "⌄"
                                color: panel.session.fg
                                font.family: panel.session.uiFont
                                font.pixelSize: 16
                            }
                            delegate: Controls.ItemDelegate {
                                required property var modelData
                                required property int index
                                width: outputPicker.width
                                highlighted: outputPicker.highlightedIndex === index
                                text: modelData.nickname || modelData.description || modelData.name
                                contentItem: Text {
                                    text: parent.text
                                    color: parent.highlighted ? panel.session.bg : panel.session.fg
                                    font.family: panel.session.uiFont
                                    elide: Text.ElideRight
                                    verticalAlignment: Text.AlignVCenter
                                }
                                background: Rectangle {
                                    radius: 5
                                    color: parent.highlighted ? panel.session.accent : "transparent"
                                }
                            }
                            popup: Controls.Popup {
                                y: outputPicker.height + 3
                                width: outputPicker.width
                                padding: 4
                                implicitHeight: Math.min(170, outputList.contentHeight + 8)
                                background: Rectangle {
                                    radius: 7
                                    color: panel.session.surface
                                    border.color: panel.session.accent
                                }
                                contentItem: ListView {
                                    id: outputList
                                    clip: true
                                    model: outputPicker.delegateModel
                                    currentIndex: outputPicker.highlightedIndex
                                    Controls.ScrollBar.vertical: Controls.ScrollBar {}
                                }
                            }
                            onActivated: index => panel.session.selectOutput(panel.session.audioOutputs[index])
                        }
                        Text {
                            visible: !outputPicker.count
                            text: "No audio outputs available"
                            color: panel.session.muted
                            font.family: panel.session.uiFont
                            font.pixelSize: 13
                        }
                    }

                    LevelSlider {
                        Layout.fillWidth: true
                        session: panel.session
                        caption: "Brightness"
                        icon: ""
                        value: Math.max(0, panel.brightness / 100)
                        available: panel.brightness >= 0
                        accent: panel.session.yellow
                        onLevelMoved: value => {
                            panel.brightness = Math.max(1, Math.round(value * 100))
                            brightnessWrite.restart()
                        }
                    }
                }
            }

            ActionButton {
                Layout.fillWidth: true
                session: panel.session
                text: "AsterDesk Settings"
                onClicked: panel.launch("connections")
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                ActionButton { session: panel.session; text: "Lock"; Layout.fillWidth: true; onClicked: panel.launch("lock") }
                ActionButton { session: panel.session; text: "Power"; selected: panel.session.section === "power"; Layout.fillWidth: true; onClicked: panel.select("power") }
            }
            ColumnLayout {
                visible: panel.session.section === "power"
                Layout.fillWidth: true
                spacing: 7
                RowLayout {
                    visible: !panel.confirm.length
                    Layout.fillWidth: true
                    ActionButton { session: panel.session; text: "Suspend"; Layout.fillWidth: true; onClicked: panel.launch("suspend") }
                    ActionButton { session: panel.session; text: "Hibernate"; Layout.fillWidth: true; onClicked: panel.launch("hibernate") }
                }
                RowLayout {
                    visible: !panel.confirm.length
                    Layout.fillWidth: true
                    ActionButton { session: panel.session; text: "Restart"; Layout.fillWidth: true; onClicked: panel.confirm = "reboot" }
                    ActionButton { session: panel.session; text: "Power off"; Layout.fillWidth: true; onClicked: panel.confirm = "poweroff" }
                }
                RowLayout {
                    visible: panel.confirm.length > 0
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: panel.confirm === "reboot" ? "Restart the system?" : "Power off the system?"
                        color: panel.session.fg
                        font.family: panel.session.uiFont
                        font.pixelSize: 14
                    }
                    ActionButton { session: panel.session; text: "Cancel"; onClicked: panel.confirm = "" }
                    ActionButton {
                        session: panel.session; text: panel.confirm === "reboot" ? "Restart" : "Power off"; danger: true
                        onClicked: panel.launch(panel.confirm)
                    }
                }
            }
        }
    }
}
