local Icons = use("icons")
local Util = use("util")
local Env = use("env")
local Live = use("live")

local Section = {}
Section.__index = Section
Section.Guarded = "section"

local Tab = {}
Tab.__index = Tab
Tab.Guarded = "tab"

local common = "Text Id Tip Shown Save Alert Owner Risk Menu Words"
local allowed = {
    toggle = "Default Changed Run Every Key KeyMode Children Listed Stuck Pin Pause",
    slider = "Default Changed Min Max Step Unit Format",
    pick = "Default Changed Values Many Max Optional Players Empty Display",
    choice = "Default Changed Values",
    number = "Default Changed Min Max",
    text = "Default Changed Max Empty Secret Live",
    key = "Default Changed Pressed Hold Toggles KeysOnly",
    color = "Default Changed Alpha",
    button = "Pressed Confirm Icon Style Half",
    label = "State",
    paragraph = "Title Body Markdown",
    code = "Body",
    divider = "",
    progress = "Value Max Format",
    graph = "Points Unit Height Format",
    stats = "Names",
    table = "Columns Empty Rows",
    list = "Rows Empty",
    image = "Image Height Caption",
    viewport = "Object Height Spin",
    players = "Pressed Buttons Me Distance",
    custom = "Object Height",
}

local rename = {
    Name = "Text",
    Title = "Text",
    Flag = "Id",
    Callback = "Changed",
    Func = "Changed",
    Value = "Default",
    CurrentValue = "Default",
    CurrentOption = "Default",
    CurrentKeybind = "Default",
    Color = "Default",
    MultipleOptions = "Many",
    PlaceholderText = "Empty",
    Tooltip = "Tip",
    Description = "Tip",
    Desc = "Tip",
    Options = "Values",
    Items = "Values",
    Multi = "Many",
    Increment = "Step",
    Suffix = "Unit",
    Content = "Body",
    Risky = "Risk",
}

local valued = { toggle = true, slider = true, pick = true, choice = true, number = true, text = true, key = true, color = true }

local pressable = { button = true, key = true, players = true }

local lists = {}
for kind, line in allowed do
    local list = {}
    for name in (common .. " " .. line):gmatch("%a+") do
        table.insert(list, name)
    end
    lists[kind] = list
end

local function tidy(hub, kind, first, second)
    local options = {}
    if type(first) == "table" then
        options = first
    elseif type(second) == "table" then
        options = table.clone(second)
        if options.Text == nil then
            options.Text = first
        end
    else
        options.Text = first
        if type(second) == "function" then
            options[pressable[kind] and "Pressed" or "Changed"] = second
        elseif second ~= nil then
            options.Default = second
        end
    end
    if kind == "slider" and type(options.Range) == "table" then
        options = table.clone(options)
        options.Min, options.Max, options.Range = options.Range[1], options.Range[2], nil
    end
    local fixed = {}
    for name, value in options do
        local target = name
        if not table.find(lists[kind], name) then
            target = rename[name]
            if target == "Changed" and pressable[kind] then
                target = "Pressed"
            end
            if not target or not table.find(lists[kind], target) then
                local near = Util.Closest(name, lists[kind])
                hub:Warn(
                    ("%s %q has no option %q.%s"):format(
                        kind,
                        tostring(options.Text or options.Name or ""),
                        tostring(name),
                        near and (" Did you mean %q?"):format(near) or ""
                    )
                )
                target = nil
            end
        end
        if target and (fixed[target] == nil or target == name) then
            fixed[target] = value
        end
    end
    return fixed
end

local function need(condition, message)
    if not condition then
        error("Emberpine: " .. message, 5)
    end
end

local check = {}

local function number(hub, options, name, least, most)
    local value = options[name]
    if value == nil then
        return
    end
    local fixed = tonumber(value)
    if not fixed or fixed ~= fixed then
        hub:Warn(("%s should be a number, not %s"):format(name, tostring(value)))
        options[name] = nil
    else
        options[name] = math.clamp(fixed, least or -math.huge, most or math.huge)
    end
end

function check.toggle(options, hub)
    need(options.Run == nil or type(options.Run) == "function", "Run must be a function")
    local mode = options.KeyMode
    need(mode == nil or mode == "Toggle" or mode == "Hold", 'KeyMode is "Toggle" or "Hold"')
    options.Stuck = options.Stuck or nil
    number(hub, options, "Stuck", 1)
    if options.Pin == true and options.Risk then
        hub:Warn(("%s has Risk, so it cannot be pinned"):format(tostring(options.Text)))
    end
end

function check.slider(options)
    options.Min, options.Max = options.Min or 0, options.Max or 100
    need(type(options.Min) == "number" and type(options.Max) == "number", "a slider needs numbers for Min and Max")
    need(options.Min < options.Max, ("slider %q needs Min smaller than Max"):format(options.Text))
    options.Step = tonumber(options.Step) or 1
    if options.Step <= 0 then
        options.Step = 1
    end
end

local function people()
    local list = {}
    for _, player in Env.Players:GetPlayers() do
        if player ~= Env.Player then
            table.insert(list, Util.Person(player))
        end
    end
    table.sort(list)
    return list
end

function check.number(options, hub)
    number(hub, options, "Min")
    number(hub, options, "Max")
    need((options.Min or -math.huge) <= (options.Max or math.huge), ("number %q needs Min smaller than Max"):format(options.Text))
end

function check.text(options, hub)
    number(hub, options, "Max", 1)
end

function check.progress(options, hub)
    number(hub, options, "Max")
end

function check.graph(options, hub)
    number(hub, options, "Height", 40)
    number(hub, options, "Points", 2, 500)
end

function check.list(options, hub)
    number(hub, options, "Rows", 1, 200)
end

function check.image(options, hub)
    number(hub, options, "Height", 1)
end

check.viewport, check.custom = check.image, check.image

function check.pick(options, hub)
    if options.Players then
        options.Values = people
    end
    if type(options.Values) == "function" then
        local source = options.Values
        options.Source = function()
            return Util.Names(source)
        end
        local list, problem = options.Source()
        if not list then
            hub:Warn(tostring(options.Text) .. ": " .. tostring(problem))
        end
        options.Values = list or {}
    end
    need(options.Max == nil or type(options.Max) == "number" and options.Max >= 1, "Max has to be 1 or more")
    options.Values = options.Values or {}
    need(type(options.Values) == "table", ("%q needs a list of Values"):format(options.Text))
    local values = {}
    for _, value in options.Values do
        table.insert(values, tostring(value))
    end
    options.Values = values
    if type(options.Default) == "table" and not options.Many then
        options.Default = options.Default[1]
    end
    if type(options.Default) == "number" and not options.Many then
        local text = tostring(options.Default)
        options.Default = table.find(values, text) and text or values[options.Default]
    end
end

function check.choice(options, hub)
    check.pick(options, hub)
    need(#options.Values > 0, ("%q needs at least one of Values"):format(options.Text))
end

function check.table(options)
    need(type(options.Columns) == "table" and #options.Columns > 0, 'a table needs Columns, like { "Mode", "Per min" }')
end

function check.stats(options)
    need(type(options.Names) == "table" and #options.Names > 0, 'stats need Names, like { "Wins", "Losses" }')
end

local function free(section, id, owner, items)
    items = items or section.Hub.Items
    local long = (section.Tab.Name .. "." .. (section.Title or "") .. "."):gsub("%s", "")
    local choices = { id, long .. id }
    if owner then
        table.insert(choices, long .. owner.Id .. "." .. id)
    end
    for _, choice in choices do
        if not items[choice] then
            return choice
        end
    end
    local count = 2
    while items[long .. id .. count] do
        count += 1
    end
    return long .. id .. count
end

local function spot(section, over, name)
    return Util.Mark(table.concat({ section.Tab.Name, section.Title or "", over or "", name }, "\n"))
end

local function add(section, kind, options, owner)
    local hub = section.Hub
    local live
    if kind == "label" and type(options.Text) == "function" then
        live, options.Text = options.Text, ""
    elseif kind == "paragraph" then
        local slot = options.Body ~= nil and "Body" or "Text"
        if type(options[slot]) == "function" then
            live, options[slot] = options[slot], ""
        end
    end
    options.Text = options.Text ~= nil and tostring(options.Text) or nil
    if valued[kind] then
        need(options.Text and options.Text ~= "", ("a %s needs a name as its first value"):format(kind))
    end
    if check[kind] then
        check[kind](options, hub)
    end
    local id, home
    if valued[kind] then
        id = options.Id and tostring(options.Id) or options.Text:gsub("%s", "")
        if not options.Id then
            home = id
            id = free(section, id, owner)
        end
    elseif options.Id then
        id = tostring(options.Id)
    end
    local over, above = owner and owner.Spot, owner and owner.Trail
    local item = hub:Register(kind, id, options, section, home and spot(section, over, home), home and spot(section, above, home))
    item.Spot = spot(section, over, (item.Text:gsub("%s", "")))
    item.Trail = home and item.Alias or id and "#" .. id or item.Spot
    if live then
        item:Set(live)
    end
    if kind == "button" and not id and not hub.Old then
        item.Nick = free(section, (item.Text:gsub("%s", "")), owner, hub.Nicks)
        hub.Nicks[item.Nick] = item
    end
    if kind == "toggle" or kind == "button" then
        hub:Sign(item)
    end
    if owner then
        item.Owner = owner
        table.insert(owner.Children, item)
    end
    if options.Half then
        local last = section.Items[#section.Items]
        item.Half = last and last.Half == 1 and 2 or 1
    end
    table.insert(section.Items, item)
    if kind == "toggle" and options.Key then
        hub:DropKey(item)
        item.KeyItem = hub:Register("key", free(section, id .. "Key", owner), {
            Text = options.Text .. " Key",
            Default = options.Key == true and "None" or options.Key,
            Mode = options.KeyMode or "Toggle",
            Save = options.Save,
            Toggles = item,
        }, section, home and spot(section, over, home .. "Key"), home and spot(section, above, home .. "Key"))
    end
    if kind == "key" and options.Toggles then
        hub:DropKey(options.Toggles)
        options.Toggles.KeyItem = item
    end
    hub:Signal("content")
    return item
end

local makers = {}

local function maker(name, kind, prepare)
    makers[name] = function(section, owner, first, second)
        if prepare then
            first, second = prepare(first, second)
        end
        return add(section, kind, tidy(section.Hub, kind, first, second), owner)
    end
end

local function plain(name)
    return function(first, second)
        if type(first) == "table" and (#first > 0 or next(first) == nil) then
            return { [name] = first }
        end
        return first, second
    end
end

maker("Toggle", "toggle")
maker("Slider", "slider")
maker("Pick", "pick")
maker("Choice", "choice")
maker("Number", "number")
maker("Text", "text")
maker("Key", "key")
maker("Color", "color")
maker("Button", "button")
maker("Label", "label")
maker("Divider", "divider")
maker("Progress", "progress", function(first, second)
    if type(first) == "table" and first.Value ~= nil then
        first = table.clone(first)
    end
    return first, second
end)
maker("Graph", "graph")
maker("Stats", "stats", plain("Names"))
maker("Table", "table", plain("Columns"))
maker("List", "list")
maker("Image", "image", function(first, second)
    if type(first) == "table" then
        return first
    end
    local options = type(second) == "table" and table.clone(second) or {}
    options.Image = options.Image or first
    return options
end)
maker("Viewport", "viewport", function(first, second)
    if typeof(first) == "Instance" then
        local options = type(second) == "table" and table.clone(second) or {}
        options.Object = first
        return options
    end
    return first, second
end)
maker("Players", "players")
maker("Custom", "custom", function(first, second)
    if typeof(first) == "Instance" then
        local options = type(second) == "table" and table.clone(second) or {}
        options.Object = first
        return options
    end
    return first, second
end)
local function prose(first, second)
    if type(first) == "string" then
        if type(second) == "table" and #second > 0 then
            return { Title = first, Body = second }
        elseif type(second) == "table" then
            second = table.clone(second)
            if second.Body or second.Content then
                second.Title = second.Title or first
            else
                second.Body = first
            end
            return second
        end
        return {
            Title = second ~= nil and first or nil,
            Body = type(second) == "function" and second or second ~= nil and tostring(second) or first,
        }
    elseif type(first) == "function" then
        second = type(second) == "table" and table.clone(second) or {}
        second.Body = first
        return second
    end
    return first
end
maker("Paragraph", "paragraph", prose)
maker("Markdown", "paragraph", function(first, second)
    first = prose(first, second)
    need(type(first) == "table", "Markdown needs some text")
    first = table.clone(first)
    first.Markdown = true
    return first
end)
maker("Code", "code", function(first, second)
    if type(first) == "string" then
        if type(second) == "table" then
            second = table.clone(second)
            second.Body = second.Body or second.Content or first
            return second
        end
        return { Body = type(second) == "string" and second or first }
    end
    return first
end)

makers.Dropdown = makers.Pick
makers.Input = makers.Text
makers.Keybind = makers.Key
makers.ColorPicker = makers.Color

Section.Makers = makers

for name, make in makers do
    Section[name] = function(self, first, second)
        return make(self, nil, first, second)
    end
end

function Section:SetTitle(title)
    self.Title = title
    self.Hub:Signal("titles")
end

function Section:Collapse(closed)
    self.Closed = closed ~= false
    self.Hub:Signal("titles")
end

function Section.Tab(hub, name, icon, options)
    if icon and not Icons.Find(icon) then
        local near = Icons.Near(tostring(icon))
        hub:Warn(('there is no icon called "%s".%s'):format(tostring(icon), near and (' Did you mean "%s"?'):format(near) or ""))
    end
    return setmetatable({
        Hub = hub,
        Name = name,
        Icon = icon,
        Sections = {},
        Pages = {},
        Index = #hub.Tabs + 1,
        Last = options.Last == true,
        Badge = options.Badge ~= "" and options.Badge or nil,
    }, Tab)
end

function Tab:Section(title, side, options)
    if type(title) == "table" then
        options = title
        title, side = options.Title or options.Text or options.Name, options.Side
    end
    options = options or {}
    if side ~= nil then
        side = tostring(side):lower()
        assert(side == "left" or side == "right" or side == "full", 'Emberpine: a section goes "Left", "Right" or "Full"')
    end
    local section = setmetatable({
        Hub = self.Hub,
        Tab = self,
        Title = title,
        Side = side,
        Items = {},
        Closed = options.Closed == true,
        Folds = options.Folds ~= false,
    }, Section)
    table.insert(self.Sections, section)
    self.Hub:Signal("content")
    self.Hub:Later()
    return section
end

function Tab:Page(name, icon)
    assert(type(name) == "string", "Emberpine: a page needs a name")
    local page = Section.Tab(self.Hub, name, icon, {})
    page.Parent = self
    table.insert(self.Pages, page)
    self.Hub:Signal("tabs")
    return page
end

function Tab:Main(first, second)
    if not self.Top then
        self.Top = setmetatable({ Hub = self.Hub, Tab = self, Items = {}, Side = "top", Folds = false }, Section)
        table.insert(self.Sections, 1, self.Top)
    end
    local item = self.Top:Toggle(first, second)
    item.Main = true
    self.Hub:Signal("content")
    return item
end

function Tab:Stats(names)
    return (self.Top or self:Quick()):Stats(names)
end

function Tab:Quick()
    if not self.Loose then
        self.Loose = self:Section()
    end
    return self.Loose
end

for name in makers do
    if name ~= "Stats" then
        Tab[name] = function(self, first, second)
            local section = self:Quick()
            return section[name](section, first, second)
        end
    end
end

function Tab:SetBadge(text)
    self.Badge = text and text ~= "" and tostring(text) or nil
    self.Hub:Signal("marks")
end

function Tab:Show(shown)
    self.Hidden = shown == false
    self.Hub:Signal("tabs")
end

function Tab:Select()
    self.Hub:Select(self)
end

return Section
