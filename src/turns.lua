local Level = use("level")
local Turns = {}

local parents = setmetatable({}, { __mode = "kv" })

function Turns.Under(child, parent)
    parents[child] = parent
end

local function text(place)
    return "After " .. tostring(place.Item.Text)
end

local function label(place)
    for _, entry in place.Line do
        local job = entry.Job
        local asked, item = job.Asked, job.Item
        if job.Live and asked and (not asked.Text or item.State == "waiting" and item.Status == asked.Text) then
            asked.Text = text(place)
            item:Mark("waiting", asked.Text)
        end
    end
end

local function hold(place, job, thread)
    place.Job, place.Item = job, job.Item
    place.Holders[thread] = (place.Holders[thread] or 0) + 1
end

local function leave(job)
    local asked, item = job.Asked, job.Item
    if not asked then
        return
    end
    asked.Count -= 1
    if asked.Count == 0 then
        job.Asked = nil
        if job.Live and item.State == "waiting" and item.Status == asked.Text then
            item:Mark(asked.State, asked.Status)
        end
    end
end

local function prune(place)
    for index = #place.Line, 1, -1 do
        local entry = place.Line[index]
        if coroutine.status(entry.Thread) == "dead" then
            table.remove(place.Line, index)
            leave(entry.Job)
        end
    end
    for thread in table.clone(place.Holders) do
        if coroutine.status(thread) == "dead" then
            place.Holders[thread] = nil
        end
    end
    if next(place.Holders) == nil then
        place.Job = nil
    end
end

local function following(hub, place)
    if place.Job or hub.Closing or hub.Pausing then
        return nil
    end
    for index, entry in place.Line do
        if entry.Job.Item.Value ~= false then
            return table.remove(place.Line, index)
        end
    end
    return nil
end

local function pass(hub, name, place)
    prune(place)
    local entry = following(hub, place)
    while entry do
        if entry.Job.Live and coroutine.status(entry.Thread) == "suspended" then
            hold(place, entry.Job, entry.Thread)
            label(place)
            entry.Wake(true)
            return
        end
        entry = following(hub, place)
    end
    if place.Job then
        label(place)
    elseif #place.Line == 0 and hub.Turns[name] == place then
        hub.Turns[name] = nil
    end
end

local function watch(hub, name, place)
    if place.Watched then
        return
    end
    place.Watched = true
    hub.Scope:Add(task.spawn(function()
        repeat
            task.wait(0.25)
            pass(hub, name, place)
        until #place.Line == 0 or hub.Closed
        place.Watched = false
        hub.Scope.Held[coroutine.running()] = nil
    end))
end

local function inside(place, thread)
    while thread do
        if place.Holders[thread] then
            return true
        end
        thread = parents[thread]
    end
    return false
end

local function queue(job, hub, name, place, thread)
    local item, entry = job.Item, { Job = job, Thread = thread }
    job.Asked = job.Asked or { State = item.State, Status = item.Status, Count = 0 }
    job.Asked.Count += 1
    table.insert(place.Line, entry)
    label(place)
    watch(hub, name, place)
    local got = job:Park(nil, false, function(wake)
        entry.Wake = wake
    end)
    if not got then
        local at = table.find(place.Line, entry)
        if at then
            table.remove(place.Line, at)
        end
    end
    leave(job)
    return got
end

function Turns.Take(job, name, run)
    if type(name) ~= "string" or type(run) ~= "function" then
        Level.Fail('Emberpine: Turn needs a name and a function, like job:Turn("Walk", function() end)')
    end
    local hub, thread = job.Item.Hub, coroutine.running()
    hub.Turns = hub.Turns or {}
    for other, place in hub.Turns do
        if other ~= name and inside(place, thread) then
            Level.Fail(("Emberpine: %q cannot start inside %q. End one turn before the next."):format(name, other))
        end
    end
    local place = hub.Turns[name]
    if place then
        prune(place)
    else
        place = { Holders = {}, Line = {} }
        hub.Turns[name] = place
    end
    if place.Job == job or not place.Job and #place.Line == 0 then
        hold(place, job, thread)
    elseif not queue(job, hub, name, place, thread) then
        return false
    end
    local got = table.pack(Level.Call(run, job))
    local count = place.Holders[thread]
    if count then
        place.Holders[thread] = count > 1 and count - 1 or nil
        pass(hub, name, place)
    end
    if not got[1] then
        error(got[2], 0)
    end
    return true, table.unpack(got, 2, got.n)
end

function Turns.End(job)
    local hub = job.Item.Hub
    for name, place in table.clone(hub.Turns or {}) do
        if place.Job == job then
            for thread in table.clone(place.Holders) do
                pcall(task.cancel, thread)
            end
            pass(hub, name, place)
        end
    end
end

return Turns
