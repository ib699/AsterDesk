import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import "."

PageScroll {
    id: page
    required property var app
    readonly property var output: Pipewire.defaultAudioSink
    readonly property var input: Pipewire.defaultAudioSource

    PwObjectTracker { objects: [page.output, page.input].filter(Boolean) }

    Repeater {
        model: [true, false]
        delegate: SettingCard {
            id: card
            required property bool modelData
            readonly property bool output: modelData
            readonly property var device: output ? page.output : page.input
            readonly property var channel: device?.audio
            readonly property var devices: Pipewire.nodes.values.filter(node =>
                !node.isStream && node.isSink === output && !!node.audio)
            readonly property string title: output ? "Output" : "Input"
            Layout.fillWidth: true

            SettingRow {
                label: card.output ? "Sound output" : "Microphone"
                detail: !card.channel ? "No device available" : card.channel.muted ? "Muted" : ""
                SettingCombo {
                    implicitWidth: Math.max(170, Math.min(310, page.availableWidth * .52))
                    model: card.devices.map(node => node.description || node.nickname || node.name)
                    currentIndex: card.devices.indexOf(card.device)
                    displayText: currentIndex >= 0 ? currentText : "No active device"
                    enabled: count > 0
                    Accessible.name: card.title + " device"
                    onActivated: index => {
                        if (card.output) Pipewire.preferredDefaultAudioSink = card.devices[index]
                        else Pipewire.preferredDefaultAudioSource = card.devices[index]
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                visible: !!card.channel
                spacing: 12

                SettingLevel {
                    label: card.title + " volume"
                    value: Math.round((card.channel?.volume ?? 0) * 100)
                    stepButtons: true
                    tint: card.channel?.muted ? Theme.faint : Theme.accent
                    onMoved: value => { if (card.channel) card.channel.volume = value / 100 }
                }
                SettingButton {
                    Layout.alignment: Qt.AlignBottom
                    implicitHeight: 32
                    Layout.preferredWidth: 82
                    text: card.channel?.muted ? "Unmute" : "Mute"
                    Accessible.name: text + " " + card.title.toLowerCase()
                    onClicked: if (card.channel) card.channel.muted = !card.channel.muted
                }
            }
        }
    }
}
