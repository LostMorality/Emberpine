local Env = use("env")
local Scope = use("scope")
local Item = use("item")
local Config = use("config")
local Theme = use("theme")
local Screen = use("screen")
local Util = use("util")
local Window = use("window")
local Dock = use("dock")
local Toast = use("toast")
local Tip = use("tip")
local Attach = use("attach")
local Settings = use("settings")
local Section = use("section")
local Dialog = use("dialog")

local Hub = {}

Hub.__index = Hub
local live = {}
local shared = { "Theme", "Accent", "Visibility", "Motion" }
Hub.Guarded = "hub"

local function running()
    local store = Env.Shared.EmberpineHubs
    if type(store) ~= "table" then
        store = {}
        Env.Shared.EmberpineHubs = store
    end
    return store
end

local known = {
    "About",
    "Bar",
    "Configs",
    "Height",
    "Id",
    "Name",
    "OpenKey",
    "Renamed",
    "Save",
    "Script",
    "Server",
    "Settings",
    "SideList",
    "Size",
    "StartHidden",
    "Theme",
    "Title",
    "Version",
    "Visibility",
    "Width",
}

local function openKey(value)
    if typeof(value) == "EnumItem" then
        value = value.Name
    end
    if value == "MouseButton2" or value == "MouseButton3" then
        return value
    end
    local ok, key = pcall(function()
        return Enum.KeyCode[value]
    end)
    return type(value) == "string" and ok and key and value ~= "Unknown" and value or nil
end

local function pressed(input)
    local kind = input.UserInputType
    if kind == Enum.UserInputType.MouseButton2 or kind == Enum.UserInputType.MouseButton3 then
        return kind.Name
    end
    return kind == Enum.UserInputType.Keyboard and input.KeyCode.Name or nil
end

local function look(saved)
    local picked = {}
    if type(saved) ~= "table" then
        return picked
    end
    if Theme.Sets[saved.Theme] then
        picked.Theme = saved.Theme
    end
    if saved.Theme == picked.Theme and type(saved.Accent) == "string" and saved.Accent:match("^%x%x%x%x%x%x$") then
        picked.Accent = saved.Accent
    end
    picked.Visibility = tonumber(saved.Visibility)
    if saved.Size == "S" or saved.Size == "M" or saved.Size == "L" then
        picked.Size = saved.Size
    end
    picked.Key = openKey(saved.Key)
    for _, name in { "List", "Tips", "Messages", "Motion" } do
        if type(saved[name]) == "boolean" then
            picked[name] = saved[name]
        end
    end
    for _, name in { "Place", "Dock" } do
        local place = saved[name]
        if type(place) == "table" and tonumber(place.X) and tonumber(place.Y) then
            picked[name] = place
        end
    end
    return picked
end

function Hub.new(options)
    if type(options) == "string" then
        options = { Title = options }
    end
    options = options or {}
    assert(type(options) == "table", "Emberpine.new needs a name or a table of options")
    options = table.clone(options)
    local title = tostring(options.Title or options.Name or options.Id or "Emberpine")
    local full = tostring(options.Id or title)
    local id = Util.FileName(full):gsub(" ", "")
    if #full:gsub("[^%w%-_ ]", "") > 32 or full:find("[\128-\255]") then
        id = id:sub(1, 23) .. "-" .. Util.Mark(full)
    end
    assert(id ~= "", "Emberpine.new needs an Id or Title with letters in it")

    local old = running()[id]
    if old then
        local ok, problem = pcall(old)
        if not ok then
            warn("Emberpine: the old copy did not close cleanly: " .. tostring(problem))
        end
    end

    local hub = setmetatable({
        Id = id,
        Title = title,
        Options = options,
        Scope = Scope.new(),
        Items = {},
        Order = {},
        Tabs = {},
        Logs = {},
        History = {},
        Signals = {},
        CloseList = {},
        Look = {},
        Panels = {},
        Started = false,
        Closed = false,
        Open = options.StartHidden ~= true,
    }, Hub)

    hub.Shut = function()
        hub:Unload()
    end
    running()[id] = hub.Shut

    hub.Config = Config.new(hub, "Emberpine/" .. id)
    if type(options.Theme) == "table" then
        options.Theme = Theme.Make("Custom", options.Theme)
    end
    local saved = look(hub.Config.Meta.Look)
    for _, other in live do
        for _, name in shared do
            if other.Picked[name] ~= nil then
                saved[name] = other.Picked[name]
                if name == "Theme" then
                    saved.Accent = nil
                end
            end
        end
    end
    hub.Picked = saved
    hub.Look = {
        Theme = saved.Theme or Theme.Sets[options.Theme] and options.Theme or "Pine",
        Accent = saved.Accent,
        Visibility = math.clamp(saved.Visibility or tonumber(options.Visibility) or 100, 30, 100),
        Size = saved.Size or table.find({ "S", "M", "L" }, options.Size) and options.Size or "M",
        Key = saved.Key or openKey(options.OpenKey) or "RightControl",
        List = if saved.List ~= nil then saved.List else options.SideList ~= false,
        Tips = saved.Tips ~= false,
        Messages = saved.Messages ~= false,
        Motion = saved.Motion ~= false,
        Place = saved.Place,
        Dock = saved.Dock,
    }
    for name in options do
        if not table.find(known, name) then
            local near = Util.Closest(name, known)
            hub:Warn(("Emberpine.new has no option %q.%s"):format(tostring(name), near and (" Did you mean %q?"):format(near) or ""))
        end
    end
    if options.Theme ~= nil and not Theme.Sets[options.Theme] then
        local near = Util.Closest(options.Theme, Theme.Order)
        hub:Warn(("there is no theme called %q.%s"):format(tostring(options.Theme), near and (" Did you mean %q?"):format(near) or ""))
    end
    if options.Size ~= nil and options.Size ~= "S" and options.Size ~= "M" and options.Size ~= "L" then
        hub:Warn('Size is "S", "M" or "L"')
    end
    if options.OpenKey ~= nil and not openKey(options.OpenKey) then
        hub:Warn(("there is no key called %q, so the menu opens with %s"):format(tostring(options.OpenKey), hub.Look.Key))
    end
    Theme.Motion = hub.Look.Motion
    Theme.Use(hub.Look.Theme, hub.Look.Accent)
    Theme.Fade(hub.Look.Visibility / 100)
    for _, other in live do
        for _, name in shared do
            other.Look[name] = hub.Look[name]
        end
        other:Signal("look")
    end
    table.insert(live, hub)
    hub.Scope:Add(function()
        table.remove(live, table.find(live, hub))
    end)
    Screen.Start(Scope.new(hub.Scope))

    hub.Gui = hub.Scope:Make("ScreenGui", {
        Name = Env.Name(),
        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        DisplayOrder = 900,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    })
    Env.Place(hub.Gui)
    hub.Scope:Connect(hub.Gui:GetPropertyChangedSignal("AbsoluteSize"), function()
        hub:Signal("look")
    end)

    Tip.Attach(hub)
    Toast.Attach(hub)
    hub.Dock = Dock.new(hub)
    hub.Window = Window.new(hub)

    local function repaint()
        for _, item in hub.Order do
            item:Refresh()
        end
        hub.Window:Counts()
    end
    Theme.Listeners[repaint] = true
    hub.Scope:Add(function()
        Theme.Listeners[repaint] = nil
    end)

    hub.Scope:Connect(Env.Input.InputBegan, function(input, handled)
        hub:Pressed(input, handled)
    end)
    hub.Scope:Connect(Env.Input.InputEnded, function(input)
        local name = pressed(input)
        if name then
            hub:Release(name)
        end
    end)
    hub.Scope:Connect(Env.Input.WindowFocusReleased, function()
        hub:Release()
    end)
    if Env.Player and Env.Player.OnTeleport then
        hub.Scope:Connect(Env.Player.OnTeleport, function()
            hub.Config:Flush()
            if hub.LookTimer then
                hub:SaveLook()
            end
        end)
    end
    if options.Settings ~= false then
        Settings.Build(hub)
    end
    hub:Later()
    return hub
end

function Hub:Later()
    if self.Started or self.Closed then
        return
    end
    if self.StartTimer then
        pcall(task.cancel, self.StartTimer)
    end
    self.StartTimer = task.delay(0.5, function()
        self.StartTimer = nil
        self:Ready()
    end)
end

function Hub:Tab(name, icon, options)
    if type(name) == "table" then
        options = name
        name, icon = options.Name or options.Text or options.Title, options.Icon
    end
    assert(type(name) == "string", 'Emberpine: a tab needs a name, like Hub:Tab("Farm", "sword")')
    local tab = Section.Tab(self, name, icon, options or {})
    table.insert(self.Tabs, tab)
    table.sort(self.Tabs, function(a, b)
        if a.Last ~= b.Last then
            return b.Last == true
        end
        return a.Index < b.Index
    end)
    self:Signal("tabs")
    self:Later()
    return tab
end

function Hub:Register(kind, id, options, place, home, alias)
    if id ~= nil then
        if self.Items[id] then
            error(("Emberpine: two controls are called %q. Give one of them its own Id."):format(id), 4)
        end
    end
    local item = Item.new(self, kind, id, options)
    item.Place, item.Home, item.Alias = place, home, alias
    if id ~= nil then
        self.Items[id] = item
    end
    table.insert(self.Order, item)
    if self.Started then
        local waiting
        if id and options.Save ~= false then
            waiting = self.Config:Take(item)
        end
        if waiting ~= nil then
            item:Load(waiting)
        end
        task.defer(function()
            if not self.Closed and not item.Turn and not item.Options.Quiet and (not item:AtDefault() or item.Value == true) then
                item:Fire()
            end
        end)
    else
        self:Later()
    end
    return item
end

function Hub:Find(id)
    local item = self.Items[id] or self.Items[(tostring(id):gsub("%s", ""))]
    if not item then
        local names = {}
        for name in self.Items do
            table.insert(names, name)
        end
        local near = Util.Closest(id, names)
        error(("Emberpine: there is no control called %q.%s"):format(tostring(id), near and (" Did you mean %q?"):format(near) or ""), 3)
    end
    return item
end

function Hub:Get(id)
    return self:Find(id):Get()
end

function Hub:Set(id, value)
    return self:Find(id):Set(value)
end

function Hub:Touched(item)
    if self.Closed then
        return
    end
    item:Redraw()
    if not self.Started then
        return
    end
    if item.Options.Save ~= false then
        self.Config:Touch()
    end
    item:Fire()
end

function Hub:Marked(item, before)
    if item.State == "problem" and before ~= "problem" and item.Options.Alert ~= false and item.Status then
        self:Say(item.Text, item.Status, "bad")
    end
    self:Signal("marks")
end

function Hub:Apply(map, keep)
    local changed = {}
    self.Config.Unknown = {}
    for id, value in map do
        if not self.Items[id] then
            self.Config.Unknown[id] = value
        end
    end
    for _, item in self.Order do
        if item.Value ~= nil and item.Options.Save ~= false then
            local value = map[item.Id]
            if value == nil then
                value = item.Default
            end
            if (map[item.Id] ~= nil or not keep) and item:Load(value) then
                table.insert(changed, item)
            end
        end
    end
    for _, item in self.Order do
        item:Refresh()
    end
    if self.Started then
        self:FireAll(changed)
    end
end

function Hub:FireAll(items)
    local turns = {}
    for _, item in items do
        turns[item] = item.Turn or 0
    end
    for _, toggles in { false, true } do
        for _, item in items do
            if self.Closed then
                return
            end
            if (item.Kind == "toggle") == toggles and (item.Turn or 0) == turns[item] then
                item:Fire()
            end
        end
    end
end

function Hub:Call(name, run, ...)
    return task.spawn(function(...)
        local ok, problem = xpcall(run, function(message)
            return tostring(message) .. "\n" .. debug.traceback()
        end, ...)
        if not ok then
            self:Log(name .. ": " .. problem)
        end
    end, ...)
end

function Hub:Ready()
    if self.Started or self.Closed then
        return self
    end
    if self.StartTimer then
        pcall(task.cancel, self.StartTimer)
        self.StartTimer = nil
    end
    self:Apply(self.Config:Begin(), true)
    self.Started = true
    local changed = {}
    for _, item in self.Order do
        if item.Value ~= nil and not item:AtDefault() or item.Value == true then
            table.insert(changed, item)
        end
    end
    self:FireAll(changed)
    self.Config:Flush()
    self:Signal("config")
    self:Signal("ready")
    return self
end

function Hub:Listen(name, scope, listener)
    local list = self.Signals[name]
    if not list then
        list = {}
        self.Signals[name] = list
    end
    list[listener] = true
    scope:Add(function()
        list[listener] = nil
    end)
end

function Hub:Signal(name)
    if self.Closed then
        return
    end
    self.Queued = self.Queued or {}
    if self.Queued[name] then
        return
    end
    self.Queued[name] = true
    task.defer(function()
        self.Queued[name] = nil
        if self.Closed then
            return
        end
        for listener in table.clone(self.Signals[name] or {}) do
            listener()
        end
    end)
end

function Hub:Active()
    local list = {}
    for _, item in self.Order do
        if item.Kind == "toggle" and item.Value == true and (item.Options.Run or item.Status or item.Options.Listed) then
            table.insert(list, item)
        end
    end
    return list
end

function Hub:Pressed(input, handled)
    local name = pressed(input)
    local capture = Env.Shared.EmberpineCapture
    local chord = Env.Shared.EmberpineChord
    if not name or capture and capture.Live() or chord and (not chord.Last or chord.Last == name) then
        return
    end
    if Env.Input:GetFocusedTextBox() or Env.Chatting() then
        return
    end
    if name == self.Look.Key then
        self:Toggle()
        return
    end
    if handled then
        return
    end
    for _, item in self.Order do
        if self.Closed then
            return
        end
        if item.Kind == "key" and not item.Locked and item.Value == name and item.Value ~= "None" then
            local options = item.Options
            if options.Toggles then
                local target = options.Toggles
                if not target.Locked then
                    if item.Mode ~= "Hold" then
                        target:Set(not target.Value)
                    else
                        item.Held = name
                        target:Set(true)
                    end
                end
            elseif options.Hold then
                item.Held = name
                self:Call(item.Text, options.Hold, true)
            end
            if options.Pressed and not self.Closed then
                self:Call(item.Text, options.Pressed)
            end
        end
    end
end

function Hub:Release(name)
    for _, item in self.Order do
        if item.Held and (name == nil or item.Held == name) then
            item.Held = nil
            if item.Options.Toggles then
                item.Options.Toggles:Set(false)
            elseif item.Options.Hold then
                self:Call(item.Text, item.Options.Hold, false)
            end
        end
    end
end

function Hub:SetTitle(title)
    self.Title = tostring(title)
    self:Signal("title")
end

function Hub:Toggle(open)
    if open == nil then
        open = not self.Open
    end
    if open and self.Busy and self.Busy() then
        return
    end
    self.Open = open
    self:Signal("open")
end

function Hub:Select(tab)
    if type(tab) == "string" then
        for _, other in self.Tabs do
            if other.Name == tab then
                self.Window:Select(other)
                return
            end
        end
        error(("Emberpine: there is no tab called %q"):format(tab), 2)
    end
    self.Window:Select(tab)
end

function Hub:Say(title, text, kind, seconds)
    local options = type(title) == "table" and title or type(text) == "table" and text or nil
    if options then
        title = options.Title or type(title) == "string" and title or self.Title
        text, kind, seconds = options.Text or options.Content, options.Kind, options.Time
    end
    local muted = self.Closed or self.Look.Messages == false and kind ~= "bad"
    return self.Toast:Push(title, text, kind, seconds, options, muted)
end

function Hub:Notify(options, text)
    if type(options) == "table" then
        return self:Say(options)
    else
        return self:Say(options, text)
    end
end

function Hub:Ask(options)
    return Dialog.Ask(self, options)
end

function Hub:Key(options)
    return Dialog.Key(self, options)
end

function Hub:Log(text)
    table.insert(self.Logs, Util.Stamp() .. "  " .. tostring(text))
    if #self.Logs > 200 then
        table.remove(self.Logs, 1)
    end
    self:Signal("log")
end

function Hub:Warn(text)
    warn("Emberpine: " .. text)
    self:Log(text)
end

function Hub:Record(text)
    table.insert(self.History, { Util.Stamp(), tostring(text) })
    if #self.History > 50 then
        table.remove(self.History, 1)
    end
    self:Signal("history")
end

function Hub:Attach(options)
    return Attach.new(self, options)
end

function Hub:Badge(object, options)
    return Attach.Badge(self, self.Scope, object, options)
end

function Hub:Theme(name)
    if self.Closed then
        return
    end
    local remade = type(name) == "table"
    if remade then
        name = Theme.Make(name.Name or "Custom", name)
    end
    if not Theme.Sets[name] then
        local near = Util.Closest(name, Theme.Order)
        error(("Emberpine: there is no theme called %q.%s"):format(tostring(name), near and (" Did you mean %q?"):format(near) or ""), 2)
    end
    self:SetLook("Theme", name)
    if remade then
        Theme.Use(name)
        self:Signal("look")
    end
end

function Hub:SetLook(name, value)
    if self.Closed then
        return
    end
    local stale = name == "Theme" and (self.Look.Accent or Theme.Accent or Theme.Name ~= value or self.Picked.Theme ~= value)
    if self.Look[name] == value and not stale then
        return
    end
    local changed = table.find(shared, name) and table.clone(live) or { self }
    for _, hub in changed do
        hub.Look[name], hub.Picked[name] = value, value
        if name == "Theme" then
            hub.Look.Accent, hub.Picked.Accent = nil, nil
        end
    end
    if name == "Theme" or name == "Accent" then
        Theme.Use(self.Look.Theme, self.Look.Accent)
    elseif name == "Visibility" then
        Theme.Fade(value / 100)
    elseif name == "Motion" then
        Theme.Motion = value
    end
    for _, hub in changed do
        hub:Signal("look")
        hub:LookLater()
    end
end

function Hub:LookLater()
    if self.LookTimer then
        return
    end
    self.LookTimer = task.delay(1, function()
        self.LookTimer = nil
        self:SaveLook()
    end)
end

function Hub:SaveLook()
    if self.LookTimer then
        pcall(task.cancel, self.LookTimer)
        self.LookTimer = nil
    end
    self.Config.Meta.Look = self.Picked
    self.Config:SaveMeta()
end

function Hub:OnClose(listener)
    if self.Closed then
        self:Call("OnClose", listener)
        return
    end
    table.insert(self.CloseList, listener)
end

function Hub:Unload()
    if self.Closed then
        return
    end
    if self.StartTimer then
        pcall(task.cancel, self.StartTimer)
    end
    local ok, problem = pcall(function()
        self:Release()
        if self.Started then
            self.Config:Flush()
        end
        if self.LookTimer then
            self:SaveLook()
        end
    end)
    if not ok then
        warn("Emberpine: " .. tostring(problem))
    end
    if self.Closed then
        return
    end
    self.Closed = true
    for _, item in self.Order do
        if item.Kind == "toggle" and (item.Value == true or item.Since) and self.Started and item.Place.Tab ~= self.SettingsTab then
            item.Value = false
            local ok, problem = pcall(item.Fire, item)
            if not ok then
                warn("Emberpine: " .. tostring(problem))
            end
        end
    end
    for _, listener in self.CloseList do
        task.spawn(function()
            local ok, problem = pcall(listener)
            if not ok then
                warn("Emberpine: " .. tostring(problem))
            end
        end)
    end
    self.Scope:Sweep()
    if running()[self.Id] == self.Shut then
        running()[self.Id] = nil
    end
end

return Hub
