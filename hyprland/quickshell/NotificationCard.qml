import QtQuick
import QtQuick.Layouts

Rectangle {
    id: card
    required property var session
    required property var notice
    property bool compact: false

    implicitHeight: contents.implicitHeight + 20
    radius: 11
    color: compact ? session.bg : Qt.tint(session.bg, Qt.rgba(session.fg.r, session.fg.g, session.fg.b, 0.06))
    border.color: Qt.rgba(session.fg.r, session.fg.g, session.fg.b, compact ? 0.24 : 0.12)

    ColumnLayout {
        id: contents
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
        spacing: 5

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    Layout.fillWidth: true
                    text: card.notice?.appName || "Notification"
                    color: card.session.accent
                    font.family: card.session.uiFont
                    font.pixelSize: 12
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    text: card.notice?.summary || ""
                    color: card.session.fg
                    font.family: card.session.uiFont
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                }
            }

            ActionButton {
                session: card.session
                text: "×"
                implicitWidth: 29
                implicitHeight: 27
                Accessible.name: "Dismiss notification"
                onClicked: card.notice?.dismiss()
            }
        }

        Text {
            Layout.fillWidth: true
            visible: text.length > 0
            text: card.notice?.body || ""
            color: card.session.muted
            font.family: card.session.uiFont
            font.pixelSize: 13
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            maximumLineCount: card.compact ? 2 : 4
            elide: Text.ElideRight
        }

        Flow {
            Layout.fillWidth: true
            visible: actions.count > 0
            spacing: 5

            Repeater {
                id: actions
                model: (card.notice?.actions || []).slice(0, 4)
                delegate: ActionButton {
                    required property var modelData
                    session: card.session
                    text: modelData.text || "Open"
                    textSize: 12
                    width: Math.min(implicitWidth, card.width - 20)
                    implicitHeight: 27
                    onClicked: modelData.invoke()
                }
            }
        }
    }
}
