local Safe = use("safe")

local Theme = {
    Order = { "Pine", "Clay", "Black", "Violet", "Harbor", "Plum", "Slate", "Contrast" },
    Name = "Pine",
    Visibility = 1,
    Motion = true,
    Scopes = {},
    Listeners = {},
}

local roles = { "bg", "rail", "surf", "raise", "line", "text", "dim", "lamp", "ink", "bad", "good" }

local sets = {
    Pine = "0f1715 121c19 182420 22322c 2c3e37 e9f0ea a3b6ab ffb26b 2a1605 ff8a92 86d6a4",
    Clay = "1f1e1d 262624 30302e 3d3d3a 4a4945 faf9f5 bfbcb0 e08b6c 2b1108 f77f95 9ccb94",
    Black = "000000 000000 0c0c0d 1c1c1f 2b2b2f ededf0 a4a4ac e4e4ea 0a0a0b ff7d85 7fd6a0",
    Violet = "0f0f0f 131313 1a1a1c 27272b 34343a f2f2f5 a9a9b3 a58bff 150a33 ff8a92 86d6a4",
    Harbor = "0e151d 111a24 17222e 21303f 2c3e50 e8eef4 9fb1c2 7fd0e8 06222b ff8a92 86d6a4",
    Plum = "17121a 1c1620 251d2a 33283a 42344a f1eaf3 b8a8be c5b0ff 1c0f3d ff8a92 86d6a4",
    Slate = "131416 18191c 202225 2d3034 3b3f44 eeeff1 adb1b7 b9e07a 1a2606 ff8a92 7fd1c0",
    Contrast = "000000 000000 101010 262626 6a6a6a ffffff dadada ffe14d 000000 ff9aa1 8ff0b0",
}

local function parse(line)
    local colors, index = {}, 0
    for hex in line:gmatch("%x+") do
        index += 1
        colors[roles[index]] = Color3.fromHex(hex)
    end
    return colors
end

Theme.Sets = {}
for name, line in sets do
    Theme.Sets[name] = parse(line)
end
Theme.Colors = Theme.Sets.Pine

local function channel(value)
    return value <= 0.03928 and value / 12.92 or ((value + 0.055) / 1.055) ^ 2.4
end

local function luminance(color)
    return 0.2126 * channel(color.R) + 0.7152 * channel(color.G) + 0.0722 * channel(color.B)
end

function Theme.Contrast(a, b)
    local first, second = luminance(a), luminance(b)
    return (math.max(first, second) + 0.05) / (math.min(first, second) + 0.05)
end

local white, black = Color3.new(1, 1, 1), Color3.new()

local function opposite(back)
    return Theme.Contrast(white, back) > Theme.Contrast(black, back) and white or black
end

local function readable(color, back)
    local toward = opposite(back)
    local fixed = color
    for step = 0, 20 do
        fixed = color:Lerp(toward, step / 20)
        if Theme.Contrast(fixed, back) >= 4.5 then
            break
        end
    end
    return fixed
end

local function color(value, fallback, part)
    if value == nil then
        return fallback
    end
    if typeof(value) == "Color3" then
        return value
    end
    local ok, made = pcall(Color3.fromHex, value)
    if not ok then
        error(('Emberpine: the theme color %s should look like "ff8800"'):format(part), 0)
    end
    return made
end

function Theme.Make(name, seed)
    local back = color(seed.Back, Theme.Sets.Pine.bg, "Back")
    local accent = color(seed.Accent, Theme.Sets.Pine.lamp, "Accent")
    local light = luminance(back) < 0.2
    local text = color(seed.Text, Color3.fromHex(light and "f2f2f5" or "17181a"), "Text")
    local surf = back:Lerp(text, 0.05)
    local lamp = readable(accent, surf)
    Theme.Sets[name] = {
        bg = back,
        rail = back:Lerp(text, 0.02),
        surf = surf,
        raise = back:Lerp(text, 0.12),
        line = back:Lerp(text, 0.18),
        text = readable(text, surf),
        dim = readable(back:Lerp(text, 0.65), surf),
        lamp = lamp,
        ink = opposite(lamp),
        bad = readable(Color3.fromHex("ff8a92"), surf),
        good = readable(Color3.fromHex("86d6a4"), surf),
    }
    if not table.find(Theme.Order, name) then
        table.insert(Theme.Order, name)
    end
    return name
end

function Theme.Apply(entry)
    local props = {}
    for property, role in entry[2] do
        props[property] = Theme.Colors[role]
    end
    if entry[3] then
        props.BackgroundTransparency = (1 - Theme.Visibility) * entry[3]
    end
    Safe.Fill(entry[1], props)
end

local function blend()
    local colors = table.clone(Theme.Sets[Theme.Name])
    if Theme.Accent then
        colors.lamp = readable(Theme.Accent, colors.surf)
        colors.ink = opposite(colors.lamp)
    end
    local lift = math.clamp((0.9 - Theme.Visibility) * 1.6, 0, 1)
    for _, role in { "dim", "bad", "good" } do
        colors[role] = colors[role]:Lerp(colors.text, role == "dim" and lift or lift * 0.4)
    end
    Theme.Colors = colors
end

function Theme.Repaint()
    for scope in Theme.Scopes do
        for _, entry in scope.Painted do
            Theme.Apply(entry)
        end
    end
    for listener in table.clone(Theme.Listeners) do
        listener()
    end
end

function Theme.Use(name, accent)
    if not Theme.Sets[name] then
        return false
    end
    Theme.Accent = accent and Color3.fromHex(accent) or nil
    Theme.Name = name
    blend()
    Theme.Repaint()
    return true
end

function Theme.Fade(visibility)
    Theme.Visibility = math.clamp(visibility, 0, 1)
    blend()
    Theme.Repaint()
end

function Theme.Hex(role)
    return "#" .. Theme.Colors[role]:ToHex()
end

return Theme
