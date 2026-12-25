local Api, Enums, Used = ...
Used = Used or {}

local Fake = { Deferred = false, Now = 1000, Errors = {}, Warnings = {}, Files = {}, Folders = {}, Clipboard = nil, Live = 0, Links = 0 }
local env = setmetatable({}, { __index = getfenv() })
Fake.Env = env
Fake.Gone = {}
Fake.Used, Fake.Api = Used, Api

local function library(level)
    level += 1
    while debug.info(level, "s") == "[C]" do
        level += 1
    end
    return (debug.info(level, "s") or ""):find("Emberpine", 1, true) ~= nil
end

local function use(name, level)
    if not Used[name] and library((level or 2) + 1) then
        Used[name] = true
    end
end

local function wrong(text)
    if library(3) then
        table.insert(Fake.Errors, text .. "\n" .. debug.traceback())
    end
    error(text, 3)
end

local function kind(name)
    return {
        __type = name,
        __tostring = function(self)
            return name .. "(" .. tostring(rawget(self, "Name") or "") .. ")"
        end,
    }
end

function env.typeof(value)
    if type(value) == "table" then
        local meta = getmetatable(value)
        if type(meta) == "table" and meta.__type then
            return meta.__type
        end
    end
    return type(value)
end

local plus = {}
local function vector(name, keys)
    local meta = kind(name)
    local function new(...)
        local given, made = { ... }, {}
        for index, key in keys do
            made[key] = given[index] or 0
        end
        return setmetatable(made, meta)
    end
    meta.__index = function(self, key)
        if key == "Magnitude" then
            local sum = 0
            for _, part in keys do
                sum += self[part] ^ 2
            end
            return sum ^ 0.5
        end
        return nil
    end
    local function each(a, b, act)
        local out = {}
        for index, key in keys do
            out[index] = act(type(a) == "number" and a or a[key], type(b) == "number" and b or b[key])
        end
        return new(table.unpack(out))
    end
    meta.__add = function(a, b)
        return each(a, b, function(x, y)
            return x + y
        end)
    end
    meta.__sub = function(a, b)
        return each(a, b, function(x, y)
            return x - y
        end)
    end
    meta.__mul = function(a, b)
        return each(a, b, function(x, y)
            return x * y
        end)
    end
    meta.__div = function(a, b)
        return each(a, b, function(x, y)
            return x / y
        end)
    end
    meta.__eq = function(a, b)
        for _, key in keys do
            if a[key] ~= b[key] then
                return false
            end
        end
        return true
    end
    return { new = new, zero = new() }
end
env.Vector2 = vector("Vector2", { "X", "Y" })
env.Vector3 = vector("Vector3", { "X", "Y", "Z" })

local udim = kind("UDim")
env.UDim = {
    new = function(s, o)
        return setmetatable({ Scale = s or 0, Offset = o or 0 }, udim)
    end,
}
local udim2 = kind("UDim2")
env.UDim2 = {
    new = function(a, b, c, d)
        if type(a) == "table" then
            return setmetatable({ X = a, Y = b }, udim2)
        end
        return setmetatable({ X = env.UDim.new(a, b), Y = env.UDim.new(c, d) }, udim2)
    end,
    fromOffset = function(x, y)
        return env.UDim2.new(0, x, 0, y)
    end,
    fromScale = function(x, y)
        return env.UDim2.new(x, 0, y, 0)
    end,
}

local color = kind("Color3")
color.__eq = function(a, b)
    return math.abs(a.R - b.R) < 1e-5 and math.abs(a.G - b.G) < 1e-5 and math.abs(a.B - b.B) < 1e-5
end
local colorMethods = {}
color.__index = colorMethods
env.Color3 = {
    new = function(r, g, b)
        return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, color)
    end,
}
function env.Color3.fromHex(hex)
    hex = hex:gsub("#", "")
    assert(#hex == 6 and hex:match("^%x+$"), "bad hex")
    return env.Color3.new(tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255)
end
function env.Color3.fromHSV(h, s, v)
    local i = math.floor(h * 6)
    local f = h * 6 - i
    local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
    local set = ({ [0] = { v, t, p }, { q, v, p }, { p, v, t }, { p, q, v }, { t, p, v }, { v, p, q } })[i % 6]
    return env.Color3.new(table.unpack(set))
end
function colorMethods:ToHex()
    return ("%02x%02x%02x"):format(math.round(self.R * 255), math.round(self.G * 255), math.round(self.B * 255))
end
function colorMethods:Lerp(o, a)
    return env.Color3.new(self.R + (o.R - self.R) * a, self.G + (o.G - self.G) * a, self.B + (o.B - self.B) * a)
end
function colorMethods:ToHSV()
    local high, low = math.max(self.R, self.G, self.B), math.min(self.R, self.G, self.B)
    local gap, h = high - low, 0
    if gap > 0 then
        if high == self.R then
            h = (self.G - self.B) / gap % 6
        elseif high == self.G then
            h = (self.B - self.R) / gap + 2
        else
            h = (self.R - self.G) / gap + 4
        end
    end
    return h / 6, high == 0 and 0 or gap / high, high
end

for _, name in { "NumberSequence", "ColorSequence", "NumberSequenceKeypoint", "ColorSequenceKeypoint", "TweenInfo", "Font" } do
    local meta = kind(name)
    env[name] = {
        new = function(...)
            local given = { ... }
            if name == "NumberSequence" and type(given[1]) == "table" then
                local last = -1
                assert(#given[1] >= 2 and #given[1] <= 20, "sequence size")
                for _, point in given[1] do
                    assert(point[1] >= last, "sequence order")
                    last = point[1]
                end
                assert(given[1][1][1] == 0 and last == 1, "sequence ends")
            end
            return setmetatable(given, meta)
        end,
    }
end

local enumItem = kind("EnumItem")
env.Enum = setmetatable({}, {
    __index = function(self, name)
        assert(Enums[name], "no enum " .. name)
        local set = {}
        for item, value in Enums[name] do
            set[item] = setmetatable({ Name = item, Value = value, EnumType = name }, enumItem)
        end
        local made = setmetatable({}, {
            __index = function(_, item)
                if not set[item] then
                    error(item .. " is not a valid member of Enum." .. name, 2)
                end
                use("Enum." .. name .. "." .. item)
                return set[item]
            end,
        })
        rawset(self, name, made)
        return made
    end,
})

local queue, count = {}, 0
local function push(at, thread, ...)
    count += 1
    local entry = { At = at, Order = count, Thread = thread, Given = table.pack(...) }
    table.insert(queue, entry)
    return entry
end
local function run(thread, ...)
    if coroutine.status(thread) ~= "suspended" then
        return
    end
    local ok, problem = coroutine.resume(thread, ...)
    if not ok then
        table.insert(Fake.Errors, tostring(problem) .. "\n" .. debug.traceback(thread))
    end
end
local levels = setmetatable({}, { __mode = "k" })
function Fake.Identity()
    Fake.Levels = levels
    env.getthreadidentity = function()
        return levels[coroutine.running()] or 8
    end
    env.setthreadidentity = function(level)
        levels[coroutine.running()] = level
    end
end
local function threaded(value)
    if type(value) == "thread" then
        return value
    end
    local thread = coroutine.create(value)
    levels[thread] = levels[coroutine.running()]
    return thread
end
local dead = setmetatable({}, { __mode = "k" })
local function alive(thread, ...)
    if select("#", ...) > 0 and coroutine.status(thread) == "dead" then
        error("cannot spawn non-suspended coroutine with arguments", 3)
    end
end
env.task = {
    spawn = function(value, ...)
        local thread = threaded(value)
        alive(thread, ...)
        run(thread, ...)
        return thread
    end,
    defer = function(value, ...)
        local thread = threaded(value)
        alive(thread, ...)
        push(Fake.Now, thread, ...)
        return thread
    end,
    delay = function(seconds, value, ...)
        local thread = threaded(value)
        push(Fake.Now + math.max(seconds, 0.001), thread, ...)
        return thread
    end,
    wait = function(seconds)
        push(Fake.Now + math.max(seconds or 0, 0.016), coroutine.running(), seconds)
        return coroutine.yield()
    end,
    cancel = function(thread)
        if thread == coroutine.running() then
            error("cannot cancel thread")
        end
        dead[thread] = true
        if coroutine.status(thread) == "suspended" then
            coroutine.close(thread)
        end
    end,
}
function Fake.Step(seconds)
    local goal = Fake.Now + (seconds or 0)
    local guard = 0
    while true do
        local best
        for index, entry in queue do
            if
                entry.At <= goal
                and (not best or entry.At < queue[best].At or entry.At == queue[best].At and entry.Order < queue[best].Order)
            then
                best = index
            end
        end
        if not best then
            break
        end
        guard += 1
        assert(guard < 200000, "runaway loop")
        local entry = table.remove(queue, best)
        Fake.Now = math.max(Fake.Now, entry.At)
        if not dead[entry.Thread] then
            run(entry.Thread, table.unpack(entry.Given, 1, entry.Given.n))
        end
    end
    Fake.Now = goal
end
function Fake.Pending()
    local n = 0
    for _, entry in queue do
        if not dead[entry.Thread] and coroutine.status(entry.Thread) == "suspended" then
            n += 1
        end
    end
    return n
end
env.os = setmetatable({
    clock = function()
        return Fake.Now
    end,
}, { __index = os })
env.warn = function(...)
    table.insert(Fake.Warnings, table.concat({ ... }, " "))
end

local serial = 0
local function order(list)
    local out = {}
    for made in list do
        table.insert(out, made)
    end
    table.sort(out, function(a, b)
        return a.Id < b.Id
    end)
    return out
end
local link = kind("RBXScriptConnection")
link.__index = {
    Disconnect = function(self)
        if self.Connected then
            self.Connected = false
            self.Soft = Fake.Dying
            Fake.Links -= 1
            self.Signal[self] = nil
        end
    end,
}
local signal = kind("RBXScriptSignal")
signal.__index = {
    Connect = function(self, handler)
        assert(type(handler) == "function", "handler")
        local made = setmetatable({ Connected = true, Signal = self.List, Handler = handler }, link)
        serial += 1
        made.Id = serial
        made.Thread = coroutine.running()
        self.List[made] = true
        Fake.Links += 1
        return made
    end,
    Raise = function(self, ...)
        local given = table.pack(...)
        for _, made in order(self.List) do
            if made.Connected and Fake.Deferred then
                local thread
                thread = coroutine.create(function(...)
                    if made.Connected or made.Soft then
                        made.Handler(...)
                    end
                end)
                levels[thread] = levels[made.Thread]
                push(Fake.Now, thread, table.unpack(given, 1, given.n))
            elseif made.Connected then
                local thread = coroutine.create(made.Handler)
                levels[thread] = levels[made.Thread]
                env.task.spawn(thread, ...)
            end
        end
    end,
    Fire = function(self, ...)
        self:Raise(...)
        if Fake.Deferred then
            Fake.Step(0)
        end
    end,
}
local function newSignal()
    return setmetatable({ List = {} }, signal)
end
Fake.Signal = newSignal

local defaults = {
    Visible = true,
    Enabled = true,
    Text = "",
    Active = false,
    LayoutOrder = 0,
    BackgroundTransparency = 0,
    Rotation = 0,
    Archivable = true,
    ScrollingEnabled = true,
    TextTransparency = 0,
}
local instance = kind("Instance")
local state = setmetatable({}, { __mode = "k" })
local methods = {}

local function measure(object)
    local data = state[object]
    if data.Class == "ScreenGui" then
        return Fake.GuiSize or Fake.Size, env.Vector2.new(0, -36), 1
    end
    local parent = data.Parent
    if not parent or not state[parent] or not Api[state[parent].Class] then
        return env.Vector2.new(), env.Vector2.new(), 1
    end
    local size, at, outer = measure(parent)
    local own, spot = data.Props.Size or env.UDim2.new(), data.Props.Position or env.UDim2.new()
    local anchor = data.Props.AnchorPoint or env.Vector2.new()
    local grow, inner = 1, outer
    for _, child in data.Children do
        if state[child].Class == "UIScale" then
            grow = state[child].Props.Scale or 1
            inner = outer * grow
        end
    end
    local w = size.X * own.X.Scale * grow + own.X.Offset * inner
    local h = size.Y * own.Y.Scale * grow + own.Y.Offset * inner
    return env.Vector2.new(w, h),
        env.Vector2.new(
            at.X + size.X * spot.X.Scale + spot.X.Offset * outer - anchor.X * w,
            at.Y + size.Y * spot.Y.Scale + spot.Y.Offset * outer - anchor.Y * h
        ),
        inner
end

local function guarded(self)
    if (levels[coroutine.running()] or 8) < 3 then
        local step = self
        while step and state[step] do
            if step == Fake.Holder then
                local text = "The current thread cannot access '" .. tostring(state[self].Props.Name) .. "' (lacking capability Plugin)"
                if library(3) then
                    table.insert(Fake.Errors, text .. "\n" .. debug.traceback())
                end
                error(text, 3)
            end
            step = state[step].Parent
        end
    end
end

instance.__index = function(self, key)
    if Fake.Levels then
        guarded(self)
    end
    local data = state[self]
    if methods[key] or data.Class ~= "DataModel" and Api[data.Class].members[key] or key:match("^Absolute") then
        use(data.Class .. "." .. key)
    end
    if Fake.Gone[key] then
        error(key .. " is not a valid member of " .. data.Class, 2)
    end
    if methods[key] then
        return methods[key]
    end
    if key == "ClassName" then
        return data.Class
    elseif key == "Parent" then
        return data.Parent
    elseif key == "AbsoluteContentSize" then
        local high = 0
        for _, child in data.Parent and state[data.Parent].Children or {} do
            if child:IsA("GuiObject") and child.Visible then
                high += child.AbsoluteSize.Y
            end
        end
        return env.Vector2.new(0, high)
    elseif key == "AbsoluteSize" then
        return (measure(self))
    elseif key == "AbsolutePosition" then
        return select(2, measure(self))
    elseif key == "TextFits" then
        return true
    end
    if data.Props[key] ~= nil then
        return data.Props[key]
    end
    local member = Api[data.Class].members[key]
    if not member then
        for _, child in data.Children do
            if state[child].Props.Name == key then
                return child
            end
        end
        wrong(key .. " is not a valid member of " .. data.Class)
    end
    if member:sub(1, 1) == "E" then
        data.Signals[key] = data.Signals[key] or newSignal()
        return data.Signals[key]
    end
    if defaults[key] ~= nil then
        return defaults[key]
    end
    if key == "CanvasPosition" then
        return env.Vector2.zero
    end
    return nil
end
local native = {
    bool = "boolean",
    string = "string",
    ContentId = "string",
    Content = "string",
    int = "number",
    float = "number",
    double = "number",
    int64 = "number",
    Color3 = "Color3",
    UDim2 = "UDim2",
    UDim = "UDim",
    Vector2 = "Vector2",
    Font = "Font",
    NumberSequence = "NumberSequence",
    ColorSequence = "ColorSequence",
}
instance.__newindex = function(self, key, value)
    if Fake.Levels then
        guarded(self)
        if key == "Parent" and value and state[value] then
            guarded(value)
        end
    end
    local data = state[self]
    if data.Gone then
        if key == "Parent" and value ~= nil then
            error("The Parent property is locked", 2)
        end
    end
    if key == "Parent" then
        if value and state[value].Shut then
            error("The current thread cannot access '" .. value.Name .. "' (lacking capability RobloxScript)", 2)
        end
        local old = data.Parent
        if old and state[old] then
            local at = table.find(state[old].Children, self)
            if at then
                table.remove(state[old].Children, at)
            end
        end
        data.Parent = value
        if value then
            table.insert(state[value].Children, self)
        end
        if data.Signals.AncestryChanged then
            data.Signals.AncestryChanged:Raise(self, value)
        end
        return
    end
    use(data.Class .. "." .. key .. "=")
    if Fake.Gone[key] then
        error(key .. " is not a valid member of " .. data.Class, 2)
    end
    local member = Api[data.Class].members[key]
    if not member or member:sub(1, 1) ~= "P" then
        wrong(key .. " is not a valid member of " .. data.Class)
    end
    if member:sub(2, 2) == "r" then
        wrong(key .. " is read only on " .. data.Class)
    end
    local wants = key == "Font" and "Enum" or member:sub(4)
    if key == "Font" and (env.typeof(value) ~= "EnumItem" or value.EnumType ~= "Font") then
        wrong(data.Class .. ".Font wants Enum.Font, got " .. tostring(value))
    end
    local got = env.typeof(value)
    if native[wants] and got ~= native[wants] and not (wants == "string" and got == "number") then
        wrong(("%s.%s wants %s, got %s"):format(data.Class, key, wants, got))
    elseif wants ~= "Font" and Enums[wants] and (got ~= "EnumItem" or value.EnumType ~= wants) then
        wrong(("%s.%s wants Enum.%s, got %s"):format(data.Class, key, wants, tostring(value)))
    end
    if native[wants] == "number" then
        assert(value == value and math.abs(value) < math.huge, "bad number for " .. key)
    end
    if data.Props[key] == value then
        return
    end
    data.Props[key] = value
    local changed = data.Changed[key]
    if changed then
        changed:Raise()
    end
end

function methods:IsA(name)
    return table.find(Api[state[self].Class].chain, name) ~= nil
end
function methods:GetChildren()
    return table.clone(state[self].Children)
end
function methods:GetDescendants()
    local all = {}
    local function walk(object)
        for _, child in state[object].Children do
            table.insert(all, child)
            walk(child)
        end
    end
    walk(self)
    return all
end
function methods:FindFirstChild(name)
    for _, child in state[self].Children do
        if state[child].Props.Name == name then
            return child
        end
    end
    return nil
end
function methods:FindFirstAncestorWhichIsA(name)
    local step = state[self].Parent
    while step and state[step] do
        if step:IsA(name) then
            return step
        end
        step = state[step].Parent
    end
    return nil
end
function methods:IsDescendantOf(other)
    local step = state[self].Parent
    while step do
        if step == other then
            return true
        end
        step = state[step] and state[step].Parent
    end
    return false
end
function methods:GetPropertyChangedSignal(key)
    local data = state[self]
    use(data.Class .. "." .. key)
    assert(not Fake.Gone[key], key .. " is not a property of " .. data.Class)
    assert(key:match("^Absolute") or Api[data.Class].members[key], key .. " is not a property of " .. data.Class)
    data.Changed[key] = data.Changed[key] or newSignal()
    return data.Changed[key]
end
function methods:Destroy()
    local data = state[self]
    if data.Gone then
        return
    end
    if data.Signals.Destroying then
        data.Signals.Destroying:Raise()
    end
    for _, child in table.clone(data.Children) do
        child:Destroy()
    end
    self.Parent = nil
    data.Gone = true
    Fake.Live -= 1
    for _, group in { data.Signals, data.Changed } do
        for _, entry in group do
            for made in table.clone(entry.List) do
                Fake.Dying = true
                made:Disconnect()
                Fake.Dying = nil
            end
        end
    end
end
function methods:Clone()
    local made = env.Instance.new(state[self].Class)
    for key, value in state[self].Props do
        state[made].Props[key] = value
    end
    return made
end
function methods:IsFocused()
    return state[self].Focused == true
end
function methods:GetBoundingBox()
    return { Position = env.Vector3.new() }, env.Vector3.new(4, 5, 1)
end
function methods:GetPivot()
    return { Position = env.Vector3.new() }
end

env.Instance = {
    new = function(class)
        use("class " .. tostring(class))
        if Fake.Gone[class] then
            error("Unable to create an Instance of type " .. class, 2)
        elseif not Api[class] then
            wrong("fake has no class " .. tostring(class))
        end
        local made = setmetatable({}, instance)
        state[made] = { Class = class, Props = { Name = class }, Children = {}, Signals = {}, Changed = {} }
        Fake.Live += 1
        return made
    end,
}
local cframe = kind("CFrame")
cframe.__mul = function(a)
    return a
end
env.CFrame = {
    new = function()
        return setmetatable({}, cframe)
    end,
    Angles = function()
        return setmetatable({}, cframe)
    end,
}
Fake.State = state

local function service(fields)
    local made = env.Instance.new("Folder")
    return setmetatable(fields, {
        __index = function(_, key)
            return methods[key] and function(_, ...)
                return methods[key](made, ...)
            end or nil
        end,
    })
end

Fake.Size = env.Vector2.new(1280, 720)
Fake.Camera = env.Instance.new("Camera")
state[Fake.Camera].Props.ViewportSize = Fake.Size
state[Fake.Camera].Props.FieldOfView = 70
function Fake.Resize(x, y)
    local before = Fake.Size
    Fake.Size = env.Vector2.new(x, y)
    if Fake.Lag then
        Fake.GuiSize = before
        env.task.delay(0.016, function()
            Fake.GuiSize = nil
            for _, gui in state[Fake.Holder].Children do
                if state[gui].Changed.AbsoluteSize then
                    state[gui].Changed.AbsoluteSize:Raise()
                end
            end
        end)
    end
    state[Fake.Camera].Props.ViewportSize = Fake.Size
    if state[Fake.Camera].Changed.ViewportSize then
        state[Fake.Camera].Changed.ViewportSize:Fire()
    end
end
Fake.CameraSwap = newSignal()
env.workspace = {
    CurrentCamera = Fake.Camera,
    GetPropertyChangedSignal = function()
        return Fake.CameraSwap
    end,
}

local input = {
    TouchEnabled = false,
    MouseEnabled = true,
    InputBegan = newSignal(),
    InputChanged = newSignal(),
    InputEnded = newSignal(),
    WindowFocusReleased = newSignal(),
    GetFocusedTextBox = function()
        return Fake.Focused
    end,
}
Fake.Input = input

local json = {}
local function encode(value)
    local t = env.typeof(value)
    if t == "table" then
        local parts = {}
        if #value > 0 or next(value) == nil then
            for index = 1, #value do
                parts[index] = encode(value[index])
            end
            return "[" .. table.concat(parts, ",") .. "]"
        end
        for key, entry in value do
            table.insert(parts, encode(tostring(key)) .. ":" .. encode(entry))
        end
        return "{" .. table.concat(parts, ",") .. "}"
    elseif t == "string" then
        if not utf8.len(value) then
            error("Can't convert to JSON")
        end
        return '"' .. value:gsub('[%c"\\]', function(c)
            return ("\\u%04x"):format(c:byte())
        end) .. '"'
    elseif t == "number" or t == "boolean" then
        return tostring(value)
    end
    error("cannot encode " .. t)
end
local function decode(text)
    local at = 1
    local value
    local function space()
        at = text:find("%S", at) or #text + 1
    end
    local function word()
        local out = {}
        at += 1
        while true do
            local c = text:sub(at, at)
            assert(c ~= "", "unterminated")
            if c == '"' then
                at += 1
                return table.concat(out)
            elseif c == "\\" then
                table.insert(out, string.char(tonumber(text:sub(at + 2, at + 5), 16)))
                at += 6
            else
                table.insert(out, c)
                at += 1
            end
        end
    end
    function value()
        space()
        local c = text:sub(at, at)
        if c == "{" or c == "[" then
            local out, close = {}, c == "{" and "}" or "]"
            at += 1
            space()
            if text:sub(at, at) == close then
                at += 1
                return out
            end
            while true do
                if c == "{" then
                    space()
                    local key = word()
                    space()
                    assert(text:sub(at, at) == ":", "colon")
                    at += 1
                    out[key] = value()
                else
                    table.insert(out, value())
                end
                space()
                local mark = text:sub(at, at)
                at += 1
                if mark == close then
                    return out
                end
                assert(mark == ",", "comma")
            end
        elseif c == '"' then
            return word()
        end
        local found = text:match("^[%w%.%-%+]+", at)
        assert(found, "value")
        at += #found
        if found == "true" then
            return true
        elseif found == "false" then
            return false
        end
        return (assert(tonumber(found), "number"))
    end
    local out = value()
    space()
    assert(at > #text, "extra")
    return out
end

local guid = 0
local services = {
    Players = {
        LocalPlayer = { Name = "me", DisplayName = "Me", UserId = 1, OnTeleport = newSignal() },
        GetPlayers = function(self)
            return { self.LocalPlayer, { Name = "bob", DisplayName = "Bob", UserId = 2 } }
        end,
        PlayerAdded = newSignal(),
        PlayerRemoving = newSignal(),
    },
    UserInputService = input,
    TextService = {},
    TeleportService = {
        TeleportInitFailed = newSignal(),
        Teleport = function(self, place)
            self.Went = place
        end,
        TeleportToPlaceInstance = function(self, place, server)
            self.Went = server
        end,
    },
    GuiService = { ReducedMotionEnabled = false, PreferredTextSize = env.Enum.PreferredTextSize.Medium },
    TextChatService = {
        ChatInputBarConfiguration = { IsFocused = false },
        FindFirstChildOfClass = function(self, name)
            return self[name]
        end,
    },
    RunService = { Heartbeat = newSignal() },
    HttpService = {
        JSONEncode = function(_, value)
            return encode(value)
        end,
        JSONDecode = function(_, text)
            return decode(text)
        end,
        GenerateGUID = function()
            guid += 1
            return ("abcdef%020d"):format(guid)
        end,
    },
    TweenService = {
        Create = function(_, object, _, goal)
            return {
                Cancel = function() end,
                Play = function()
                    for key, value in goal do
                        object[key] = value
                    end
                end,
            }
        end,
    },
}
Api.DataModel = Api.DataModel or { chain = Api.Folder.chain, members = table.clone(Api.Folder.members) }
Api.DataModel.members.PlaceId, Api.DataModel.members.JobId = "Pr:int64", "Pr:string"
env.game = env.Instance.new("DataModel")
state[env.game].Props.PlaceId, state[env.game].Props.JobId = 1234, "server-1"
Fake.Holder = env.Instance.new("Folder")
Fake.Holder.Parent = env.game
local open = {}
Fake.Watched, Fake.Asked = {}, {}
function Fake.Prefer(name, value)
    services.GuiService[name] = value
    if Fake.Watched["GuiService." .. name] then
        Fake.Watched["GuiService." .. name]:Fire()
    end
end
methods.GetService = function(_, name)
    use("service " .. name)
    if library(2) then
        Fake.Asked[name] = (Fake.Asked[name] or 0) + 1
    end
    local found = services[name]
    if Fake.Gone[name] or not found then
        error("'" .. name .. "' is not a valid Service name", 2)
    end
    if state[found] then
        return found
    end
    if not open[found] then
        local meta = { __newindex = found }
        meta.__index = function(_, key)
            if key == "ClassName" then
                return name
            elseif key == "GetPropertyChangedSignal" then
                return function(_, property)
                    use(name .. "." .. property)
                    assert(found[property] ~= nil and not Fake.Gone[property], property .. " is not a property of " .. name)
                    Fake.Watched[name .. "." .. property] = Fake.Watched[name .. "." .. property] or newSignal()
                    return Fake.Watched[name .. "." .. property]
                end
            end
            use(name .. "." .. key)
            if Fake.Gone[key] then
                error(key .. " is not a valid member of " .. name, 2)
            end
            return found[key]
        end
        open[found] = setmetatable({}, meta)
    end
    return open[found]
end
env._G = {}
services.CoreGui = Fake.Holder
services.Players.LocalPlayer.WaitForChild = function(_, name)
    return assert(name == "PlayerGui" and Fake.Holder, name)
end
env.gethui = function()
    return Fake.Holder
end
env.cloneref = function(value)
    return value
end
local shared = {}
env.getgenv = function()
    return shared
end
env.setclipboard = function(text)
    Fake.Clipboard = text
end
env.writefile = function(path, text)
    if Fake.Cut then
        Fake.Files[path] = text:sub(1, Fake.Cut)
        error("disk is gone")
    end
    local folder = path:match("^(.*)/")
    assert(not folder or Fake.Folders[folder], "no folder for " .. path)
    Fake.Writes = (Fake.Writes or 0) + 1
    Fake.Files[path] = text
end
env.readfile = function(path)
    return assert(Fake.Files[path], "no file")
end
env.isfile = function(path)
    return Fake.Files[path] ~= nil
end
env.isfolder = function(path)
    return Fake.Folders[path] == true
end
env.makefolder = function(path)
    Fake.Folders[path] = true
end
env.delfile = function(path)
    Fake.Files[path] = nil
end
env.listfiles = function(folder)
    local out = {}
    for path in Fake.Files do
        if path:sub(1, #folder + 1) == folder .. "/" then
            table.insert(out, (path:gsub("/", "\\")))
        end
    end
    return out
end

function Fake.Click(object)
    object.Activated:Fire()
end
function Fake.Text(object, text)
    state[object].Focused = true
    object.Focused:Fire()
    object.Text = text
    state[object].Focused = false
    object.FocusLost:Fire(true)
end
function Fake.Find(test)
    for _, object in Fake.Holder:GetDescendants() do
        if test(object) then
            return object
        end
    end
    return nil
end
function Fake.Press(key)
    input.InputBegan:Fire(
        { UserInputType = env.Enum.UserInputType.Keyboard, KeyCode = env.Enum.KeyCode[key], Position = env.Vector3.new() },
        false
    )
    input.InputEnded:Fire(
        { UserInputType = env.Enum.UserInputType.Keyboard, KeyCode = env.Enum.KeyCode[key], Position = env.Vector3.new() },
        false
    )
end

function Fake.Mouse(button, down)
    local change = { UserInputType = env.Enum.UserInputType[button], KeyCode = { Name = "Unknown" }, Position = env.Vector3.new() }
    input[down and "InputBegan" or "InputEnded"]:Fire(change, false)
end
function Fake.KeyMove(key, down)
    local change = { UserInputType = env.Enum.UserInputType.Keyboard, KeyCode = env.Enum.KeyCode[key], Position = env.Vector3.new() }
    input[down and "InputBegan" or "InputEnded"]:Fire(change, false)
end
function Fake.Hold(object, x, y, touch)
    local kind = env.Enum.UserInputType[touch and "Touch" or "MouseButton1"]
    local change = {
        UserInputState = env.Enum.UserInputState.Begin,
        UserInputType = kind,
        KeyCode = { Name = "Unknown" },
        Position = env.Vector3.new(x, y),
    }
    object.InputBegan:Raise(change)
    input.InputBegan:Fire(change, true)
    return {
        Move = function(toX, toY)
            if touch then
                change.UserInputState = env.Enum.UserInputState.Change
                change.Position = env.Vector3.new(toX, toY)
                input.InputChanged:Fire(change, true)
            else
                input.InputChanged:Fire({
                    UserInputState = env.Enum.UserInputState.Change,
                    UserInputType = env.Enum.UserInputType.MouseMovement,
                    Position = env.Vector3.new(toX, toY),
                }, true)
            end
        end,
        Up = function()
            change.UserInputState = env.Enum.UserInputState.End
            input.InputEnded:Fire(change, true)
        end,
    }
end
Fake.Services = services

return Fake
