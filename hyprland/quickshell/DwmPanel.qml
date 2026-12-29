import QtQuick
import Quickshell

Scope {
    id: display
    required property var screen
    required property var session
    required property var systemControls
    readonly property var monitor: session.dwmState.monitors.find(item => item.x === screen.x && item.y === screen.y)
    readonly property string output: monitor ? "dwm-" + monitor.id : ""
    readonly property bool popupOpen: !!output && session.popupOutput === output
    readonly property var layoutIcons: ["󰕮", "󰹟", "󰕴", "󰹬", "󰕬", "󰕪", "󰕭", "󰕰",
        "󰕳", "󰕶", "󰹫", "󰕫", "󰹙", "󰹗"]
    readonly property var layoutNames: ["Tiling", "Monocle", "Spiral", "Dwindle", "Deck", "Bottom stack",
        "Horizontal stack", "Grid", "Row grid", "Horizontal grid", "Gapless grid", "Centered master",
        "Centered floating master", "Floating"]

    function send(action, value) {
        if (monitor) {
            session.popupOutput = ""
            Quickshell.execDetached(["asterdesk", "--bar-action", action, String(monitor.id), String(value)])
        }
    }

    component Overlay: Window {
        flags: Qt.FramelessWindowHint | Qt.X11BypassWindowManagerHint
        color: "transparent"
    }

    Overlay {
        title: "AsterDesk Bar"
        visible: !!display.monitor?.visible
        x: display.monitor?.barX ?? 0
        y: display.monitor?.barY ?? 0
        width: display.monitor?.barWidth ?? 1
        height: display.session.barHeight
        color: display.session.bg

        TopBar {
            width: parent.width
            session: display.session
            output: display.output
            layoutIcon: display.layoutIcons[display.monitor?.layout] || "󰕮"
            layoutName: display.layoutNames[display.monitor?.layout] || "Change layout"
            spaces: Array.from({length: display.session.dwmState.tags || 0}, (_, i) => {
                const tag = 1 << i
                return {active: !!(display.monitor?.active & tag), occupied: !!(display.monitor?.occupied & tag),
                    urgent: !!(display.monitor?.urgent & tag)}
            })
            onWorkspaceSelected: (number, button, modifiers) => {
                const right = button === Qt.RightButton
                const move = !!(modifiers & Qt.AltModifier)
                const action = move ? (right ? "toggle-tag" : "tag") : (right ? "toggle-view" : "view")
                display.send(action, number)
            }
            onLayoutSelected: display.send("layout", 0)
        }
    }

    LazyLoader {
        active: display.popupOpen && display.session.section !== "calendar"
        Overlay {
            title: "AsterDesk Quick Settings"
            x: display.screen.x + display.screen.width - width - 8
            y: display.popupY(height)
            width: content.implicitWidth
            height: content.implicitHeight
            visible: true
            QuickSettings {
                id: content
                anchors.fill: parent
                screen: display.screen
                session: display.session
                systemControls: display.systemControls
            }
        }
    }

    LazyLoader {
        active: display.popupOpen && display.session.section === "calendar"
        Overlay {
            title: "AsterDesk Calendar"
            x: display.screen.x + Math.round((display.screen.width - width) / 2)
            y: display.popupY(height)
            width: content.implicitWidth
            height: content.implicitHeight
            visible: true
            CalendarPopup {
                id: content
                anchors.fill: parent
                screen: display.screen
                session: display.session
            }
        }
    }

    LazyLoader {
        active: !!display.session.notifications.banner && display.session.notifications.output === display.output
        Overlay {
            title: "AsterDesk Notification"
            width: Math.min(360, display.screen.width - 18)
            height: card.implicitHeight
            x: display.screen.x + Math.round((display.screen.width - width) / 2)
            y: display.popupY(height)
            visible: true
            NotificationCard {
                id: card
                anchors.fill: parent
                session: display.session
                notice: display.session.notifications.banner
                compact: true
            }
        }
    }

    function popupY(height) {
        const barY = monitor?.barY ?? screen.y
        return monitor?.visible
            ? monitor.top ? barY + session.popupTop : barY - height - 8
            : screen.y + 8
    }
}
