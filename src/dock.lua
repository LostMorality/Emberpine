local Env = use("env")
local Scope = use("scope")
local Screen = use("screen")
local Surface = use("surface")
local Pointer = use("pointer")
local Lamp = use("lamp")
local Util = use("util")
local Theme = use("theme")
local Safe = use("safe")
local Menus = use("menus")
local Fit = use("fit")

local Dock = {}
Dock.__index = Dock

local tall = Enum.AutomaticSize.Y

function Dock.new(hub)
    local self = setmetatable({ Hub = hub, Rows = {} }, Dock)
    for _, name in { "open", "marks", "look", "ready", "content" } do
        hub:Listen(name, hub.Scope, function()
            self:Update()
        end)
    end
    local function again()
        if self.Frame then
            self.Scope:Sweep()
            self.Frame, self.Rows, self.Dragging = nil, {}, false
        end
        self:Update()
    end
    Screen.Watch(hub.Scope, again)
    hub:Listen("text", hub.Scope, again)
    return self
end

function Dock:Draw()
    local hub = self.Hub
    local scope = Scope.new(hub.Scope)
    self.Scope = scope
    local touch = Screen.Touch
    local frame = scope:Make("Frame", {
        Active = true,
        AutomaticSize = tall,
        Corner = 8,
        Name = "List",
        Paint = { BackgroundColor3 = "bg" },
        Size = UDim2.fromOffset(Fit.Wide(touch and 160 or 200), 0),
        ZIndex = 8,
    })
    self.Frame = frame
    scope:Make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Paint = { Color = "line" } }, frame)
    Surface.Scale(hub, scope, frame)
    scope:Make("UIListLayout", {}, frame)
    local head = scope:Make("TextButton", {
        BackgroundTransparency = 1,
        Bold = true,
        LayoutOrder = -5000,
        Pad = { 0, 12, 0, 16 },
        Paint = { TextColor3 = "text" },
        Size = UDim2.new(1, 0, 0, Fit.Row(touch and 42 or 34)),
        Text = hub.Title,
        TextTruncate = Enum.TextTruncate.AtEnd,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, frame)
    scope:Make("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Corner = 2,
        Paint = { BackgroundColor3 = "lamp" },
        Position = UDim2.new(0, -16, 0.5, 0),
        Size = UDim2.fromOffset(4, 18),
    }, head)
    hub:Listen("title", scope, function()
        head.Text = hub.Title
    end)
    hub.Tip.Bind(scope, head, function()
        return "Click to open the menu. Drag to move this."
    end)
    self:Grab(scope, head, function()
        hub:Toggle(true)
    end)
    scope:Connect(frame:GetPropertyChangedSignal("AbsoluteSize"), function()
        self:Place()
    end)
    frame.Parent = hub.Gui
end

function Dock:Grab(scope, object, tap)
    local hub, frame = self.Hub, self.Frame
    local from, start, moved
    Pointer.Drag(scope, object, {
        Start = function(input)
            from, start, moved = input.Position, frame.Position, false
            self.Dragging = true
        end,
        Move = function(input)
            local gap = input.Position - from
            if moved or gap.Magnitude > 6 then
                moved = true
                local size = frame.AbsoluteSize
                local x, y = Surface.Clamp(hub, start.X.Offset + gap.X, start.Y.Offset + gap.Y, size.X, size.Y)
                frame.Position = UDim2.fromOffset(x, y)
            end
        end,
        Stop = function(lost)
            self.Dragging = false
            if hub.Closed or scope.Dead then
                return
            end
            if moved then
                hub:SetLook("Dock", { X = frame.Position.X.Offset, Y = frame.Position.Y.Offset })
            elseif not lost then
                tap()
            end
        end,
    })
end

function Dock:Place()
    local hub, frame = self.Hub, self.Frame
    if not frame or self.Dragging then
        return
    end
    local area, size = Surface.Area(hub), frame.AbsoluteSize
    local scale = Fit.Scales[frame]
    local now = Safe.Read(scale, "Scale", 1)
    local fits = math.min(Surface.Factor(hub), (area.Y - 12) * now / math.max(size.Y, 1))
    if math.abs(fits - now) > 0.005 then
        Safe.Put(scale, "Scale", fits)
        size = size * (fits / now)
    end
    local place = hub.Look.Dock or {}
    local x, y = Surface.Clamp(hub, tonumber(place.X) or area.X, tonumber(place.Y) or (area.Y - size.Y) / 2, size.X, size.Y)
    if x < 420 and y < 260 and not hub.Look.Dock then
        y = math.min(270, area.Y - size.Y - 6)
    end
    if not hub.Look.Dock then
        x, y = Menus.Stack(hub, x, y, size.X, size.Y)
    end
    frame.Position = UDim2.fromOffset(math.round(x), math.round(y))
    self:Tell()
end

function Dock:Tell()
    local frame = self.Frame
    local at, size = frame.Position, frame.AbsoluteSize
    local now = frame.Visible and ("%d %d %d %d"):format(at.X.Offset, at.Y.Offset, size.X, size.Y) or ""
    if self.Told ~= now then
        self.Told = now
        Menus.Shifted(self.Hub)
    end
end

function Dock:Row(item, pinned)
    local hub = self.Hub
    local scope = Scope.new(self.Scope)
    local row = { Scope = scope, Pinned = pinned }
    row.Label = scope:Make(pinned and "TextButton" or "TextLabel", {
        AutomaticSize = tall,
        BackgroundTransparency = 1,
        Pad = { 4, pinned and 50 or 10, 6, 16 },
        Paint = { TextColor3 = "text" },
        RichText = true,
        Size = UDim2.new(1, 0, 0, Fit.Row(pinned and Screen.Touch and 46 or 32)),
        TextSize = 18,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, self.Frame)
    row.Paint = scope.Painted[#scope.Painted]
    row.Lamp = Lamp.new(scope, { Corner = 2, Position = UDim2.fromOffset(-16, 3), Size = UDim2.new(0, 4, 1, -4) }, row.Label)
    if pinned then
        local switch = scope:Make("Frame", {
            AnchorPoint = Vector2.new(1, 0.5),
            Corner = 5,
            Name = "Switch",
            Paint = { BackgroundColor3 = "line" },
            Position = UDim2.new(1, 40, 0.5, 1),
            Size = UDim2.fromOffset(28, 16),
        }, row.Label)
        local back = scope.Painted[#scope.Painted]
        local knob = scope:Make("Frame", {
            AnchorPoint = Vector2.new(0, 0.5),
            Corner = 3,
            Paint = { BackgroundColor3 = "dim" },
            Size = UDim2.fromOffset(10, 10),
        }, switch)
        local face = scope.Painted[#scope.Painted]
        function row.Show(on)
            scope:Repaint(back, "BackgroundColor3", on and "lamp" or "line")
            scope:Repaint(face, "BackgroundColor3", on and "ink" or "dim")
            knob.Position = UDim2.new(0, on and 15 or 3, 0.5, 0)
        end
        self:Grab(scope, row.Label, function()
            if not item.Locked then
                item:Set(not item.Value)
            end
        end)
        hub.Tip.Bind(scope, row.Label, function()
            return item.Tip
        end)
    end
    return row
end

function Dock:Update()
    local hub = self.Hub
    if hub.Closed or not Screen.Ready then
        return
    end
    local list, pinned = {}, {}
    for _, item in hub.Look.List and hub:Pins() or {} do
        table.insert(list, item)
        pinned[item] = true
    end
    local active = {}
    for _, item in hub.Look.List and hub:Active() or {} do
        if not pinned[item] then
            table.insert(active, item)
        end
    end
    local show = not hub.Open and hub.Started and (#list + #active > 0 or Safe.Read(Env.Input, "TouchEnabled", false))
    if not show then
        if self.Frame then
            self.Frame.Visible = false
            self:Tell()
        end
        return
    end
    if not self.Frame then
        self:Draw()
    end
    local seen, most = {}, Screen.Phone and 5 or 9
    table.sort(active, function(a, b)
        if (a.State == "problem") ~= (b.State == "problem") then
            return a.State == "problem"
        end
        return (a.Since or 0) < (b.Since or 0)
    end)
    most = #list > 0 and math.max(most, #list + (Screen.Phone and 1 or 2)) or most
    table.move(active, 1, math.min(#active, most - #list), #list + 1, list)
    for index, item in list do
        seen[item] = true
        local row = self.Rows[item]
        if row and row.Pinned ~= pinned[item] then
            row.Scope:Sweep()
            row = nil
        end
        if not row then
            row = self:Row(item, pinned[item])
            self.Rows[item] = row
        end
        row.Scope:Repaint(row.Paint, "TextColor3", (item.Value or not pinned[item]) and "text" or "dim")
        Safe.Put(row.Label, "TextTransparency", item.Locked and pinned[item] and 0.5 or 0)
        Safe.Put(row.Label, "LayoutOrder", item.State == "problem" and not pinned[item] and index - 1000 or index)
        local note = (not Screen.Phone or item.State == "problem") and item.Status or nil
        row.Label.Text = Util.Escape(item.Text)
            .. (
                note
                    and ('\n<font size="%d" color="%s">%s</font>'):format(
                        Fit.Size(17),
                        Theme.Hex(item.State == "problem" and "bad" or "dim"),
                        Util.Escape(note)
                    )
                or ""
            )
        row.Lamp(item.Value and item.State or "off")
        if row.Show then
            row.Show(item.Value)
        end
    end
    for item, row in table.clone(self.Rows) do
        if not seen[item] then
            row.Scope:Sweep()
            self.Rows[item] = nil
        end
    end
    self.Frame.Visible = true
    self:Place()
end

return Dock
