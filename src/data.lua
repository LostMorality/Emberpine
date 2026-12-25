local Level = use("level")
local Env = use("env")

local Data = {}
Data.__index = Data
Data.Guarded = "data"

local allowed = "Use text, numbers, true or false, or tables of those."

local function copy(value, name, above)
    local kind = typeof(value)
    if kind == "boolean" then
        return value
    elseif kind == "string" then
        if utf8.len(value) then
            return value
        end
        return nil, ("%s has text with broken letters in it."):format(name)
    elseif kind == "number" then
        if value == value and math.abs(value) < math.huge then
            return value
        end
        return nil, ("%s is not a real number."):format(name)
    elseif kind ~= "table" or getmetatable(value) ~= nil then
        return nil, ("%s is a %s. %s"):format(name, kind == "table" and "special table" or kind, allowed)
    elseif above[value] then
        return nil, ("%s has itself inside."):format(name)
    end
    above[value] = true
    local made, count, high, words = {}, 0, 0, false
    for key, entry in value do
        count += 1
        if type(key) == "number" and key >= 1 and key % 1 == 0 then
            high = math.max(high, key)
        elseif type(key) == "string" and utf8.len(key) then
            words = true
        else
            return nil, ("%s has %s as a name. Use text for names."):format(name, tostring(key))
        end
        local kept, problem = copy(entry, name .. "." .. tostring(key), above)
        if problem then
            return nil, problem
        end
        made[key] = kept
    end
    above[value] = nil
    if high > 0 and (words or high ~= count) then
        return nil, ("%s mixes a list with names or has gaps. Use a full list, or text for every name."):format(name)
    end
    return made
end

local function named(name)
    if type(name) ~= "string" or not utf8.len(name) then
        Level.Fail('Emberpine: saved data needs a name first, like :Get("Coins")')
    end
end

local function good(saved)
    return type(saved.Values) == "table"
end

function Data.new(hub, defaults)
    if defaults ~= nil and type(defaults) ~= "table" then
        Level.Fail("Emberpine: Data needs a table, like Hub:Data({ Coins = 0 })")
    end
    local plain, problem = copy(defaults or {}, "Data", {})
    if problem or #plain > 0 then
        Level.Fail("Emberpine: " .. (problem or "Data needs names, like Hub:Data({ Coins = 0 })"))
    end
    local self = hub.Store
    if self then
        for name, value in plain do
            self.Defaults[name] = value
        end
        return self
    end
    self = setmetatable({ Hub = hub, Defaults = plain, Values = {}, Path = hub.Config.Folder .. "/data.json" }, Data)
    hub.Store = self
    if hub.Closed then
        self.Over = true
        return self
    end
    if hub.Config.Usable then
        local saved = hub.Config:Read(self.Path, good)
        if saved then
            self.Values = saved.Values
        elseif Env.Has(self.Path) then
            hub:Log("The saved data is broken, so it starts over")
        end
    end
    if Env.Player and Env.Player.OnTeleport then
        hub.Scope:Connect(Env.Player.OnTeleport, function()
            self:Flush()
        end)
    end
    hub.Scope:Add(function()
        self:Flush()
        self.Over = true
    end)
    return self
end

function Data:Get(name)
    named(name)
    local value = self.Values[name]
    if value == nil then
        value = self.Defaults[name]
    end
    return (copy(value, name, {}))
end

function Data:Put(name, value)
    if type(value) ~= "table" and self.Values[name] == value then
        return
    end
    self.Values[name] = value
    if self.Over or not self.Hub.Config.Usable then
        return
    end
    self.Dirty = true
    if not self.Timer then
        self.Timer = task.delay(1, function()
            self.Timer = nil
            self:Flush()
        end)
    end
end

function Data:Set(name, value)
    named(name)
    local kept, problem
    if value ~= nil then
        kept, problem = copy(value, name, {})
        if problem then
            Level.Fail("Emberpine: cannot save this. " .. problem)
        end
    end
    self:Put(name, kept)
end

function Data:Add(name, amount)
    named(name)
    local now = self:Get(name)
    now = if now == nil then 0 else now
    amount = if amount == nil then 1 else amount
    if type(now) ~= "number" or type(amount) ~= "number" then
        Level.Fail(
            ("Emberpine: Add only works with numbers, and %s is a %s"):format(name, type(if type(now) ~= "number" then now else amount))
        )
    end
    local kept, problem = copy(now + amount, name, {})
    if problem then
        Level.Fail("Emberpine: cannot save this. " .. problem)
    end
    self:Put(name, kept)
    return kept
end

function Data:Flush()
    if self.Timer then
        pcall(task.cancel, self.Timer)
        self.Timer = nil
    end
    if self.Dirty and not self.Over then
        self.Dirty = not self.Hub.Config:Write(self.Path, { Format = 1, Values = self.Values })
    end
end

return Data
