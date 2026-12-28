import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "."

ShellRoot {
    id: desktop
    readonly property string project: Quickshell.shellDir.replace(/\/settings\/qml\/?$/, "")
    readonly property string helper: desktop.project + "/settings/helpers/settings.sh"
    readonly property bool windowVisible: window.visible && window.visibility !== Window.Minimized
    readonly property bool wayland: !!Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")
    readonly property string state: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/AsterDesk"
    property string page: Quickshell.env("ASTERDESK_SETTINGS_PAGE") || "connections"
    property var loadedPages: ({ [pageIndex]: true })
    Component.onCompleted: loadedPages = { [pageIndex]: true }
    property string palette: "tundra"
    property string notice: ""
    property bool noticeError: false
    property alias modal: dialog
    readonly property var navigation: [
        { id: "connections", label: "Connections", icon: "󰖩" },
        { id: "appearance", label: "Appearance", icon: "󰏘" },
        { id: "displays", label: "Displays", icon: "󰍹" },
        { id: "usb", label: "USB drives", icon: "󰕓" },
        { id: "power", label: "Power", icon: "󰁹" },
        { id: "pointer", label: "Mouse & touchpad", icon: "󰍽" },
        { id: "keyboard", label: "Keyboard shortcuts", icon: "󰌌" }
    ]
    readonly property int pageIndex: Math.max(0, navigation.findIndex(item => item.id === page))

    function open(name) {
        if (dialog.opened) return
        if (!navigation.some(item => item.id === name)) name = "connections"
        if (name !== page) {
            page = name
            transition.restart()
        }
        if (!window.visible || window.visibility === Window.Minimized) window.showNormal()
        window.raise()
        window.requestActivate()
    }
    function report(message, error) {
        notice = message || (error ? "The change could not be completed." : "")
        noticeError = !!error
        if (notice) noticeTimer.restart()
    }
    function json(output, empty) {
        const data = output.trim()
        if (!data) return empty
        try { return JSON.parse(data) } catch (_) { return empty }
    }
    function rows(output) {
        const trimmed = output.trim()
        if (!trimmed) return []
        return trimmed.split("\n").map(line => desktop.json(line, null)).filter(row => row)
    }
    function label(value) {
        return value.replace(/[-_]/g, " ").replace(/\b\w/g, c => c.toUpperCase())
    }
    function fileUrl(path) { return path ? "file://" + path.split("/").map(encodeURIComponent).join("/") : "" }

    onPageIndexChanged: loadedPages = Object.assign({}, loadedPages, { [pageIndex]: true })
    Timer { id: noticeTimer; interval: 5500; onTriggered: desktop.notice = "" }
    IpcHandler {
        target: "settings"
        function open(page: string): void { desktop.open(page) }
    }
    FileView {
        path: desktop.state + "/theme"
        preload: true; watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const name = text().split("\n")[0]
            if (/^[a-z0-9_-]+$/.test(name)) desktop.palette = name
        }
    }
    FileView {
        path: desktop.project + "/themes/bar/" + desktop.palette
        preload: true; watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const value = text().match(/^accent=(#[a-f0-9]{6})$/mi) || text().match(/^blue=(#[a-f0-9]{6})$/mi)
            if (value) Theme.accent = Qt.lighter(value[1], 1.08)
        }
    }
    Window {
        id: window
        title: "AsterDesk Settings"
        visible: true
        width: 1130; height: 760
        minimumWidth: 760; minimumHeight: 535
        color: Theme.backdrop
        flags: (desktop.wayland ? Qt.Window : Qt.Dialog) | Qt.FramelessWindowHint
        onClosing: {
            if (dialog.opened) dialog.finish(false)
            Qt.quit()
        }
        Item {
            id: body
            anchors.fill: parent
            enabled: !dialog.opened
            Rectangle { anchors.fill: parent; color: Theme.backdrop }
            Rectangle {
                id: titlebar
                anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                height: 49
                color: Theme.rail
                DragHandler {
                    target: null
                    onActiveChanged: if (active) window.startSystemMove()
                }
                TapHandler {
                    onDoubleTapped: if (window.visibility === Window.Maximized) window.showNormal(); else window.showMaximized()
                }
                SettingText {
                    anchors.verticalCenter: parent.verticalCenter; x: 19
                    text: "AsterDesk Settings"
                    font.pixelSize: 13; font.weight: Font.DemiBold
                }
                RowLayout {
                    anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                    spacing: 3
                    SettingButton { text: "−"; quiet: true; implicitWidth: 37; implicitHeight: 32; font.pixelSize: 17; Accessible.name: "Minimize"; onClicked: if (desktop.wayland) window.hide(); else window.showMinimized() }
                    SettingButton {
                        text: window.visibility === Window.Maximized ? "❐" : "□"
                        quiet: true; implicitWidth: 37; implicitHeight: 32; font.pixelSize: 17; Accessible.name: "Maximize or restore"
                        onClicked: if (window.visibility === Window.Maximized) window.showNormal(); else window.showMaximized()
                    }
                    SettingButton { text: "×"; quiet: true; danger: true; implicitWidth: 37; implicitHeight: 32; font.pixelSize: 17; Accessible.name: "Close"; onClicked: window.close() }
                }
            }
            Rectangle {
                id: rail
                anchors.top: titlebar.bottom; anchors.bottom: parent.bottom; anchors.left: parent.left
                width: window.width < 930 ? 192 : 222
                color: Theme.rail
                Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Theme.border; opacity: .7 }
                Item {
                    width: parent.width - 22; height: 52 * desktop.navigation.length
                    x: 11; y: 13
                    Rectangle {
                        width: parent.width; height: 44; y: 4 + desktop.pageIndex * 52
                        radius: 11; color: Theme.raised
                        Behavior on y { NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic } }
                        Rectangle { x: 2; anchors.verticalCenter: parent.verticalCenter; width: 3; height: 20; radius: 2; color: Theme.accent }
                    }
                    Column {
                        anchors.fill: parent
                        Repeater {
                            model: desktop.navigation
                            delegate: Item {
                                id: entry
                                required property var modelData
                                width: parent.width; height: 52
                                Rectangle {
                                    x: 4; y: 4; width: parent.width - 8; height: 44; radius: 10
                                    color: Theme.raised
                                    opacity: (hover.hovered || entry.activeFocus) && desktop.page !== entry.modelData.id ? .60 : 0
                                    border.color: entry.activeFocus ? Theme.accent : "transparent"
                                    border.width: 1
                                    Behavior on opacity { NumberAnimation { duration: 110 } }
                                }
                                RowLayout {
                                    x: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 11
                                    SettingText { text: entry.modelData.icon; font.family: Theme.iconFont; font.pixelSize: 19; color: desktop.page === entry.modelData.id ? Theme.accent : Theme.muted }
                                    SettingText {
                                        text: entry.modelData.label; wrapMode: Text.NoWrap; font.pixelSize: 13
                                        color: desktop.page === entry.modelData.id ? Theme.text : Theme.muted
                                        font.weight: desktop.page === entry.modelData.id ? Font.DemiBold : Font.Normal
                                    }
                                }
                                HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                                activeFocusOnTab: true
                                Keys.onReturnPressed: desktop.open(entry.modelData.id)
                                Keys.onSpacePressed: desktop.open(entry.modelData.id)
                                TapHandler { onTapped: desktop.open(entry.modelData.id) }
                                Accessible.role: Accessible.PageTab
                                Accessible.name: entry.modelData.label
                                Accessible.onPressAction: desktop.open(entry.modelData.id)
                            }
                        }
                    }
                }
                SettingText {
                    x: 23; anchors.bottom: parent.bottom; anchors.bottomMargin: 21
                    text: desktop.wayland ? "Hyprland session" : "DWM session"
                    color: Theme.faint; font.pixelSize: 12
                }
            }
            StackLayout {
                id: content
                anchors.top: titlebar.bottom; anchors.bottom: parent.bottom
                anchors.left: rail.right; anchors.right: parent.right
                currentIndex: desktop.pageIndex
                transform: Translate { id: offset }

                Repeater {
                    model: [connections, appearance, displays, usb, power, pointer, keyboard]
                    delegate: Loader {
                        required property var modelData
                        required property int index
                        active: index === desktop.pageIndex || !!desktop.loadedPages[index]
                        sourceComponent: modelData
                    }
                }
            }
            ParallelAnimation {
                id: transition
                NumberAnimation { target: content; property: "opacity"; from: .55; to: 1; duration: Theme.motion }
                NumberAnimation { target: offset; property: "x"; from: 12; to: 0; duration: Theme.motion; easing.type: Easing.OutCubic }
            }
            Component { id: connections; ConnectionsPage { app: desktop } }
            Component { id: appearance; AppearancePage { app: desktop } }
            Component { id: displays; DisplaysPage { app: desktop } }
            Component { id: usb; HardwarePage { app: desktop; section: "usb" } }
            Component { id: power; HardwarePage { app: desktop; section: "power" } }
            Component { id: pointer; HardwarePage { app: desktop; section: "pointer" } }
            Component { id: keyboard; ShortcutsPage { app: desktop } }

            Repeater {
                model: [
                    { edge: Qt.LeftEdge, cursor: Qt.SizeHorCursor, x: 0, y: 7, w: 6, h: body.height - 14 },
                    { edge: Qt.RightEdge, cursor: Qt.SizeHorCursor, x: body.width - 6, y: 7, w: 6, h: body.height - 14 },
                    { edge: Qt.TopEdge, cursor: Qt.SizeVerCursor, x: 7, y: 0, w: body.width - 14, h: 5 },
                    { edge: Qt.BottomEdge, cursor: Qt.SizeVerCursor, x: 7, y: body.height - 6, w: body.width - 14, h: 6 },
                    { edge: Qt.TopEdge | Qt.LeftEdge, cursor: Qt.SizeFDiagCursor, x: 0, y: 0, w: 7, h: 7 },
                    { edge: Qt.TopEdge | Qt.RightEdge, cursor: Qt.SizeBDiagCursor, x: body.width - 7, y: 0, w: 7, h: 7 },
                    { edge: Qt.BottomEdge | Qt.LeftEdge, cursor: Qt.SizeBDiagCursor, x: 0, y: body.height - 7, w: 7, h: 7 },
                    { edge: Qt.BottomEdge | Qt.RightEdge, cursor: Qt.SizeFDiagCursor, x: body.width - 7, y: body.height - 7, w: 7, h: 7 }
                ]
                delegate: MouseArea {
                    required property var modelData
                    x: modelData.x; y: modelData.y; width: modelData.w; height: modelData.h
                    cursorShape: modelData.cursor
                    enabled: window.visibility !== Window.Maximized
                    onPressed: window.startSystemResize(modelData.edge)
                }
            }
        }
        MultiEffect {
            anchors.fill: body
            source: body
            visible: dialog.opened
            blurEnabled: true
            blurMax: 18
            blur: .5
            autoPaddingEnabled: false
        }
        Rectangle {
            visible: desktop.notice.length > 0
            anchors.bottom: parent.bottom; anchors.bottomMargin: 16
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width - 35, message.implicitWidth + 32)
            height: message.implicitHeight + 20
            radius: 11; color: Theme.raised; border.color: desktop.noticeError ? Theme.danger : Theme.border; border.width: 1
            SettingText {
                id: message
                width: parent.width - 22; anchors.centerIn: parent
                text: desktop.notice; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 13
            }
        }
        Modal { id: dialog; anchors.fill: parent }
    }
}
