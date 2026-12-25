local Util = use("util")
local Level = use("level")

local Guard = {}

local real = setmetatable({}, { __mode = "kv" })
local made = setmetatable({}, { __mode = "kv" })

local quiet = {}
for name in ("Locked Status Since Tip Job Icon Alpha Owner Wanted Held"):gmatch("%a+") do
    quiet[name] = true
end

function Guard.Raw(value)
    return real[value] or value
end

local function maker(object)
    local function make(_, first, ...)
        if real[first] ~= object then
            error("Emberpine: call it with a colon, like :Text(...)", 2)
        end
        return Guard.Wrap(Level.Run(object.TextBox, object, ...))
    end
    return setmetatable({}, {
        __call = make,
        __tostring = function()
            return object.Text
        end,
        __concat = function(a, b)
            return tostring(a) .. tostring(b)
        end,
        __len = function()
            return #object.Text
        end,
    })
end

local function names(object)
    local list = {}
    local source = getmetatable(object).__index
    while type(source) == "table" do
        for name, value in source do
            if type(value) == "function" then
                table.insert(list, name)
            end
        end
        local parent = getmetatable(source)
        source = parent and parent.__index
    end
    return list
end

function Guard.Wrap(object)
    if typeof(object) ~= "table" or real[object] or not object.Guarded then
        return object
    end
    if made[object] then
        return made[object]
    end
    local cache = {}
    local cover = setmetatable({}, {
        __index = function(_, key)
            if cache[key] then
                return cache[key]
            end
            if key == "Text" and object.Kind == "toggle" then
                cache.Text = maker(object)
                return cache.Text
            end
            local value = object[key]
            if key == "Value" and type(value) == "table" then
                return table.clone(value)
            end
            if type(value) == "function" then
                local function call(first, ...)
                    if real[first] ~= object then
                        error(("Emberpine: call it with a colon, like :%s(...)"):format(tostring(key)), 2)
                    end
                    local given = table.pack(...)
                    for index = 1, given.n do
                        given[index] = Guard.Raw(given[index])
                    end
                    local results
                    if Level.Low() then
                        results = table.pack(Level.Run(value, object, table.unpack(given, 1, given.n)))
                    else
                        results = table.pack(value(object, table.unpack(given, 1, given.n)))
                    end
                    for index = 1, results.n do
                        results[index] = Guard.Wrap(results[index])
                    end
                    return table.unpack(results, 1, results.n)
                end
                cache[key] = call
                return call
            end
            if value == nil and type(key) == "string" and not quiet[key] then
                local plain = key:gsub("^Add", ""):gsub("^Create", ""):gsub("^New", "")
                local near = Util.Closest(plain, names(object))
                if near then
                    error(("Emberpine: %s has no %q. Did you mean %q?"):format(object.Guarded, key, near), 2)
                end
            end
            return Guard.Wrap(value)
        end,
        __newindex = function(_, key, value)
            if Level.Low() then
                Level.Note(Level.Low(), value)
            end
            object[key] = value
        end,
        __tostring = function()
            return "Emberpine " .. object.Guarded
        end,
    })
    real[cover] = object
    made[object] = cover
    return cover
end

return Guard
