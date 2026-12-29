import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: panel
    required property var session
    required property var systemControls

    readonly property var radios: session.radios
    readonly property bool airplaneOn: !!systemControls.radios.enabled
    readonly property var nightLight: systemControls.lighting
    readonly property color cardFill: Qt.tint(session.bg, Qt.rgba(session.fg.r, session.fg.g, session.fg.b, 0.055))
    readonly property color cardEdge: Qt.rgba(session.fg.r, session.fg.g, session.fg.b, 0.12)
    property int brightness: -1
    property string confirm: ""
    readonly property int listHeight: Math.max(50, Math.min(245, screen.height - 410))

    anchors { top: true; right: true }
    margins { top: session.popupTop; right: 8 }
    implicitWidth: Math.min(468, screen.width - 18)
    implicitHeight: Math.min(content.implicitHeight + 32, screen.height - margins.top - 10)
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    WlrLayershell.namespace: "asterdesk-quick"
    color: "transparent"

    Component.onCompleted: {
        systemControls.refreshAirplane()
        systemControls.refreshNightLight()
    }

    Connections {
        target: panel.systemControls
        function onRadiosChanged() { panel.radios.refresh() }
    }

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
        command: [panel.session.project + "/scripts/hardware/brightness.sh", "status"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() && !brightnessWrite.running && !brightnessApply.running)
                    panel.brightness = Number(text.trim())
            }
        }
    }
    Timer { interval: 5000; repeat: true; running: true; onTriggered: if (!brightnessRead.running) brightnessRead.running = true }
    Timer {
        id: brightnessWrite
        interval: 65
        onTriggered: {
            if (brightnessApply.running) { restart(); return }
            brightnessApply.command = [panel.session.project + "/scripts/hardware/brightness.sh", "set", String(panel.brightness)]
            brightnessApply.running = true
        }
    }
    Process {
        id: brightnessApply
        onExited: code => { if (code && !brightnessRead.running) brightnessRead.running = true }
    }

    Rectangle {
        anchors.fill: parent
        radius: 17
        color: panel.session.bg
        border.color: Qt.rgba(panel.session.fg.r, panel.session.fg.g, panel.session.fg.b, 0.17)
    }

    Controls.ScrollView {
        id: scroll
        anchors.fill: parent
        anchors.margins: 16
        contentWidth: availableWidth
        clip: true
        Controls.ScrollBar.horizontal.policy: Controls.ScrollBar.AlwaysOff

        ColumnLayout {
            id: content
            width: scroll.availableWidth
            spacing: 12
            focus: true
            Keys.onEscapePressed: panel.close()

            RowLayout {
                Layout.fillWidth: true
                spacing: 9

                StatusReadout {
                    visible: panel.session.hasBattery
                    session: panel.session
                    Layout.preferredWidth: Math.min(148, content.width * 0.36)
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 57
                    radius: 12
                    color: panel.cardFill
                    border.color: panel.cardEdge

                    RowLayout {
                        anchors { fill: parent; margins: 5 }
                        spacing: 3
                        QuickControl {
                            session: panel.session
                            Layout.fillWidth: true
                            symbol: "󰒓"
                            text: "Settings"
                            onClicked: panel.launch("settings")
                        }
                        QuickControl {
                            session: panel.session
                            Layout.fillWidth: true
                            symbol: "󰌾"
                            text: "Lock"
                            Accessible.name: "Lock screen"
                            onClicked: panel.launch("lock")
                        }
                        QuickControl {
                            session: panel.session
                            Layout.fillWidth: true
                            symbol: "󰐥"
                            text: "Power"
                            selected: panel.session.section === "power"
                            Accessible.name: "Power options"
                            onClicked: panel.select("power")
                        }
                    }
                }
            }

            Rectangle {
                visible: panel.session.section === "power"
                Layout.fillWidth: true
                implicitHeight: powerActions.implicitHeight + 16
                radius: 12
                color: panel.cardFill
                border.color: panel.cardEdge

                ColumnLayout {
                    id: powerActions
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                    spacing: 7

                    GridLayout {
                        visible: !panel.confirm.length
                        columns: 2
                        columnSpacing: 6
                        rowSpacing: 6
                        uniformCellWidths: true
                        Layout.fillWidth: true
                        Repeater {
                            model: [
                                {label: "Suspend", action: "suspend"},
                                {label: "Hibernate", action: "hibernate"},
                                {label: "Restart", action: "reboot"},
                                {label: "Power off", action: "poweroff"}
                            ]
                            delegate: ActionButton {
                                required property var modelData
                                session: panel.session
                                Layout.fillWidth: true
                                text: modelData.label
                                onClicked: {
                                    if (["reboot", "poweroff"].includes(modelData.action)) panel.confirm = modelData.action
                                    else panel.launch(modelData.action)
                                }
                            }
                        }
                    }
                    RowLayout {
                        visible: !!panel.confirm.length
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: panel.confirm === "reboot" ? "Restart the system?" : "Power off the system?"
                            color: panel.session.fg
                            font.family: panel.session.uiFont
                            font.pixelSize: 14
                            wrapMode: Text.Wrap
                        }
                        ActionButton { session: panel.session; text: "Cancel"; onClicked: panel.confirm = "" }
                        ActionButton {
                            session: panel.session
                            text: panel.confirm === "reboot" ? "Restart" : "Power off"
                            danger: true
                            onClicked: panel.launch(panel.confirm)
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: levels.implicitHeight + 20
                radius: 12
                color: panel.cardFill
                border.color: panel.cardEdge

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
                        QuickControl {
                            session: panel.session
                            symbol: panel.session.section === "audio" ? "󰅀" : "󰅂"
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

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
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
                        Item { Layout.preferredWidth: 31 }
                    }
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: content.width >= 360 ? 2 : 1
                columnSpacing: 9
                rowSpacing: 9
                uniformCellWidths: true
                Repeater {
                    model: ["wifi", "bluetooth"]
                    delegate: QuickTile {
                        required property string modelData
                        readonly property string radioState: panel.radios[modelData].state
                        readonly property string deviceName: panel.radioLink(modelData)
                        session: panel.session
                        Layout.fillWidth: true
                        title: modelData === "wifi" ? "Wi-Fi" : "Bluetooth"
                        detail: panel.airplaneOn ? "Paused by airplane mode"
                            : deviceName || (powered ? "Disconnected" : radioState)
                        icon: modelData === "wifi" ? (powered ? "" : "󰤭") : (powered ? "" : "󰂲")
                        powered: !panel.airplaneOn && radioState === "On"
                        canToggle: !panel.airplaneOn && !panel.systemControls.airplaneBusy && !panel.radios.busy
                            && ["On", "Off"].includes(radioState)
                        hasDetails: !panel.airplaneOn
                        expanded: panel.session.section === modelData
                        onOpen: panel.select(modelData)
                        onToggle: panel.radios.run(modelData, "toggle-power", "")
                    }
                }

                QuickTile {
                    session: panel.session
                    Layout.fillWidth: true
                    title: "Night Light"
                    detail: !panel.nightLight.available ? "Unavailable"
                        : panel.nightLight.mode === "schedule" ? "Scheduled"
                        : powered ? "On" : "Off"
                    icon: "󰖔"
                    powered: !!panel.nightLight.active
                    canToggle: !!panel.nightLight.available && !panel.systemControls.nightBusy
                    hasDetails: true
                    onOpen: panel.launch("night-light")
                    onToggle: panel.systemControls.toggleNightLight()
                }
                QuickTile {
                    session: panel.session
                    Layout.fillWidth: true
                    title: "Airplane Mode"
                    detail: !panel.systemControls.radios.available ? "Unavailable" : powered ? "Radios paused" : "Off"
                    icon: "󰀝"
                    powered: panel.airplaneOn
                    canToggle: !!panel.systemControls.radios.available && !panel.systemControls.airplaneBusy
                    onToggle: {
                        if (["wifi", "bluetooth"].includes(panel.session.section)) panel.select(panel.session.section)
                        panel.systemControls.toggleAirplane()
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

            Text {
                Layout.fillWidth: true
                visible: text.length > 0
                text: panel.systemControls.error
                color: panel.session.red
                font.family: panel.session.uiFont
                font.pixelSize: 12
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
            }


        }
    }
}
