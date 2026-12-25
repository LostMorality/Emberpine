local Scope = use("scope")
local Level = use("level")
local Turns = use("turns")
local Change = use("change")

local Job = {}
Job.__index = Job

local grace = 3
local again = "Hit an error, trying again"
local owners = setmetatable({}, { __mode = "kv" })

local function clear(entry)
    if entry.Timer then
        pcall(task.cancel, entry.Timer)
        entry.Timer = nil
    end
    if entry.Link then
        pcall(entry.Link.Disconnect, entry.Link)
        entry.Link = nil
    end
end

function Job.new(item)
    return setmetatable({ Item = item, Live = true, Waits = {}, Scope = Scope.new(), Errors = 0, Seen = 0, Asking = 0 }, Job)
end

function Job.Of(thread)
    return owners[thread]
end

function Job:Stir()
    self.Seen = os.clock()
    local was, item = self.Stalled, self.Item
    if was then
        self.Stalled = nil
        if self.Live and item.State == "problem" and item.Status == was.Text then
            item:Mark(was.State, was.Status)
        end
    end
end

function Job:Alive()
    self:Stir()
    return self.Live
end

function Job:Park(seconds, value, begin)
    local entry = { Thread = coroutine.running() }
    local early
    self.Waits[entry] = true
    local function wake(...)
        if not self.Waits[entry] then
            return
        end
        self.Waits[entry] = nil
        self.Seen = os.clock()
        clear(entry)
        if coroutine.status(entry.Thread) == "suspended" then
            task.spawn(entry.Thread, ...)
        else
            early = table.pack(...)
        end
    end
    if begin then
        local ok, link = pcall(begin, wake)
        if not ok then
            self.Waits[entry] = nil
            error(link, 0)
        end
        entry.Link = link
        if not self.Waits[entry] then
            clear(entry)
            if early then
                return table.unpack(early, 1, early.n)
            end
            return false
        end
    end
    if seconds then
        entry.Timer = task.delay(seconds, function()
            entry.Timer = nil
            wake(value)
        end)
    end
    return coroutine.yield()
end

function Job:Check(run, over)
    local thread
    local parent = coroutine.running()
    local got, ok, value = self:Park(over and math.max(0, over - os.clock()), false, function(wake)
        task.spawn(function()
            thread = coroutine.running()
            owners[thread] = self
            Turns.Under(thread, parent)
            wake(true, Level.Call(run))
        end)
    end)
    if not got then
        pcall(task.cancel, thread)
        return nil
    end
    if not ok then
        error(value, 0)
    end
    return value
end

function Job:Wait(what, limit)
    self:Stir()
    if not self.Live then
        task.wait()
        return false
    end
    local kind = typeof(what)
    if kind == "function" then
        local over = limit and os.clock() + limit
        while true do
            local value = self:Check(what, over)
            if not self.Live then
                return false
            elseif value then
                return value
            end
            local left = over and over - os.clock() or 0.1
            if left <= 0 or not self:Park(math.min(left, 0.1), true) then
                return false
            end
        end
    elseif kind == "RBXScriptSignal" or kind == "table" and type(what.Connect) == "function" then
        return self:Park(limit, false, function(wake)
            return what:Connect(function(...)
                wake(true, ...)
            end)
        end)
    elseif kind == "table" then
        Level.Fail("Emberpine: Wait needs seconds, a function or an event")
    end
    return self:Park(what or 0, true)
end

function Job:Turn(name, run)
    self:Stir()
    if not self.Live then
        task.wait()
        return false
    end
    return Turns.Take(self, name, run)
end

function Job:Change(object, property, value)
    self:Stir()
    if self.Live then
        Change.Put(self, object, property, value)
    end
end

function Job:Working(text)
    self:Stir()
    if self.Live then
        self.Item:Mark("working", text)
    end
end

function Job:Waiting(text)
    self:Stir()
    if self.Live then
        self.Item:Mark("waiting", text)
    end
end

function Job:Problem(text)
    self:Stir()
    if self.Live then
        self.Item:Mark("problem", text)
    end
end

function Job:Done(text)
    self:Stir()
    if self.Live then
        self.Item:Finish(text)
    end
end

function Job:Connect(signal, handler)
    self:Stir()
    return self.Scope:Connect(signal, function(...)
        if self.Live then
            self.Item.Hub:Call(self.Item.Text, function(...)
                owners[coroutine.running()] = self
                Level.Drop(handler)
                handler(...)
            end, ...)
        end
    end)
end

function Job:Add(thing)
    self:Stir()
    if type(thing) == "thread" then
        owners[thing] = self
    end
    return self.Scope:Add(thing)
end

function Job:Stop()
    if not self.Live then
        return
    end
    self.Live = false
    local waits = self.Waits
    self.Waits = {}
    self.Scope:Sweep()
    for entry in waits do
        clear(entry)
        if coroutine.status(entry.Thread) == "suspended" then
            task.spawn(entry.Thread, false)
        end
    end
    if self.Guard then
        pcall(task.cancel, self.Guard)
    end
    local thread = self.Thread
    if thread then
        task.delay(grace, function()
            if coroutine.status(thread) ~= "dead" then
                pcall(task.cancel, thread)
            end
            Turns.End(self)
        end)
    end
end

function Job:Holding()
    for thing in self.Scope.Held do
        local over = type(thing) == "thread" and coroutine.status(thing) == "dead"
            or typeof(thing) == "RBXScriptConnection" and not thing.Connected
        if not over then
            return true
        end
    end
    return false
end

function Job:Idle()
    if not self.Busy or self.Asking > 0 then
        return false
    end
    for entry in self.Waits do
        if coroutine.status(entry.Thread) ~= "dead" then
            return false
        end
    end
    return true
end

function Job:Watch(most)
    local text, item = ("No sign of life for %gs"):format(most), self.Item
    self.Guard = task.spawn(function()
        while self.Live do
            if not self:Idle() then
                self.Seen = os.clock()
            elseif not self.Stalled and os.clock() - self.Seen >= most then
                self.Stalled = { State = item.State, Status = item.Status, Text = text }
                item:Mark("problem", text)
            end
            task.wait(math.min(1, most / 4))
        end
    end)
end

function Job:Start(run)
    if self.Item.Options.Stuck then
        self:Watch(self.Item.Options.Stuck)
    end
    task.spawn(function()
        self.Thread = coroutine.running()
        owners[self.Thread] = self
        while self.Live do
            self.Scope:Sweep()
            for entry in table.clone(self.Waits) do
                if coroutine.status(entry.Thread) == "dead" then
                    self.Waits[entry] = nil
                    clear(entry)
                end
            end
            self.Scope = Scope.new()
            local started = os.clock()
            self.Seen, self.Busy = started, true
            local ok, problem = Level.Trace(run, self)
            self:Stir()
            self.Busy = false
            if not self.Live then
                return
            end
            if ok then
                self.Errors = 0
                if self.Once then
                    return
                end
                if not self.Item.Options.Every and self:Holding() then
                    return
                end
                self:Wait(self.Item.Options.Every or 1)
            else
                Change.Back(self.Scope)
                self.Errors = os.clock() - started > 60 and 1 or self.Errors + 1
                self.Item.Hub:Log(self.Item.Text .. ": " .. problem)
                if self.Errors >= 3 then
                    self.Item:Finish("Stopped after 3 errors", true)
                    return
                end
                self:Problem(again)
                self:Wait(2 * self.Errors)
                if self.Live and self.Item.Status == again then
                    self.Item:Mark("on", nil)
                end
            end
        end
    end)
end

Level.Wrap(Job, "new Of Start Stop Holding")

return Job
