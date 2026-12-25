local Scope = use("scope")
local Surface = use("surface")
local Screen = use("screen")
local Safe = use("safe")

local Popup = {}

function Popup.Open(hub, anchor, width, height, build)
    Popup.Close(hub)
    hub.Tip.Hide()
    local scope = Scope.new(hub.Scope)
    hub.Popup = scope
    scope:Add(function()
        if hub.Popup == scope then
            hub.Popup = nil
        end
    end)
    local back = scope:Make("TextButton", {
        BackgroundTransparency = 1,
        Size = UDim2.fromScale(1, 1),
        ZIndex = 50,
    })
    scope:Connect(back.Activated, function()
        if not hub.Holding then
            Popup.Close(hub)
        end
    end)
    local factor = Surface.Factor(hub)
    local spot, size = Surface.Spot(hub, anchor)
    local area = Surface.Area(hub)
    height = math.min(height, (area.Y - 24) / factor)
    local x = spot.X + size.X - width * factor
    local y = spot.Y + size.Y + 4
    if y + height * factor > area.Y - 6 then
        y = spot.Y - height * factor - 4
    end
    x, y = Surface.Clamp(hub, x, y, width * factor, height * factor)
    local frame = scope:Make("Frame", {
        Active = true,
        Corner = 8,
        Paint = { BackgroundColor3 = "raise" },
        Position = UDim2.fromOffset(x, y),
        Size = UDim2.fromOffset(width, height),
        ZIndex = 51,
    }, back)
    local edge = scope:Make("UIStroke", { Paint = { Color = "line" } }, frame)
    Safe.Put(edge, "ApplyStrokeMode", Enum.ApplyStrokeMode.Border)
    Surface.Scale(hub, scope, frame)
    build(scope, frame, height)
    back.Parent = hub.Gui
    Screen.Watch(scope, function()
        Popup.Close(hub)
    end)
    hub:Listen("look", scope, function()
        if Surface.Factor(hub) ~= factor then
            Popup.Close(hub)
        end
    end)
    scope:Add(task.spawn(function()
        while not scope.Dead do
            task.wait(0.1)
            if not scope.Dead and not Surface.Shown(hub, anchor) then
                task.defer(scope.Sweep, scope)
                return
            end
        end
    end))
    return scope
end

function Popup.Close(hub)
    local open = hub.Popup
    hub.Popup = nil
    if open then
        open:Sweep()
    end
end

return Popup
