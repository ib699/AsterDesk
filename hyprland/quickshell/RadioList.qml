import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls

ColumnLayout {
    id: listing
    required property var session
    required property var controller
    required property string kind
    required property int maxHeight

    readonly property bool wifi: kind === "wifi"
    readonly property var snapshot: wifi ? controller.wifi : controller.bluetooth
    readonly property var devices: snapshot.devices.filter(item => !item.wired)
    property string disconnectId: ""
    spacing: 8

    RowLayout {
        Layout.fillWidth: true
        Text {
            text: listing.wifi ? "Wi-Fi networks" : "Bluetooth devices"
            Layout.fillWidth: true
            color: listing.session.fg
            font.family: listing.session.uiFont
            font.pixelSize: 15
            font.weight: Font.DemiBold
        }
        ActionButton {
            session: listing.session
            text: "Refresh"
            enabled: !listing.controller.busy && listing.snapshot.state === "On"
            onClicked: listing.controller.run(listing.kind, "scan", "")
        }
    }

    Text {
        visible: listing.devices.length === 0
        text: listing.snapshot.state === "Off" ? (listing.wifi ? "Wi-Fi is off." : "Bluetooth is off.")
            : listing.snapshot.state === "Unavailable" ? "Waiting for the adapter…" : "No devices found."
        color: listing.session.muted
        font.family: listing.session.uiFont
        font.pixelSize: 13
    }

    ListView {
        id: list
        visible: count > 0
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, listing.maxHeight)
        Layout.minimumHeight: Math.min(contentHeight, 48)
        clip: true
        spacing: 5
        model: listing.devices
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: Controls.ScrollBar {}

        delegate: Rectangle {
            id: device
            required property var modelData
            readonly property string identifier: modelData.id || ""
            readonly property bool connected: modelData.connected
            readonly property bool disclosed: connected && identifier.length > 0 && listing.disconnectId === identifier
            readonly property color ink: connected ? listing.session.green : listing.session.accent
            width: list.width - (list.contentHeight > list.height ? 9 : 0)
            height: disclosed ? 82 : 50
            radius: 8
            color: connected ? Qt.tint(listing.session.bg, Qt.rgba(ink.r, ink.g, ink.b, 0.14))
                : activate.hovered ? listing.session.surface : Qt.rgba(listing.session.fg.r, listing.session.fg.g, listing.session.fg.b, 0.045)
            border.color: connected || activate.activeFocus ? Qt.rgba(ink.r, ink.g, ink.b, 0.62)
                : Qt.rgba(listing.session.fg.r, listing.session.fg.g, listing.session.fg.b, 0.12)

            function toggleActions() {
                if (connected && identifier.length > 0)
                    listing.disconnectId = disclosed ? "" : identifier
            }

            TapHandler {
                acceptedButtons: Qt.RightButton
                onTapped: device.toggleActions()
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 5
                spacing: 2

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 5
                    Controls.AbstractButton {
                        id: activate
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        leftPadding: 5
                        rightPadding: 5
                        hoverEnabled: true
                        enabled: device.identifier.length > 0 && (!listing.controller.busy || device.connected)
                        Accessible.name: device.modelData.name + (device.connected ? ", connected. Show actions" : ", connect")
                        onClicked: {
                            if (device.connected)
                                device.toggleActions()
                            else
                                listing.controller.run(listing.kind, "connect", device.identifier)
                        }
                        background: Item {}
                        contentItem: RowLayout {
                            spacing: 8
                            Rectangle {
                                Layout.preferredWidth: 30
                                Layout.preferredHeight: 30
                                Layout.alignment: Qt.AlignVCenter
                                radius: 6
                                color: Qt.rgba(device.ink.r, device.ink.g, device.ink.b, 0.13)
                                Text {
                                    anchors.fill: parent
                                    text: device.connected ? "" : listing.wifi ? "" : ""
                                    font.family: listing.session.nerdFont
                                    font.pixelSize: 15
                                    color: device.ink
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 1
                                Text {
                                    Layout.fillWidth: true
                                    text: device.modelData.name
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                    color: listing.session.fg
                                    font.family: listing.session.uiFont
                                    font.pixelSize: 14
                                    font.weight: Font.DemiBold
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: device.connected ? "Connected" : device.modelData.paired ? "Paired"
                                        : listing.wifi ? (device.modelData.secured ? "Secured" : "Open") : "Nearby"
                                    color: device.connected ? device.ink : listing.session.muted
                                    font.family: listing.session.uiFont
                                    font.pixelSize: 12
                                }
                            }
                            Text {
                                text: listing.wifi && !device.connected && device.modelData.signal > 0
                                    ? device.modelData.signal + "%" : ""
                                Layout.alignment: Qt.AlignVCenter
                                color: listing.session.muted
                                font.family: listing.session.uiFont
                                font.pixelSize: 12
                            }
                        }
                    }
                    ActionButton {
                        visible: device.connected
                        session: listing.session
                        text: "···"
                        implicitWidth: 31
                        implicitHeight: 29
                        selected: device.disclosed
                        Accessible.name: "Connection actions"
                        onClicked: device.toggleActions()
                    }
                }
                ActionButton {
                    visible: device.disclosed
                    session: listing.session
                    text: "Disconnect"
                    danger: true
                    implicitHeight: 27
                    enabled: !listing.controller.busy
                    Layout.alignment: Qt.AlignRight
                    onClicked: {
                        listing.disconnectId = ""
                        listing.controller.run(listing.kind, "disconnect", device.identifier)
                    }
                }
            }
        }
    }
}
