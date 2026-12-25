local Level = use("level")
local Change = {}

local places = {}

local function write(object, property, value)
    return pcall(function()
        object[property] = value
    end)
end

local function find(place, job)
    for index, entry in place.Line do
        if entry.Job == job then
            return index, entry
        end
    end
    return nil
end

local function drop(object, property, place, entry)
    local at = table.find(place.Line, entry)
    if not at then
        return
    end
    local newest = at == #place.Line
    table.remove(place.Line, at)
    local under = place.Line[#place.Line]
    if not under then
        places[object][property] = nil
        if next(places[object]) == nil then
            places[object] = nil
        end
    end
    if newest then
        write(object, property, if under then under.Value else place.Old)
    end
end

function Change.Put(job, object, property, value)
    local kind = typeof(object)
    if kind ~= "Instance" and kind ~= "table" or type(property) ~= "string" then
        Level.Fail('Emberpine: Change needs an object, a property and a value, like job:Change(humanoid, "WalkSpeed", 50)')
    end
    if job.Scope.Dead then
        return
    end
    local place = places[object] and places[object][property]
    if not place then
        local ok, old = pcall(function()
            return object[property]
        end)
        if not ok then
            Level.Fail("Emberpine: " .. tostring(old))
        end
        place = { Old = old, Line = {} }
        places[object] = places[object] or {}
        places[object][property] = place
    end
    local at, entry = find(place, job)
    if at then
        table.remove(place.Line, at)
    else
        entry = { Job = job, Change = true }
        function entry.Disconnect()
            drop(object, property, place, entry)
        end
    end
    entry.Value = value
    table.insert(place.Line, entry)
    job.Scope:Add(entry)
    local ok, problem = write(object, property, value)
    if not ok and not (property == "Parent" and tostring(problem):find("locked", 1, true)) then
        job.Scope:Remove(entry)
        Level.Fail("Emberpine: " .. tostring(problem))
    end
end

function Change.Back(scope)
    for thing in table.clone(scope.Held) do
        if type(thing) == "table" and rawget(thing, "Change") then
            scope:Remove(thing)
        end
    end
end

return Change
