local Screen = use("screen")
local Safe = use("safe")
local Fit = use("fit")

local Surface = {}

local sizes = { S = 0.88, M = 1, L = 1.15 }

function Surface.Factor(hub)
    if hub.Look.Size == "XL" then
        local area = Surface.Area(hub)
        local fits = math.min((area.X - 24) / 600, (area.Y - 24) / 400)
        return math.clamp(math.floor(fits * 100) / 100, sizes.L, 1.5)
    end
    return sizes[hub.Look.Size] or 1
end

function Surface.Scale(hub, scope, object)
    local scale = Safe.New("UIScale")
    Safe.Put(scale, "Scale", Surface.Factor(hub))
    scale.Parent = object
    Fit.Scales[object] = scale
    local function fit()
        Safe.Put(scale, "Scale", Surface.Factor(hub))
        if hub.Look.Size == "XL" and Fit.Big() then
            Fit.All()
        end
    end
    hub:Listen("look", scope, fit)
    Screen.Watch(scope, fit)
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
