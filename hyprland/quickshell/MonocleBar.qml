import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

PanelWindow {
    id: tabs
    required property var session
    readonly property var monitor: Hyprland.monitorFor(screen)
    readonly property var workspace: monitor?.activeWorkspace
    readonly property var clients: workspace?.lastIpcObject.tiledLayout === "monocle"
        ? Hyprland.toplevels.values.filter(client => client.workspace?.id === workspace.id && !client.lastIpcObject.floating)
        : []
    readonly property var addresses: {
        const known = (session.tabOrder[workspace?.id] || []).filter(address => clients.some(client => client.lastIpcObject.address === address))
        return known.concat(clients.map(client => client.lastIpcObject.address).filter(address => !known.includes(address)))
    }
    readonly property string selected: monitor?.focused ? Hyprland.activeToplevel?.lastIpcObject.address || ""
        : workspace?.lastIpcObject.lastwindow || ""

    visible: session.barVisible && addresses.length > 1 && !clients.some(client => (client.lastIpcObject.fullscreen & 2) !== 0)
    anchors { bottom: true; left: true; right: true }
    implicitHeight: 29
    exclusiveZone: 29
    WlrLayershell.namespace: "asterdesk-monocle"
    color: session.bg

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 7
        anchors.rightMargin: 7
        spacing: 3
        Repeater {
            model: tabs.addresses
            delegate: ActionButton {
                required property string modelData
                readonly property var client: tabs.clients.find(item => item.lastIpcObject.address === modelData)
                session: tabs.session
                text: client?.title || "Window"
                selected: tabs.selected === modelData
                implicitHeight: 25
                Layout.maximumWidth: 228
                onClicked: tabs.session.dispatch("focus({window=" + JSON.stringify("address:" + modelData) + "})")
            }
        }
        Item { Layout.fillWidth: true }
        BarButton {
            session: tabs.session; implicitHeight: 27; text: "●"; textSize: 12; ink: tabs.session.green; hint: "Move tab left"
            onClicked: tabs.session.switchTab(tabs.workspace, tabs.addresses, tabs.selected, -1)
        }
        BarButton {
            session: tabs.session; implicitHeight: 27; text: "●"; textSize: 12; ink: tabs.session.yellow; hint: "Move tab right"
            onClicked: tabs.session.switchTab(tabs.workspace, tabs.addresses, tabs.selected, 1)
        }
        BarButton {
            session: tabs.session; implicitHeight: 27; text: "●"; textSize: 12; ink: tabs.session.red; hint: "Close selected window"
            onClicked: if (tabs.addresses.includes(tabs.selected))
                tabs.session.dispatch("window.close({window=" + JSON.stringify("address:" + tabs.selected) + "})")
        }
    }
}
