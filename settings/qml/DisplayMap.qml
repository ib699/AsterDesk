import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "."

Rectangle {
    id: map
    required property var monitors
    required property string selected
    required property string primary
    required property var isEnabled
    required property string emptyText
    signal displaySelected(string name)

    readonly property bool hasUnknownSizes: monitors.some(monitor => !map.hasSize(monitor))
    readonly property var reference: monitors.find(map.hasSize)
    readonly property real referenceDiagonal: reference ? Math.hypot(reference.widthMm, reference.heightMm) : 355
    readonly property var dimensions: monitors.map(map.size)
    readonly property real totalWidth: dimensions.reduce((width, size) => width + size.width, 0)
    readonly property real maxHeight: dimensions.reduce((height, size) => Math.max(height, size.height), 0)
    readonly property int spacing: 14
    readonly property real factor: totalWidth && maxHeight
        ? Math.max(0, Math.min((width - 36 - spacing * (monitors.length - 1)) / totalWidth, (height - 32) / maxHeight))
        : 0

    implicitHeight: 194
    radius: 12
    color: Theme.backdrop
    clip: true

    function hasSize(monitor) {
        return monitor.widthMm > 0 && monitor.heightMm > 0
    }
    function size(monitor) {
        if (hasSize(monitor))
            return monitor.rotated ? { width: monitor.heightMm, height: monitor.widthMm }
                : { width: monitor.widthMm, height: monitor.heightMm }
        const resolution = (monitor.modes[0] || monitor.mode || "").match(/^(\d+)x(\d+)/)
        const ratio = resolution ? Number(resolution[1]) / Number(resolution[2]) : 16 / 9
        const height = referenceDiagonal / Math.hypot(ratio, 1)
        return monitor.rotated ? { width: height, height: height * ratio }
            : { width: height * ratio, height }
    }
    function inches(monitor) {
        return hasSize(monitor) ? (Math.hypot(monitor.widthMm, monitor.heightMm) / 25.4).toFixed(1) + "″" : ""
    }

    SettingText {
        anchors.centerIn: parent
        width: parent.width - 32
        horizontalAlignment: Text.AlignHCenter
        visible: map.monitors.length === 0
        text: map.emptyText
        subdued: true
    }

    Row {
        anchors.centerIn: parent
        spacing: map.spacing
        Repeater {
            model: map.monitors
            delegate: AbstractButton {
                id: screen
                required property var modelData
                readonly property bool selected: map.selected === modelData.name
                readonly property bool enabledInLayout: map.isEnabled(modelData)
                readonly property string measurement: map.inches(modelData)
                readonly property var physicalSize: map.size(modelData)
                width: physicalSize.width * map.factor
                height: physicalSize.height * map.factor
                padding: 0
                hoverEnabled: true
                Accessible.name: [modelData.name, measurement, modelData.name === map.primary ? "Primary" : "",
                    enabledInLayout ? "" : "Off in this layout"].filter(Boolean).join(", ")
                onClicked: map.displaySelected(modelData.name)

                background: Rectangle {
                    radius: Math.min(12, width / 6, height / 6)
                    color: screen.selected || screen.hovered ? Theme.raised : Theme.rail
                    border.width: screen.selected || screen.visualFocus ? 2 : 1
                    border.color: screen.selected || screen.visualFocus ? Theme.accent : Theme.border
                    opacity: screen.enabledInLayout ? 1 : .65
                    Behavior on color { ColorAnimation { duration: 110 } }
                }
                contentItem: Item {
                    clip: true
                    Column {
                        width: Math.max(0, parent.width - 12)
                        anchors.centerIn: parent
                        spacing: 3
                        SettingText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            visible: screen.height > 73 && screen.width > 55
                            text: screen.modelData.builtin ? "󰌢" : "󰍹"
                            font.family: Theme.iconFont
                            font.pixelSize: 23
                            color: screen.selected ? Theme.accent : Theme.muted
                        }
                        SettingText {
                            width: parent.width
                            visible: screen.height > 20 && screen.width > 36
                            text: screen.modelData.name
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.NoWrap
                            elide: Text.ElideRight
                            font.weight: Font.DemiBold
                            font.pixelSize: screen.width < 88 ? 12 : 15
                        }
                        SettingText {
                            width: parent.width
                            visible: screen.height > 39 && screen.width > 50
                            text: [screen.measurement, !screen.enabledInLayout ? "Off"
                                : screen.modelData.name === map.primary ? "Primary" : ""].filter(Boolean).join("  ·  ")
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.NoWrap
                            elide: Text.ElideRight
                            subdued: true
                            font.pixelSize: screen.width < 108 ? 10 : 12
                        }
                    }
                }
            }
        }
    }
}
