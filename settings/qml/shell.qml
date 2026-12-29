import QtQuick
import QtQuick.Controls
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
    readonly property string startPage: Quickshell.env("ASTERDESK_SETTINGS_PAGE") || "connections"
    property alias page: location.page
    property alias detail: location.detail
    property var loadedPages: ({ [pageIndex]: true })
    Component.onCompleted: loadedPages = { [pageIndex]: true }
    property string palette: "tundra"
    readonly property var defaultWindowControls: ({position: "right", minimize: true, maximize: true, close: true})
    property var windowControls: defaultWindowControls
    property string notice: ""
    property bool noticeError: false
    property alias modal: dialog
    readonly property var navigation: [
        { id: "connections", label: "Connections", category: "Connectivity", icon: "󰖩", keywords: "network internet", children: [
            { id: "network", label: "Wi-Fi & Ethernet", keywords: "wifi network ip dns gateway subnet" },
            { id: "bluetooth", label: "Bluetooth", keywords: "pair wireless headphones" }
        ]},
        { id: "appearance", label: "Appearance", category: "Desktop", icon: "󰏘", keywords: "theme style", children: [
            { id: "desktop", label: "Desktop palette & wallpaper", keywords: "color background picture" },
            { id: "gtk", label: "App themes", keywords: "gtk theme" },
            { id: "launcher", label: "Launcher", keywords: "rofi fuzzel theme" },
            { id: "window", label: "Window controls", keywords: "title bar minimize maximize close buttons" }
        ]},
        { id: "notifications", label: "Notifications", category: "Desktop", icon: "󰂚", keywords: "banners do not disturb alerts" },
        { id: "displays", label: "Displays", category: "Devices", icon: "󰍹", keywords: "monitor resolution scale mirror" },
        { id: "night-light", label: "Brightness & Night Light", category: "Devices", icon: "󰃠", keywords: "display backlight blue filter warmth" },
        { id: "sound", label: "Sound", category: "Devices", icon: "󰕾", keywords: "volume microphone speakers input output" },
        { id: "usb", label: "USB drives", category: "Devices", icon: "󰕓", keywords: "mount automount removable storage" },
        { id: "power", label: "Power", category: "Devices", icon: "󰁹", keywords: "battery performance idle timeout" },
        { id: "pointer", label: "Mouse & touchpad", category: "Input", icon: "󰍽", keywords: "cursor pointer speed scrolling tap" },
        { id: "keyboard", label: "Keyboard", category: "Input", icon: "󰌌", keywords: "input language layout", children: [
            { id: "shortcuts", label: "Keyboard shortcuts", keywords: "bindings keybindings" }
        ]},
        { id: "clock", label: "Date & Time", category: "System", icon: "󰥔", keywords: "clock timezone ntp automatic" },
        { id: "region", label: "Region & Language", category: "System", icon: "󰗊", keywords: "locale system language formats" }
    ]
    readonly property int pageIndex: Math.max(0, navigation.findIndex(item => item.id === page))
    readonly property var currentSection: navigation[pageIndex]
    readonly property string sectionTitle: (currentSection.children || []).find(child => child.id === detail)?.label
        || currentSection.label

    function navigate(name, child) {
        if (dialog.opened) return
        const section = navigation.find(item => item.id === name) || navigation[0]
        const subpage = (section.children || []).some(item => item.id === child) ? child : ""
        if (section.id === page && subpage === detail) return
        page = section.id
        detail = subpage
        transition.restart()
    }

    function open(name) {
        if (dialog.opened) return
        if (name === "shortcuts") navigate("keyboard", "shortcuts")
        else navigate(name, "")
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
    function reloadSettings() {
        if (dialog.opened) return false
        Qt.callLater(() => Quickshell.reload(false))
        return true
    }

    PersistentProperties {
        id: location
        property string page: desktop.startPage === "shortcuts" ? "keyboard" : desktop.startPage
        property string detail: desktop.startPage === "shortcuts" ? "shortcuts" : ""
    }

    onPageIndexChanged: loadedPages = Object.assign({}, loadedPages, { [pageIndex]: true })
    Shortcut {
        sequence: "Ctrl+K"
        enabled: windowVisible && !dialog.opened
        onActivated: rail.toggleSearch()
    }
    Shortcut {
        sequence: "F5"
        enabled: windowVisible && !dialog.opened
        onActivated: desktop.reloadSettings()
    }
    Timer { id: noticeTimer; interval: 5500; onTriggered: desktop.notice = "" }
    IpcHandler {
        target: "settings"
        function open(page: string): void { desktop.open(page) }
        function reload(): bool { return desktop.reloadSettings() }
    }
    Connections {
        target: Quickshell
        function onReloadFailed(errorString) { desktop.report(errorString || "Could not reload Settings.", true) }
    }
    FileView {
        path: desktop.state + "/theme"
        preload: true; watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const name = text().split("\n")[0]
            desktop.palette = /^[a-z0-9_-]+$/.test(name) ? name : "tundra"
        }
        onLoadFailed: desktop.palette = "tundra"
    }
    FileView {
        path: desktop.project + "/themes/bar/" + desktop.palette
        preload: true; watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: Theme.loadPalette(text())
        onLoadFailed: Theme.loadPalette("")
    }
    FileView {
        path: desktop.state + "/window-controls.tsv"
        preload: true; watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const match = text().trim().match(/^(left|right)\t([01])\t([01])\t([01])$/)
            desktop.windowControls = match
                ? {position: match[1], minimize: match[2] === "1", maximize: match[3] === "1", close: match[4] === "1"}
                : desktop.defaultWindowControls
        }
        onLoadFailed: desktop.windowControls = desktop.defaultWindowControls
    }
    Window {
        id: window
        title: "AsterDesk Settings"
        visible: true
        width: 1130; height: 760
        minimumWidth: 760; minimumHeight: 535
        color: Theme.backdrop
        palette.window: Theme.backdrop
        palette.base: Theme.rail
        palette.alternateBase: Theme.surface
        palette.button: Theme.surface
        palette.mid: Theme.border
        palette.windowText: Theme.text
        palette.text: Theme.text
        palette.buttonText: Theme.text
        palette.placeholderText: Theme.faint
        palette.accent: Theme.accent
        palette.highlight: Theme.accent
        palette.highlightedText: Theme.accentText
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
                Rectangle {
                    x: rail.width - 1
                    width: 1
                    height: parent.height
                    color: Theme.border
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Theme.border
                }

                SettingButton {
                    id: searchSettings
                    text: "󰍉"
                    quiet: true
                    padding: 0
                    leftPadding: 0
                    rightPadding: 0
                    x: rail.width - width - 8
                    width: 37
                    height: 33
                    anchors.verticalCenter: parent.verticalCenter
                    font.family: Theme.iconFont
                    font.pixelSize: 18
                    Accessible.name: rail.searching ? "Close settings search" : "Search settings"
                    onClicked: rail.toggleSearch()
                }
                SettingText {
                    anchors.verticalCenter: parent.verticalCenter
                    x: desktop.windowControls.position === "left" && windowButtons.width > 0 ? windowButtons.width + 10 : 9
                    width: searchSettings.x - x - 3
                    text: "Settings"
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                }

                Item {
                    x: rail.width
                    width: titlebar.width - x
                    height: titlebar.height
                    SettingButton {
                        id: backButton
                        visible: desktop.detail.length > 0
                        x: 9
                        width: 35
                        height: 33
                        anchors.verticalCenter: parent.verticalCenter
                        text: "‹"
                        quiet: true
                        padding: 0
                        leftPadding: 0
                        rightPadding: 0
                        font.pixelSize: 23
                        Accessible.name: "Back to " + desktop.currentSection.label
                        onClicked: desktop.navigate(desktop.page, "")
                    }
                    SettingText {
                        readonly property int inset: Math.max(backButton.visible ? 48 : 12,
                            desktop.windowControls.position === "right" ? windowButtons.width + 18 : 12)
                        anchors.centerIn: parent
                        width: Math.max(0, parent.width - 2 * inset)
                        text: desktop.sectionTitle
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                        wrapMode: Text.NoWrap
                        elide: Text.ElideRight
                    }
                }
                RowLayout {
                    id: windowButtons
                    anchors.verticalCenter: parent.verticalCenter
                    x: desktop.windowControls.position === "left" ? 8 : titlebar.width - width - 8
                    spacing: 3

                    Repeater {
                        model: desktop.windowControls.position === "left" ? ["close", "minimize", "maximize"]
                            : ["minimize", "maximize", "close"]
                        delegate: SettingButton {
                            required property string modelData
                            id: windowButton
                            readonly property color dotColor: modelData === "close" ? Theme.warning
                                : modelData === "minimize" ? Theme.green : Theme.yellow
                            visible: desktop.windowControls[modelData]
                            text: modelData === "maximize" && window.visibility === Window.Maximized
                                ? "Restore window" : desktop.label(modelData) + " window"
                            quiet: true
                            padding: 0
                            leftPadding: 0
                            rightPadding: 0
                            implicitWidth: 30
                            implicitHeight: 32
                            Accessible.name: text
                            ToolTip.text: text
                            ToolTip.delay: 650
                            ToolTip.visible: hovered && !down

                            contentItem: Text {
                                text: "●"
                                font.family: Theme.iconFont
                                font.pixelSize: 12
                                color: windowButton.hovered || windowButton.down ? Theme.text : windowButton.dotColor
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            onClicked: {
                                if (modelData === "close") window.close()
                                else if (modelData === "minimize") {
                                    if (desktop.wayland) window.hide(); else window.showMinimized()
                                } else if (window.visibility === Window.Maximized) window.showNormal()
                                else window.showMaximized()
                            }
                        }
                    }
                }
            }
            SettingsSidebar {
                id: rail
                app: desktop
                anchors { top: titlebar.bottom; bottom: parent.bottom; left: parent.left }
                width: window.width < 930 && desktop.windowControls.position === "right" ? 192 : 222
            }
            StackLayout {
                id: content
                anchors.top: titlebar.bottom; anchors.bottom: parent.bottom
                anchors.left: rail.right; anchors.right: parent.right
                currentIndex: desktop.pageIndex

                Repeater {
                    model: [connections, appearance, notifications, displays, lighting, sound,
                        usb, power, pointer, keyboard, clock, region]
                    delegate: Loader {
                        id: pageLoader
                        required property var modelData
                        required property int index
                        active: index === desktop.pageIndex || !!desktop.loadedPages[index]
                        asynchronous: true
                        sourceComponent: modelData

                        PageScroll {
                            anchors.fill: parent
                            visible: pageLoader.status === Loader.Loading || pageLoader.status === Loader.Error
                            LoadingPreview { visible: pageLoader.status === Loader.Loading }
                            SettingCard {
                                visible: pageLoader.status === Loader.Error
                                SettingText { text: "This settings page could not be loaded."; Layout.fillWidth: true }
                            }
                        }
                    }
                }
            }
            NumberAnimation {
                id: transition
                target: content
                property: "opacity"
                from: 0.91
                to: 1
                duration: 120
                easing.type: Easing.OutCubic
            }
            Component { id: connections; ConnectionsPage { app: desktop } }
            Component { id: appearance; AppearancePage { app: desktop } }
            Component { id: notifications; NotificationsPage { app: desktop } }
            Component { id: displays; DisplaysPage { app: desktop } }
            Component { id: lighting; LightingPage { app: desktop } }
            Component { id: sound; SoundPage { app: desktop } }
            Component { id: clock; ClockPage { app: desktop } }
            Component { id: region; RegionPage { app: desktop } }
            Component { id: usb; UsbPage { app: desktop } }
            Component { id: power; PowerPage { app: desktop } }
            Component { id: pointer; PointerPage { app: desktop } }
            Component {
                id: keyboard
                Item {
                    readonly property bool editing: desktop.page === "keyboard" && desktop.detail === "shortcuts"
                    property bool shortcutsOpened: false
                    onEditingChanged: if (editing) shortcutsOpened = true
                    KeyboardPage { app: desktop; anchors.fill: parent; visible: !parent.editing }
                    Loader {
                        anchors.fill: parent
                        visible: parent.editing
                        active: parent.editing || parent.shortcutsOpened
                        sourceComponent: ShortcutsPage { app: desktop }
                    }
                }
            }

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
