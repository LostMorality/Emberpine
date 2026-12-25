local Safe = { Skipped = {}, Listeners = {} }

local seen = {}

local function nothing() end

local function silent()
    return {
        Connect = function()
            return { Disconnect = nothing }
        end,
    }
end

function Safe.Note(name, problem)
    if seen[name] then
        return
    end
    seen[name] = tostring(problem)
    table.insert(Safe.Skipped, name)
    for listener in table.clone(Safe.Listeners) do
        listener(name, seen[name])
    end
end

function Safe.Listen(scope, listener)
    for _, name in Safe.Skipped do
        listener(name, seen[name])
    end
    Safe.Listeners[listener] = true
    scope:Add(function()
        Safe.Listeners[listener] = nil
    end)
end

local function class(object)
    local ok, name = pcall(function()
        return object.ClassName
    end)
    return ok and tostring(name) or typeof(object)
end

local function write(object, property, value)
    object[property] = value
end

function Safe.Put(object, property, value)
    local ok, problem = pcall(write, object, property, value)
    if not ok then
        Safe.Note(class(object) .. "." .. property, problem)
    end
    return ok
end

local function fill(object, props)
    for property, value in props do
        object[property] = value
    end
end

function Safe.Fill(object, props)
    if not pcall(fill, object, props) then
        for property, value in props do
            Safe.Put(object, property, value)
        end
    end
end

local function read(object, property)
    return object[property]
end

function Safe.Read(object, property, other)
    local ok, value = pcall(read, object, property)
    if not ok then
        Safe.Note(class(object) .. "." .. property, value)
    end
    return if ok and value ~= nil then value else other
end

function Safe.Changed(scope, object, property, handler)
    local ok, signal = pcall(function()
        return object:GetPropertyChangedSignal(property)
    end)
    if ok then
        return scope:Connect(signal, handler)
    end
    Safe.Note(class(object) .. "." .. property, signal)
    return nil
end

function Safe.New(name)
    local ok, object = pcall(Instance.new, name)
    if ok then
        return object
    end
    if name:sub(1, 2) ~= "UI" then
        error(object, 0)
    end
    Safe.Note(name, object)
    return {
        ClassName = name,
        AbsoluteContentSize = Vector2.zero,
        Destroy = nothing,
        GetPropertyChangedSignal = silent,
    }
end

return Safe
