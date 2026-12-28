.pragma library

const masks = { ALT: "Mod1Mask", CTRL: "ControlMask", SHIFT: "ShiftMask", SUPER: "Mod4Mask" }

function parts(value) {
    return value.split("+").map(part => part.trim())
}
function normalized(value) {
    let fields = parts(value)
    let key = fields.pop()
    fields = fields.map(flag => flag.toUpperCase())
    if (/^[A-Z]$/.test(key)) key = key.toLowerCase()
    if (/^f[0-9]+$/i.test(key)) key = key.toUpperCase()
    return Object.keys(masks).filter(name => fields.includes(name)).concat(key).join(" + ")
}
function hyprRows(content) {
    return content.trim().split("\n").filter(Boolean).map(line => {
        let [id, key, category, label] = line.split("\t")
        return {id, key: normalized(key), category, label}
    })
}
function maskC(source) {
    return source.replace(/\/\*[\s\S]*?\*\/|\/\/[^\n]*|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'/g, match => match.replace(/[^\n]/g, " "))
}
function unmaskModifiers(value, aliases, seen) {
    seen = seen || []
    const resolved = []
    for (const piece of value.replace(/[()]/g, "").split("|")) {
        const token = piece.trim()
        if (token in aliases && !seen.includes(token))
            resolved.push(...unmaskModifiers(aliases[token], aliases, seen.concat(token)))
        else if (token !== "0" && token) resolved.push(token)
    }
    return resolved
}
function translateC(modifier, key, aliases) {
    const flags = unmaskModifiers(modifier, aliases)
    const result = flags.map(flag => Object.keys(masks).find(name => masks[name] === flag) || flag)
    const name = key.startsWith("XF86XK_") ? "XF86" + key.slice(7) : key.replace(/^XK_/, "")
    return result.concat(name).join(" + ")
}
function sourceKey(key) {
    const fields = parts(key)
    const symbol = fields.pop()
    return [fields.map(flag => masks[flag] || flag).join("|") || "0",
            symbol.startsWith("XF86") ? "XF86XK_" + symbol.slice(4) : "XK_" + symbol]
}
function describe(handler, body, tag) {
    if (tag !== undefined) {
        const labels = {view: "View workspace", toggleview: "Toggle workspace visibility",
                        tag: "Move window to workspace", toggletag: "Toggle workspace on window"}
        return ["Workspaces", (labels[handler] || handler) + " " + (Number(tag) + 1)]
    }
    if (handler === "spawn") {
        const extract = [
            [/downvol|upvol|mutevol|light_up|light_down/, "Audio & brightness", ""],
            [/settings\/run\.sh/, "Session & desktop", "Open AsterDesk Settings"],
            [/theme-menu\.sh/, "Session & desktop", "Open Appearance"],
            [/toggle-keyboard|langcmd/, "Session & desktop", "Switch keyboard language"],
            [/lockcmd/, "Session & desktop", "Lock and hibernate"],
            [/killall/, "Session & desktop", "End the session"],
            [/displays\.sh/, "Displays", "Refresh display layout"],
            [/usb-media\.sh.*unmount/, "Apps & tools", "Unmount USB drive"],
            [/usb-media\.sh.*mount/, "Apps & tools", "Mount USB drive"],
            [/screenshotcmd/, "Apps & tools", "Take a screenshot"],
            [/rofi/, "Apps & tools", "Open application launcher"],
            [/chromium/, "Apps & tools", "Open Chromium"],
            [/thunar/, "Apps & tools", "Open file manager"],
            [/alacritty/, "Apps & tools", "Open terminal"],
            [/stashd/, "Apps & tools", "Open clipboard history"]
        ]
        for (const [pattern, category, brief] of extract) {
            if (pattern.test(body)) return [category, brief || body.match(pattern)[0].replace("_", " ")]
        }
        const command = body.match(/\.v\s*=\s*(\w+)|SHCMD\("([^"]*)/)
        return ["Apps & tools", command ? command[1] || command[2] : "Run command"]
    }
    if (/gap|layout|tabmode|setmfact|setcfact|incnmaster/.test(handler)) return ["Layouts & gaps", handler]
    if (/focusmon|tagmon/.test(handler)) return ["Displays", handler === "focusmon" ? "Focus display" : "Move window to display"]
    if (/^view$|^tag$|shiftview/.test(handler)) return ["Workspaces", handler]
    if (/togglebar|togglequicksettings|restart/.test(handler)) return ["Session & desktop", handler]
    return ["Windows", handler]
}
function entries(source, offset, aliases, macro) {
    const text = maskC(source)
    const rows = []
    let depth = 0, begin = 0
    for (let i = 0; i < text.length; ++i) {
        if (text[i] === "{") {
            if (!depth) begin = i
            ++depth
        } else if (text[i] === "}" && depth > 0 && --depth === 0) {
            const prefix = text.slice(begin + 1, i).match(/^(\s*)([^,]+),\s*([a-zA-Z0-9_]+)\s*,\s*([a-zA-Z0-9_]+)\s*,/)
            if (!prefix) continue
            const [, whitespace, mod, key, handler] = prefix
            const start = begin + 1 + whitespace.length
            const end = begin + 1 + prefix[0].indexOf(key, whitespace.length + mod.length + 1) + key.length
            const body = source.slice(begin, i + 1)
            const workspace = macro ? macro.tag : body.match(/\.ui\s*=\s*1\s*<<\s*(\d+)/)?.[1]
            const [category, label] = describe(handler, body, workspace)
            rows.push({
                id: String(offset + start) + (macro ? "/" + start : ""),
                key: translateC(mod, key, aliases), category, label, start: offset + start, end: offset + end,
                macro, localStart: start, localEnd: end
            })
        }
    }
    return rows
}
function dwmRows(source) {
    const masked = maskC(source)
    const declaration = /static\s+(?:const\s+)?Key\s+keys\s*\[\s*\]\s*=\s*\{/.exec(masked)
    if (!declaration) return []
    const offset = declaration.index + declaration[0].length
    const end = masked.indexOf("\n};", offset)
    if (end < 0) return []
    const text = source.slice(offset, end)
    const ctext = masked.slice(offset, end)
    const aliases = {}
    const definitions = /^[ \t]*#define[ \t]+([a-zA-Z_]\w*)[ \t]+([A-Za-z0-9_|() \t]+)$/gm
    const head = source.slice(0, offset)
    let token
    while ((token = definitions.exec(head)) !== null) aliases[token[1]] = token[2]
    const rows = entries(text, offset, aliases, null)
    const definition = /^[ \t]*#define[ \t]+TAGKEYS\([^)]*\)[ \t]*\\\n((?:.*\\\n)*[^\n]*)/m.exec(source)
    if (!definition) return rows
    const calls = /\bTAGKEYS\s*\(\s*([a-zA-Z0-9_]+)\s*,\s*(\d+)\s*\)/g
    let call
    while ((call = calls.exec(ctext)) !== null) {
        const expanded = definition[1].replace(/\\\n/g, "\n").replace(/\bKEY\b/g, call[1]).replace(/\bTAG\b/g, call[2]).trim()
        const macro = { start: offset + call.index, end: offset + call.index + call[0].length, source: expanded, tag: call[2] }
        rows.push(...entries(expanded, macro.start, aliases, macro))
    }
    return rows.sort((a, b) => a.start - b.start)
}
function replace(source, edits) {
    for (const edit of edits.sort((a, b) => b.start - a.start))
        source = source.slice(0, edit.start) + edit.value + source.slice(edit.end)
    return source
}
function renderDwm(source, rows, edits) {
    const direct = [], macros = new Map()
    for (const row of rows) {
        if (!edits[row.id]) continue
        const value = sourceKey(edits[row.id]).join(", ")
        if (row.macro) {
            if (!macros.has(row.macro.start)) macros.set(row.macro.start, { macro: row.macro, edits: [] })
            macros.get(row.macro.start).edits.push({start: row.localStart, end: row.localEnd, value})
        } else direct.push({start: row.start, end: row.end, value})
    }
    for (const { macro, edits } of macros.values())
        direct.push({start: macro.start, end: macro.end, value: replace(macro.source, edits)})
    return replace(source, direct)
}
