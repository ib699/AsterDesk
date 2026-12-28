pragma Singleton
import QtQuick
import Quickshell

QtObject {
    readonly property string iconFont: "JetBrainsMono Nerd Font Mono"
    readonly property string uiFont: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ? "Adwaita Sans" : iconFont
    property color accent: "#b9d1c4"
    readonly property color backdrop: "#161b1f"
    readonly property color rail: "#1d2428"
    readonly property color surface: "#222b30"
    readonly property color raised: "#2b373d"
    readonly property color border: "#3a484e"
    readonly property color text: "#eef3f1"
    readonly property color muted: "#a9b8bb"
    readonly property color faint: "#788a90"
    readonly property color danger: "#ffb4ad"
    readonly property color accentText: "#14201c"
    readonly property int motion: 160
    Behavior on accent { ColorAnimation { duration: 200 } }
}
