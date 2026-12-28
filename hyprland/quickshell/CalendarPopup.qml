import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: calendar
    required property var session
    readonly property bool wide: screen.width >= 700
    readonly property date today: session.clock.date
    readonly property var locale: Qt.locale()
    readonly property int firstWeekday: locale.firstDayOfWeek % 7
    property date month: new Date(today.getFullYear(), today.getMonth(), 1, 12)
    readonly property int firstOffset: (month.getDay() - firstWeekday + 7) % 7

    anchors.top: true
    margins.top: session.popupTop
    implicitWidth: Math.min(wide ? 730 : 350, screen.width - 18)
    implicitHeight: frame.implicitHeight + 32
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    WlrLayershell.namespace: "asterdesk-calendar"
    color: "transparent"

    function close() {
        session.popupOutput = ""
    }
    function step(offset) {
        month = new Date(month.getFullYear(), month.getMonth() + offset, 1, 12)
    }


    Rectangle {
        anchors.fill: parent
        radius: 14
        color: calendar.session.bg
        border.color: Qt.rgba(calendar.session.fg.r, calendar.session.fg.g, calendar.session.fg.b, 0.20)
    }

    GridLayout {
        id: frame
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
        columns: calendar.wide ? 3 : 1
        columnSpacing: 16
        rowSpacing: 14
        focus: true
        Keys.onEscapePressed: calendar.close()

        NotificationHistory {
            Layout.fillWidth: true
            Layout.preferredWidth: 330
            Layout.preferredHeight: calendar.wide ? content.implicitHeight
                : Math.max(130, Math.min(240, calendar.screen.height - calendar.margins.top - content.implicitHeight - 55))
            session: calendar.session
            onCloseRequested: calendar.close()
        }

        Rectangle {
            visible: calendar.wide
            Layout.fillHeight: true
            Layout.preferredWidth: 1
            color: Qt.rgba(calendar.session.fg.r, calendar.session.fg.g, calendar.session.fg.b, 0.15)
        }

        ColumnLayout {
            id: content
            Layout.fillWidth: true
            Layout.preferredWidth: 330
            Layout.alignment: Qt.AlignTop
            spacing: 9

            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: calendar.month.toLocaleDateString(calendar.locale, "MMMM yyyy")
                    color: calendar.session.fg
                    font.family: calendar.session.uiFont
                    font.pixelSize: 20
                    font.weight: Font.Bold
                }
                ActionButton {
                    session: calendar.session
                    text: "‹"
                    textSize: 20
                    Accessible.name: "Previous month"
                    onClicked: calendar.step(-1)
                }
                ActionButton {
                    session: calendar.session
                    text: "›"
                    textSize: 20
                    Accessible.name: "Next month"
                    onClicked: calendar.step(1)
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 7
                rowSpacing: 3
                columnSpacing: 3

                Repeater {
                    model: 7
                    delegate: Text {
                        required property int index
                        readonly property int weekday: (calendar.firstWeekday + index) % 7 || 7
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        horizontalAlignment: Text.AlignHCenter
                        text: calendar.locale.dayName(weekday, Locale.ShortFormat)
                        color: calendar.session.muted
                        font.family: calendar.session.uiFont
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                }

                Repeater {
                    model: 42
                    delegate: Rectangle {
                        id: day
                        required property int index
                        readonly property date value: new Date(calendar.month.getFullYear(), calendar.month.getMonth(),
                            index - calendar.firstOffset + 1, 12)
                        readonly property bool thisMonth: value.getMonth() === calendar.month.getMonth()
                        readonly property bool isToday: thisMonth && value.toDateString() === calendar.today.toDateString()
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        implicitHeight: 31
                        radius: 8
                        color: isToday ? calendar.session.accent : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: day.value.getDate()
                            color: day.isToday ? calendar.session.bg : day.thisMonth ? calendar.session.fg : calendar.session.muted
                            opacity: day.thisMonth ? 1 : 0.6
                            font.family: calendar.session.uiFont
                            font.pixelSize: 14
                            font.weight: day.isToday ? Font.Bold : Font.Normal
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: calendar.today.toLocaleDateString(calendar.locale, "ddd, d MMM")
                    color: calendar.session.muted
                    font.family: calendar.session.uiFont
                    font.pixelSize: 13
                }
                ActionButton {
                    session: calendar.session
                    text: "Today"
                    onClicked: calendar.month = new Date(calendar.today.getFullYear(), calendar.today.getMonth(), 1, 12)
                }
            }
        }
    }
}
