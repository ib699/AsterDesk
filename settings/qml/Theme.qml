pragma Singleton
import QtQuick
import Quickshell

QtObject {
    readonly property int pageWidth: 840
    readonly property int pagePadding: 28
    readonly property int pageRightPadding: 32
    readonly property int sectionPadding: 16
    readonly property int controlWidth: 200
    readonly property int actionWidth: 132
    readonly property int actionGap: 7
    readonly property string iconFont: "JetBrainsMono Nerd Font Mono"
    readonly property string uiFont: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ? "Adwaita Sans" : iconFont
    property var colors: ({})
    readonly property color backdrop: colors.black || "#25282d"
    readonly property color panel: colors.grey || "#353c4b"
    readonly property color rail: mix(backdrop, panel, .38)
    readonly property color surface: mix(backdrop, panel, .76)
    readonly property color raised: mix(surface, text, .09)
    readonly property color border: mix(surface, text, .20)
    readonly property color text: colors.white || "#e6edf3"
    readonly property color muted: colors.muted || mix(text, backdrop, .24)
    readonly property color faint: mix(muted, backdrop, .23)
    readonly property color green: colors.green || "#a8c5b3"
    readonly property color yellow: colors.yellow || "#ebcf9c"
    readonly property color warning: colors.red || "#fca5a5"
    readonly property color danger: mix(warning, text, .22)
    property color accent: colors.accent || colors.blue || "#a8ccfa"
    readonly property color accentText: luminance(accent) > .18 ? "#090a0c" : "#ffffff"
    readonly property int motion: 160
    Behavior on accent { ColorAnimation { duration: 160 } }

    function loadPalette(contents) {
        const next = {}
        for (const line of contents.split("\n")) {
            const swatch = line.match(/^([a-z_][a-z0-9_]*)=(#[0-9a-f]{6})\s*$/i)
            if (swatch) next[swatch[1]] = swatch[2]
        }
        colors = next
    }

    function mix(from, to, weight) {
        return Qt.rgba(from.r + (to.r - from.r) * weight,
            from.g + (to.g - from.g) * weight,
            from.b + (to.b - from.b) * weight, 1)
    }

    function luminance(color) {
        function channel(value) {
            return value <= .04045 ? value / 12.92 : Math.pow((value + .055) / 1.055, 2.4)
        }
        return .2126 * channel(color.r) + .7152 * channel(color.g) + .0722 * channel(color.b)
    }
}
