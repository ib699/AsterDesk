import QtQuick
import QtQuick.Layouts
import "."

ColumnLayout {
    id: preview
    property string message: "Loading settings…"
    property bool gallery: false
    property real sweep: -0.3
    Layout.fillWidth: true
    spacing: 17
    opacity: 0
    Accessible.role: Accessible.StaticText
    Accessible.name: message

    NumberAnimation on opacity {
        from: 0
        to: 1
        duration: 180
        running: preview.visible
    }

    SequentialAnimation {
        running: preview.visible
        loops: Animation.Infinite
        NumberAnimation { target: preview; property: "sweep"; from: -0.3; to: 1.55; duration: 1700 }
        PauseAnimation { duration: 320 }
    }

    component Shimmer: Rectangle {
        id: shape
        property real delay: 0
        property int column: 0
        property int columnCount: 1
        property color backdrop: preview.gallery ? Theme.surface : Theme.backdrop
        readonly property real center: (preview.sweep - delay) * columnCount - column
        readonly property real spread: 0.28 * columnCount
        readonly property real leading: stop(-spread)
        readonly property real middle: stop(0)
        readonly property real trailing: stop(spread)
        readonly property color base: Theme.mix(backdrop, Theme.text, 0.08)
        readonly property color sheen: Theme.mix(backdrop, Theme.text, 0.16)
        radius: Math.min(implicitHeight / 2, 9)
        antialiasing: true

        function stop(offset) { return Math.max(0, Math.min(1, center + offset)) }
        function shade(position) {
            const light = Math.max(0, 1 - Math.abs(position - center) / spread)
            return Theme.mix(base, sheen, light * light)
        }

        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: shape.shade(0) }
            GradientStop { position: shape.leading; color: shape.shade(shape.leading) }
            GradientStop { position: shape.middle; color: shape.shade(shape.middle) }
            GradientStop { position: shape.trailing; color: shape.shade(shape.trailing) }
            GradientStop { position: 1; color: shape.shade(1) }
        }
    }

    ColumnLayout {
        visible: !preview.gallery
        Layout.fillWidth: true
        spacing: 21

        Shimmer { implicitWidth: 146; implicitHeight: 16 }
        Repeater {
            model: [0.61, 0.48, 0.54]
            delegate: ColumnLayout {
                id: lines
                required property int index
                required property real modelData
                Layout.fillWidth: true
                spacing: 9

                Shimmer {
                    Layout.preferredWidth: Math.min(420, lines.width * lines.modelData)
                    implicitHeight: 11
                    delay: (lines.index + 1) * 0.06
                }
                Shimmer {
                    Layout.preferredWidth: Math.min(320, lines.width * lines.modelData * 0.72)
                    implicitHeight: 9
                    delay: (lines.index + 1) * 0.06 + 0.04
                }
            }
        }
    }

    SettingCard {
        visible: preview.gallery
        SettingRow { label: "Desktop palette" }
        Shimmer {
            Layout.preferredWidth: Math.min(285, parent.width * 0.7)
            implicitHeight: 9
        }

        GridLayout {
            id: palettes
            Layout.fillWidth: true
            columns: width >= 490 ? 4 : 2
            columnSpacing: 7
            rowSpacing: 7
            uniformCellWidths: true

            Repeater {
                model: 8
                delegate: Shimmer {
                    required property int index
                    Layout.fillWidth: true
                    implicitHeight: 52
                    column: index % palettes.columns
                    columnCount: palettes.columns
                    delay: Math.floor(index / palettes.columns) * 0.06
                }
            }
        }
    }

    SettingCard {
        visible: preview.gallery
        SettingRow { label: "Wallpaper" }
        Shimmer { implicitWidth: 174; implicitHeight: 9; delay: 0.08 }

        RowLayout {
            Layout.fillWidth: true
            spacing: 7
            Repeater {
                model: [128, 104, 64]
                delegate: Shimmer {
                    required property int index
                    required property int modelData
                    implicitWidth: modelData
                    implicitHeight: 32
                    radius: 16
                    delay: 0.1 + index * 0.04
                }
            }
        }

        Shimmer { Layout.fillWidth: true; implicitHeight: 40; delay: 0.14 }

        GridLayout {
            id: images
            Layout.fillWidth: true
            columns: Math.max(2, Math.floor(width / 165))
            columnSpacing: 8
            rowSpacing: 8
            uniformCellWidths: true

            Repeater {
                model: images.columns * 2
                delegate: Shimmer {
                    required property int index
                    Layout.fillWidth: true
                    implicitHeight: 111
                    column: index % images.columns
                    columnCount: images.columns
                    delay: 0.14 + Math.floor(index / images.columns) * 0.06
                }
            }
        }
    }
}
