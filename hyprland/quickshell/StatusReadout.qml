import QtQuick
import QtQuick.Layouts

Rectangle {
    id: meter
    required property var session
    readonly property real fraction: Math.min(100, Math.max(0, session.charge)) / 100
    readonly property color ink: session.charging ? session.green
        : session.charge <= 10 ? session.red : session.charge <= 20 ? session.yellow : session.accent

    implicitWidth: 132
    implicitHeight: 57
    radius: 12
    color: Qt.tint(session.bg, Qt.rgba(session.fg.r, session.fg.g, session.fg.b, 0.055))
    border.color: Qt.rgba(session.fg.r, session.fg.g, session.fg.b, 0.12)
    Accessible.role: Accessible.StaticText
    Accessible.name: (session.charging ? "Charging, " : "Battery, ") + session.charge + "%"

    ColumnLayout {
        anchors { fill: parent; margins: 12 }
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 5
            Text {
                Layout.fillWidth: true
                text: meter.session.charging ? "Charging" : "Battery"
                color: meter.session.muted
                font.family: meter.session.uiFont
                font.pixelSize: 12
                elide: Text.ElideRight
            }
            Text {
                text: meter.session.charge + "%"
                color: meter.session.fg
                font.family: meter.session.uiFont
                font.pixelSize: 14
                font.weight: Font.DemiBold
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 5
            radius: height / 2
            color: Qt.tint(meter.session.bg, Qt.rgba(meter.session.fg.r, meter.session.fg.g, meter.session.fg.b, 0.15))
            Rectangle {
                width: parent.width * meter.fraction
                height: parent.height
                radius: height / 2
                color: meter.ink
                Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
            }
        }
    }
}
