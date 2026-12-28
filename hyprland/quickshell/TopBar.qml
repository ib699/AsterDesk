import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

PanelWindow {
    id: bar
    required property var session
    readonly property var monitor: Hyprland.monitorFor(screen)
    readonly property var workspace: monitor?.activeWorkspace
    readonly property string layout: workspace?.lastIpcObject.tiledLayout || "dwindle"

    readonly property color hoverFill: Qt.rgba(session.fg.r, session.fg.g, session.fg.b, 0.13)

    function selected(section) {
        return session.popupOutput === screen.name && session.section === section
    }

    anchors { top: true; left: true; right: true }
    // Cover rounding seams with tiled windows without increasing reserved space.
    implicitHeight: session.barHeight + 2
    exclusiveZone: session.barHeight
    mask: Region { item: controlsArea }
    visible: session.barVisible
    WlrLayershell.namespace: "asterdesk-bar"
    color: session.bg

    Item {
        id: controlsArea
        width: parent.width
        height: bar.session.barHeight
    }

    BarHoverHighlight { target: leftSection; hovered: leftHover.hovered; color: bar.hoverFill }

    BarHoverHighlight { target: clock; hovered: centerHover.hovered; color: bar.hoverFill }


    RowLayout {
        id: leftSection
        HoverHandler { id: leftHover }
        anchors { verticalCenter: controlsArea.verticalCenter; left: parent.left; leftMargin: 5 }
        spacing: 4

        BarButton {
            session: bar.session
            text: ""
            textSize: 23
            hint: "Applications · Right click for Quick Settings"
            onClicked: bar.session.command("launcher", ["--output", bar.screen.name])
            onSecondaryClicked: bar.session.toggleQuick("", bar.screen.name)
        }

        RowLayout {
            spacing: 2

            Repeater {
                model: 6
                delegate: Controls.AbstractButton {
                    id: dot
                    required property int index
                    readonly property int number: index + 1
                    readonly property bool active: bar.workspace?.id === number
                    readonly property var space: Hyprland.workspaces.values.find(item => item.id === number)
                    readonly property bool occupied: (space?.lastIpcObject.windows || 0) > 0
                    implicitWidth: 29
                    implicitHeight: bar.session.barHeight
                    hoverEnabled: true
                    Accessible.name: "Workspace " + number
                    onClicked: bar.session.workspace(number)
                    background: Item {
                        Rectangle {
                            anchors.centerIn: parent
                            width: dot.active ? 23 : dot.occupied || dot.hovered ? 7 : 5
                            height: dot.active || dot.occupied || dot.hovered ? 7 : 5
                            radius: height / 2
                            color: dot.space?.urgent ? bar.session.red : dot.active || dot.occupied || dot.hovered
                                ? bar.session.accent : bar.session.muted
                            Behavior on width { NumberAnimation { duration: 105; easing.type: Easing.OutCubic } }
                        }
                    }
                }
            }
        }

        BarButton {
            session: bar.session
            text: bar.layout === "monocle" ? "󰹟" : bar.layout === "master" ? "󰕭" : "󰕮"
            hint: (bar.layout === "monocle" ? "Monocle" : bar.layout === "master" ? "Master" : "Tiling") + " · Change layout"
            onClicked: bar.session.cycleLayout(bar.workspace)
        }
    }

    BarButton {
        id: clock
        HoverHandler { id: centerHover }
        anchors.centerIn: controlsArea
        session: bar.session
        glyph: false
        textSize: 15
        ink: bar.session.fg
        text: Qt.formatDateTime(bar.session.clock.date, "ddd dd MMM · HH:mm")
        hint: "Calendar"
        selected: bar.selected("calendar")
        onClicked: bar.session.toggleQuick("calendar", bar.screen.name)
    }

    BarButton {
        anchors { verticalCenter: clock.verticalCenter; right: clock.left; rightMargin: 3 }
        visible: bar.session.notifications.doNotDisturb
        session: bar.session
        text: "󰂛"
        textSize: 17
        ink: bar.session.accent
        hint: "Turn off Do Not Disturb"
        onClicked: bar.session.notifications.doNotDisturb = false
    }

    RowLayout {
        anchors { verticalCenter: controlsArea.verticalCenter; right: parent.right; rightMargin: 8 }
        spacing: 5

        BarButton {
            visible: bar.session.usbMounted
            session: bar.session
            text: ""
            hint: "USB drive mounted"
            onClicked: bar.session.command("usb")
        }

        StatusReadout {
            visible: value.length > 0
            session: bar.session
            icon: ""
            value: bar.session.ram
            hint: "RAM in use"
            Layout.rightMargin: 7
        }
        StatusReadout {
            visible: bar.session.hasBattery
            session: bar.session
            icon: bar.session.charging ? "" : ["", "", "", "", ""][Math.min(4, Math.floor(bar.session.charge / 20))]
            iconSize: bar.session.charging ? 17 : 24
            value: bar.session.charge + "%"
            ink: bar.session.charge <= 10 ? bar.session.red : bar.session.charge <= 20 ? bar.session.yellow : bar.session.fg
            hint: bar.session.charging ? "Charging" : "Battery"
        }
        BarButton {
            id: keyboard
            session: bar.session
            glyph: false
            text: bar.session.language
            textSize: 16
            hint: "Keyboard layout"
            Layout.rightMargin: 4
            onClicked: bar.session.command("keyboard")
            background: BarHoverHighlight {
                target: keyboard
                hovered: keyboard.hovered || keyboard.down || keyboard.visualFocus
                color: bar.hoverFill
            }
        }
        Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 14
            color: Qt.rgba(bar.session.fg.r, bar.session.fg.g, bar.session.fg.b, 0.22)
        }
        Controls.AbstractButton {
            id: systemButton
            readonly property bool expanded: bar.session.quickOpen && bar.session.popupOutput === bar.screen.name
            implicitWidth: contentItem.implicitWidth + leftPadding + rightPadding
            implicitHeight: bar.session.barHeight
            leftPadding: 8
            rightPadding: 8
            hoverEnabled: true
            Accessible.name: "Quick Settings"
            onClicked: {
                if (expanded)
                    bar.session.popupOutput = ""
                else
                    bar.session.toggleQuick("", bar.screen.name)
            }

            background: BarHoverHighlight {
                target: systemButton
                hovered: systemButton.hovered || systemButton.down || systemButton.visualFocus || systemButton.expanded
                color: bar.hoverFill
            }
            contentItem: RowLayout {
                spacing: 12

                Text {
                    text: bar.session.networkIcon
                    color: bar.session.network ? bar.session.accent : bar.session.muted
                    font.family: bar.session.nerdFont
                    font.pixelSize: 21
                }
                Text {
                    text: bar.session.volumeMuted ? "󰖁" : ""
                    color: bar.session.accent
                    font.family: bar.session.nerdFont
                    font.pixelSize: 21
                }
                Text {
                    text: ""
                    color: bar.session.accent
                    font.family: bar.session.nerdFont
                    font.pixelSize: 21
                }
            }
        }
    }
}
