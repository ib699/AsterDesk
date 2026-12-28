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

            delegate: AbstractButton {
                id: entry
                required property var modelData
                readonly property bool selected: app.page === modelData.id && (!modelData.detail || app.detail === modelData.detail)
                width: ListView.view.width - 1
                height: entry.modelData.detail ? 51 : 42
                hoverEnabled: true
                padding: 9
                Accessible.name: modelData.group ? modelData.group + ", " + modelData.label : modelData.label
                Accessible.selected: selected
                onClicked: app.navigate(modelData.id, modelData.detail || "")

                contentItem: RowLayout {
                    spacing: 9
                    SettingText {
                        text: entry.modelData.icon
                        font.family: Theme.iconFont
                        font.pixelSize: 17
                        color: entry.selected ? Theme.accent : Theme.muted
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        SettingText {
                            text: entry.modelData.label
                            Layout.fillWidth: true
                            wrapMode: Text.NoWrap
                            elide: Text.ElideRight
                            font.pixelSize: 13
                            font.weight: entry.selected ? Font.DemiBold : Font.Normal
                        }
                        SettingText {
                            visible: !!entry.modelData.group
                            text: entry.modelData.group || ""
                            subdued: true
                            font.pixelSize: 11
                        }
                    }
                }
                background: Rectangle {
                    radius: 9
                    color: entry.selected || entry.hovered || entry.visualFocus ? Theme.raised : "transparent"
                    border.width: entry.visualFocus ? 1 : 0
                    border.color: Theme.accent
                    Behavior on color { ColorAnimation { duration: 120 } }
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
            color: Theme.faint
            font.pixelSize: 12
        }
    }
}
