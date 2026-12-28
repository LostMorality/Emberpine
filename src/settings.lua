local Env = use("env")
local Screen = use("screen")
local Fit = use("fit")
local Theme = use("theme")
local Util = use("util")
local Report = use("report")

local Settings = {}

local function said(hub)
    return function(ok, problem, done)
        if ok then
            hub:Say(done, nil, "good", 2)
        else
            hub:Say("That did not work", problem, "bad")
        end
    end
end

local function summary(count, on)
    local text = count == 1 and "1 setting changes." or count .. " settings change."
    if #on == 0 then
        return text
    end
    local risky, safe = {}, {}
    for _, item in on do
        table.insert(item.Options.Risk and risky or safe, item.Text .. (item.Options.Risk and " (Risky)" or ""))
    end
    local names = table.move(safe, 1, #safe, #risky + 1, table.clone(risky))
    local shown = table.concat(names, ", ", 1, math.min(5, #names))
    if #names > 5 then
        shown ..= (" and %d more"):format(#names - 5)
        if #risky > 5 then
            shown ..= (" (%d of them risky)"):format(#risky - 5)
        end
    end
    return text .. "\nTurns on: " .. shown
end

local function saving(hub, tab)
    local config = hub.Config
    local configs = tab:Section("Configs", "Left")
    local list = configs:Pick("Config", {
        Id = "Emberpine.Config",
        Empty = "No config",
        Optional = false,
        Save = false,
        Tip = "Pick a saved setup to load it.",
        Values = config:List(),
    })
    local name =
        configs:Text("Name", { Id = "Emberpine.Name", Empty = "New name", Max = 32, Save = false, Tip = "Type a name, then press Save." })
    local save = configs:Button("Save", { Half = true, Tip = "Saves your setup. Uses the name above if you typed one." })
    local load = configs:Button("Load Again", { Half = true, Tip = "Goes back to the last save." })
    local start =
        configs:Toggle("Load On Start", { Id = "Emberpine.Start", Save = false, Tip = "Uses this config every time the script runs." })
    local auto = configs:Toggle(
        "Save By Itself",
        { Default = config.Meta.Auto ~= false, Id = "Emberpine.Auto", Save = false, Tip = "Saves a moment after you change something." }
    )
    local remove = configs:Button("Hold to Delete", { Confirm = true, Tip = "Deletes this config for good." })

    local busy, back = false, nil
    local say = said(hub)
    local sync
    local function loaded(kept, text, made)
        if hub.Closed then
            return
        end
        if back then
            back:Close()
        end
        back = hub:Say(text, {
            Always = true,
            Button = "Undo",
            Kind = "good",
            Pressed = function()
                local ok, problem = config:Return(kept)
                if ok and made and made ~= kept.Current then
                    ok, problem = config:Delete(made)
                end
                say(ok, problem, "Undone")
            end,
        })
    end
    function sync()
        busy = true
        local names = config:List()
        if config.Current and not table.find(names, config.Current) then
            table.insert(names, config.Current)
        end
        list.Values = names
        list.Value = config.Current or ""
        list:Refresh()
        start:Set(config.Current ~= nil and config.Meta.Start == config.Current)
        busy = false
        local reason = not config.Usable and "This executor cannot save files" or nil
        for _, item in { list, name, save, load, start, auto, remove } do
            if item.Locked ~= reason then
                item:Lock(reason)
            end
        end
    end
    list:On(function(value)
        if not busy and value ~= "" and value ~= config.Current then
            local kept = config:Keep()
            local ok, problem = config:Load(value)
            if ok then
                loaded(kept, "Loaded " .. value)
            else
                say(ok, problem)
            end
            sync()
        end
    end)
    save.Options.Pressed = function()
        local typed = Util.FileName(name.Value)
        if typed == "" and name.Value:find("%S") then
            say(false, "Use plain letters or numbers in the name")
            return
        end
        local ok, problem = config:Save(typed ~= "" and typed or nil)
        name:Set("")
        say(ok, problem, "Saved " .. tostring(config.Current))
    end
    load.Options.Pressed = function()
        local current = config.Current
        if not current then
            say(false, "Pick a config first")
            return
        end
        local kept = config:Keep()
        config.Dirty = false
        local ok, problem = config:Load(current)
        if ok then
            loaded(kept, "Loaded " .. current)
        else
            say(ok, problem)
        end
    end
    start:On(function(on)
        if busy then
            return
        end
        if on and not config.Current then
            say(false, "Save a config first")
            sync()
            return
        end
        if on then
            config.Meta.Start = config.Current
        elseif config.Meta.Start == config.Current then
            config.Meta.Start = nil
        end
        config.Meta.Used = true
        config:SaveMeta()
    end)
    auto:On(function(on)
        config.Meta.Auto = on
        config:SaveMeta()
        if on and config.Dirty then
            config:Flush()
        end
    end)
    remove.Options.Pressed = function()
        if not config.Current then
            say(false, "Pick a config first")
            return
        end
        local gone = config.Current
        local ok, problem = config:Delete(gone)
        say(ok, problem, "Deleted " .. gone)
    end
    hub:Listen("config", hub.Scope, sync)

    local share = tab:Section("Share", "Left")
    share:Button("Copy Share Code", {
        Tip = "Lets a friend paste your setup.",
        Pressed = function()
            say(Env.Copy(config:Share()), "This executor cannot copy", "Copied")
        end,
    })
    local code = share:Text(
        "Paste Code",
        { Empty = "Paste here", Id = "Emberpine.Code", Max = 100000, Save = false, Tip = "Paste a friend's code and press Enter." }
    )
    local asking = false
    code:On(function(text)
        if text == "" then
            return
        end
        code:Set("")
        if asking then
            return
        end
        local ok, map, _, keys = config:Open(text)
        if not ok then
            say(false, map)
            return
        end
        local count, on = config:Compare(map, keys)
        if count > 0 then
            asking = true
            local answer = hub:Ask({
                No = "Cancel",
                Text = summary(count, on),
                Title = "Use this shared setup?",
                Yes = "Use It",
            })
            asking = false
            if answer ~= "Use It" or hub.Closed then
                return
            end
        end
        local kept = config:Keep()
        local done, problem = config:Import(text)
        if done then
            loaded(kept, "Loaded the shared setup", config.Current)
        else
            say(done, problem)
        end
    end)
end

local function server(hub, tab)
    local config = hub.Config
    local box = tab:Section("Server", "Left")
    local file = hub.Options.Script
    local queued = false
    if file then
        local again = box:Toggle("Run After Teleport", {
            Default = config.Meta.Again == true,
            Id = "Emberpine.Again",
            Save = false,
            Tip = "Starts this script again when the game moves you.",
        })
        again:On(function(on)
            config.Meta.Again = on
            config:SaveMeta()
        end)
        if type(Env.Queue()) ~= "function" or not Env.Files then
            again:Lock("This executor cannot do that")
        elseif not Env.Has(file) then
            again:Lock("Cannot find " .. file)
        end
    end
    if Env.Player and Env.Player.OnTeleport then
        hub.Scope:Connect(Env.Player.OnTeleport, function()
            local again = hub.Items["Emberpine.Again"]
            if queued or not again or again.Locked or not again.Value then
                return
            end
            local line = "if not game:IsLoaded() then game.Loaded:Wait() end loadstring(readfile(%q))()"
            local ok, problem = pcall(Env.Queue(), line:format(file))
            queued = ok
            if not ok then
                hub:Log("Run After Teleport: " .. tostring(problem))
            end
        end)
    end
    if Env.Teleport then
        hub.Scope:Connect(Env.Teleport.TeleportInitFailed, function(player, _, message)
            if player == Env.Player then
                hub:Say("Teleport failed", tostring(message or ""), "bad")
            end
        end)
    end
    box:Button("Copy Server", {
        Tip = "Copies a line that joins this server. Send it to a friend.",
        Pressed = function()
            local line = ('game:GetService("TeleportService"):TeleportToPlaceInstance(%.0f, "%s")'):format(game.PlaceId, game.JobId)
            hub:Say(Env.Copy(line) and "Copied" or "This executor cannot copy", nil, "good", 2)
        end,
    })
    box:Button("Hold to Rejoin", {
        Confirm = true,
        Tip = "Leaves and joins this server again.",
        Pressed = function()
            config:Flush()
            local ok, problem = pcall(function()
                if #Env.Players:GetPlayers() > 1 then
                    Env.Teleport:TeleportToPlaceInstance(game.PlaceId, game.JobId, Env.Player)
                else
                    Env.Teleport:Teleport(game.PlaceId, Env.Player)
                end
            end)
            if not ok then
                hub:Say("Could not rejoin", tostring(problem), "bad")
            end
        end,
    })
end

local function accent(look)
    return look.Accent and Color3.fromHex(look.Accent) or Theme.Sets[look.Theme].lamp
end

function Settings.Build(hub)
    local tab = hub:Tab("Settings", "settings", { Last = true })
    hub.SettingsTab = tab
    local config, look = hub.Config, hub.Look

    if hub.Options.Configs ~= false then
        saving(hub, tab)
    end
    local style = tab:Section("Look", "Right")
    local theme = style:Pick(
        "Theme",
        { Default = look.Theme, Id = "Emberpine.Theme", Save = false, Tip = "Changes every color.", Values = Theme.Order }
    )
    local set = theme.Set
    theme.Set = function(self, value)
        local changed = set(self, value)
        if not changed and value == self.Value then
            hub:SetLook("Theme", value)
        end
        return changed
    end
    local function follow()
        look.Theme = Theme.Name
        if theme.Value ~= Theme.Name and table.find(theme.Values, Theme.Name) then
            theme.Value = Theme.Name
            if not hub.Started then
                theme.Default = theme.Value
            end
            theme:Refresh()
        end
    end
    Theme.Listeners[follow] = true
    hub.Scope:Add(function()
        Theme.Listeners[follow] = nil
    end)
    theme:On(function(value)
        hub:SetLook("Theme", value)
    end)
    style
        :Color("Your Color", {
            Default = accent(look),
            Id = "Emberpine.Accent",
            Save = false,
            Tip = "Recolors switches and sliders. Pick a theme to undo it.",
        })
        :On(function(value)
            hub:SetLook("Accent", value:ToHex())
        end)
    local visible = style:Slider("Window Visibility", {
        Default = look.Visibility,
        Id = "Emberpine.Visibility",
        Max = 100,
        Min = 30,
        Save = false,
        Tip = "Lower shows more of the game behind the menu.",
        Unit = "%",
    })
    visible:On(function(value)
        hub:SetLook("Visibility", value)
    end)
    local function scale(name, id, low, high, tip)
        local item = style:Slider(name, {
            Default = look[id],
            Id = "Emberpine." .. id,
            Max = high,
            Min = low,
            Save = false,
            Tip = tip,
            Unit = "%",
        })
        local old = item.Set
        item.Set = function(self, value)
            return old(self, Fit.Percent(value, low, high) or value)
        end
        item.Let = function(value)
            hub:SetLook(id, value)
        end
        item:On(function(value)
            if not item.Held then
                hub:SetLook(id, value)
            end
        end)
    end
    scale("Menu Size", "Size", 60, 150, "Makes the whole menu smaller or bigger. Let go to see it.")
    scale("Text Size", "Text", 70, 160, "Makes only the text smaller or bigger. Let go to see it.")
    style
        :Toggle("Animations", { Default = look.Motion, Id = "Emberpine.Motion", Save = false, Tip = "Small slides and fades." })
        :On(function(on)
            hub:SetLook("Motion", on)
        end)
    local loose = style:Toggle("Drag Off Screen", {
        Default = look.OffScreen,
        Id = "Emberpine.OffScreen",
        Save = false,
        Tip = "Lets the menu hang off the sides and the bottom.",
    })
    loose:On(function(on)
        hub:SetLook("OffScreen", on)
    end)
    loose:Show(not Screen.Phone)

    local menu = tab:Section("Menu", "Right")
    local key = menu:Key("Open Menu", {
        Default = look.Key,
        Id = "Emberpine.Key",
        KeysOnly = look.Key:sub(1, 5) ~= "Mouse",
        Save = false,
        Tip = "Click, then press a new key.",
    })
    key:On(function(value)
        if value == "None" then
            key:Set(look.Key)
        else
            hub:SetLook("Key", value)
        end
    end)
    if not hub.Old then
        local pause = menu:Toggle("Pause Everything", {
            Id = "Emberpine.Pause",
            Key = look.Pause or true,
            Save = false,
            Tip = "Turns off what is on. Switch it back to go on.",
        })
        pause:On(function(on)
            hub:Pause(on)
        end)
        pause.KeyItem:On(function()
            local own = pause.KeyItem
            hub:SetLook("Pause", own.Value ~= "None" and own:Saved() or nil)
        end)
    end
    menu
        :Toggle(
            "Side List",
            { Default = look.List, Id = "Emberpine.List", Save = false, Tip = "Shows what is on while the menu is hidden." }
        )
        :On(function(on)
            hub:SetLook("List", on)
        end)
    menu
        :Toggle(
            "Messages",
            { Default = look.Messages, Id = "Emberpine.Messages", Save = false, Tip = "Small pop-ups. Problems always show." }
        )
        :On(function(on)
            hub:SetLook("Messages", on)
        end)
    menu:Toggle("Tooltips", { Default = look.Tips, Id = "Emberpine.Tips", Save = false, Tip = "These little boxes." }):On(function(on)
        hub:SetLook("Tips", on)
    end)
    menu:Button("Center", {
        Half = true,
        Tip = "Puts the menu back in the middle.",
        Pressed = function()
            hub.Window.Slip = 0
            hub:SetLook("Dock", nil)
            hub:SetLook("Place", nil)
            hub:Signal("look")
        end,
    })
    menu:Button("Copy Log", {
        Half = true,
        Tip = "Copies recent errors, for asking for help.",
        Pressed = function()
            said(hub)(Env.Copy(Report.Text(hub)), "This executor cannot copy", "Copied")
        end,
    })
    menu:Button("Hold to Unload", {
        Confirm = true,
        Tip = "Turns everything off and removes the menu.",
        Pressed = function()
            hub:Unload()
        end,
    })

    if hub.Options.Server ~= false then
        server(hub, tab)
    end

    hub:Listen("look", hub.Scope, function()
        loose:Show(not Screen.Phone)
        for _, name in { "Theme", "Accent", "Visibility", "Size", "Text", "Motion", "Key", "List", "Messages", "Tips", "OffScreen" } do
            local item, value = hub.Items["Emberpine." .. name], hub.Look[name]
            if name == "Accent" then
                value = accent(hub.Look)
            end
            if name == "Theme" and not table.find(item.Values, value) then
                item:SetValues(Theme.Order)
            end
            if not item.Held and item.Value ~= value and item:Assign(value) then
                if not hub.Started then
                    item.Default = item:Saved()
                end
                item:Refresh()
            end
        end
    end)
end

return Settings
