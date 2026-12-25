local Level = {}

local get, set = getthreadidentity, setthreadidentity
local home
local own = setmetatable({}, { __mode = "k" })

if type(get) == "function" and type(set) == "function" then
    local ok, now = pcall(get)
    home = ok and type(now) == "number" and now or nil
end

Level.Home = home

local function now()
    local ok, level = pcall(get)
    return ok and type(level) == "number" and level or home
end

function Level.Low()
    local level = home and now()
    return level and level < home and level or nil
end

function Level.Raise()
    local level = Level.Low()
    if level then
        pcall(set, home)
    end
    return level
end

function Level.Back(level)
    if level and now() ~= level then
        pcall(set, level)
    end
end

function Level.Drop(run)
    if not home then
        return nil
    end
    local level = now()
    if own[run] and own[run] ~= level then
        pcall(set, own[run])
    end
    return level
end

function Level.Note(level, value, depth)
    if type(value) == "function" then
        own[value] = level
    elseif type(value) == "table" and getmetatable(value) == nil and (depth or 0) < 3 then
        for _, entry in value do
            Level.Note(level, entry, (depth or 0) + 1)
        end
    end
end

function Level.Fail(message)
    local mine, depth = debug.info(1, "s"), 2
    while true do
        local source = debug.info(depth, "s")
        if not source then
            error(message, 0)
        elseif source ~= mine and source ~= "[C]" then
            error(message, depth)
        end
        depth += 1
    end
end

local function finish(level, ok, ...)
    Level.Back(level)
    if not ok then
        error((...), 0)
    end
    return ...
end

function Level.Run(run, ...)
    local level = Level.Raise()
    if not level then
        return run(...)
    end
    for index = 1, select("#", ...) do
        Level.Note(level, (select(index, ...)))
    end
    return finish(level, pcall(run, ...))
end

function Level.Cover(run)
    return function(...)
        return Level.Run(run, ...)
    end
end

function Level.Wrap(class, except)
    for name, run in class do
        if type(run) == "function" and not (" " .. (except or "") .. " "):find(" " .. tostring(name) .. " ", 1, true) then
            class[name] = Level.Cover(run)
        end
    end
end

local function after(level, ...)
    Level.Back(level)
    return ...
end

function Level.Call(run, ...)
    local level = Level.Drop(run)
    return after(level, pcall(run, ...))
end

function Level.Trace(run, ...)
    local level = Level.Drop(run)
    return after(
        level,
        xpcall(run, function(message)
            return tostring(message) .. "\n" .. debug.traceback()
        end, ...)
    )
end

return Level
