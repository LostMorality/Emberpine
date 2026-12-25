local Theme = use("theme")
local Env = use("env")
local Safe = use("safe")
local Level = use("level")
local Fit = use("fit")

local Scope = {}
Scope.__index = Scope

local family = "rbxasset://fonts/families/TitilliumWeb.json"
pcall(function()
    Scope.Regular = Font.new(family)
    Scope.Bold = Font.new(family, Enum.FontWeight.Bold)
end)

function Scope.Face(object, bold)
    if not Scope.Regular or not Safe.Put(object, "FontFace", bold and Scope.Bold or Scope.Regular) then
        Safe.Put(object, "Font", Enum.Font.TitilliumWeb)
    end
end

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
        TextSize = 19,
        TextXAlignment = Enum.TextXAlignment.Left,
    },
    TextButton = { BorderSizePixel = 0, AutoButtonColor = false, TextSize = 19, Text = "" },
    TextBox = {
        BorderSizePixel = 0,
        TextSize = 19,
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
    return self:Add(signal:Connect(Level.Home and function(...)
        Level.Raise()
        handler(...)
    end or handler))
end

function Scope.Drop(thing)
    local kind = typeof(thing)
    if kind == "Instance" then
        thing:Destroy()
    elseif kind == "RBXScriptConnection" then
        thing:Disconnect()
    elseif kind == "function" then
        local ok, problem = Level.Call(thing)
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
        Safe.Put(entry[1], property, Theme.Colors[role])
    end
end

function Scope:Make(class, props, parent)
    local object = Safe.New(class)
    if base[class] then
        Safe.Fill(object, base[class])
    end
    local text = class == "TextLabel" or class == "TextButton" or class == "TextBox"
    if text then
        Scope.Face(object, props.Bold)
    end
    local plain = {}
    for property, value in props do
        if property == "Corner" then
            local corner = Safe.New("UICorner")
            Safe.Put(corner, "CornerRadius", UDim.new(0, value))
            corner.Parent = object
        elseif property == "Pad" then
            local pad = Safe.New("UIPadding")
            Safe.Fill(pad, {
                PaddingTop = UDim.new(0, value[1]),
                PaddingRight = UDim.new(0, value[2]),
                PaddingBottom = UDim.new(0, value[3]),
                PaddingLeft = UDim.new(0, value[4]),
            })
            pad.Parent = object
        elseif property == "Paint" then
            self:Paint(object, value, props.Fade)
        elseif property ~= "Fade" and property ~= "Bold" then
            plain[property] = value
        end
    end
    if text then
        plain.TextSize = Fit.Size(plain.TextSize or base[class].TextSize)
    end
    Safe.Fill(object, plain)
    object.Parent = parent
    self.Made[object] = true
    if text then
        Fit.Add(object)
    end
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
        Safe.Fill(object, goal)
        return
    end
    local ok = pcall(function()
        local tween = Env.Tween:Create(object, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
        playing[object] = tween
        tween:Play()
    end)
    if not ok then
        Safe.Fill(object, goal)
    end
end

return Scope
