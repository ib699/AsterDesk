local function quote(path)
    return "'" .. path:gsub("'", "'\\''") .. "'"
end
local root = os.getenv("KESTRELDESK_DIR")
if not root then
    local config = os.getenv("XDG_CONFIG_HOME") or os.getenv("HOME") .. "/.config"
    local link = io.popen("readlink -f -- " .. quote(config .. "/hypr/hyprland.lua"), "r")
    local path = link and link:read("*l")
    if link then link:close() end
    root = path and path:match("^(.*)/config/hyprland/hyprland%.lua$")
end
assert(root, "Start this session with run-hyprland.sh or install the Hyprland config link first")
local state = (os.getenv("XDG_STATE_HOME") or os.getenv("HOME") .. "/.local/state") .. "/KestrelDesk/hyprland"
local function include(path)
    local file = io.open(path)
    if file then
        file:close()
        dofile(path)
        return true
    end
end

hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })
hl.config({
    general = { gaps_in = 0, gaps_out = 0, float_gaps = 0, border_size = 0, layout = "dwindle",
                ["col.active_border"] = "rgb(91aec9)", ["col.inactive_border"] = "rgb(353c4b)" },
    decoration = { rounding = 0, shadow = { enabled = false }, blur = { enabled = false } },
    animations = { enabled = true },
    input = { kb_layout = "us,ir", repeat_delay = 200, repeat_rate = 50, sensitivity = 0.4,
              touchpad = { tap_to_click = true, natural_scroll = true } },
    misc = { disable_hyprland_logo = true, disable_splash_rendering = true },
})
hl.animation({ leaf = "global", enabled = false })
hl.curve("quickEaseOut", { type = "bezier", points = { {0.25, 0.55}, {0.4, 1.0} } })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 1.4, bezier = "quickEaseOut", style = "popin 96%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.1, bezier = "quickEaseOut", style = "popin 97%" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 1.4, bezier = "quickEaseOut" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 1.1, bezier = "quickEaseOut" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 1.5, bezier = "quickEaseOut", style = "slidefade 6%" })
if not include(state .. "/monitors.lua") then
    hl.monitor({ output = "desc:Sharp Corporation LQ135P1JX51", mode = "preferred", position = "auto", scale = 4/3 })
end
include(state .. "/pointer.lua")
hl.window_rule({ match = { class = [[^(kestreldesk-settings\.py|io\.github\.ib699\.KestrelDeskSettings(\.Wayland)?|Gimp)$]] },
                 float = true, center = true })
hl.window_rule({ match = { class = "^(firefox|org.mozilla.firefox)$" }, workspace = "6 silent" })

local dsp = hl.dsp
local quoted = quote(root)
local function action(name)
    return dsp.exec_cmd(quoted .. "/scripts/session/hypr-action.sh " .. name)
end
local function layout(name)
    return function()
        local workspace = hl.get_active_workspace()
        if workspace then
            local next_layout = name or (workspace.tiled_layout == "monocle" and "dwindle" or "monocle")
            hl.workspace_rule({ workspace = workspace.addressable_name, layout = next_layout })
            hl.dispatch(dsp.event("kestreldesk-layout"))
        end
    end
end
local handlers = {
    terminal = dsp.exec_cmd("alacritty"), launcher = dsp.exec_cmd("rofi -show drun"),
    browser = dsp.exec_cmd("chromium"), files = dsp.exec_cmd("thunar"),
    quick = action("quick"), settings = action("settings"), appearance = action("appearance"),
    mount = action("mount"), unmount = action("unmount"), displays = action("displays"),
    screenshot = action("screenshot"), lock = action("hibernate"), keyboard = action("keyboard"),
    bar = action("bar"), restart = dsp.reload_config(), logout = dsp.exit(),
    volume_up = dsp.exec_cmd("pactl set-sink-volume @DEFAULT_AUDIO_SINK@ +5%"),
    volume_down = dsp.exec_cmd("pactl set-sink-volume @DEFAULT_AUDIO_SINK@ -5%"),
    mute = dsp.exec_cmd("pactl set-sink-mute @DEFAULT_AUDIO_SINK@ toggle"),
    bright_up = dsp.exec_cmd("brightnessctl -c backlight set +5%"),
    bright_down = dsp.exec_cmd("brightnessctl -c backlight set 5%-"),
    f7 = dsp.exec_cmd("brightnessctl -c backlight set +5%"),
    f6 = dsp.exec_cmd("brightnessctl -c backlight set 5%-"),
    close = dsp.window.close(), float = dsp.window.float({ action = "toggle" }),
    fullscreen = dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }),
    monocle = layout("monocle"), tile = layout("dwindle"), master = layout("master"), layout_toggle = layout(),
    group = dsp.group.toggle(), group_next = dsp.group.next(), group_prev = dsp.group.prev(),
    focus_next = dsp.window.cycle_next({ tiled = true }), focus_prev = dsp.window.cycle_next({ tiled = true, next = false }),
    move_next = dsp.window.swap({ next = true }), move_prev = dsp.window.swap({ prev = true }),
    workspace_next = action("next"), workspace_prev = action("prev"),
    workspace_last = dsp.focus({ workspace = "previous" }),
    monitor_next = dsp.focus({ monitor = "+1" }), monitor_prev = dsp.focus({ monitor = "-1" }),
    send_monitor_next = dsp.window.move({ monitor = "+1" }),
    send_monitor_prev = dsp.window.move({ monitor = "-1" }),
}
for i = 1, 6 do
    handlers["workspace_" .. i] = dsp.focus({ workspace = tostring(i) })
    handlers["send_" .. i] = dsp.window.move({ workspace = tostring(i), follow = false })
end
local overrides = {}
local file = io.open(state .. "/bindings.tsv")
if file then
    for line in file:lines() do
        local id, chord = line:match("^([^\t]+)\t([^\t]+)")
        if id then overrides[id] = chord end
    end
    file:close()
end
for line in io.lines(root .. "/config/hyprland/bindings.tsv") do
    local id, chord, _, description = line:match("^([^\t]+)\t([^\t]+)\t([^\t]+)\t(.+)$")
    if id then
        hl.bind(overrides[id] or chord, assert(handlers[id], id), { description = description })
    end
end
hl.on("hyprland.start", function()
    hl.dispatch(action("startup"))
end)
