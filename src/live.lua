local Surface = use("surface")
local Level = use("level")

local Live = {}

local function near(frame)
    local at, size = frame.AbsolutePosition, frame.AbsoluteSize
    local parent = frame.Parent
    while parent do
        if parent:IsA("ScrollingFrame") then
            local top, high = parent.AbsolutePosition.Y, parent.AbsoluteSize.Y
            if at.Y + size.Y < top or at.Y > top + high then
                return false
            end
        end
        parent = parent.Parent
    end
    return true
end

local function shown(item)
    if not item:Visible() then
        return false
    end
    for _, frame in item.Views do
        if typeof(frame) == "Instance" and Surface.Shown(item.Hub, frame) and near(frame) then
            return true
        end
    end
    return false
end

local function call(hub, entry)
    entry.Busy = true
    local thread
    thread = task.spawn(function()
        local ok, value = Level.Call(entry.Run)
        entry.Busy = false
        entry.Thread = nil
        if thread then
            hub.Scope.Held[thread] = nil
        end
        if hub.Closed or not hub.Lives[entry] then
            return
        end
        if ok then
            entry.Show(value)
        elseif not entry.Faulty then
            entry.Faulty = true
            hub:Log(entry.Name .. ": " .. tostring(value))
        end
    end)
    if entry.Busy then
        entry.Thread = hub.Scope:Add(thread)
    end
end

local function work(hub)
    while not hub.Closed and next(hub.Lives) ~= nil do
        for entry in table.clone(hub.Lives) do
            local now = os.clock()
            if hub.Started and hub.Lives[entry] and not entry.Busy and now >= entry.Next and shown(entry.Item) then
                entry.Next = now + 0.9
                call(hub, entry)
            end
        end
        task.wait(0.25)
    end
    hub.LiveTimer = nil
    hub.Scope.Held[coroutine.running()] = nil
end

function Live.Drop(item, slot)
    local entry = item.Lives and item.Lives[slot]
    if entry then
        item.Lives[slot] = nil
        item.Hub.Lives[entry] = nil
        local thread = entry.Thread
        if thread and coroutine.status(thread) == "suspended" then
            item.Hub.Scope:Remove(thread)
        end
    end
end

function Live.Put(item, slot, name, run, show)
    Live.Drop(item, slot)
    local hub = item.Hub
    if hub.Closed then
        return
    end
    local entry = { Item = item, Name = name, Run = run, Show = show, Next = 0 }
    item.Lives = item.Lives or {}
    hub.Lives = hub.Lives or {}
    item.Lives[slot], hub.Lives[entry] = entry, true
    if not hub.LiveTimer then
        hub.LiveTimer = hub.Scope:Add(task.defer(work, hub))
    end
end

return Live
