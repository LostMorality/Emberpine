local Scope = use("scope")

local Job = {}
Job.__index = Job

local grace = 3
local again = "Hit an error, trying again"
local owners = setmetatable({}, { __mode = "kv" })

function Job.new(item)
    return setmetatable({ Item = item, Live = true, Waits = {}, Scope = Scope.new(), Errors = 0 }, Job)
end

function Job.Of(thread)
    return owners[thread]
end

function Job:Alive()
    return self.Live
end

function Job:Wait(seconds)
    if not self.Live then
        task.wait()
        return false
    end
    local entry = { Thread = coroutine.running() }
    self.Waits[entry] = true
    entry.Timer = task.delay(seconds or 0, function()
        if self.Waits[entry] then
            self.Waits[entry] = nil
            if coroutine.status(entry.Thread) == "suspended" then
                task.spawn(entry.Thread, true)
            end
        end
    end)
    return coroutine.yield()
end

function Job:Working(text)
    if self.Live then
        self.Item:Mark("working", text)
    end
end

function Job:Waiting(text)
    if self.Live then
        self.Item:Mark("waiting", text)
    end
end

function Job:Problem(text)
    if self.Live then
        self.Item:Mark("problem", text)
    end
end

function Job:Done(text)
    if self.Live then
        self.Item:Finish(text)
    end
end

function Job:Connect(signal, handler)
    return self.Scope:Connect(signal, function(...)
        if self.Live then
            self.Item.Hub:Call(self.Item.Text, function(...)
                owners[coroutine.running()] = self
                handler(...)
            end, ...)
        end
    end)
end

function Job:Add(thing)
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
        pcall(task.cancel, entry.Timer)
        if coroutine.status(entry.Thread) == "suspended" then
            task.spawn(entry.Thread, false)
        end
    end
    local thread = self.Thread
    if thread then
        task.delay(grace, function()
            if coroutine.status(thread) ~= "dead" then
                pcall(task.cancel, thread)
            end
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

function Job:Start(run)
    task.spawn(function()
        self.Thread = coroutine.running()
        owners[self.Thread] = self
        while self.Live do
            self.Scope:Sweep()
            self.Scope = Scope.new()
            local started = os.clock()
            local ok, problem = xpcall(run, function(message)
                return tostring(message) .. "\n" .. debug.traceback()
            end, self)
            if not self.Live then
                return
            end
            if ok then
                self.Errors = 0
                if not self.Item.Options.Every and self:Holding() then
                    return
                end
                self:Wait(self.Item.Options.Every or 1)
            else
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

return Job
