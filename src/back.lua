local Level = use("level")
local Job = use("jobs")

local Back = {}
Back.__index = Back
Back.Guarded = "background job"

local quiet = {}
quiet.__index = quiet

function quiet:Mark(state, text)
    text = text ~= nil and tostring(text) or nil
    local before = self.State
    self.State, self.Status = state, text
    if state == "problem" and before ~= "problem" and text then
        self.Hub:Say(self.Text, text, "bad")
    end
end

function quiet:Finish(text, bad)
    self.Back:Stop()
    if text then
        self.Hub:Say(self.Text, text, bad and "bad" or "good")
        self.Hub:Record(self.Text .. ": " .. text)
    end
end

function Back.new(hub, name, run)
    if type(name) ~= "string" or type(run) ~= "function" then
        Level.Fail('Emberpine: Run needs a name and a function, like Hub:Run("Coins", function(job) end)')
    end
    local self = setmetatable({ Hub = hub, Run = run }, Back)
    self.Item = setmetatable({ Hub = hub, Text = name, Options = {}, State = "on", Back = self }, quiet)
    if hub.Closed then
        self.Over = true
        return self
    end
    hub.Backs = hub.Backs or {}
    table.insert(hub.Backs, self)
    if hub.Started then
        task.defer(self.Start, self)
    end
    return self
end

function Back:Start()
    if self.Over or self.Job or self.Hub.Closed then
        return
    end
    self.Job = Job.new(self.Item)
    self.Job.Once = true
    self.Job:Start(self.Run)
end

function Back:Stop()
    if self.Over then
        return
    end
    self.Over = true
    local at = table.find(self.Hub.Backs, self)
    if at then
        table.remove(self.Hub.Backs, at)
    end
    if self.Job then
        self.Job:Stop()
    end
end

function Back.Begin(hub)
    for _, back in table.clone(hub.Backs or {}) do
        back:Start()
    end
end

function Back.End(hub)
    for _, back in table.clone(hub.Backs or {}) do
        back:Stop()
    end
end

return Back
