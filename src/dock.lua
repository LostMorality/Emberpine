local Env = use("env")
local Scope = use("scope")
local Screen = use("screen")
local Surface = use("surface")
local Pointer = use("pointer")
local Lamp = use("lamp")
local Util = use("util")
local Theme = use("theme")

local Dock = {}
Dock.__index = Dock

local tall = Enum.AutomaticSize.Y

function Dock.new(hub)
    local self = setmetatable({ Hub = hub, Rows = {} }, Dock)
    for _, name in { "open", "marks", "look", "ready" } do
        hub:Listen(name, hub.Scope, function()
            self:Update()
        end)
    end
    Screen.Watch(hub.Scope, function()
        if self.Frame then
            self.Scope:Sweep()
            self.Frame, self.Rows = nil, {}
        end
        self:Update()
    end)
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
        Size = UDim2.fromOffset(touch and 170 or 220, 0),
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
        Size = UDim2.new(1, 0, 0, touch and 42 or 34),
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
    local from, start, moved
    Pointer.Drag(scope, head, {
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
                hub:Toggle(true)
            end
        end,
    })
    scope:Connect(frame:GetPropertyChangedSignal("AbsoluteSize"), function()
        self:Place()
    end)
    frame.Parent = hub.Gui
end

function Dock:Place()
    local hub, frame = self.Hub, self.Frame
    if not frame or self.Dragging then
        return
    end
    local area, size = Surface.Area(hub), frame.AbsoluteSize
    local place = hub.Look.Dock or {}
    local x, y = Surface.Clamp(hub, tonumber(place.X) or area.X, tonumber(place.Y) or (area.Y - size.Y) / 2, size.X, size.Y)
    if x < 420 and y < 260 and not hub.Look.Dock then
        y = math.min(270, area.Y - size.Y - 6)
    end
    frame.Position = UDim2.fromOffset(math.round(x), math.round(y))
end

function Dock:Update()
    local hub = self.Hub
    if hub.Closed or not Screen.Ready then
        return
    end
    local active = hub.Look.List and hub:Active() or {}
    local show = not hub.Open and hub.Started and (#active > 0 or Env.Input.TouchEnabled)
    if not show then
        if self.Frame then
            self.Frame.Visible = false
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
    for index, item in active do
        if index > most then
            break
        end
        seen[item] = true
        local row = self.Rows[item]
        if not row then
            local scope = Scope.new(self.Scope)
            row = { Scope = scope }
            row.Label = scope:Make("TextLabel", {
                AutomaticSize = tall,
                Pad = { 4, 10, 6, 16 },
                Paint = { TextColor3 = "text" },
                RichText = true,
                Size = UDim2.new(1, 0, 0, 30),
                TextSize = 16,
                TextWrapped = true,
            }, self.Frame)
            row.Lamp = Lamp.new(scope, { Corner = 2, Position = UDim2.fromOffset(-16, 3), Size = UDim2.new(0, 4, 1, -4) }, row.Label)
            self.Rows[item] = row
        end
        row.Label.LayoutOrder = item.State == "problem" and index - 1000 or index
        local note = (not Screen.Phone or item.State == "problem") and item.Status or nil
        row.Label.Text = Util.Escape(item.Text)
            .. (
                note
                    and ('\n<font size="15" color="%s">%s</font>'):format(
                        Theme.Hex(item.State == "problem" and "bad" or "dim"),
                        Util.Escape(note)
                    )
                or ""
            )
        row.Lamp(item.State)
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
