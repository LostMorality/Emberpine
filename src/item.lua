local Job = use("jobs")
local Util = use("util")
local Level = use("level")
local Guard = use("guard")
local Env = use("env")

local Item = {}
Item.__index = Item
Item.Guarded = "control"

local clean = {}

function clean.toggle(_, value)
    if type(value) == "boolean" then
        return value
    end
    return nil
end

local function number(item, value)
    value = tonumber(value)
    if not value or value ~= value then
        return nil
    end
    local options = item.Options
    local fixed = math.clamp(value, options.Min or -math.huge, options.Max or math.huge)
    if item.Loading and fixed ~= value and math.abs(value) < math.huge then
        item.Wanted = value
    end
    value = fixed
    if math.abs(value) == math.huge then
        return nil
    end
    return value
end

clean.number = number

function clean.slider(item, value)
    value = number(item, value)
    if not value then
        return nil
    end
    local step, low = item.Options.Step or 1, item.Options.Min
    local snapped = low + math.round((value - low) / step) * step
    return math.clamp(tonumber(("%.14g"):format(snapped)), low, item.Options.Max)
end

function clean.text(item, value)
    value = type(value) == "number" and tostring(value) or value
    if type(value) ~= "string" then
        return nil
    end
    value = Util.Mend(value)
    local most = item.Options.Max or 200
    if utf8.len(value) > most then
        value = value:sub(1, utf8.offset(value, most + 1) - 1)
    end
    return value
end

function clean.key(item, value)
    if value == nil or value == "" or value == "None" then
        return "None"
    end
    if typeof(value) == "EnumItem" then
        value = value.Name
    end
    if type(value) ~= "string" then
        return nil
    end
    local name, mode = value:match("^(%w+):(%a+)$")
    value = name or value
    local good = value == "None"
    if value == "MouseButton2" or value == "MouseButton3" then
        good = not item.Options.KeysOnly
    elseif not good then
        local ok, key = pcall(function()
            return Enum.KeyCode[value]
        end)
        good = ok and key ~= nil
    end
    if not good then
        return nil
    end
    if item.Options.Toggles and (mode == "Hold" or mode == "Toggle") then
        item.Mode = mode
    end
    return value
end

function clean.choice(item, value)
    value = type(value) == "number" and tostring(value) or value
    if table.find(item.Values, value) then
        return value
    end
    item.Wanted = type(value) == "string" and value ~= "" and value or nil
    return nil
end

function clean.pick(item, value)
    if not item.Options.Many then
        value = type(value) == "number" and tostring(value) or value
        if value ~= nil and type(value) ~= "string" then
            return nil
        end
        if value == nil or value == "" then
            return (item.Options.Optional or item.Options.Players) and "" or nil
        end
        if table.find(item.Values, value) then
            return value
        end
        item.Wanted = value
        return nil
    end
    if type(value) == "string" or type(value) == "number" then
        value = { value }
    end
    if type(value) ~= "table" then
        return nil
    end
    local wanted, picked, missing = {}, {}, {}
    for key, entry in value do
        if entry == true and type(key) == "string" then
            wanted[key] = true
        elseif type(entry) == "string" or type(entry) == "number" then
            wanted[tostring(entry)] = true
        end
    end
    for _, name in item.Values do
        if wanted[name] then
            table.insert(picked, name)
            wanted[name] = nil
        end
    end
    for name in wanted do
        table.insert(missing, name)
    end
    while item.Options.Max and #picked > item.Options.Max do
        local last = #picked
        for index = #picked, 1, -1 do
            if item.Keep and not table.find(item.Keep, picked[index]) then
                last = index
                break
            end
        end
        table.remove(picked, last)
    end
    table.sort(missing)
    item.Wanted = #missing > 0 and missing or nil
    return picked
end

function clean.color(item, value)
    if typeof(value) == "Color3" then
        return value
    end
    if type(value) ~= "string" then
        return nil
    end
    local hex = value:match("^#?(%x+)$")
    if not hex or #hex ~= 6 and #hex ~= 8 then
        return nil
    end
    if #hex == 8 then
        item.Alpha = tonumber(hex:sub(7), 16) / 255
    end
    return Color3.fromHex(hex:sub(1, 6))
end

local function whole(alpha)
    return math.round(math.clamp(tonumber(alpha) or 1, 0, 1) * 255) / 255
end

local function same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then
        return a == b
    end
    if #a ~= #b then
        return false
    end
    for index, value in a do
        if b[index] ~= value then
            return false
        end
    end
    return true
end

local starts = {
    toggle = function()
        return false
    end,
    slider = function(options)
        return options.Min
    end,
    number = function(options)
        return options.Min or math.min(0, options.Max or 0)
    end,
    text = function()
        return ""
    end,
    key = function()
        return "None"
    end,
    color = function()
        return Color3.new(1, 1, 1)
    end,
    choice = function(options)
        return options.Values[1]
    end,
    pick = function(options)
        if options.Many then
            return {}
        end
        return (options.Optional or options.Players) and "" or options.Values[1] or ""
    end,
}

function Item.new(hub, kind, id, options)
    local item = setmetatable({
        Hub = hub,
        Kind = kind,
        Id = id,
        Options = options,
        Text = options.Text or id or "",
        Mode = options.Mode,
        Values = options.Values and table.clone(options.Values),
        Views = {},
        Listeners = {},
        Children = {},
        Shown = options.Shown ~= false,
        State = "off",
    }, use("shows")[kind] or Item)
    item:SetTip(options.Tip)
    if starts[kind] then
        local value = options.Default
        if value ~= nil then
            value = clean[kind](item, value)
            if value == nil and kind ~= "pick" then
                error(("Emberpine: %s has a Default that does not fit"):format(tostring(id)), 4)
            end
        end
        if value == nil then
            value = starts[kind](options)
        end
        item.Value, item.Default = value, value
        if kind == "color" then
            item.Alpha = options.Alpha and whole(options.Alpha)
            item.Default = item:Saved()
        elseif item.Mode then
            item.Default = item:Saved()
        end
    end
    if kind == "table" and type(options.Rows) == "table" then
        item.Lines = options.Rows
    end
    if options.Changed then
        item:On(options.Changed)
    end
    return item
end

function Item:Get()
    return type(self.Value) == "table" and table.clone(self.Value) or self.Value
end

function Item:Has(name)
    return type(self.Value) == "table" and table.find(self.Value, tostring(name)) ~= nil
end

function Item:On(listener)
    table.insert(self.Listeners, listener)
    return self
end

function Item:Assign(value)
    if self.Options.Players then
        self.Values = self.Options.Source() or self.Values
    end
    self.Wanted = nil
    local alpha, mode = self.Alpha, self.Mode
    local fixed = clean[self.Kind](self, value)
    if not self.Options.Alpha then
        self.Alpha = nil
    end
    if fixed == nil or same(fixed, self.Value) and self.Alpha == alpha and self.Mode == mode then
        return false, fixed ~= nil
    end
    self.Value = fixed
    return true, true
end

function Item:Fallback()
    if type(self.Default) == "table" or table.find(self.Values, self.Default) then
        return self.Default
    end
    return (self.Options.Optional or self.Options.Players) and "" or self.Values[1] or ""
end

function Item:Pausable()
    return self.Kind == "toggle" and self.Options.Pause ~= false and self.Place.Tab ~= self.Hub.SettingsTab
end

function Item:Load(value)
    if self.Hub.Paused and self:Pausable() then
        if type(value) ~= "boolean" then
            value = self.Default
        end
        if value and not self.Value then
            self.Rest = true
            return false
        end
        self.Rest = nil
    end
    self.Loading = true
    local changed, fits = self:Assign(value)
    self.Loading = nil
    if fits then
        return changed
    end
    if self.Kind ~= "pick" and self.Kind ~= "choice" then
        return (self:Assign(self.Default))
    end
    local plain = self:Fallback()
    if same(plain, self.Value) then
        return false
    end
    self.Value = plain
    return true
end

function Item:Peek(value)
    local kept = { "Alpha", "Mode", "Rest", "Value", "Values", "Wanted" }
    local before, was = self:Saved(), {}
    for _, name in kept do
        was[name] = self[name]
    end
    self:Load(value)
    local after, stays = self:Saved(), same(was.Value, self.Value)
    for _, name in kept do
        self[name] = was[name]
    end
    return not same(before, after), after, stays
end

function Item:Set(value)
    if self.Hub.Closed then
        return false
    end
    if not clean[self.Kind] then
        Level.Fail(('Emberpine: "%s" has no value to set'):format(tostring(self.Text)))
    end
    if self.Rest and not self.Hub.Pausing and type(value) == "boolean" then
        self.Rest = nil
        if self.Options.Save ~= false and self.Hub.Started then
            self.Hub.Config:Touch()
        end
        self:Refresh()
    end
    local wanted = self.Wanted
    if not self:Assign(value) then
        if type(self.Wanted) == "string" and (wanted ~= nil or self.Value ~= "" and not self:AtDefault()) then
            self.Wanted = wanted
            return false
        end
        if not same(self.Wanted, wanted) and self.Options.Save ~= false and self.Hub.Started then
            self.Hub.Config:Touch()
        end
        return false
    end
    self.Hub:Touched(self)
    return true
end

function Item:Reset()
    if not clean[self.Kind] then
        return false
    end
    local changed = self:Set(self.Default)
    if not changed and (self.Kind == "pick" or self.Kind == "choice") and not self:AtDefault() then
        return self:Set(self:Fallback())
    end
    return changed
end

function Item:SetAlpha(alpha)
    alpha = whole(alpha)
    if self.Options.Alpha and self.Alpha ~= alpha and not self.Hub.Closed then
        self.Alpha = alpha
        self.Hub:Touched(self)
    end
end

function Item:AtDefault()
    if self.Kind == "color" or self.Mode then
        return self:Saved() == self.Default
    end
    return same(self.Value, self.Default)
end

function Item:Saved()
    if self.Kind == "color" then
        return "#" .. self.Value:ToHex() .. (self.Alpha and ("%02x"):format(math.round(self.Alpha * 255)) or "")
    end
    if self.Kind == "toggle" and self.KeyItem and self.KeyItem.Held then
        return false
    end
    if self.Rest then
        return true
    end
    if self.Mode then
        return self.Value .. ":" .. self.Mode
    end
    if self.Wanted == nil then
        return self.Value
    end
    if type(self.Wanted) == "table" then
        local all = table.clone(self.Value)
        table.move(self.Wanted, 1, #self.Wanted, #all + 1, all)
        return all
    end
    return self.Wanted
end

function Item:SetMode(mode)
    if self.Mode and self.Mode ~= mode then
        self.Mode = mode
        self.Hub:Touched(self)
        if self.Options.Toggles then
            self.Options.Toggles:Refresh()
            if mode == "Hold" and not self.Held and not self.Options.Toggles.Locked then
                self.Options.Toggles:Set(false)
            end
        end
    end
end

function Item:SetRange(low, high)
    if self.Kind ~= "slider" and self.Kind ~= "number" then
        error("Emberpine: only sliders and numbers have a range", 2)
    end
    if type(low) ~= "number" or type(high) ~= "number" or low >= high then
        error("Emberpine: SetRange needs a smaller and a bigger number, like :SetRange(1, 250)", 2)
    end
    self.Options.Min, self.Options.Max = low, high
    if self:Load(if self.Wanted ~= nil then self.Wanted else self.Value) then
        self.Hub:Touched(self)
    else
        self:Refresh()
    end
end

function Item:Reload()
    local names, problem = self.Options.Source()
    if not names then
        self.Hub:Log(self.Text .. ": " .. tostring(problem))
        return
    end
    self:SetValues(names, true)
end

function Item:Player()
    if self.Kind ~= "pick" or not self.Options.Players then
        Level.Fail("Emberpine: only a Dropdown with Players = true has a player")
    end
    local many, found, wanted = self.Options.Many, {}, self.Wanted
    for _, player in wanted ~= nil and Env.Players:GetPlayers() or {} do
        local name = Util.Person(player)
        if name == wanted or type(wanted) == "table" and table.find(wanted, name) then
            self:Reload()
            break
        end
    end
    for _, player in Env.Players:GetPlayers() do
        local name = Util.Person(player)
        if not many and self.Value == name then
            return player
        elseif many and table.find(self.Value, name) then
            table.insert(found, player)
        end
    end
    return many and found or nil
end

function Item:SetValues(values, stay)
    if self.Hub.Closed then
        return
    end
    if self.Kind ~= "pick" and self.Kind ~= "choice" then
        error("Emberpine: only a Dropdown or a Choice has values", 2)
    end
    if type(values) == "function" then
        self.Options.Source = function()
            return Util.Names(values)
        end
        self:Reload()
        return
    end
    if type(values) ~= "table" then
        error('Emberpine: SetValues needs a list, like :SetValues({ "Wolf", "Bear" })', 2)
    end
    if not stay and not self.Options.Players then
        self.Options.Source = nil
    end
    local keep, waiting = self:Saved(), self.Wanted
    self.Values = {}
    for _, value in values do
        table.insert(self.Values, tostring(value))
    end
    local before, default = self.Value, self.Options.Default
    if default ~= nil then
        default = clean[self.Kind](self, default)
        if default ~= nil and (type(default) ~= "table" or #default > #self.Default) then
            self.Default = default
        end
    end
    self.Wanted, self.Keep = nil, type(before) == "table" and before or nil
    local fixed = clean[self.Kind](self, keep)
    self.Keep = nil
    if fixed == nil and stay then
        fixed = before
        self.Wanted = (before == "" or waiting ~= nil) and self.Wanted or nil
    end
    if fixed == nil then
        fixed = self:Fallback()
    end
    self.Value = fixed
    if same(before, fixed) then
        self:Refresh()
    else
        self.Hub:Touched(self)
    end
end

function Item:Refresh()
    for view in table.clone(self.Views) do
        local ok, problem = pcall(view, self)
        if not ok and self.Broken ~= problem then
            self.Broken = problem
            self.Hub:Log(tostring(self.Text) .. ": " .. tostring(problem))
        end
    end
end

function Item:Redraw()
    self:Refresh()
    for _, child in self.Children do
        child:Redraw()
    end
end

function Item:Word(plain, ...)
    local format = self.Options.Format
    if not format then
        return plain
    end
    local ok, text = Level.Call(format, ...)
    if ok then
        return tostring(text)
    end
    if not self.Faulty then
        self.Faulty = true
        self.Hub:Log(self.Text .. ": " .. tostring(text))
    end
    return plain
end

function Item:SetText(text)
    text = tostring(text)
    if self.Text ~= text then
        self.Text = text
        self:Refresh()
        if self.Kind == "toggle" then
            self.Hub:Signal("marks")
        end
    end
end

function Item:SetTip(text)
    local risk = self.Options.Risk
    if risk == true then
        risk = "This can be risky."
    end
    self.Tip = risk and (text and risk .. "\n" .. text or risk) or text
end

function Item:Show(shown)
    shown = shown ~= false
    if self.Shown ~= shown then
        self.Shown = shown
        self:Redraw()
        self.Hub:Signal("marks")
    end
end

function Item:Visible()
    return self.Shown and (not self.Owner or self.Owner.Value == true and self.Owner:Visible())
end

function Item:Lock(reason)
    self.Locked = reason and tostring(reason) or nil
    self:Refresh()
    if self.Kind == "toggle" then
        self.Hub:Signal("marks")
    end
end

function Item:Mark(state, text)
    text = text ~= nil and tostring(text) or nil
    if self.State == state and self.Status == text then
        return
    end
    local before = self.State
    self.State, self.Status = state, text
    self:Refresh()
    self.Hub:Marked(self, before)
end

function Item:Working(text)
    self:Mark("working", text)
end

function Item:Waiting(text)
    self:Mark("waiting", text)
end

function Item:Problem(text)
    self:Mark("problem", text)
end

function Item:Idle()
    self:Mark(self.Value == true and "on" or "off", nil)
end

function Item:Finish(text, bad)
    if self.Kind == "toggle" and self.Value == true then
        self:Set(false)
    end
    if text then
        self.Hub:Say(self.Text, text, bad and "bad" or "good")
        self.Hub:Record(self.Text .. ": " .. text)
    end
end

function Item:Press()
    local pressed, hub = self.Options.Pressed, self.Hub
    if not pressed or self.Locked or hub.Closed then
        return
    end
    task.spawn(function()
        local ok, problem = Level.Trace(pressed, Guard.Wrap(self))
        if not ok then
            hub:Log(self.Text .. ": " .. problem)
            hub:Say(self.Text, "That did not work. See the log.", "bad")
        end
    end)
end

function Item:Drive()
    local on = self.Value == true
    if on == (self.Since ~= nil) then
        return
    end
    if on then
        self.Since = os.clock()
        self:Mark("on", nil)
        if self.Options.Run then
            self.Job = Job.new(self)
            self.Job:Start(self.Options.Run)
        end
    else
        self.Since = nil
        local job = self.Job
        self.Job = nil
        if job then
            job:Stop()
        end
        if self.Since then
            return
        end
        self:Mark("off", nil)
    end
end

function Item:Fire()
    local turn, closed = (self.Turn or 0) + 1, self.Hub.Closed
    self.Turn = turn
    if self.Kind == "toggle" then
        self:Drive()
    end
    for _, listener in table.clone(self.Listeners) do
        if self.Turn ~= turn or self.Hub.Closed ~= closed then
            return
        end
        self.Hub:Call(self.Text, listener, self:Get(), Guard.Wrap(self))
    end
end

for _, name in
    {
        "Toggle",
        "Slider",
        "Pick",
        "Dropdown",
        "Choice",
        "Number",
        "Text",
        "Input",
        "Key",
        "Keybind",
        "Color",
        "ColorPicker",
        "Button",
        "Label",
        "Paragraph",
        "Markdown",
        "Code",
        "Divider",
        "Progress",
        "Graph",
        "Stats",
        "Table",
        "List",
        "Image",
        "Viewport",
        "Players",
        "Custom",
    }
do
    local method = name == "Text" and "TextBox" or name
    Item[method] = function(self, first, second)
        assert(self.Kind == "toggle", "Emberpine: only a toggle can have controls under it")
        return use("section").Makers[name](self.Place, self, first, second)
    end
end

return Item
