local Screen = use("screen")

local Surface = {}

local sizes = { S = 0.88, M = 1, L = 1.15 }

function Surface.Factor(hub)
    return sizes[hub.Look.Size] or 1
end

function Surface.Scale(hub, scope, object)
    local scale = Instance.new("UIScale")
    scale.Scale = Surface.Factor(hub)
    scale.Parent = object
    hub:Listen("look", scope, function()
        scale.Scale = Surface.Factor(hub)
    end)
    return scale
end

function Surface.Shown(hub, object)
    while object and object ~= hub.Gui do
        if object:IsA("GuiObject") and not object.Visible then
            return false
        end
        object = object.Parent
    end
    return object ~= nil
end

function Surface.Spot(hub, object)
    local origin = hub.Gui.AbsolutePosition
    return object.AbsolutePosition - origin, object.AbsoluteSize
end

function Surface.Area(hub)
    local size = hub.Gui.AbsoluteSize
    if size.X < 100 or size.Y < 100 then
        return Screen.Size
    end
    return size
end

function Surface.Clamp(hub, x, y, width, height)
    local area = Surface.Area(hub)
    return math.clamp(x, 6, math.max(6, area.X - width - 6)), math.clamp(y, 6, math.max(6, area.Y - height - 6))
end

return Surface
