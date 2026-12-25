local Scope = use("scope")
local Fit = use("fit")
local Screen = use("screen")
local Surface = use("surface")
local Level = use("level")

local Toast = {}
Toast.__index = Toast

local most = 3

function Toast.Attach(hub)
    local self = setmetatable({ Hub = hub, Shown = {}, Waiting = {} }, Toast)
    hub.Toast = self
    local function size()
        return UDim2.fromOffset(math.min(Fit.Wide(264), math.floor(Surface.Area(hub).X / Surface.Factor(hub)) - 28), 0)
    end
    self.Holder = hub.Scope:Make("Frame", {
        Name = "Messages",
        AnchorPoint = Vector2.new(1, 1),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Position = UDim2.new(1, -14, 1, -14),
        Size = size(),
        ZIndex = 70,
    }, hub.Gui)
    hub.Scope:Make("UIListLayout", { Padding = UDim.new(0, 8), VerticalAlignment = Enum.VerticalAlignment.Bottom }, self.Holder)
    Surface.Scale(hub, hub.Scope, self.Holder)
    for _, name in { "look", "text" } do
        hub:Listen(name, hub.Scope, function()
            self.Holder.Size = size()
        end)
    end
end

local Note = {}
Note.__index = Note
Note.Guarded = "message"

function Note:Set(title, text)
    if self.Closed then
        return
    end
    self.Title = title ~= nil and tostring(title) or self.Title
    self.Text = text ~= nil and tostring(text) or self.Text
    self.Key = self.Title .. "\n" .. self.Text
    if self.Until then
        self.Until = os.clock() + self.Time
    end
    if self.Refresh then
        self.Refresh()
    end
end

function Note:Close()
    self.Toast:Close(self)
end

function Toast:Push(title, text, kind, seconds, options, muted)
    options = options or {}
    title, text = tostring(title or ""), text and tostring(text) or ""
    local key = options.Alone and {} or title .. "\n" .. text
    kind, seconds = kind or "info", tonumber(seconds)
    local old
    for _, list in muted and {} or { self.Shown, self.Waiting } do
        for _, other in list do
            if other.Key ~= key or other.Button ~= options.Button then
                continue
            end
            if kind == "bad" and other.Kind ~= "bad" then
                old = other
            else
                if seconds ~= math.huge or other.Time == math.huge or self:Lasting() < most * 2 then
                    other.Time = seconds or other.Time
                end
                other.Until = os.clock() + other.Time
                other.Pressed = options.Pressed
                return other
            end
        end
    end
    local entry = setmetatable({
        Button = options.Button,
        Closed = muted == true,
        Key = key,
        Kind = kind,
        Pressed = options.Pressed,
        Text = text,
        Time = seconds or (options.Button and 12 or kind == "bad" and 8 or 4),
        Title = title,
        Toast = self,
    }, Note)
    if muted then
        return entry
    end
    if entry.Kind == "bad" then
        table.insert(self.Waiting, 1, entry)
    else
        table.insert(self.Waiting, entry)
    end
    if old then
        self:Close(old)
    end
    if #self.Waiting > 12 then
        table.remove(self.Waiting).Closed = true
    end
    self:Fill()
    return entry
end

function Toast:Lasting()
    local count = 0
    for _, list in { self.Shown, self.Waiting } do
        for _, entry in list do
            count += entry.Time == math.huge and 1 or 0
        end
    end
    return count
end

function Toast:Fill()
    local busy, still = 0, 0
    for _, entry in self.Shown do
        if entry.Time == math.huge then
            still += 1
        else
            busy += 1
        end
    end
    for _, entry in table.clone(self.Waiting) do
        local lasting = entry.Time == math.huge
        if lasting and still < most * 2 or not lasting and busy < most then
            table.remove(self.Waiting, table.find(self.Waiting, entry))
            self:Draw(entry)
            busy += lasting and 0 or 1
            still += lasting and 1 or 0
        end
    end
end

local colors = { bad = "bad", good = "good", info = "lamp" }

function Toast:Draw(entry)
    local scope = Scope.new(self.Hub.Scope)
    entry.Scope = scope
    entry.Until = os.clock() + entry.Time
    table.insert(self.Shown, entry)
    self.Count = (self.Count or 0) + 1
    local card = scope:Make("TextButton", {
        AutomaticSize = Enum.AutomaticSize.Y,
        ClipsDescendants = true,
        Corner = 8,
        LayoutOrder = entry.Kind == "bad" and self.Count - 100000 or self.Count,
        Paint = { BackgroundColor3 = "bg" },
        Size = UDim2.new(1, 0, 0, 40),
    })
    scope:Make("Frame", {
        Corner = 2,
        Paint = { BackgroundColor3 = colors[entry.Kind] or "lamp" },
        Position = UDim2.fromOffset(6, 9),
        Size = UDim2.new(0, 4, 1, -18),
    }, card)
    local body = scope:Make("Frame", {
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Pad = { 8, 14, 10, 18 },
        Size = UDim2.fromScale(1, 0),
    }, card)
    scope:Make("UIListLayout", {}, body)
    local head = scope:Make("TextLabel", {
        AutomaticSize = Enum.AutomaticSize.Y,
        Bold = true,
        Paint = { TextColor3 = "text" },
        Size = UDim2.fromScale(1, 0),
        Text = entry.Title,
        TextWrapped = true,
    }, body)
    local more = scope:Make("TextLabel", {
        AutomaticSize = Enum.AutomaticSize.Y,
        LayoutOrder = 2,
        Paint = { TextColor3 = "dim" },
        Size = UDim2.fromScale(1, 0),
        Text = entry.Text,
        TextWrapped = true,
        Visible = entry.Text ~= "",
    }, body)
    entry.Refresh = function()
        head.Text, more.Text, more.Visible = entry.Title, entry.Text, entry.Text ~= ""
    end
    if entry.Button then
        local line = scope:Make("Frame", {
            BackgroundTransparency = 1,
            LayoutOrder = 3,
            Pad = { 8, 0, 0, 0 },
            Size = UDim2.new(1, 0, 0, 4 + Fit.Row(Screen.Touch and 42 or 32)),
        }, body)
        local button = scope:Make("TextButton", {
            Bold = true,
            Corner = 6,
            Paint = { BackgroundColor3 = "lamp", TextColor3 = "ink" },
            Size = UDim2.fromScale(1, 1),
            Text = tostring(entry.Button),
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, line)
        scope:Connect(button.Activated, function()
            local pressed = entry.Pressed
            self:Close(entry)
            if pressed then
                task.spawn(function()
                    local ok, problem = Level.Call(pressed)
                    if not ok then
                        self.Hub:Log(entry.Title .. ": " .. tostring(problem))
                    end
                end)
            end
        end)
    end
    card.Parent = self.Holder
    scope:Connect(card.Activated, function()
        if not entry.Fixed then
            self:Close(entry)
        end
    end)
    scope:Add(task.spawn(function()
        while os.clock() < entry.Until do
            task.wait(math.clamp(entry.Until - os.clock(), 0.1, 1))
        end
        task.defer(function()
            self:Close(entry)
        end)
    end))
end

function Toast:Close(entry)
    entry.Closed = true
    local waiting = table.find(self.Waiting, entry)
    if waiting then
        table.remove(self.Waiting, waiting)
    end
    local index = table.find(self.Shown, entry)
    if index then
        table.remove(self.Shown, index)
        entry.Scope:Sweep()
        if not self.Hub.Closed then
            self:Fill()
        end
    end
end

return Toast
