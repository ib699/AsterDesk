import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "."

Rectangle {
    id: sidebar
    required property var app
    property bool searching: false
    color: Theme.rail

    readonly property string query: search.text.trim().toLowerCase()
    readonly property var entries: {
        if (!query) return app.navigation
        const words = query.replace(/[-_]+/g, " ").split(/\s+/).filter(Boolean)
        const match = text => words.every(word => text.toLowerCase().replace(/[-_]+/g, " ").includes(word))
        const hits = []
        for (const section of app.navigation) {
            if (match(section.label + " " + (section.keywords || ""))) hits.push(section)
            for (const child of section.children || []) {
                if (match(child.label + " " + section.label + " " + (child.keywords || ""))) {
                    hits.push({id: section.id, detail: child.id, label: child.label, group: section.label, icon: section.icon})
                }
            }
        }
        return hits
    }

    function toggleSearch() {
        searching = !searching
        if (searching) search.forceActiveFocus()
        else search.clear()
    }

    Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Theme.border }

    ColumnLayout {
        anchors { fill: parent; margins: 10; bottomMargin: 16 }
        spacing: 8

        SettingField {
            id: search
            Layout.fillWidth: true
            visible: sidebar.searching
            placeholderText: "Find a setting"
            Accessible.name: "Search settings sections"
            onAccepted: if (sidebar.entries.length)
                app.navigate(sidebar.entries[0].id, sidebar.entries[0].detail || "")
            Keys.onEscapePressed: sidebar.toggleSearch()
        }

        ListView {
            id: navigationList
            Layout.fillWidth: true
            Layout.fillHeight: true
            model: sidebar.entries
            clip: true
            spacing: 2
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            delegate: Column {
                id: row
                required property var modelData
                required property int index
                readonly property bool startsGroup: !sidebar.query.length && index > 0
                    && sidebar.entries[index - 1].category !== modelData.category
                width: ListView.view.width - 1

                Item {
                    width: parent.width
                    height: row.startsGroup ? 19 : 0
                    visible: row.startsGroup

                    Rectangle {
                        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                        anchors.leftMargin: 9
                        anchors.rightMargin: 9
                        height: 1
                        color: Theme.border
                    }
                }
                AbstractButton {
                    id: entry
                    readonly property bool selected: app.page === row.modelData.id && (!row.modelData.detail || app.detail === row.modelData.detail)
                    width: parent.width
                    height: row.modelData.detail ? 50 : 38
                    hoverEnabled: true
                    padding: 0
                    leftPadding: 10
                    rightPadding: 10
                    Accessible.name: row.modelData.group ? row.modelData.group + ", " + row.modelData.label : row.modelData.label
                    Accessible.selected: selected
                    onClicked: app.navigate(row.modelData.id, row.modelData.detail || "")

                    contentItem: RowLayout {
                        spacing: 9
                        SettingText {
                            Layout.alignment: Qt.AlignVCenter
                            text: row.modelData.icon
                            font.family: Theme.iconFont
                            font.pixelSize: 17
                            color: entry.selected ? Theme.accent : Theme.muted
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 2
                            SettingText {
                                text: row.modelData.label
                                Layout.fillWidth: true
                                wrapMode: Text.NoWrap
                                elide: Text.ElideRight
                                font.pixelSize: 13
                                font.weight: entry.selected ? Font.DemiBold : Font.Normal
                            }
                            SettingText {
                                visible: !!row.modelData.group
                                text: row.modelData.group || ""
                                subdued: true
                                font.pixelSize: 11
                            }
                        }
                    }
                    background: Item {
                        Rectangle {
                            anchors { fill: parent; topMargin: 2; bottomMargin: 2 }
                            radius: 8
                            color: entry.down ? Theme.mix(Theme.rail, Theme.accent, 0.22)
                                : entry.selected ? Theme.mix(Theme.rail, Theme.accent, entry.hovered ? 0.17 : 0.13)
                                : entry.hovered || entry.visualFocus ? Theme.raised : "transparent"
                            border.width: entry.visualFocus ? 1 : 0
                            border.color: Theme.accent
                            Behavior on color { ColorAnimation { duration: 95; easing.type: Easing.OutCubic } }
                        }
                    }
                }
            }

            SettingText {
                visible: navigationList.count === 0
                x: 8; y: 10
                width: parent.width - 16
                text: "No matching settings."
                subdued: true
            }
        }

        SettingText {
            text: app.wayland ? "Hyprland session" : "DWM session"
            Layout.leftMargin: 8
            Layout.topMargin: 6
            color: Theme.faint
            font.pixelSize: 12
        }
    }
}
