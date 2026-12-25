local Hub = use("hub")
local Guard = use("guard")
local Theme = use("theme")
local Util = use("util")
local Env = use("env")
local Builder = use("builder")
local Level = use("level")

local Emberpine = {
    Version = "@@VERSION@@",
    License = "Emberpine, Copyright (c) 2026 Pops, MIT License. "
        .. "Icons: Lucide (ISC License, Copyright (c) Lucide Icons and Contributors; parts from Feather, MIT License, Copyright (c) Cole Bemis). "
        .. "Icon ids: Fluent (MIT License, Copyright (c) 2023 dawid). "
        .. "Full texts: https://github.com/LostMorality/Emberpine",
    Player = Env.Player,
    Short = Util.Short,
    Commas = Util.Commas,
    Time = Util.Time,
    Clock = Util.Clock,
    Themes = Theme.Order,
}

function Emberpine.new(options)
    return Guard.Wrap(Level.Run(Hub.new, options))
end

Emberpine.Window = Emberpine.new

function Emberpine.Obsidian()
    local Obsidian = use("obsidian")
    return Level.Run(Obsidian.Library), Level.Run(Obsidian.SaveManager), Level.Run(Obsidian.ThemeManager)
end

function Emberpine.BuildTime()
    return Builder.Worst, Builder.Idle()
end

return Emberpine
