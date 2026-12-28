import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: toast
    required property var session

    anchors.top: true
    margins.top: session.popupTop
    implicitWidth: Math.min(360, screen.width - 18)
    implicitHeight: card.implicitHeight
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "asterdesk-notification"
    color: "transparent"

    NotificationCard {
        id: card
        anchors.fill: parent
        session: toast.session
        notice: toast.session.notifications.banner
        compact: true
    }
}
