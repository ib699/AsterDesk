import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import "."

PageScroll {
    id: page
    required property var app
    title: "Appearance"
    subtitle: "Choose your desktop colors, wallpaper, and application themes."
    property string tab: "desktop"
    property var records: []
    property string palette: "tundra"
    property string wallpaper: ""
    property string group: "all"
    property string initialPalette: ""
    property string initialWallpaper: ""
    property string gtk: ""
    property string rofi: ""
    readonly property var palettes: records.filter(row => row.kind === "palette")
    readonly property var wallpapers: records.filter(row => row.kind === "wallpaper" &&
        (group === "all" || (group === "match" ? row.group === palette || row.group === "all" : row.group === "shikai")))
    readonly property var gtkThemes: records.filter(row => row.kind === "gtk")
    readonly property var rofiThemes: records.filter(row => row.kind === "rofi")
    readonly property bool dirty: palette !== initialPalette || wallpaper !== initialWallpaper
    function load(reset) {
        reader.run(["appearance", "list"], (ok, output, error) => {
            if (!ok) { app.report(error, true); return }
            records = app.rows(output)
            const saved = records.find(row => row.kind === "state")
            if (!saved) return
            initialPalette = saved.palette
            initialWallpaper = saved.wallpaper
            if (reset) {
                palette = saved.palette
                wallpaper = saved.wallpaper
                gtk = saved.gtk
                rofi = saved.rofi
            }
        })
    }
    function run(action, args, feedback, reset) {
        writer.run(["appearance", action].concat(args || []), (ok, _, error) => {
            app.report(ok ? feedback : error, !ok)
            load(reset)
        })
    }
    Component.onCompleted: load(true)
    Command { id: reader; helper: app.helper }
    Command { id: writer; helper: app.helper }

    FileDialog {
        id: chooser
        title: "Choose a wallpaper"
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp *.avif *.bmp)", "All files (*)"]
        onAccepted: page.wallpaper = decodeURIComponent(selectedFile.toString().replace(/^file:\/\//, ""))
    }

    RowLayout {
        Layout.fillWidth: true
        SettingButton { text: "Desktop"; primary: tab === "desktop"; onClicked: tab = "desktop" }
        SettingButton { text: "App themes"; primary: tab === "gtk"; onClicked: tab = "gtk" }
        SettingButton { text: "Launcher"; primary: tab === "launcher"; onClicked: tab = "launcher" }
    }
    SettingCard {
        Layout.fillWidth: true
        visible: tab === "desktop"
        SettingRow {
            label: "Desktop palette"
            detail: "Colors for the bar, quick settings, and launcher."
            SettingButton {
                text: "Apply desktop"; primary: true
                enabled: dirty && !!wallpaper && !writer.running
                onClicked: page.run("apply", [palette, wallpaper], "Desktop appearance updated.", true)
            }
        }
        RowLayout {
            visible: palette !== initialPalette && wallpaper !== initialWallpaper && !!initialWallpaper
            Layout.fillWidth: true
            SettingButton {
                text: "Apply palette only"; quiet: true; enabled: !writer.running
                onClicked: page.run("apply", [palette, initialWallpaper], "Desktop palette updated.", false)
            }
            SettingButton {
                text: "Apply wallpaper only"; quiet: true; enabled: !writer.running
                onClicked: page.run("apply", [initialPalette, wallpaper], "Wallpaper updated.", false)
            }
        }
        Flow {
            Layout.fillWidth: true
            spacing: 7
            Repeater {
                model: palettes
                delegate: SettingButton {
                    required property var modelData
                    text: app.label(modelData.name)
                    primary: palette === modelData.name
                    onClicked: palette = modelData.name
                }
            }
        }
    }
    SettingCard {
        Layout.fillWidth: true
        visible: tab === "desktop"
        SettingRow {
            label: "Wallpaper"
            detail: wallpaper ? app.label(wallpaper.split("/").pop().replace(/\.[^.]+$/, "")) : "Choose a picture"
            SettingButton { text: "Browse files"; onClicked: chooser.open() }
        }
        RowLayout {
            Layout.fillWidth: true
            SettingCombo {
                Layout.fillWidth: true
                model: ["All wallpapers", "Match desktop palette", "Shikai wallpapers"]
                onActivated: page.group = ["all", "match", "shikai"][currentIndex]
            }
            SettingButton {
                text: writer.running ? "Working…" : "Download ML4W collection"
                enabled: !writer.running
                onClicked: app.modal.show("Download wallpapers?", "Download the ML4W collection into the AsterDesk wallpaper gallery.",
                    "Download", accepted => { if (accepted) page.run("download", [], "Wallpaper collection downloaded.", false) })
            }
        }
        GridView {
            id: gallery
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(380, Math.max(cellHeight, Math.ceil(wallpapers.length / columns) * cellHeight))
            readonly property int columns: Math.max(2, Math.floor(width / 176))
            cellWidth: width / columns
            cellHeight: 116
            visible: wallpapers.length > 0
            clip: true
            cacheBuffer: 150
            model: wallpapers
            ScrollBar.vertical: ScrollBar {}
            delegate: Rectangle {
                id: card
                required property var modelData
                width: gallery.cellWidth - 8; height: gallery.cellHeight - 8
                radius: 11; color: Theme.backdrop
                border.width: page.wallpaper === modelData.path ? 2 : 1
                border.color: page.wallpaper === modelData.path ? Theme.accent : Theme.border
                Image {
                    anchors.fill: parent; anchors.margins: 3
                    source: app.fileUrl(card.modelData.path)
                    sourceSize.width: 360
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 27; radius: 8; color: "#de192024" }
                SettingText {
                    anchors.bottom: parent.bottom; anchors.bottomMargin: 6
                    x: 8; width: parent.width - 16
                    text: card.modelData.name; elide: Text.ElideRight; wrapMode: Text.NoWrap; font.pixelSize: 11
                }
                TapHandler { onTapped: page.wallpaper = card.modelData.path }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                Accessible.name: card.modelData.name
                Accessible.role: Accessible.Button
                Accessible.onPressAction: page.wallpaper = card.modelData.path
            }
        }
        SettingText { visible: wallpapers.length === 0; text: "No wallpapers match this filter."; subdued: true }
    }
    SettingCard {
        Layout.fillWidth: true
        visible: tab === "gtk"
        SettingRow {
            label: "GTK theme"
            detail: "Used by GTK applications after they reload their theme."
            SettingButton {
                text: "Apply GTK theme"; primary: true; enabled: gtkSelect.currentIndex >= 0 && !writer.running
                onClicked: {
                    const theme = gtkThemes[gtkSelect.currentIndex]
                    if (theme) page.run("gtk", [theme.name, theme.path], "GTK theme updated.", true)
                }
            }
        }
        SettingCombo {
            id: gtkSelect
            Layout.fillWidth: true
            model: gtkThemes.map(row => row.name)
            currentIndex: Math.max(0, gtkThemes.findIndex(row => row.name === gtk))
            onActivated: gtk = currentText
        }
    }
    SettingCard {
        visible: tab === "launcher"
        Layout.fillWidth: true
        SettingRow {
            label: app.wayland ? "Fuzzel launcher" : "Rofi launcher"
            detail: app.wayland ? "Fuzzel follows the desktop palette. Rofi themes are also available for DWM." : "Choose and preview a theme for the application launcher."
        }
        SettingCombo {
            id: rofiSelect
            Layout.fillWidth: true
            model: rofiThemes.map(row => app.label(row.name))
            currentIndex: Math.max(0, rofiThemes.findIndex(row => row.path === rofi))
            onActivated: rofi = rofiThemes[currentIndex].path
        }
        RowLayout {
            Layout.fillWidth: true
            SettingButton {
                text: "Preview Rofi"
                enabled: rofiSelect.currentIndex >= 0 && !writer.running
                onClicked: page.run("preview-rofi", [rofiThemes[rofiSelect.currentIndex].path], "", false)
            }
            SettingButton {
                text: "Apply Rofi theme"; primary: true
                enabled: rofiSelect.currentIndex >= 0 && !writer.running
                onClicked: page.run("rofi", [rofiThemes[rofiSelect.currentIndex].path], "Rofi theme updated.", true)
            }
        }
    }
}
