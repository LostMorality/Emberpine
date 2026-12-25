local Theme = use("theme")
local Env = use("env")

local Scope = {}
Scope.__index = Scope

local family = "rbxasset://fonts/families/TitilliumWeb.json"
Scope.Regular = Font.new(family)
Scope.Bold = Font.new(family, Enum.FontWeight.Bold)

local base = {
    Frame = { BorderSizePixel = 0 },
    ScrollingFrame = {
        BorderSizePixel = 0,
        BackgroundTransparency = 1,
        ScrollBarThickness = 4,
        CanvasSize = UDim2.new(),
        ScrollingDirection = Enum.ScrollingDirection.Y,
        ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
    },
    TextLabel = {
        BorderSizePixel = 0,
        BackgroundTransparency = 1,
        TextSize = 17,
        TextXAlignment = Enum.TextXAlignment.Left,
    },
    TextButton = { BorderSizePixel = 0, AutoButtonColor = false, TextSize = 17, Text = "" },
    TextBox = {
        BorderSizePixel = 0,
        TextSize = 17,
        Text = "",
        ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Left,
    },
    ImageLabel = { BorderSizePixel = 0, BackgroundTransparency = 1 },
    UIListLayout = { SortOrder = Enum.SortOrder.LayoutOrder },
}

function Scope.new(parent)
    local scope = setmetatable({ Held = {}, Made = {}, Painted = {}, Parent = parent, Dead = false }, Scope)
    Theme.Scopes[scope] = true
    if parent then
        parent.Held[scope] = true
    end
    return scope
end

function Scope:Add(thing)
    if self.Dead then
        Scope.Drop(thing)
        return thing
    end
    self.Held[thing] = true
    return thing
end

function Scope:Remove(thing)
    if self.Held[thing] then
        self.Held[thing] = nil
        Scope.Drop(thing)
    end
end

function Scope:Connect(signal, handler)
    return self:Add(signal:Connect(handler))
end

function Scope.Drop(thing)
    local kind = typeof(thing)
    if kind == "Instance" then
        thing:Destroy()
    elseif kind == "RBXScriptConnection" then
        thing:Disconnect()
    elseif kind == "function" then
        local ok, problem = pcall(thing)
        if not ok then
            warn("Emberpine cleanup: " .. tostring(problem))
        end
    elseif kind == "thread" then
        pcall(task.cancel, thing)
    elseif kind == "table" then
        local ok, problem = pcall(function()
            local stop = thing.Sweep or thing.Disconnect or thing.Destroy
            stop(thing)
        end)
        if not ok then
            warn("Emberpine cleanup: " .. tostring(problem))
        end
    end
end

function Scope:Sweep()
    if self.Dead then
        return
    end
    self.Dead = true
    Theme.Scopes[self] = nil
    if self.Parent then
        self.Parent.Held[self] = nil
    end
    local held = self.Held
    self.Held, self.Made, self.Painted = {}, {}, {}
    local last = {}
    for thing in held do
        if typeof(thing) == "Instance" then
            table.insert(last, thing)
        elseif type(thing) == "function" or type(thing) == "table" then
            Scope.Drop(thing)
        end
    end
    for thing in held do
        local kind = type(thing)
        if kind == "thread" or typeof(thing) == "RBXScriptConnection" then
            Scope.Drop(thing)
        end
    end
    for _, thing in last do
        thing:Destroy()
    end
end

function Scope:Paint(object, paint, fade)
    local entry = { object, paint, fade }
    table.insert(self.Painted, entry)
    Theme.Apply(entry)
    return entry
end

function Scope:Repaint(entry, property, role)
    if entry[2][property] ~= role then
        entry[2][property] = role
        entry[1][property] = Theme.Colors[role]
    end
end

function Scope:Make(class, props, parent)
    local object = Instance.new(class)
    local start = base[class]
    if start then
        for property, value in start do
            object[property] = value
        end
    end
    if class == "TextLabel" or class == "TextButton" or class == "TextBox" then
        object.FontFace = props.Bold and Scope.Bold or Scope.Regular
    end
    for property, value in props do
        if property == "Corner" then
            local corner = Instance.new("UICorner")
            corner.CornerRadius = UDim.new(0, value)
            corner.Parent = object
        elseif property == "Pad" then
            local pad = Instance.new("UIPadding")
            pad.PaddingTop, pad.PaddingRight = UDim.new(0, value[1]), UDim.new(0, value[2])
            pad.PaddingBottom, pad.PaddingLeft = UDim.new(0, value[3]), UDim.new(0, value[4])
            pad.Parent = object
        elseif property == "Paint" then
            self:Paint(object, value, props.Fade)
        elseif property ~= "Fade" and property ~= "Bold" then
            object[property] = value
        end
    end
    object.Parent = parent
    self.Made[object] = true
    if not parent or not self.Made[parent] then
        self:Add(object)
    end
    return object
end

local playing = setmetatable({}, { __mode = "k" })

function Scope:Tween(object, seconds, goal)
    if not Theme.Motion then
        if playing[object] then
            playing[object]:Cancel()
            playing[object] = nil
        end
        for property, value in goal do
            object[property] = value
        end
        return
    end
    local tween = Env.Tween:Create(object, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
    playing[object] = tween
    tween:Play()
end

return Scope
