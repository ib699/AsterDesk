import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls

Item {
    id: bar
    required property var session
    required property string output
    required property var spaces
    required property string layoutIcon
    required property string layoutName
    signal workspaceSelected(int number, int button, int modifiers)
    signal layoutSelected()

    readonly property color hoverFill: Qt.rgba(session.fg.r, session.fg.g, session.fg.b, 0.13)
    height: session.barHeight

    function selected(section) {
        return session.popupOutput === output && session.section === section
    }

    Item {
        id: controlsArea
        width: parent.width
        height: bar.session.barHeight
    }

    BarHoverHighlight { target: leftSection; hovered: leftHover.hovered; color: bar.hoverFill }

    RowLayout {
        id: leftSection
        HoverHandler { id: leftHover }
        anchors { verticalCenter: controlsArea.verticalCenter; left: parent.left; leftMargin: 5 }
        spacing: 4

        RowLayout {
            spacing: 2

            Repeater {
                model: bar.spaces.length
                delegate: Controls.AbstractButton {
                    id: dot
                    required property int index
                    readonly property int number: index + 1
                    readonly property var workspaceState: bar.spaces[index]
                    readonly property bool active: !!workspaceState?.active
                    readonly property bool occupied: !!workspaceState?.occupied
                    implicitWidth: 29
                    implicitHeight: bar.session.barHeight
                    hoverEnabled: true
                    Accessible.name: "Workspace " + number
                    onClicked: bar.workspaceSelected(number, Qt.LeftButton, Qt.NoModifier)
                    MouseArea {
                        anchors.fill: parent
                        enabled: bar.session.dwm
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onPressed: mouse => {
                            mouse.accepted = mouse.button === Qt.RightButton || !!(mouse.modifiers & Qt.AltModifier)
                        }
                        onClicked: mouse => bar.workspaceSelected(dot.number, mouse.button, mouse.modifiers)
                    }
                    background: Item {
                        Rectangle {
                            anchors.centerIn: parent
                            width: dot.active ? 23 : dot.occupied || dot.hovered ? 7 : 5
                            height: dot.active || dot.occupied || dot.hovered ? 7 : 5
                            radius: height / 2
                            color: dot.workspaceState?.urgent ? bar.session.red : dot.active || dot.occupied || dot.hovered
                                ? bar.session.accent : bar.session.muted
                            Behavior on width { NumberAnimation { duration: 105; easing.type: Easing.OutCubic } }
                        }
                    }
                }
            }
        }
    }

    BarButton {
        id: clock
        implicitWidth: contentItem.implicitWidth + 34
        anchors.centerIn: controlsArea
        session: bar.session
        glyph: false
        textSize: 15
        ink: bar.session.fg
        text: Qt.formatDateTime(bar.session.clock.date, "ddd dd MMM · HH:mm")
        hint: "Calendar"
        selected: bar.selected("calendar")
        onClicked: bar.session.toggleQuick("calendar", bar.output)
        background: BarHoverHighlight {
            target: clock
            hovered: clock.hovered || clock.down || clock.visualFocus || clock.selected
            color: bar.hoverFill
        }
    }

    BarButton {
        id: dndButton
        anchors { verticalCenter: clock.verticalCenter; right: clock.left; rightMargin: 3 }
        visible: bar.session.notifications.doNotDisturb
        session: bar.session
        text: "󰂛"
        textSize: 17
        ink: bar.session.accent
        hint: "Turn off Do Not Disturb"
        onClicked: bar.session.notifications.doNotDisturb = false
        background: BarHoverHighlight {
            target: dndButton
            width: height
            hovered: dndButton.hovered || dndButton.down || dndButton.visualFocus
            color: bar.hoverFill
        }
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

        BarButton {
            id: keyboard
            session: bar.session
            glyph: false
            text: bar.session.language
            textSize: 16
            hint: "Keyboard layout"
            onClicked: bar.session.command("keyboard")
            background: BarHoverHighlight {
                target: keyboard
                hovered: keyboard.hovered || keyboard.down || keyboard.visualFocus
                color: bar.hoverFill
            }
        }
        BarButton {
            id: layoutButton
            session: bar.session
            text: bar.layoutIcon
            hint: bar.layoutName + " · Change layout"
            onClicked: bar.layoutSelected()
            background: BarHoverHighlight {
                target: layoutButton
                hovered: layoutButton.hovered || layoutButton.down || layoutButton.visualFocus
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
            readonly property bool expanded: bar.session.quickOpen && bar.session.popupOutput === bar.output
            implicitWidth: contentItem.implicitWidth + leftPadding + rightPadding
            implicitHeight: bar.session.barHeight
            leftPadding: 8
            rightPadding: 8
            hoverEnabled: true
            Accessible.name: bar.session.hasBattery
                ? "Quick Settings, battery " + bar.session.charge + "%" + (bar.session.charging ? ", charging" : "")
                : "Quick Settings"
            onClicked: {
                if (expanded)
                    bar.session.popupOutput = ""
                else
                    bar.session.toggleQuick("", bar.output)
            }

            background: BarHoverHighlight {
                target: systemButton
                hovered: systemButton.hovered || systemButton.down || systemButton.visualFocus || systemButton.expanded
                color: bar.hoverFill
            }
            contentItem: RowLayout {
                spacing: 9

                Text {
                    text: bar.session.networkIcon
                    color: bar.session.network ? bar.session.fg : bar.session.muted
                    font.family: bar.session.nerdFont
                    font.pixelSize: 22
                    Layout.alignment: Qt.AlignVCenter
                }
                Text {
                    text: bar.session.volumeMuted ? "󰖁" : ""
                    color: bar.session.volumeMuted ? bar.session.muted : bar.session.fg
                    font.family: bar.session.nerdFont
                    font.pixelSize: 22
                    Layout.alignment: Qt.AlignVCenter
                }
                BatteryIcon {
                    visible: bar.session.hasBattery
                    session: bar.session
                    Layout.alignment: Qt.AlignVCenter
                }
                Text {
                    text: ""
                    color: bar.session.fg
                    font.family: bar.session.nerdFont
                    font.pixelSize: 22
                    Layout.alignment: Qt.AlignVCenter
                }
            }
        }
    }
}
