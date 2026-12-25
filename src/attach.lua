local Scope = use("scope")
local Fit = use("fit")
local Safe = use("safe")
local Surface = use("surface")
local Builder = use("builder")
local Controls = use("controls")
local Screen = use("screen")
local Level = use("level")

local Attach = {}
Attach.__index = Attach
Attach.Guarded = "panel"

local tall = Enum.AutomaticSize.Y

local function follow(scope, object, changed)
    local links = {}
    local pending = false
    local function request()
        if pending then
            return
        end
        pending = true
        task.defer(function()
            pending = false
            if not scope.Dead then
                changed()
            end
        end)
    end
    local function bind()
        for _, link in links do
            scope:Remove(link)
        end
        table.clear(links)
        local step = object
        while step and step ~= game do
            if step:IsA("GuiObject") then
                table.insert(links, scope:Connect(step:GetPropertyChangedSignal("Visible"), request))
            elseif step:IsA("LayerCollector") then
                table.insert(links, scope:Connect(step:GetPropertyChangedSignal("Enabled"), request))
            end
            step = step.Parent
        end
        request()
    end
    scope:Connect(object:GetPropertyChangedSignal("AbsolutePosition"), request)
    scope:Connect(object:GetPropertyChangedSignal("AbsoluteSize"), request)
    scope:Connect(object.AncestryChanged, bind)
    bind()
end

local function visible(object)
    local step = object
    while step and step ~= game do
        if step:IsA("GuiObject") and not step.Visible or step:IsA("LayerCollector") and not step.Enabled then
            return false
        end
        step = step.Parent
    end
    return step == game
end

local function overlaps(hub, object)
    local spot, size = Surface.Spot(hub, object)
    local area = Surface.Area(hub)
    return spot.X + size.X > 0 and spot.Y + size.Y > 0 and spot.X < area.X and spot.Y < area.Y
end

function Attach.new(hub, options)
    assert(
        type(options) == "table" and (type(options.Find) == "function" or typeof(options.To) == "Instance"),
        "Emberpine: Attach needs To (a game window) or Find (a function that returns it)"
    )
    local self = setmetatable({ Hub = hub, Options = options, Items = {}, Scope = Scope.new(hub.Scope), Shown = true }, Attach)
    if hub.Closed then
        self.Scope:Sweep()
        return self
    end
    table.insert(hub.Panels, self)
    self.Scope:Add(task.spawn(function()
        while not self.Scope.Dead do
            local target = self.Target
            if not target or not target:IsDescendantOf(game) then
                self:Aim(options.To)
                if options.Find then
                    local ok, found = Level.Call(options.Find)
                    if not ok and self.Problem ~= found then
                        self.Problem = found
                        hub:Log("Attach: " .. tostring(found))
                    end
                    if ok and typeof(found) == "Instance" and found:IsA("GuiObject") then
                        self:Aim(found)
                    end
                end
            end
            task.wait(self.Target and 2 or 0.5)
        end
    end))
    hub:Listen("look", self.Scope, function()
        self:Place()
    end)
    hub:Listen("text", self.Scope, function()
        if self.Drawn then
            self.Drawn:Sweep()
            self.Drawn, self.Frame = nil, nil
        end
        self:Place()
    end)
    Screen.Watch(self.Scope, function()
        self:Place()
    end)
    return self
end

function Attach:Aim(target)
    if target == self.Target and target and target:IsDescendantOf(game) then
        return
    end
    if self.Follow then
        self.Follow:Sweep()
        self.Follow = nil
    end
    self.Target = target
    if target and target:IsDescendantOf(game) then
        self.Follow = Scope.new(self.Scope)
        follow(self.Follow, target, function()
            self:Place()
        end)
    else
        self.Target = nil
        self:Place()
    end
end

function Attach:Show(id)
    if self.Hub.Closed then
        return self
    end
    local item = type(id) == "table" and id or self.Hub:Find(id)
    table.insert(self.Items, item)
    if self.Frame then
        self:Fill()
    end
    return self
end

function Attach:SetVisible(shown)
    self.Shown = shown ~= false
    self:Place()
end

function Attach:Draw()
    local hub, scope = self.Hub, Scope.new(self.Scope)
    self.Drawn = scope
    self.Frame = scope:Make("Frame", {
        Active = true,
        AutomaticSize = tall,
        Corner = 10,
        Pad = { 0, 0, 8, 0 },
        Paint = { BackgroundColor3 = "bg" },
        Size = UDim2.fromOffset(tonumber(self.Options.Width) or Fit.Wide(240), 0),
        Visible = false,
        ZIndex = 6,
    })
    scope:Make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Paint = { Color = "line" } }, self.Frame)
    Surface.Scale(hub, scope, self.Frame)
    scope:Make("UIListLayout", {}, self.Frame)
    local head = scope:Make("TextLabel", {
        Bold = true,
        Pad = { 0, 14, 0, 28 },
        Paint = { TextColor3 = "text" },
        Size = UDim2.new(1, 0, 0, Fit.Row(40)),
        Text = self.Options.Title or hub.Title,
        TextSize = 20,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, self.Frame)
    scope:Make("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Corner = 2,
        Paint = { BackgroundColor3 = "lamp" },
        Position = UDim2.new(0, -14, 0.5, 0),
        Size = UDim2.fromOffset(5, 18),
    }, head)
    self.List = scope:Make("ScrollingFrame", {
        AutomaticCanvasSize = tall,
        LayoutOrder = 2,
        Paint = { ScrollBarImageColor3 = "dim" },
        Size = UDim2.new(1, 0, 0, 0),
    }, self.Frame)
    self.Layout = scope:Make("UIListLayout", {}, self.List)
    scope:Connect(self.Layout:GetPropertyChangedSignal("AbsoluteContentSize"), function()
        self:Fit()
    end)
    scope:Connect(self.Frame:GetPropertyChangedSignal("AbsoluteSize"), function()
        self:Place()
    end)
    self.Frame.Parent = hub.Gui
    self.Count = 0
    self:Fill()
end

function Attach:Fill()
    while self.Count < #self.Items do
        self.Count += 1
        local index = self.Count
        local item = self.Items[index]
        Builder.Push(self.Drawn, function()
            Controls.Draw(self.Drawn, item, self.List, index, self.Hub, self.List)
        end)
    end
end

function Attach:Fit()
    local factor = Surface.Factor(self.Hub)
    local room = Surface.Area(self.Hub).Y / factor - 24 - Fit.Row(40)
    self.List.Size = UDim2.new(1, 0, 0, math.ceil(math.clamp(self.Layout.AbsoluteContentSize.Y / factor, 0, math.max(60, room))))
end

function Attach:Place()
    if self.Scope.Dead or not Screen.Ready then
        return
    end
    local target = self.Target
    local show = self.Shown and target ~= nil and visible(target) and target.AbsoluteSize.X > 1 and overlaps(self.Hub, target)
    if not show then
        if self.Frame then
            self.Frame.Visible = false
        end
        return
    end
    if not self.Frame then
        self:Draw()
    end
    self:Fit()
    local hub = self.Hub
    local spot, size = Surface.Spot(hub, target)
    local own, area = self.Frame.AbsoluteSize, Surface.Area(hub)
    local gap = tonumber(self.Options.Gap) or 8
    local spots = {
        right = Vector2.new(spot.X + size.X + gap, spot.Y),
        left = Vector2.new(spot.X - own.X - gap, spot.Y),
        bottom = Vector2.new(spot.X, spot.Y + size.Y + gap),
        top = Vector2.new(spot.X, spot.Y - own.Y - gap),
    }
    local other = { right = "left", left = "right", top = "bottom", bottom = "top" }
    local side = tostring(self.Options.Side or "Right"):lower()
    local function fits(name)
        local at = spots[name]
        return at and at.X >= 0 and at.Y >= 0 and at.X + own.X <= area.X and at.Y + own.Y <= area.Y
    end
    if not spots[side] then
        side = "right"
    end
    if not fits(side) and fits(other[side]) then
        side = other[side]
    end
    local x, y = Surface.Clamp(hub, spots[side].X, spots[side].Y, own.X, own.Y)
    self.Frame.Position = UDim2.fromOffset(math.round(x), math.round(y))
    self.Frame.Visible = true
end

function Attach:Remove()
    self.Scope:Sweep()
end

local Badge = {}
Badge.__index = Badge
Badge.Guarded = "badge"

function Attach.Badge(hub, owner, object, options)
    if getmetatable(hub) == Attach then
        hub, owner, object, options = hub.Hub, hub.Scope, owner, object
    end
    assert(typeof(object) == "Instance" and object:IsA("GuiObject"), "Emberpine: a badge needs one of the game's buttons or frames")
    options = type(options) == "table" and options or { Text = options }
    local scope = Scope.new(owner)
    local self = setmetatable({ Hub = hub, Scope = scope, Object = object }, Badge)
    self.Label = scope:Make("TextLabel", {
        AnchorPoint = Vector2.new(0.5, 1),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 0,
        Corner = 5,
        Pad = { 0, 8, 0, 16 },
        Paint = { BackgroundColor3 = "bg", TextColor3 = "text" },
        Size = UDim2.fromOffset(20, Fit.Row(22)),
        TextSize = 17,
        ZIndex = 5,
    })
    self.Bar = scope:Make("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Corner = 2,
        Paint = { BackgroundColor3 = "lamp" },
        Position = UDim2.new(0, -9, 0.5, 0),
        Size = UDim2.fromOffset(4, 12),
    }, self.Label)
    self.Paint = scope.Painted[#scope.Painted]
    Surface.Scale(hub, scope, self.Label)
    self.Label.Parent = hub.Gui
    local clip = object:FindFirstAncestorWhichIsA("ScrollingFrame")
    local function place()
        local spot, size = Surface.Spot(hub, object)
        local x, y = spot.X + size.X / 2, spot.Y + size.Y - 6
        local shown = visible(object)
        if shown and clip then
            local low, room = Surface.Spot(hub, clip)
            shown = y <= low.Y + room.Y and y - Fit.Row(22) * Surface.Factor(hub) >= low.Y and x >= low.X and x <= low.X + room.X
        end
        self.Label.Visible = shown
        self.Label.Position = UDim2.fromOffset(x, y)
    end
    hub:Listen("text", scope, function()
        Safe.Put(self.Label, "TextSize", Fit.Size(17))
        self.Label.Size = UDim2.fromOffset(20, Fit.Row(22))
        place()
    end)
    hub:Listen("look", scope, place)
    follow(scope, object, place)
    if clip then
        Safe.Changed(scope, clip, "CanvasPosition", place)
        scope:Connect(clip:GetPropertyChangedSignal("AbsoluteSize"), place)
    end
    scope:Connect(object.Destroying, function()
        scope:Sweep()
    end)
    self:Set(options.Text, options.State)
    if hub.Closed then
        scope:Sweep()
    end
    return self
end

function Badge:Set(text, state)
    self.Label.Text = tostring(text or "")
    self.Scope:Repaint(
        self.Paint,
        "BackgroundColor3",
        state == "bad" and "bad" or state == "good" and "good" or state == "off" and "line" or "lamp"
    )
end

function Badge:Remove()
    self.Scope:Sweep()
end

return Attach
