import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import "."

PageScroll {
    id: page
    required property var app
    readonly property string tab: app.page === "appearance" ? app.detail : ""
    property var records: []
    property bool catalogReady: false
    property string catalogError: ""
    readonly property bool needsCatalog: ["desktop", "gtk", "launcher"].includes(tab)
    property string selectedPalette: "tundra"
    property string wallpaper: ""
    property string galleryFilter: "match"
    property string initialPalette: ""
    property string initialWallpaper: ""
    property string gtk: ""
    property string rofi: ""
    property string savedGtk: ""
    property string savedRofi: ""
    property bool downloading: false
    readonly property var palettes: records.filter(row => row.kind === "palette")
    readonly property var wallpaperCatalog: records.filter(row => row.kind === "wallpaper")
    readonly property var collection: records.find(row => row.kind === "collection")
    readonly property bool collectionIncomplete: !!collection && Number(collection.installed) < Number(collection.total)
    readonly property var matchingWallpapers: wallpaperCatalog.filter(row => row.group === selectedPalette)
    readonly property var shikaiWallpapers: wallpaperCatalog.filter(row => row.group === "shikai")
    readonly property var wallpapers: {
        const collection = galleryFilter === "match" ? matchingWallpapers
            : galleryFilter === "shikai" ? shikaiWallpapers : wallpaperCatalog
        const query = wallpaperSearch.text.trim().toLowerCase()
        if (!query) return collection
        const terms = query.split(/\s+/)
        return collection.filter(row => terms.every(term => row.name.toLowerCase().includes(term)))
    }
    readonly property var gtkThemes: records.filter(row => row.kind === "gtk")
    readonly property var rofiThemes: records.filter(row => row.kind === "rofi")
    readonly property bool paletteDirty: !!initialPalette && selectedPalette !== initialPalette
    readonly property bool wallpaperDirty: !!initialWallpaper && wallpaper !== initialWallpaper
    readonly property bool dirty: paletteDirty || wallpaperDirty
    readonly property string wallpaperName: wallpaperCatalog.find(row => row.path === wallpaper)?.name
        || app.label(wallpaper.split("/").pop().replace(/\.[^.]+$/, ""))

    function paletteName(name) {
        return ({onedark: "One Dark", tokyonight: "Tokyo Night"})[name] || app.label(name)
    }

    function pickPalette(name) {
        selectedPalette = name
        galleryFilter = "match"
        wallpaperSearch.clear()
    }

    function reset() {
        pickPalette(initialPalette)
        wallpaper = initialWallpaper
    }

    function load() {
        if (reader.running) return
        catalogError = ""
        reader.run(["appearance", "list"], (ok, output, error) => {
            const next = ok ? app.rows(output) : []
            const saved = next.find(row => row.kind === "state")
            if (!saved) {
                catalogError = error || "Could not load appearance settings."
                if (catalogReady) app.report(catalogError, true)
                return
            }
            records = next
            if (!initialPalette) {
                selectedPalette = saved.palette
                wallpaper = saved.wallpaper
                gtk = saved.gtk
                rofi = saved.rofi
            }
            initialPalette = saved.palette
            initialWallpaper = saved.wallpaper
            savedGtk = saved.gtk
            savedRofi = saved.rofi
            catalogReady = true
        })
    }

    function run(action, args, feedback) {
        if (writer.running) return
        downloading = action === "download"
        writer.run(["appearance", action].concat(args), (ok, _, error) => {
            downloading = false
            if (!ok || feedback) app.report(ok ? feedback : error, !ok)
            if (action !== "preview-rofi") load()
        })
    }

    function download() {
        app.modal.show("Download wallpapers?", "Download the missing images from the ML4W wallpaper collection.",
            "Download", accepted => {
                if (accepted) page.run("download", [], "Wallpaper collection downloaded.")
            })
    }

    function updateWindowControls(key, value) {
        if (chromeWriter.running) return
        const previous = app.windowControls
        const next = Object.assign({}, previous)
        if (key) next[key] = value
        else Object.assign(next, app.defaultWindowControls)
        if (next.position === previous.position && next.minimize === previous.minimize &&
            next.maximize === previous.maximize && next.close === previous.close) return

        app.windowControls = next
        chromeWriter.run(["appearance", "window-controls", next.position, next.minimize ? "1" : "0",
            next.maximize ? "1" : "0", next.close ? "1" : "0"], (ok, _, error) => {
                if (!ok) {
                    app.windowControls = previous
                    app.report(error || "Could not save the window buttons.", true)
                }
        })
    }

    onTabChanged: Qt.callLater(scrollToTop)
    Component.onCompleted: load()
    Command { id: reader; helper: app.helper }
    Command { id: writer; helper: app.helper }
    Command { id: chromeWriter; helper: app.helper }

    FileDialog {
        id: chooser
        title: "Choose a wallpaper"
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp *.avif *.bmp)", "All files (*)"]
        onAccepted: page.wallpaper = decodeURIComponent(selectedFile.toString().replace(/^file:\/\//, ""))
    }

    SettingGroup {
        visible: tab === ""
        title: "Desktop"
        SettingLink {
            text: "Desktop palette & wallpaper"
            glyph: "󰸉"
            value: page.paletteName(page.initialPalette || app.palette)
            onClicked: app.navigate("appearance", "desktop")
        }
        SettingLink {
            text: "Window controls"
            glyph: "󰖯"
            value: app.label(app.windowControls.position)
            divider: true
            onClicked: app.navigate("appearance", "window")
        }
    }

    SettingGroup {
        visible: tab === ""
        title: "Applications"
        SettingLink {
            text: "App themes"
            glyph: "󰏘"
            value: page.savedGtk || "System default"
            onClicked: app.navigate("appearance", "gtk")
        }
        SettingLink {
            text: "Launcher"
            glyph: "󰀻"
            value: app.wayland ? "Fuzzel" : "Rofi"
            divider: true
            onClicked: app.navigate("appearance", "launcher")
        }
    }

    SettingCard {
        visible: tab === "window"
        Layout.fillWidth: true
        SettingRow {
            label: "Title bar buttons"
            detail: "Choose which buttons appear on every Settings page."
            SettingButton {
                text: "Reset to defaults"
                enabled: !chromeWriter.running && (app.windowControls.position !== "right" ||
                    !app.windowControls.minimize || !app.windowControls.maximize || !app.windowControls.close)
                onClicked: page.updateWindowControls("", null)
            }
        }
        SettingRow {
            label: "Button position"
            SettingCombo {
                model: ["Left", "Right"]
                currentIndex: app.windowControls.position === "left" ? 0 : 1
                enabled: !chromeWriter.running
                Accessible.name: "Window button position"
                onActivated: page.updateWindowControls("position", currentIndex === 0 ? "left" : "right")
            }
        }
        Repeater {
            model: ["minimize", "maximize", "close"]
            delegate: SettingRow {
                id: buttonPreference
                required property string modelData
                label: "Show " + modelData + " button"
                SettingSwitch {
                    checked: app.windowControls[buttonPreference.modelData]
                    enabled: !chromeWriter.running
                    Accessible.name: buttonPreference.label
                    onToggled: page.updateWindowControls(buttonPreference.modelData, checked)
                }
            }
        }
    }

    LoadingPreview {
        visible: page.needsCatalog && !page.catalogReady && !page.catalogError
        gallery: page.tab === "desktop"
        message: gallery ? "Loading palettes and wallpapers…" : "Loading appearance settings…"
    }

    SettingCard {
        visible: page.needsCatalog && !page.catalogReady && !!page.catalogError
        SettingRow {
            label: "Appearance settings unavailable"
            detail: page.catalogError
            SettingButton { text: "Try again"; enabled: !reader.running; onClicked: page.load() }
        }
    }

    SettingCard {
        Layout.fillWidth: true
        visible: page.catalogReady && tab === "desktop"
        SettingRow {
            label: "Desktop palette"
            detail: "Filters wallpapers and sets colors for Settings, the bar, and Quick Settings."
            SettingButton {
                text: "Apply palette"
                primary: true
                visible: page.paletteDirty
                enabled: !writer.running && !!initialWallpaper
                onClicked: page.run("apply", [page.selectedPalette, page.initialWallpaper], "Desktop palette updated.")
            }
        }
        GridLayout {
            id: paletteGrid
            Layout.fillWidth: true
            columns: width >= 490 ? 4 : 2
            columnSpacing: 7
            rowSpacing: 7
            uniformCellWidths: true

            Repeater {
                model: palettes
                delegate: PaletteTile {
                    required property var modelData
                    Layout.fillWidth: true
                    paletteData: modelData
                    text: page.paletteName(modelData.name)
                    current: page.initialPalette === modelData.name
                    chosen: page.selectedPalette === modelData.name
                    onClicked: page.pickPalette(modelData.name)
                }
            }
        }
    }

    SettingCard {
        Layout.fillWidth: true
        visible: page.catalogReady && tab === "desktop"
        SettingRow {
            label: "Wallpaper"
            detail: page.wallpaperName
            SettingButton {
                text: "Browse files"
                onClicked: chooser.open()
            }
            SettingButton {
                text: "Reset choices"
                quiet: true
                visible: page.dirty
                enabled: !writer.running
                onClicked: page.reset()
            }
            SettingButton {
                text: page.paletteDirty ? "Apply both" : "Apply wallpaper"
                visible: page.wallpaperDirty || !page.paletteDirty
                primary: true
                enabled: page.wallpaperDirty && !!wallpaper && !writer.running
                onClicked: page.run("apply", [page.selectedPalette, page.wallpaper], "Desktop appearance updated.")
            }
        }
        SettingButton {
            text: "Apply wallpaper only"
            quiet: true
            Layout.alignment: Qt.AlignRight
            visible: page.paletteDirty && page.wallpaperDirty
            enabled: !writer.running
            onClicked: page.run("apply", [page.initialPalette, page.wallpaper], "Wallpaper updated.")
        }

        Flow {
            Layout.fillWidth: true
            spacing: 7
            Repeater {
                model: [
                    { key: "match", label: "Matches " + page.paletteName(page.selectedPalette) },
                    { key: "all", label: "All wallpapers" },
                    { key: "shikai", label: "Shikai", enabled: page.shikaiWallpapers.length > 0 }
                ]
                delegate: SettingButton {
                    required property var modelData
                    text: modelData.label
                    enabled: modelData.enabled !== false
                    primary: page.galleryFilter === modelData.key
                    onClicked: page.galleryFilter = modelData.key
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            SettingField {
                id: wallpaperSearch
                Layout.fillWidth: true
                placeholderText: "Search wallpapers"
                Accessible.name: "Search wallpapers"
            }
            SettingButton {
                text: "Clear"
                visible: wallpaperSearch.text.length > 0
                quiet: true
                onClicked: wallpaperSearch.clear()
            }
            SettingText {
                text: wallpapers.length + (wallpapers.length === 1 ? " wallpaper" : " wallpapers")
                subdued: true
                font.pixelSize: 12
                wrapMode: Text.NoWrap
            }
        }

        GridView {
            id: gallery
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(350, Math.ceil(wallpapers.length / columns) * cellHeight)
            readonly property int columns: Math.max(2, Math.floor(width / 165))
            cellWidth: width / columns
            cellHeight: 119
            visible: wallpapers.length > 0
            clip: true
            cacheBuffer: 155
            model: wallpapers
            onModelChanged: Qt.callLater(positionViewAtBeginning)
            ScrollBar.vertical: ScrollBar {}
            delegate: AbstractButton {
                id: card
                required property var modelData
                readonly property bool chosen: page.wallpaper === modelData.path
                width: gallery.cellWidth - 8
                height: gallery.cellHeight - 8
                padding: 0
                hoverEnabled: true
                Accessible.name: modelData.name + (chosen ? ", selected wallpaper" : "")
                onClicked: page.wallpaper = modelData.path
                background: Rectangle {
                    radius: 10
                    color: card.chosen ? Theme.accent : Theme.border
                    border.width: 1
                    border.color: card.visualFocus || card.hovered ? Theme.accent : color
                }
                contentItem: Item {
                    Rectangle {
                        anchors { fill: parent; margins: 3 }
                        radius: 7
                        color: Theme.raised
                    }
                    SettingText {
                        anchors.centerIn: parent
                        visible: thumbnail.status === Image.Error
                        text: "󰋩"
                        color: Theme.muted
                        font.family: Theme.iconFont
                        font.pixelSize: 24
                    }
                    Image {
                        id: thumbnail
                        anchors { fill: parent; margins: 3 }
                        opacity: status === Image.Ready ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 130 } }
                        source: app.fileUrl(card.modelData.path)
                        sourceSize.width: 350
                        asynchronous: true
                        fillMode: Image.PreserveAspectCrop
                    }
                    Rectangle {
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 3 }
                        height: 25
                        radius: 6
                        color: Qt.rgba(Theme.backdrop.r, Theme.backdrop.g, Theme.backdrop.b, .92)
                        SettingText {
                            anchors { verticalCenter: parent.verticalCenter; left: parent.left; right: parent.right; margins: 7 }
                            text: card.modelData.name
                            elide: Text.ElideRight
                            wrapMode: Text.NoWrap
                            font.pixelSize: 12
                        }
                    }
                    Rectangle {
                        visible: card.chosen
                        anchors { top: parent.top; right: parent.right; margins: 7 }
                        width: 21
                        height: 21
                        radius: 10
                        color: Theme.accent
                        SettingText { anchors.centerIn: parent; text: "✓"; color: Theme.accentText; font.weight: Font.Bold }
                    }
                }
            }
        }
        SettingText {
            visible: !reader.running && wallpapers.length === 0
            text: wallpaperSearch.text.trim() ? "No wallpapers match your search."
                : galleryFilter === "match" ? "No installed wallpapers match " + page.paletteName(page.selectedPalette) + "."
                : "No wallpapers in this collection."
            subdued: true
            Layout.fillWidth: true
        }
        SettingRow {
            visible: page.collectionIncomplete || page.downloading
            label: "ML4W wallpaper collection"
            detail: page.downloading ? "Downloading wallpapers…" : collection
                ? collection.installed + " of " + collection.total + " installed" : ""
            SettingButton {
                text: "Download missing wallpapers"
                enabled: !writer.running
                onClicked: page.download()
            }
        }
    }

    SettingCard {
        Layout.fillWidth: true
        visible: page.catalogReady && tab === "gtk"
        SettingRow {
            label: "GTK theme"
            detail: savedGtk ? "Applied theme: " + savedGtk : "Using the system default theme."
            SettingButton {
                text: "Apply GTK theme"
                primary: true
                enabled: gtkSelect.currentIndex >= 0 && gtkSelect.currentText !== savedGtk && !writer.running
                onClicked: {
                    const theme = gtkThemes[gtkSelect.currentIndex]
                    if (theme) page.run("gtk", [theme.name, theme.path], "GTK theme updated.")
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
        visible: page.catalogReady && tab === "launcher" && app.wayland
        Layout.fillWidth: true
        SettingRow {
            label: "Fuzzel"
            detail: "Follows the applied desktop palette, " + page.paletteName(initialPalette) + "."
            SettingButton {
                text: "Change desktop palette"
                onClicked: app.navigate("appearance", "desktop")
            }
        }
    }

    SettingCard {
        visible: page.catalogReady && tab === "launcher"
        Layout.fillWidth: true
        SettingRow {
            label: app.wayland ? "Rofi (DWM)" : "Rofi launcher"
            detail: savedRofi ? "Applied theme: " + app.label(savedRofi.split("/").pop().replace(/\.rasi$/, ""))
                : "Using the default Rofi theme."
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
            Layout.alignment: Qt.AlignRight
            SettingButton {
                text: "Preview Rofi"
                enabled: rofiSelect.currentIndex >= 0 && !writer.running
                onClicked: page.run("preview-rofi", [rofiThemes[rofiSelect.currentIndex].path], "")
            }
            SettingButton {
                text: "Apply Rofi theme"
                primary: true
                enabled: rofiSelect.currentIndex >= 0 && rofiThemes[rofiSelect.currentIndex]?.path !== savedRofi && !writer.running
                onClicked: page.run("rofi", [rofiThemes[rofiSelect.currentIndex].path], "Rofi theme updated.")
            }
        }
    }
}
