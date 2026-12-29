import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Notifications

Scope {
    id: center
    required property bool historyOpen

    property alias doNotDisturb: preferences.doNotDisturb
    readonly property bool bannersEnabled: preferences.banners && !doNotDisturb && !historyOpen
    readonly property var history: server.trackedNotifications.values.filter(notice => !notice.transient).reverse()
    property var pending: []
    property var banner: null
    property string output: ""

    onBannersEnabledChanged: if (!bannersEnabled) {
        const skipped = pending
        pending = []
        showNext()
        for (const notice of skipped) {
            if (notice?.tracked && notice.transient)
                notice.expire()
        }
    }

    function showNext() {
        bannerTimer.stop()
        const previous = banner
        const ready = pending.filter(notice => notice?.tracked)
        const next = bannersEnabled ? ready.shift() : null
        pending = ready
        output = next ? Hyprland.focusedMonitor?.name || Quickshell.screens[0]?.name || "" : ""
        banner = next || null
        if (previous?.tracked && previous.transient)
            previous.expire()
        if (banner)
            bannerTimer.restart()
    }

    PersistentProperties {
        id: preferences
        property bool doNotDisturb: false
        property bool banners: true
        property int duration: 2
    }

    IpcHandler {
        target: "notifications"
        function status(): string {
            return JSON.stringify({doNotDisturb: center.doNotDisturb, banners: preferences.banners, seconds: preferences.duration})
        }
        function setDnd(enabled: bool): void { center.doNotDisturb = enabled }
        function setBanners(enabled: bool): void { preferences.banners = enabled }
        function setDuration(seconds: int): void {
            if ([2, 4, 6, 10].includes(seconds)) preferences.duration = seconds
        }
    }

    NotificationServer {
        id: server
        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        actionsSupported: true
        onNotification: notice => {
            if (notice.transient && (!center.bannersEnabled || center.pending.length >= 8))
                return
            if (!notice.transient && center.history.length >= 50)
                center.history[center.history.length - 1].expire()
            notice.tracked = true
            if (!notice.lastGeneration && center.bannersEnabled && center.pending.length < 8) {
                center.pending = [...center.pending, notice]
                if (!center.banner)
                    center.showNext()
            }
        }
    }

    Timer {
        id: bannerTimer
        interval: preferences.duration * 1000
        onTriggered: center.showNext()
    }

    Connections {
        target: center.banner
        function onClosed() {
            center.banner = null
            center.showNext()
        }
    }
}
