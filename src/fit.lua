local Env = use("env")
local Safe = use("safe")
local Theme = use("theme")
local Util = use("util")

local Fit = { Scales = setmetatable({}, { __mode = "k" }), Text = 100 }

local normal = 1.15
local ratio = normal

Fit.Sizes = { S = 88, M = 100, L = 115, XL = 150 }

function Fit.Percent(value, low, high)
    value = Fit.Sizes[value] or tonumber(value)
    return value and value == value and math.clamp(math.round(value), low, high) or nil
end

function Fit.Use(percent)
    Fit.Text, ratio = percent, percent / 100 * normal
end

function Fit.Ratio()
    return ratio
end

function Fit.Size(size)
    return math.max(1, math.round(size * ratio))
end

function Fit.Row(height)
    return math.round(height + 29 * (ratio - 1))
end

function Fit.Wide(width)
    return math.round(width * ratio)
end

Util.Size = Fit.Size

local capped = setmetatable({}, { __mode = "k" })
local waiting = {}
local busy = false
local text = { TextLabel = true, TextButton = true, TextBox = true }

function Fit.Big()
    local ok, big = pcall(function()
        return Env.Gui.PreferredTextSize.Name ~= "Medium"
    end)
    return ok and big
end

function Fit.Still()
    local ok, still = pcall(function()
        return Env.Gui.ReducedMotionEnabled
    end)
    return ok and still == true
end

local function cap(object, big)
    local limit = capped[object]
    local ok, size, grows = pcall(function()
        local way = object.AutomaticSize
        return object.TextSize, way == Enum.AutomaticSize.Y or way == Enum.AutomaticSize.XY
    end)
    if not big or not ok or grows then
        if limit then
            limit:Destroy()
            capped[object] = nil
        end
        return
    end
    local step = object.Parent
    while step and step.ClassName ~= "ScreenGui" do
        size *= Fit.Scales[step] and Safe.Read(Fit.Scales[step], "Scale", 1) or 1
        step = step.Parent
    end
    if not limit then
        limit = Safe.New("UITextSizeConstraint")
        capped[object] = limit
    end
    Safe.Put(limit, "MaxTextSize", math.max(1, math.round(size)))
    limit.Parent = object
end

local function flush()
    local list, big = waiting, Fit.Big()
    waiting, busy = {}, false
    for object in list do
        if object.Parent then
            cap(object, big)
        end
    end
end

local function later()
    if not busy then
        busy = true
        task.defer(flush)
    end
end

function Fit.Add(object)
    if Fit.Big() then
        waiting[object] = true
        later()
    end
end

function Fit.All()
    for scope in Theme.Scopes do
        for object in scope.Made do
            if typeof(object) == "Instance" and text[object.ClassName] then
                waiting[object] = true
            end
        end
    end
    later()
end

function Fit.Start(hub)
    if next(capped) or Fit.Big() then
        Fit.All()
    end
    hub:Listen("look", hub.Scope, function()
        if Fit.Big() then
            Fit.All()
        end
    end)
    if Env.Gui then
        Safe.Changed(hub.Scope, Env.Gui, "PreferredTextSize", Fit.All)
    end
end

return Fit
