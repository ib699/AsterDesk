import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Wayland

ShellRoot {
    id: desktop

    readonly property string project: Quickshell.env("ASTERDESK_DIR") || Quickshell.shellDir.replace(/\/hyprland\/quickshell\/?$/, "")
    readonly property bool dwm: Quickshell.env("ASTERDESK_DWM_SHELL") === "1"
    property var dwmState: ({monitors: [], language: "US"})
    readonly property string runtime: Quickshell.env("ASTERDESK_HYPR_RUNTIME")
    readonly property string action: project + (dwm ? "/dwm/scripts/shell-action.sh" : "/hyprland/action.sh")
    readonly property string nerdFont: "JetBrainsMono Nerd Font Mono"
    readonly property string uiFont: "Adwaita Sans"
    readonly property int barHeight: dwm ? dwmState.height || 34 : 34
    // Leave room for the bar's background extension and the gap above each card.
    readonly property int popupTop: barVisible ? barHeight + 10 : 8
    property int lockMinutes: 0
    property bool barVisible: true
    property string popupOutput: ""
    property string section: ""
    readonly property bool quickOpen: popupOutput.length > 0 && section !== "calendar"
    property string hyprLanguage: "US"
    readonly property string language: dwm ? dwmState.language : hyprLanguage
    property bool usbMounted: false
    property var palette: ({})
    property var tabOrder: ({})
    readonly property var radios: radioController
    readonly property var notifications: notificationCenter

    readonly property color bg: palette.black || "#25282d"
    readonly property color surface: palette.grey || "#353c4b"
    readonly property color fg: palette.white || "#e6edf3"
    readonly property color muted: palette.muted || Qt.tint(fg, Qt.rgba(bg.r, bg.g, bg.b, 0.30))
    readonly property color accent: palette.accent || palette.blue || "#91aec9"
    readonly property color green: palette.green || "#a8c5b3"
    readonly property color yellow: palette.yellow || "#ebcf9c"
    readonly property color red: palette.red || "#fca5a5"
    readonly property var clock: clockModel
    readonly property var battery: UPower.displayDevice
    readonly property bool hasUPowerBattery: !!battery?.ready &&
        (battery.isLaptopBattery || UPower.devices.values.some(item => item.isLaptopBattery))
    property int acpiCharge: -1
    property bool acpiCharging: false
    readonly property bool hasBattery: hasUPowerBattery || acpiCharge >= 0
    readonly property int charge: hasUPowerBattery ? Math.round(battery.percentage * 100) : Math.max(0, acpiCharge)
    readonly property bool charging: hasUPowerBattery ? battery.state === UPowerDeviceState.Charging : acpiCharging
    readonly property var output: Pipewire.defaultAudioSink
    readonly property var sink: output?.audio
    readonly property var audioOutputs: Pipewire.nodes.values.filter(node => node.isSink && !node.isStream)

    function selectOutput(node) {
        Pipewire.preferredDefaultAudioSink = node
    }
    property int pulseVolume: -1
    property bool pulseMuted: false
    readonly property bool volumeAvailable: !!sink || pulseVolume >= 0
    readonly property bool volumeMuted: sink ? sink.muted : pulseMuted
    readonly property real volume: sink ? sink.volume : Math.max(0, pulseVolume / 100)
    readonly property var network: Networking.devices.values.find(device => device.connected && device.type === DeviceType.Wifi)
        || Networking.devices.values.find(device => device.connected && device.type === DeviceType.Wired)
    readonly property string networkIcon: !network ? "󰤭" : network.type === DeviceType.Wifi ? "" : "󰈀"

    function command(name, args) {
        Quickshell.execDetached([action, name].concat(args || []))
    }

    function setVolume(value) {
        const adjusted = Math.max(0, Math.min(1, value))
        if (sink)
            sink.volume = adjusted
        else {
            pulseVolume = Math.round(adjusted * 100)
            pulseWrite.restart()
        }
    }

    function toggleMute() {
        if (sink)
            sink.muted = !sink.muted
        else if (volumeAvailable) {
            pulseMuted = !pulseMuted
            Quickshell.execDetached(["pactl", "set-sink-mute", "@DEFAULT_SINK@", pulseMuted ? "1" : "0"])
        }
    }

    function dispatch(expression) {
        Hyprland.dispatch("hl.dsp." + expression)
    }

    function workspace(id) {
        desktop.dispatch("focus({workspace=" + JSON.stringify(String(id)) + "})")
    }

    function cycleLayout(workspace) {
        if (!workspace)
            return
        const current = workspace.lastIpcObject.tiledLayout
        const next = current === "dwindle" ? "monocle" : current === "monocle" ? "master" : "dwindle"
        const selector = JSON.stringify(workspace.name)
        Quickshell.execDetached(["hyprctl", "eval",
            "hl.workspace_rule({workspace=" + selector + ",layout=" + JSON.stringify(next) +
            "}); hl.dispatch(hl.dsp.event('asterdesk-layout'))"])
    }

    function toggleQuick(section, output) {
        const name = output || desktop.preferredOutput
        if (!name || (popupOutput === name && desktop.section === section)) {
            popupOutput = ""
            return
        }
        desktop.section = section
        popupOutput = name
    }

    function workspacesChanged() {
        refreshWorkspaces.restart()
    }

    function switchTab(workspace, addresses, address, offset) {
        if (!workspace || addresses.length < 2)
            return
        const saved = addresses.slice(0)
        const from = saved.indexOf(address)
        if (from < 0)
            return
        const to = (from + offset + saved.length) % saved.length
        const peer = saved[to]
        const target = JSON.stringify("address:" + address)
        desktop.dispatch("focus({window=" + target + "})")
        desktop.dispatch("window.swap({target=" + JSON.stringify("address:" + peer) + "})")
        saved[from] = peer
        saved[to] = address
        tabOrder = Object.assign({}, tabOrder, { [workspace.id]: saved })
    }

    readonly property string preferredOutput: dwm
        ? (dwmState.monitors.length ? "dwm-" + dwmState.selected : "")
        : Hyprland.focusedMonitor?.name || Quickshell.screens[0]?.name || ""

    NotificationCenter {
        id: notificationCenter
        preferredOutput: desktop.preferredOutput
        historyOpen: desktop.popupOutput.length > 0 && desktop.section === "calendar"
    }

    DesktopControls { id: desktopControls; project: desktop.project }

    FileView {
        path: desktop.dwm ? "" : desktopControls.preferences + "/lock-idle-minutes"
        preload: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const minutes = Number(text().trim())
            desktop.setLockTimer(Number.isInteger(minutes) && minutes >= 1 && minutes <= 1440 ? minutes : 0)
        }
        onLoadFailed: desktop.setLockTimer(0)
    }
    function setLockTimer(minutes) {
        if (minutes === lockMinutes) return
        // Recreate the monitor so each timeout gets a fresh Wayland idle subscription.
        lockTimer.active = false
        lockMinutes = minutes
        lockTimer.active = minutes > 0
    }
    Loader {
        id: lockTimer
        active: false
        sourceComponent: IdleMonitor {
            timeout: desktop.lockMinutes * 60
            onIsIdleChanged: if (isIdle) desktop.command("lock")
        }
    }

    RadioController { id: radioController; session: desktop; visible: desktop.quickOpen }

    IpcHandler {
        target: "desktop"
        function quick(section: string, output: string): void { desktop.toggleQuick(section, output) }
        function quickDwm(section: string, monitor: int): bool {
            const output = desktop.dwmState.monitors.find(item => item.id === monitor)
            if (!desktop.dwm || !output) return false
            desktop.toggleQuick(section, "dwm-" + monitor)
            return true
        }
        function closeQuick(): void { desktop.popupOutput = "" }
        function bar(): void {
            desktop.barVisible = !desktop.barVisible
            desktop.popupOutput = ""
        }
        function refreshUsb(): void { if (!usb.running) usb.running = true }
    }

    SystemClock { id: clockModel; precision: SystemClock.Minutes }
    PwObjectTracker { objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : [] }

    FileView {
        path: desktop.dwm ? "" : desktop.runtime + "/asterdesk-palette.json"
        preload: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: desktop.palette = JSON.parse(text())
    }

    FileView {
        id: dwmTheme
        path: desktop.dwm ? desktopControls.preferences + "/theme" : ""
        preload: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const name = text().trim()
            dwmPalette.paletteName = /^[a-z0-9_-]+$/.test(name) ? name : "tundra"
        }
        onLoadFailed: dwmPalette.paletteName = "tundra"
    }
    FileView {
        id: dwmPalette
        property string paletteName: "tundra"
        path: desktop.dwm ? desktop.project + "/themes/bar/" + paletteName : ""
        preload: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const colors = {}
            for (const line of text().split("\n")) {
                const swatch = line.match(/^([a-z_][a-z0-9_]*)=(#[0-9a-f]{6})\s*$/i)
                if (swatch) colors[swatch[1]] = swatch[2]
            }
            desktop.palette = colors
        }
    }
    Process {
        id: dwmWatch
        running: desktop.dwm
        command: ["asterdesk", "--watch-bar"]
        stdout: SplitParser {
            onRead: line => {
                try { desktop.dwmState = JSON.parse(line) } catch (_) {}
            }
        }
        onExited: desktop.dwmState = {monitors: [], language: "US"}
    }

    Process {
        id: batteryStatus
        command: [desktop.action, "battery"]
        stdout: StdioCollector {
            onStreamFinished: {
                const state = text.match(/^(\d+) ([01])\s*$/)
                desktop.acpiCharge = state ? Number(state[1]) : -1
                desktop.acpiCharging = state?.[2] === "1"
            }
        }
    }
    Timer {
        interval: 30000
        repeat: true
        triggeredOnStart: true
        running: desktop.dwm && !desktop.hasUPowerBattery
        onTriggered: if (!batteryStatus.running) batteryStatus.running = true
    }

    Process {
        id: usb
        command: [desktop.project + "/scripts/hardware/usb-media.sh", "status"]
        onExited: exitCode => desktop.usbMounted = exitCode === 0
    }
    Timer { interval: 12000; repeat: true; running: desktop.barVisible; triggeredOnStart: true; onTriggered: {
        if (!usb.running) usb.running = true
    } }

    Process {
        id: keyboard
        command: ["hyprctl", "-j", "devices"]
        running: !desktop.dwm
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text.length)
                    return
                const devices = JSON.parse(text).keyboards || []
                const device = devices.find(item => item.main) || devices[0]
                const code = device?.layout?.split(",")[device.active_layout_index || 0]
                if (code)
                    desktop.hyprLanguage = code.trim().toUpperCase()
            }
        }
    }

    Process {
        id: pulseState
        command: ["sh", "-c", "LC_ALL=C pactl get-sink-volume @DEFAULT_SINK@ && LC_ALL=C pactl get-sink-mute @DEFAULT_SINK@"]
        stdout: StdioCollector {
            onStreamFinished: {
                const percent = text.match(/(\d+)%/)?.[1]
                if (percent !== undefined)
                    desktop.pulseVolume = Number(percent)
                desktop.pulseMuted = text.includes("Mute: yes")
            }
        }
    }
    Timer {
        interval: 4500; repeat: true; triggeredOnStart: true
        running: !desktop.sink && ((desktop.dwm && desktop.barVisible) || desktop.quickOpen)
        onTriggered: if (!pulseState.running) pulseState.running = true
    }
    Timer {
        id: pulseWrite
        interval: 65
        onTriggered: Quickshell.execDetached(["pactl", "set-sink-volume", "@DEFAULT_SINK@", desktop.pulseVolume + "%"])
    }

    Timer { id: refreshWorkspaces; interval: 35; onTriggered: Hyprland.refreshWorkspaces() }
    Connections {
        target: desktop.dwm ? null : Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded") desktopControls.restoreNightLight()
            if ((event.name === "activelayout" || event.name === "configreloaded"
                || (event.name === "custom" && event.data === "asterdesk-keyboard")) && !keyboard.running)
                keyboard.running = true
            if (["openwindow", "closewindow", "movewindowv2", "workspacev2", "configreloaded"].includes(event.name)
                || (event.name === "custom" && event.data === "asterdesk-layout"))
                desktop.workspacesChanged()
        }
    }

    Variants {
        model: desktop.dwm ? [] : Quickshell.screens
        Scope {
            id: display
            required property var modelData
            readonly property var monitor: Hyprland.monitorFor(modelData)
            readonly property var workspace: monitor?.activeWorkspace
            readonly property string layout: workspace?.lastIpcObject.tiledLayout || "dwindle"
            readonly property bool popupOpen: desktop.popupOutput === modelData.name
            readonly property var popup: !popupOpen ? null : desktop.section === "calendar"
                ? calendarPopup.item : quickPopup.item

            PanelWindow {
                id: bar
                screen: display.modelData
                anchors { top: true; left: true; right: true }
                // Cover rounding seams without increasing reserved space.
                implicitHeight: desktop.barHeight + 2
                exclusiveZone: desktop.barHeight
                mask: Region { item: content }
                visible: desktop.barVisible
                WlrLayershell.namespace: "asterdesk-bar"
                color: desktop.bg

                TopBar {
                    id: content
                    width: parent.width
                    session: desktop
                    output: display.modelData.name
                    layoutIcon: display.layout === "monocle" ? "󰹟" : display.layout === "master" ? "󰕭" : "󰕮"
                    layoutName: display.layout === "monocle" ? "Monocle" : display.layout === "master" ? "Master" : "Tiling"
                    spaces: Array.from({length: 6}, (_, i) => {
                        const space = Hyprland.workspaces.values.find(item => item.id === i + 1)
                        return {active: display.workspace?.id === i + 1,
                            occupied: (space?.lastIpcObject.windows || 0) > 0, urgent: space?.urgent}
                    })
                    onWorkspaceSelected: number => desktop.workspace(number)
                    onLayoutSelected: desktop.cycleLayout(display.workspace)
                }
            }

            MonocleBar { screen: display.modelData; session: desktop }
            LazyLoader {
                active: !!desktop.notifications.banner && desktop.notifications.output === display.modelData.name
                NotificationToast { screen: display.modelData; session: desktop }
            }
            LazyLoader {
                id: quickPopup
                active: display.popupOpen && desktop.section !== "calendar"
                PanelWindow {
                    screen: display.modelData
                    anchors { top: true; right: true }
                    margins { top: desktop.popupTop; right: 8 }
                    implicitWidth: quickContent.implicitWidth
                    implicitHeight: quickContent.implicitHeight
                    exclusionMode: ExclusionMode.Ignore
                    WlrLayershell.layer: WlrLayer.Overlay
                    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
                    WlrLayershell.namespace: "asterdesk-quick"
                    color: "transparent"
                    QuickSettings {
                        id: quickContent
                        anchors.fill: parent
                        screen: display.modelData
                        session: desktop
                        systemControls: desktopControls
                    }
                }
            }
            LazyLoader {
                id: calendarPopup
                active: display.popupOpen && desktop.section === "calendar"
                PanelWindow {
                    screen: display.modelData
                    anchors.top: true
                    margins.top: desktop.popupTop
                    implicitWidth: calendarContent.implicitWidth
                    implicitHeight: calendarContent.implicitHeight
                    exclusionMode: ExclusionMode.Ignore
                    WlrLayershell.layer: WlrLayer.Overlay
                    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
                    WlrLayershell.namespace: "asterdesk-calendar"
                    color: "transparent"
                    CalendarPopup {
                        id: calendarContent
                        anchors.fill: parent
                        screen: display.modelData
                        session: desktop
                    }
                }
            }
            HyprlandFocusGrab {
                windows: display.popup ? [bar, display.popup] : [bar]
                active: display.popupOpen
                onCleared: if (display.popupOpen)
                    desktop.popupOutput = ""
            }
        }
    }

    Variants {
        model: desktop.dwm ? Quickshell.screens : []
        DwmPanel {
            required property var modelData
            screen: modelData
            session: desktop
            systemControls: desktopControls
        }
    }
}
