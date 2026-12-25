local Env = use("env")
local Util = use("util")

local Config = {}
Config.__index = Config

local format = 1

function Config.new(hub, folder)
    local config = setmetatable({
        Hub = hub,
        Folder = folder,
        Usable = Env.Files and hub.Options.Save ~= false,
        Unknown = {},
        Homes = {},
        Meta = { Auto = true },
        Current = nil,
        State = "Not saved",
        Dirty = false,
    }, Config)
    if config.Usable then
        local path = ""
        for part in (folder .. "/configs"):gmatch("[^/]+") do
            path = path == "" and part or path .. "/" .. part
            if not isfolder(path) and not pcall(makefolder, path) then
                config.Usable = false
                hub:Log("Could not make the config folder")
                break
            end
        end
    end
    if config.Usable then
        config.Meta = config:Read(folder .. "/menu.json") or config.Meta
        if type(config.Meta.Look) ~= "table" then
            config.Meta.Look = nil
        end
        if type(config.Meta.Start) ~= "string" then
            config.Meta.Start = nil
        end
    end
    return config
end

function Config:Read(path)
    for _, name in { path, path .. ".tmp", path .. ".bak" } do
        if Env.Has(name) then
            local ok, text = pcall(readfile, name)
            local value = ok and Env.Decode(text)
            if value then
                if name ~= path then
                    self.Hub:Log("Used the backup of " .. path)
                end
                return value
            end
        end
    end
    return nil
end

function Config:Write(path, value)
    local ok, problem = pcall(function()
        local text = Env.Encode(value)
        writefile(path .. ".tmp", text)
        assert(readfile(path .. ".tmp") == text, "the file did not save fully")
        if Env.Has(path) then
            local old = readfile(path)
            if Env.Decode(old) then
                writefile(path .. ".bak", old)
            end
        end
        writefile(path, text)
        assert(readfile(path) == text, "the file did not save fully")
        if delfile then
            delfile(path .. ".tmp")
        end
    end)
    if not ok then
        self.Hub:Log("Save failed: " .. tostring(problem))
    end
    return ok
end

function Config:Path(name)
    return self.Folder .. "/configs/" .. name .. ".json"
end

function Config:List()
    local names = {}
    if self.Usable and listfiles then
        local ok, files = pcall(listfiles, self.Folder .. "/configs")
        for _, file in ok and files or {} do
            local name = file:match("([^/\\]+)%.json$")
            if name then
                table.insert(names, name)
            end
        end
    end
    table.sort(names, function(a, b)
        return a:lower() < b:lower()
    end)
    return names
end

function Config:Pack()
    local values, seen = {}, {}
    for _, item in self.Hub.Order do
        if item.Value ~= nil and item.Options.Save ~= false and Util.Valid(item.Id) and Util.Valid(item:Saved()) then
            local entry = { item.Id, item:Saved(), item.Home }
            if item.Home and item.Alias ~= item.Home then
                entry[4] = item.Alias
            end
            table.insert(values, entry)
            seen[item.Id] = item.Home or true
        end
    end
    for id, value in self.Unknown do
        local home = self.Homes[id]
        if not seen[id] or home and home ~= seen[id] then
            table.insert(values, { id:match("^[^\n]*"), value, home })
        end
    end
    return { Format = format, Hub = self.Hub.Id, Version = self.Hub.Options.Version or 1, Values = values }
end

local function follow(renamed, items, name)
    local new = renamed[name]
    for _ = 1, 20 do
        if new == nil or items[new] or renamed[new] == nil then
            break
        end
        new = renamed[new]
    end
    return new ~= name and new or nil
end

local function inside(renamed, items, id)
    local parts = id:split(".")
    for index = 3, #parts - 1 do
        parts[index] = follow(renamed, {}, parts[index]) or parts[index]
    end
    local new = table.concat(parts, ".")
    if #parts > 2 and not items[new] then
        local last = parts[#parts]
        local base = last:match("^(.+)Key$")
        local other = base and follow(renamed, {}, base)
        local swap = follow(renamed, {}, last) or other and other .. "Key"
        if swap then
            parts[#parts] = swap
            local full = table.concat(parts, ".")
            new = (items[full] or not items[swap]) and full or new
        end
    end
    return new ~= id and new or nil
end

function Config:Unpack(saved)
    if type(saved) ~= "table" or type(saved.Values) ~= "table" then
        return false, "That is not an Emberpine config"
    end
    if saved.Hub ~= self.Hub.Id then
        return false, "That config is for " .. tostring(saved.Hub)
    end
    if (tonumber(saved.Format) or 0) > format then
        return false, "That config needs a newer Emberpine"
    end
    local items, renamed = self.Hub.Items, self.Hub.Options.Renamed or {}
    local map, homes, places, loose, groups, had = {}, {}, {}, {}, {}, {}
    for _, item in self.Hub.Order do
        if item.Home and item.Value ~= nil and item.Options.Save ~= false then
            for _, home in item.Alias ~= item.Home and { item.Home, item.Alias } or { item.Home } do
                homes[home] = homes[home] or {}
                table.insert(homes[home], item.Id)
            end
        end
    end
    for _, entry in saved.Values do
        if type(entry) == "table" and type(entry[1]) == "string" then
            had[entry[1]] = true
        end
    end
    for _, entry in saved.Values do
        if type(entry) == "table" and type(entry[1]) == "string" and entry[2] ~= nil then
            local id = entry[1]
            local base = id:match("^(.+)Key$")
            local new = follow(renamed, items, id)
            if new and items[id] and had[new] then
                new = nil
            end
            if not new and not items[id] then
                local name = base and follow(renamed, items, base)
                local owner = name and items[name]
                new = owner and owner.KeyItem and owner.KeyItem.Id or name and name .. "Key" or nil
            end
            local moved = not new and not items[id] and not homes[entry[3]] and inside(renamed, items, id)
            local home = not new and type(entry[3]) == "string" and entry[3] or nil
            if home and not homes[home] and homes[entry[4]] then
                home = entry[4]
            end
            local kept = { Id = new or moved or id, Value = entry[2], Home = home }
            if home and homes[home] then
                groups[home] = groups[home] or { Same = true }
                table.insert(groups[home], kept)
                groups[home].Same = groups[home].Same and items[id] ~= nil and (items[id].Home == home or items[id].Alias == home)
            else
                table.insert(loose, kept)
            end
        end
    end
    for home, group in groups do
        for index, entry in group do
            if index == "Same" then
                continue
            end
            local id = if group.Same then entry.Id else homes[home][index]
            if id then
                map[id] = entry.Value
            else
                table.insert(loose, entry)
            end
        end
    end
    for _, entry in loose do
        local id = entry.Id
        if map[id] ~= nil and entry.Home then
            id ..= "\n" .. entry.Home
        end
        if map[id] == nil or not entry.Home then
            map[id] = entry.Value
            places[id] = entry.Home
        end
    end
    return true, map, places
end

function Config:Take(item)
    local from, twins = item.Id, {}
    for id in self.Unknown do
        if item.Home and self.Homes[id] == item.Home then
            table.insert(twins, id)
        end
    end
    table.sort(twins, function(a, b)
        if #a ~= #b then
            return #a < #b
        end
        return a < b
    end)
    if #twins > 0 then
        local mine = table.find(twins, from)
        for _, id in twins do
            local holder = self.Hub.Items[id:match("^[^\n]*")]
            if id == from or holder and holder ~= item then
                mine = table.find(twins, id)
                break
            end
        end
        from = twins[mine or 1]
    end
    local value = self.Unknown[from]
    if #twins > 0 or not item.Home or not self.Homes[from] then
        self.Unknown[from] = nil
    end
    return value
end

function Config:SetState(text)
    self.State = text
    self.Hub:Signal("config")
end

function Config:SaveMeta()
    if self.Usable then
        self:Write(self.Folder .. "/menu.json", self.Meta)
    end
end

function Config:Save(name)
    if not self.Usable then
        return false, "This executor cannot save files"
    end
    if name == nil then
        name = self.Current or ""
    else
        name = Util.FileName(name)
        for _, other in self:List() do
            if other:lower() == name:lower() then
                name = other
            end
        end
    end
    if name == "" then
        return false, "Give the config a name first"
    end
    if self.Current and name ~= self.Current and self.Meta.Auto ~= false then
        local kept, trouble = self:Flush()
        if not kept then
            return false, trouble
        end
    end
    if not self:Write(self:Path(name), self:Pack()) then
        return false, "Could not save. See the log."
    end
    self.Dirty = false
    self.Current = name
    self:SetState("Saved")
    return true
end

function Config:Load(name)
    if not self.Usable then
        return false, "This executor cannot load files"
    end
    local kept, trouble = self:Flush()
    if not kept then
        return false, trouble
    end
    local saved = self:Read(self:Path(name))
    if not saved then
        return false, "That config is missing or broken"
    end
    local ok, map, places = self:Unpack(saved)
    if not ok then
        return false, map
    end
    self.Current, self.Dirty, self.Homes = name, false, places
    self.Hub:Apply(map)
    if not self.Dirty then
        self:SetState("Saved")
    end
    return true
end

function Config:Delete(name)
    if not self.Usable or not delfile then
        return false, "This executor cannot delete files"
    end
    for _, ending in { "", ".bak", ".tmp" } do
        if Env.Has(self:Path(name) .. ending) then
            pcall(delfile, self:Path(name) .. ending)
        end
    end
    if self.Meta.Start == name then
        self.Meta.Start = nil
        self:SaveMeta()
    end
    if self.Current == name then
        self.Current = nil
        self.Dirty = false
        self:SetState("Not saved")
    end
    self.Hub:Signal("config")
    return true
end

function Config:Touch()
    if not self.Usable or not self.Current or self.Hub.Closed then
        return
    end
    self.Dirty = true
    if self.Meta.Auto == false then
        self:SetState("Unsaved")
        return
    end
    if self.Timer then
        return
    end
    self:SetState("Saving")
    self.Timer = task.delay(1, function()
        self.Timer = nil
        self:Flush()
    end)
end

function Config:Flush()
    if self.Timer then
        pcall(task.cancel, self.Timer)
        self.Timer = nil
    end
    if self.Dirty and self.Current then
        if self.Meta.Auto ~= false then
            local kept, trouble = self:Save()
            if not kept then
                self:SetState("Unsaved")
            end
            return kept, trouble
        end
        self:SetState("Unsaved")
    end
    return true
end

function Config:Begin()
    if self.Hub.Options.Configs == false then
        return {}
    end
    if not self.Usable then
        self:SetState("Cannot save")
        return {}
    end
    local name = self.Meta.Start
    if name == nil and not self.Meta.Used then
        name = "Main"
        self.Meta.Start, self.Meta.Used = name, true
        self:SaveMeta()
    end
    if not name then
        return {}
    end
    local saved = self:Read(self:Path(name))
    if saved then
        local ok, map, places = self:Unpack(saved)
        if ok then
            self.Homes = places
            self.Current = name
            self.State = "Saved"
            return map
        end
        self.Hub:Log("Could not load " .. name .. ": " .. map)
        return {}
    end
    if Env.Has(self:Path(name)) then
        self.Hub:Log("The config " .. name .. " is broken, so it was left alone")
        return {}
    end
    self.Current = name
    self.Dirty = true
    return {}
end

function Config:Share()
    return "EMBERPINE1 " .. Env.Encode(self:Pack())
end

function Config:Import(code)
    local body = tostring(code):match("^%s*EMBERPINE1%s+(.+)$")
    local saved = body and Env.Decode(body)
    if not saved then
        return false, "That is not a share code"
    end
    local ok, map, places = self:Unpack(saved)
    if not ok then
        return false, map
    end
    local kept, trouble = self:Flush()
    if not kept then
        return false, trouble
    end
    local taken, name, count = {}, "Shared", 1
    for _, other in self:List() do
        taken[other:lower()] = true
    end
    while taken[name:lower()] or self.Usable and Env.Has(self:Path(name)) do
        count += 1
        name = "Shared " .. count
    end
    if self.Usable then
        if not self:Write(self:Path(name), saved) then
            return false, "Could not save. See the log."
        end
        self.Current, self.Dirty = name, false
    end
    self.Homes = places
    self.Hub:Apply(map)
    if self.Usable and not self.Hub.Closed then
        return self:Save()
    end
    return true
end

return Config
