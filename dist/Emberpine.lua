local Modules, Loaded = {}, {}

local function use(name)
    local found = Loaded[name]
    if found == nil then
        found = Modules[name]()
        Loaded[name] = found
    end
    return found
end

Modules.attach = function()
    local Scope = use("scope")
    local Fit = use("fit")
    local Safe = use("safe")
    local Surface = use("surface")
    local Builder = use("builder")
    local Controls = use("controls")
    local Screen = use("screen")
    local Level = use("level")

    local Attach = {}
    Attach.__index = Attach
    Attach.Guarded = "panel"

    local tall = Enum.AutomaticSize.Y

    local function follow(scope, object, changed)
        local links = {}
        local pending = false
        local function request()
            if pending then
                return
            end
            pending = true
            task.defer(function()
                pending = false
                if not scope.Dead then
                    changed()
                end
            end)
        end
        local function bind()
            for _, link in links do
                scope:Remove(link)
            end
            table.clear(links)
            local step = object
            while step and step ~= game do
                if step:IsA("GuiObject") then
                    table.insert(links, scope:Connect(step:GetPropertyChangedSignal("Visible"), request))
                elseif step:IsA("LayerCollector") then
                    table.insert(links, scope:Connect(step:GetPropertyChangedSignal("Enabled"), request))
                end
                step = step.Parent
            end
            request()
        end
        scope:Connect(object:GetPropertyChangedSignal("AbsolutePosition"), request)
        scope:Connect(object:GetPropertyChangedSignal("AbsoluteSize"), request)
        scope:Connect(object.AncestryChanged, bind)
        bind()
    end

    local function visible(object)
        local step = object
        while step and step ~= game do
            if step:IsA("GuiObject") and not step.Visible or step:IsA("LayerCollector") and not step.Enabled then
                return false
            end
            step = step.Parent
        end
        return step == game
    end

    local function overlaps(hub, object)
        local spot, size = Surface.Spot(hub, object)
        local area = Surface.Area(hub)
        return spot.X + size.X > 0 and spot.Y + size.Y > 0 and spot.X < area.X and spot.Y < area.Y
    end

    function Attach.new(hub, options)
        assert(
            type(options) == "table" and (type(options.Find) == "function" or typeof(options.To) == "Instance"),
            "Emberpine: Attach needs To (a game window) or Find (a function that returns it)"
        )
        local self = setmetatable(
            { Hub = hub, Options = options, Items = {}, Scope = Scope.new(hub.Scope), Shown = true },
            Attach
        )
        if hub.Closed then
            self.Scope:Sweep()
            return self
        end
        table.insert(hub.Panels, self)
        self.Scope:Add(task.spawn(function()
            while not self.Scope.Dead do
                local target = self.Target
                if not target or not target:IsDescendantOf(game) then
                    self:Aim(options.To)
                    if options.Find then
                        local ok, found = Level.Call(options.Find)
                        if not ok and self.Problem ~= found then
                            self.Problem = found
                            hub:Log("Attach: " .. tostring(found))
                        end
                        if ok and typeof(found) == "Instance" and found:IsA("GuiObject") then
                            self:Aim(found)
                        end
                    end
                end
                task.wait(self.Target and 2 or 0.5)
            end
        end))
        hub:Listen("look", self.Scope, function()
            self:Place()
        end)
        hub:Listen("text", self.Scope, function()
            if self.Drawn then
                self.Drawn:Sweep()
                self.Drawn, self.Frame = nil, nil
            end
            self:Place()
        end)
        Screen.Watch(self.Scope, function()
            self:Place()
        end)
        return self
    end

    function Attach:Aim(target)
        if target == self.Target and target and target:IsDescendantOf(game) then
            return
        end
        if self.Follow then
            self.Follow:Sweep()
            self.Follow = nil
        end
        self.Target = target
        if target and target:IsDescendantOf(game) then
            self.Follow = Scope.new(self.Scope)
            follow(self.Follow, target, function()
                self:Place()
            end)
        else
            self.Target = nil
            self:Place()
        end
    end

    function Attach:Show(id)
        if self.Hub.Closed then
            return self
        end
        local item = type(id) == "table" and id or self.Hub:Find(id)
        table.insert(self.Items, item)
        if self.Frame then
            self:Fill()
        end
        return self
    end

    function Attach:SetVisible(shown)
        self.Shown = shown ~= false
        self:Place()
    end

    function Attach:Draw()
        local hub, scope = self.Hub, Scope.new(self.Scope)
        self.Drawn = scope
        self.Frame = scope:Make("Frame", {
            Active = true,
            AutomaticSize = tall,
            Corner = 10,
            Pad = { 0, 0, 8, 0 },
            Paint = { BackgroundColor3 = "bg" },
            Size = UDim2.fromOffset(tonumber(self.Options.Width) or Fit.Wide(240), 0),
            Visible = false,
            ZIndex = 6,
        })
        scope:Make(
            "UIStroke",
            { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Paint = { Color = "line" } },
            self.Frame
        )
        Surface.Scale(hub, scope, self.Frame)
        scope:Make("UIListLayout", {}, self.Frame)
        local head = scope:Make("TextLabel", {
            Bold = true,
            Pad = { 0, 14, 0, 28 },
            Paint = { TextColor3 = "text" },
            Size = UDim2.new(1, 0, 0, Fit.Row(40)),
            Text = self.Options.Title or hub.Title,
            TextSize = 20,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, self.Frame)
        scope:Make("Frame", {
            AnchorPoint = Vector2.new(0, 0.5),
            Corner = 2,
            Paint = { BackgroundColor3 = "lamp" },
            Position = UDim2.new(0, -14, 0.5, 0),
            Size = UDim2.fromOffset(5, 18),
        }, head)
        self.List = scope:Make("ScrollingFrame", {
            AutomaticCanvasSize = tall,
            LayoutOrder = 2,
            Paint = { ScrollBarImageColor3 = "dim" },
            Size = UDim2.new(1, 0, 0, 0),
        }, self.Frame)
        self.Layout = scope:Make("UIListLayout", {}, self.List)
        scope:Connect(self.Layout:GetPropertyChangedSignal("AbsoluteContentSize"), function()
            self:Fit()
        end)
        scope:Connect(self.Frame:GetPropertyChangedSignal("AbsoluteSize"), function()
            self:Place()
        end)
        self.Frame.Parent = hub.Gui
        self.Count = 0
        self:Fill()
    end

    function Attach:Fill()
        while self.Count < #self.Items do
            self.Count += 1
            local index = self.Count
            local item = self.Items[index]
            Builder.Push(self.Drawn, function()
                Controls.Draw(self.Drawn, item, self.List, index, self.Hub, self.List)
            end)
        end
    end

    function Attach:Fit()
        local factor = Surface.Factor(self.Hub)
        local room = Surface.Area(self.Hub).Y / factor - 24 - Fit.Row(40)
        self.List.Size =
            UDim2.new(1, 0, 0, math.ceil(math.clamp(self.Layout.AbsoluteContentSize.Y / factor, 0, math.max(60, room))))
    end

    function Attach:Place()
        if self.Scope.Dead or not Screen.Ready then
            return
        end
        local target = self.Target
        local show = self.Shown
            and target ~= nil
            and visible(target)
            and target.AbsoluteSize.X > 1
            and overlaps(self.Hub, target)
        if not show then
            if self.Frame then
                self.Frame.Visible = false
            end
            return
        end
        if not self.Frame then
            self:Draw()
        end
        self:Fit()
        local hub = self.Hub
        local spot, size = Surface.Spot(hub, target)
        local own, area = self.Frame.AbsoluteSize, Surface.Area(hub)
        local gap = tonumber(self.Options.Gap) or 8
        local spots = {
            right = Vector2.new(spot.X + size.X + gap, spot.Y),
            left = Vector2.new(spot.X - own.X - gap, spot.Y),
            bottom = Vector2.new(spot.X, spot.Y + size.Y + gap),
            top = Vector2.new(spot.X, spot.Y - own.Y - gap),
        }
        local other = { right = "left", left = "right", top = "bottom", bottom = "top" }
        local side = tostring(self.Options.Side or "Right"):lower()
        local function fits(name)
            local at = spots[name]
            return at and at.X >= 0 and at.Y >= 0 and at.X + own.X <= area.X and at.Y + own.Y <= area.Y
        end
        if not spots[side] then
            side = "right"
        end
        if not fits(side) and fits(other[side]) then
            side = other[side]
        end
        local x, y = Surface.Clamp(hub, spots[side].X, spots[side].Y, own.X, own.Y)
        self.Frame.Position = UDim2.fromOffset(math.round(x), math.round(y))
        self.Frame.Visible = true
    end

    function Attach:Remove()
        self.Scope:Sweep()
    end

    local Badge = {}
    Badge.__index = Badge
    Badge.Guarded = "badge"

    function Attach.Badge(hub, owner, object, options)
        if getmetatable(hub) == Attach then
            hub, owner, object, options = hub.Hub, hub.Scope, owner, object
        end
        assert(
            typeof(object) == "Instance" and object:IsA("GuiObject"),
            "Emberpine: a badge needs one of the game's buttons or frames"
        )
        options = type(options) == "table" and options or { Text = options }
        local scope = Scope.new(owner)
        local self = setmetatable({ Hub = hub, Scope = scope, Object = object }, Badge)
        self.Label = scope:Make("TextLabel", {
            AnchorPoint = Vector2.new(0.5, 1),
            AutomaticSize = Enum.AutomaticSize.X,
            BackgroundTransparency = 0,
            Corner = 5,
            Pad = { 0, 8, 0, 16 },
            Paint = { BackgroundColor3 = "bg", TextColor3 = "text" },
            Size = UDim2.fromOffset(20, Fit.Row(22)),
            TextSize = 17,
            ZIndex = 5,
        })
        self.Bar = scope:Make("Frame", {
            AnchorPoint = Vector2.new(0, 0.5),
            Corner = 2,
            Paint = { BackgroundColor3 = "lamp" },
            Position = UDim2.new(0, -9, 0.5, 0),
            Size = UDim2.fromOffset(4, 12),
        }, self.Label)
        self.Paint = scope.Painted[#scope.Painted]
        Surface.Scale(hub, scope, self.Label)
        self.Label.Parent = hub.Gui
        local clip = object:FindFirstAncestorWhichIsA("ScrollingFrame")
        local function place()
            local spot, size = Surface.Spot(hub, object)
            local x, y = spot.X + size.X / 2, spot.Y + size.Y - 6
            local shown = visible(object)
            if shown and clip then
                local low, room = Surface.Spot(hub, clip)
                shown = y <= low.Y + room.Y
                    and y - Fit.Row(22) * Surface.Factor(hub) >= low.Y
                    and x >= low.X
                    and x <= low.X + room.X
            end
            self.Label.Visible = shown
            self.Label.Position = UDim2.fromOffset(x, y)
        end
        hub:Listen("text", scope, function()
            Safe.Put(self.Label, "TextSize", Fit.Size(17))
            self.Label.Size = UDim2.fromOffset(20, Fit.Row(22))
            place()
        end)
        hub:Listen("look", scope, place)
        follow(scope, object, place)
        if clip then
            Safe.Changed(scope, clip, "CanvasPosition", place)
            scope:Connect(clip:GetPropertyChangedSignal("AbsoluteSize"), place)
        end
        scope:Connect(object.Destroying, function()
            scope:Sweep()
        end)
        self:Set(options.Text, options.State)
        if hub.Closed then
            scope:Sweep()
        end
        return self
    end

    function Badge:Set(text, state)
        self.Label.Text = tostring(text or "")
        self.Scope:Repaint(
            self.Paint,
            "BackgroundColor3",
            state == "bad" and "bad" or state == "good" and "good" or state == "off" and "line" or "lamp"
        )
    end

    function Badge:Remove()
        self.Scope:Sweep()
    end

    return Attach
end

Modules.back = function()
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
end

Modules.builder = function()
    local Level = use("level")

    local Builder = { Budget = 0.002, Worst = 0 }

    local queue, first, last = {}, 1, 0
    local busy = false

    local function work()
        Level.Raise()
        while first <= last do
            local started = os.clock()
            repeat
                local step = queue[first]
                queue[first] = nil
                first += 1
                if not step.Scope.Dead then
                    local ok, problem = pcall(step.Run)
                    if not ok then
                        warn("Emberpine build: " .. tostring(problem))
                    end
                end
            until first > last or os.clock() - started >= Builder.Budget
            Builder.Worst = math.max(Builder.Worst, os.clock() - started)
            if first <= last then
                task.wait()
            end
        end
        busy = false
    end

    function Builder.Push(scope, run)
        last += 1
        queue[last] = { Scope = scope, Run = run }
        if not busy then
            busy = true
            task.defer(work)
        end
    end

    function Builder.Idle()
        return not busy
    end

    return Builder
end

Modules.change = function()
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
            Level.Fail(
                'Emberpine: Change needs an object, a property and a value, like job:Change(humanoid, "WalkSpeed", 50)'
            )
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
end

Modules.config = function()
    local Env = use("env")
    local Util = use("util")
    local Level = use("level")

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
            Keys = {},
            Meta = { Auto = true },
            Current = nil,
            State = "Not saved",
            Dirty = false,
        }, Config)
        if config.Usable then
            local path = ""
            for part in (folder .. "/configs"):gmatch("[^/]+") do
                path = path == "" and part or path .. "/" .. part
                if not Env.Folder(path) then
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

    function Config:Read(path, good)
        for _, name in { path, path .. ".tmp", path .. ".bak" } do
            if Env.Has(name) then
                local ok, text = pcall(readfile, name)
                local value = ok and Env.Decode(text)
                if value and (not good or good(value)) then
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
            if
                item.Value ~= nil
                and item.Options.Save ~= false
                and Util.Valid(item.Id)
                and Util.Valid(item:Saved())
            then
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
        local pack = { Format = format, Hub = self.Hub.Id, Version = self.Hub.Options.Version or 1, Values = values }
        if #self.Keys > 0 then
            pack.Keys = table.clone(self.Keys)
        end
        return pack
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

    local function part(renamed, name)
        local new = follow(renamed, {}, name)
        for size = 1, new and 0 or #name:match("%d*$") do
            local count = name:sub(-size)
            local base = count ~= "1" and count:sub(1, 1) ~= "0" and follow(renamed, {}, name:sub(1, -size - 1))
            if base then
                return base .. count
            end
        end
        return new
    end

    local function inside(renamed, items, id)
        local parts = id:split(".")
        for index = 3, #parts - 1 do
            parts[index] = part(renamed, parts[index]) or parts[index]
        end
        local new = table.concat(parts, ".")
        if #parts > 2 and not items[new] then
            local last = parts[#parts]
            local base = last:match("^(.+)Key$")
            local other = base and part(renamed, base)
            local swap = part(renamed, last) or other and other .. "Key"
            if swap then
                parts[#parts] = swap
                local full = table.concat(parts, ".")
                new = (items[full] or not items[swap]) and full or new
            end
        end
        return new ~= id and new or nil
    end

    function Config:Match(list, item)
        if not item.Sign then
            return nil
        end
        local signs, renamed = self.Hub.Signs, self.Hub.Options.Renamed or {}
        local name, items = item.Id, self.Hub.Items
        if not name then
            name, items = item.Nick, self.Hub.Nicks
        end
        for index, entry in list or {} do
            if entry[1] == item.Sign then
                return index
            end
        end
        for index, entry in name and list or {} do
            local id = entry[3]
            local nick = id and id:match("^\n(.*)$")
            if id and not signs[entry[1]] and (nick == nil) == (item.Id ~= nil) then
                id = nick or id
                if
                    id == name
                    or follow(renamed, items, id) == name
                    or not items[id] and inside(renamed, items, id) == name
                then
                    return index
                end
            end
        end
        return nil
    end

    function Config.Put(list, index, item, value)
        list = table.clone(list or {})
        if value == nil then
            if index then
                table.remove(list, index)
            end
        else
            local name = item.Id or item.Nick and "\n" .. item.Nick
            list[index or #list + 1] = { item.Sign, value, Util.Valid(name) and name or nil }
        end
        return list
    end

    function Config.Entries(list, kind)
        local good, seen = {}, {}
        for _, entry in type(list) == "table" and list or {} do
            if
                type(entry) == "table"
                and type(entry[1]) == "string"
                and type(entry[2]) == kind
                and not seen[entry[1]]
                and #good < 2000
            then
                seen[entry[1]] = true
                table.insert(good, { entry[1], entry[2], type(entry[3]) == "string" and entry[3] or nil })
            end
        end
        return good
    end

    function Config:SetKey(item, value)
        self.Keys = Config.Put(self.Keys, self:Match(self.Keys, item), item, value ~= "None" and value or nil)
        self:Touch()
    end

    function Config:Unpack(saved)
        if type(saved) ~= "table" or type(saved.Values) ~= "table" or type(saved.Hub) ~= "string" then
            return false, "That is not an Emberpine config"
        end
        if saved.Hub ~= self.Hub.Id then
            return false, "That config is for " .. tostring(saved.Hub)
        end
        if (tonumber(saved.Format) or 0) > format then
            return false, "That config needs a newer Emberpine"
        end
        local items, renamed = self.Hub.Items, self.Hub.Options.Renamed or {}
        local map, homes, places, loose, groups, had, heirs = {}, {}, {}, {}, {}, {}, {}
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
                local heir = new and items[id] and items[new]
                if heir and heir.Sign and heir.Value ~= nil and heir.Options.Save ~= false then
                    heirs[id] = heir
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
                    groups[home].Same = groups[home].Same
                        and items[id] ~= nil
                        and (items[id].Home == home or items[id].Alias == home)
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
        local keys = Config.Entries(saved.Keys, "string")
        for _, entry in keys do
            local heir = entry[3] and heirs[entry[3]]
            if heir then
                entry[1], entry[3] = heir.Sign, heir.Id
            end
        end
        return true, map, places, keys
    end

    function Config:Compare(map, keys)
        local count, on = 0, {}
        for _, item in self.Hub.Order do
            if item.Value ~= nil and item.Options.Save ~= false then
                local value = map[item.Id]
                if value == nil then
                    value = item.Default
                end
                local changes, after = item:Peek(value)
                if changes then
                    count += 1
                    if item.Kind == "toggle" and after == true then
                        table.insert(on, item)
                    end
                end
            end
            if self.Hub:Keyed(item) then
                local mine, other = self:Match(self.Keys, item), self:Match(keys, item)
                if (mine and self.Keys[mine][2]) ~= (other and keys[other][2]) then
                    count += 1
                end
            end
        end
        return count, on
    end

    function Config:Keep()
        return { Current = self.Current, Dirty = self.Dirty, Pack = self:Pack() }
    end

    function Config:Return(kept)
        local flushed, trouble = self:Flush()
        if not flushed then
            return false, trouble
        end
        local ok, map, places, keys = self:Unpack(kept.Pack)
        if not ok then
            return false, map
        end
        self.Current, self.Dirty, self.Homes, self.Keys = kept.Current, false, places, keys
        self.Hub:Apply(map)
        if self.Hub.Closed then
            return true
        end
        if not self.Current then
            self:SetState(self.Usable and "Not saved" or "Cannot save")
        elseif self.Meta.Auto ~= false or kept.Dirty then
            self:Touch()
        elseif not self.Dirty then
            self:SetState("Saved")
        end
        self.Hub:Signal("config")
        return true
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
        local ok, map, places, keys = self:Unpack(saved)
        if not ok then
            return false, map
        end
        self.Current, self.Dirty, self.Homes, self.Keys = name, false, places, keys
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
            local ok, map, places, keys = self:Unpack(saved)
            if ok then
                self.Homes, self.Keys = places, keys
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

    function Config:Open(code)
        local body = tostring(code):match("^%s*EMBERPINE1%s+(.+)$")
        local saved = body and Env.Decode(body)
        if not saved then
            return false, "That is not a share code"
        end
        local ok, map, places, keys = self:Unpack(saved)
        return ok, map, places, keys, saved
    end

    function Config:Import(code)
        local ok, map, places, keys, saved = self:Open(code)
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
        self.Homes, self.Keys = places, keys
        self.Hub:Apply(map)
        if self.Usable and not self.Hub.Closed then
            return self:Save()
        end
        return true
    end

    Level.Wrap(Config, "new")

    return Config
end

Modules.controls = function()
    local Env = use("env")
    local Theme = use("theme")
    local Scope = use("scope")
    local Screen = use("screen")
    local Lamp = use("lamp")
    local Pointer = use("pointer")
    local Popup = use("popup")
    local Util = use("util")
    local Surface = use("surface")
    local Safe = use("safe")
    local Level = use("level")
    local Guard = use("guard")
    local Rowmenu = use("rowmenu")
    local Fit = use("fit")

    local Controls = {}

    local top, left = Enum.TextXAlignment.Center, Enum.TextXAlignment.Left
    local right = Enum.TextXAlignment.Right
    local cut = Enum.TextTruncate.AtEnd
    local tall = Enum.AutomaticSize.Y

    local function big()
        return Screen.Phone or Screen.Touch
    end

    function Controls.Height()
        return Fit.Row(big() and 44 or 34)
    end

    local function describe(item)
        local text = Util.Escape(item.Text)
        local note, role = item.Status, "dim"
        local risk = item.Options.Risk
        if risk then
            text ..= ('  <font size="%d" color="%s">Risky</font>'):format(Fit.Size(17), Theme.Hex("bad"))
            if not note and Screen.Touch and type(risk) == "string" then
                note = risk
            end
        end
        if item.Locked then
            note = item.Locked ~= "true" and item.Locked or "Locked"
        elseif item.Rest and not note then
            note = "Paused"
        elseif item.State == "problem" then
            note, role = "! " .. (note or "Needs you"), "bad"
        end
        if note and note ~= "" then
            text ..= ('\n<font size="%d" color="%s">%s</font>'):format(
                Fit.Size(item.Main and 19 or 17),
                Theme.Hex(role),
                Util.Escape(note)
            )
        end
        return text
    end

    local function row(scope, item, parent, order, room, class)
        local height = Controls.Height()
        local frame = scope:Make(class or "Frame", {
            AutomaticSize = tall,
            BackgroundTransparency = 1,
            LayoutOrder = order,
            Paint = { BackgroundColor3 = "raise" },
            Size = UDim2.new(1, 0, 0, height),
        })
        local gap = math.max(0, (height - Fit.Wide(29)) // 2)
        local label = scope:Make("TextLabel", {
            AutomaticSize = tall,
            Pad = { gap, 0, gap, item.Owner and 26 or 14 },
            Paint = { TextColor3 = "text" },
            RichText = true,
            Size = UDim2.new(1 - room.Scale, -room.Offset, 0, height),
            TextWrapped = true,
            TextYAlignment = Enum.TextYAlignment.Center,
        }, frame)
        scope.Hub.Tip.Bind(scope, frame, function()
            return item.Tip
        end)
        Rowmenu.Bind(scope, item, label)
        scope.Frame = frame
        frame.Parent = parent
        return frame, label
    end

    local function watch(scope, item, refresh)
        local function view()
            refresh(item)
        end
        item.Views[view] = scope.Frame or true
        scope:Add(function()
            item.Views[view] = nil
        end)
        view()
    end

    local function basic(frame, label, item)
        frame.Visible = item:Visible()
        label.Text = describe(item)
        Safe.Put(label, "TextTransparency", item.Locked and 0.5 or 0)
    end

    local short = {
        RightControl = "RCtrl",
        LeftControl = "LCtrl",
        RightShift = "RShift",
        LeftShift = "LShift",
        LeftAlt = "LAlt",
        RightAlt = "RAlt",
        Return = "Enter",
        Unknown = "None",
        MouseButton2 = "RMB",
        MouseButton3 = "MMB",
    }

    local function rival(hub, item)
        local other = hub:Rival(item)
        if other then
            hub:Say(short[item.Value] or Util.Pad(item.Value), "Also used by " .. other)
        end
    end

    local function capture(scope, hub, item, button)
        local shared, mine = Env.Shared, {}
        if shared.EmberpineCapture then
            return
        end
        function mine.Live()
            return not scope.Dead and not hub.Closed and Surface.Shown(hub, button)
        end
        shared.EmberpineCapture = mine
        button.Text = "Press a key"
        local link
        local function finish()
            if link then
                local found = link
                link = nil
                scope:Remove(found)
                task.defer(function()
                    if shared.EmberpineCapture == mine then
                        shared.EmberpineCapture = nil
                    end
                    if item.Own and item.Value == "None" and item.Own.KeyItem == item then
                        hub:DropKey(item.Own)
                    end
                end)
            end
        end
        link = scope:Connect(Env.Input.InputBegan, function(input)
            if item.Locked or not mine.Live() then
                finish()
                item:Refresh()
            elseif input.UserInputType == Enum.UserInputType.Keyboard or Util.PadKey(input) then
                local name = input.KeyCode.Name
                finish()
                if name == "Backspace" or name == "Delete" then
                    item:Set("None")
                elseif name ~= "Escape" and name ~= "Unknown" then
                    local same = item.Value == name
                    item:Set(name)
                    rival(hub, item)
                    if same and item.Again then
                        item.Again()
                    end
                end
                item:Refresh()
            elseif
                not item.Options.KeysOnly
                and (
                    input.UserInputType == Enum.UserInputType.MouseButton2
                    or input.UserInputType == Enum.UserInputType.MouseButton3
                )
            then
                finish()
                item:Set(input.UserInputType.Name)
                rival(hub, item)
                item:Refresh()
            elseif
                input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch
            then
                finish()
                item:Refresh()
            end
        end)
        scope:Add(finish)
        return true
    end

    local function caption(key)
        if key.Value == "None" then
            return "No key"
        end
        return (key.Mode == "Hold" and "Hold " or "") .. (short[key.Value] or Util.Pad(key.Value))
    end

    local function keyButton(scope, hub, item, parent, offset, small)
        local button = scope:Make("TextButton", {
            AnchorPoint = Vector2.new(1, 0.5),
            AutomaticSize = Enum.AutomaticSize.X,
            Corner = 5,
            Pad = { 0, 8, 0, 8 },
            Paint = { BackgroundColor3 = "bg", TextColor3 = small and "dim" or "text" },
            Position = UDim2.new(1, -offset, 0.5, 0),
            Size = UDim2.fromOffset(28, Fit.Row(big() and 32 or small and 22 or 26)),
            TextSize = small and 16 or 19,
            TextXAlignment = top,
        }, parent)
        scope:Connect(button.Activated, function()
            if not item.Locked then
                task.defer(capture, scope, hub, item, button)
            end
        end)
        if item.Mode then
            scope:Connect(button.InputBegan, function(input)
                if
                    input.UserInputType == Enum.UserInputType.MouseButton2
                    and not Env.Shared.EmberpineCapture
                    and not item.Locked
                then
                    item:SetMode(item.Mode == "Hold" and "Toggle" or "Hold")
                end
            end)
        end
        if item.Mode or item.Own then
            hub.Tip.Bind(scope, button, function()
                local other = hub:Rival(item)
                local text = item.Mode == "Hold" and "On while you hold the key. Right click to change."
                    or item.Mode and "Press to switch. Right click for hold."
                    or "Press the key to use this button."
                return other and text .. "\nAlso used by " .. other or text
            end)
        end
        watch(scope, item, function()
            button.Text = caption(item)
        end)
        return button
    end

    local function chips(scope, hub, item, frame, offset)
        local key, inner
        return function()
            if key ~= item.KeyItem then
                key = item.KeyItem
                if inner then
                    inner:Sweep()
                    inner, scope.Chip = nil, nil
                end
                if key and not Screen.Touch then
                    inner = Scope.new(scope)
                    scope.Chip = keyButton(inner, hub, key, frame, offset, true)
                end
            end
            return inner and math.max(Fit.Wide(key.Mode == "Hold" and 104 or 66), #caption(key) * Fit.Wide(8) + 16) or 0
        end
    end

    local build = use("display")

    local scale = { k = 1e3, m = 1e6, b = 1e9 }

    function build.toggle(scope, item, parent, order, hub)
        local main = item.Main
        local width, height = main and 48 or 34, main and 26 or 18
        if big() and not main then
            width, height = 44, 26
        end
        local room = UDim.new(0, width + 24)
        local frame, label = row(scope, item, parent, order, room, "TextButton")
        if main then
            Safe.Put(label, "TextSize", Fit.Size(21))
            Scope.Face(label, true)
            label.Size = UDim2.new(1, -room.Offset, 0, Fit.Row(62))
        end
        local lamp = Lamp.new(scope, {
            Corner = 2,
            Position = UDim2.fromOffset(0, main and 10 or 6),
            Size = main and UDim2.new(0, 5, 1, -20) or UDim2.new(0, 4, 1, -12),
        }, frame)
        local switch = scope:Make("Frame", {
            AnchorPoint = Vector2.new(1, 0.5),
            Corner = 6,
            Paint = { BackgroundColor3 = "line" },
            Position = UDim2.new(1, -14, 0.5, 0),
            Size = UDim2.fromOffset(width, height),
        }, frame)
        local back = scope.Painted[#scope.Painted]
        local knob = scope:Make("Frame", {
            AnchorPoint = Vector2.new(0, 0.5),
            Corner = 4,
            Paint = { BackgroundColor3 = "dim" },
            Position = UDim2.new(0, 3, 0.5, 0),
            Size = UDim2.fromOffset((width - 8) // 2, height - 6),
        }, switch)
        local face = scope.Painted[#scope.Painted]
        local chip = chips(scope, hub, item, frame, width + 24)
        scope:Connect(frame.MouseEnter, function()
            Safe.Put(frame, "BackgroundTransparency", main and 1 or 0)
        end)
        scope:Connect(frame.MouseLeave, function()
            Safe.Put(frame, "BackgroundTransparency", 1)
        end)
        scope:Connect(frame.Activated, function()
            if not item.Locked and not hub.Holding then
                item:Set(not item.Value)
            end
        end)
        local drawn
        watch(scope, item, function()
            basic(frame, label, item)
            label.Size = UDim2.new(1, -room.Offset - chip(), 0, label.Size.Y.Offset)
            lamp(item.Value and item.State or "off")
            scope:Repaint(back, "BackgroundColor3", item.Value and "lamp" or "line")
            scope:Repaint(face, "BackgroundColor3", item.Value and "ink" or "dim")
            if drawn ~= item.Value then
                local goal =
                    { Position = item.Value and UDim2.new(1, -3 - (width - 8) // 2, 0.5, 0) or UDim2.new(0, 3, 0.5, 0) }
                if drawn == nil then
                    knob.Position = goal.Position
                else
                    scope:Tween(knob, 0.15, goal)
                end
                drawn = item.Value
            end
        end)
    end

    function build.slider(scope, item, parent, order, hub)
        local options = item.Options
        local side = Fit.Wide(90)
        local frame, label = row(scope, item, parent, order, UDim.new(0, side))
        local bar = big() and 32 or 18
        local grip = scope:Make("TextButton", {
            BackgroundTransparency = 1,
            LayoutOrder = 2,
            Size = UDim2.new(1, 0, 0, bar + 6),
        }, frame)
        scope:Make("UIListLayout", {}, frame)
        local head = scope:Make(
            "Frame",
            { AutomaticSize = tall, BackgroundTransparency = 1, LayoutOrder = 1, Size = UDim2.fromScale(1, 0) },
            frame
        )
        label.Parent = head
        label.Size = UDim2.new(1, -side - 14, 0, Fit.Row(30))
        local box = scope:Make("TextBox", {
            AnchorPoint = Vector2.new(1, 0),
            BackgroundTransparency = 1,
            Bold = true,
            Paint = { TextColor3 = "text" },
            Position = UDim2.new(1, -14, 0, 3),
            Size = UDim2.fromOffset(side, Fit.Row(26)),
            TextXAlignment = right,
        }, head)
        local track = scope:Make("Frame", {
            AnchorPoint = Vector2.new(0, 0.5),
            Corner = 3,
            Paint = { BackgroundColor3 = "bg" },
            Position = UDim2.new(0, 14, 0.5, -3),
            Size = UDim2.new(1, -28, 0, 6),
        }, grip)
        local fill = scope:Make(
            "Frame",
            { Corner = 3, Paint = { BackgroundColor3 = "lamp" }, Size = UDim2.fromScale(0, 1) },
            track
        )
        local knob = scope:Make("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Corner = 3,
            Paint = { BackgroundColor3 = "text" },
            Size = UDim2.fromOffset(big() and 14 or 8, big() and 26 or 16),
        }, track)
        local function move(input)
            if item.Locked or not Surface.Shown(hub, grip) then
                return
            end
            local width = track.AbsoluteSize.X
            if width > 0 then
                local at = math.clamp((input.Position.X - track.AbsolutePosition.X) / width, 0, 1)
                item:Set(options.Min + (options.Max - options.Min) * at)
            end
        end
        local page = scope.Page
        Pointer.Drag(scope, grip, {
            Start = function(input)
                if item.Locked then
                    return false
                end
                if page then
                    Safe.Put(page, "ScrollingEnabled", false)
                end
                item.Held = true
                move(input)
                return true
            end,
            Move = move,
            Stop = function()
                item.Held = nil
                if item.Let then
                    item.Let(item.Value)
                end
                if page then
                    Safe.Put(page, "ScrollingEnabled", true)
                end
            end,
        })
        local before
        scope:Connect(box.Focused, function()
            box.Text = tostring(item.Value)
            before = box.Text
        end)
        scope:Connect(box.FocusLost, function()
            local text = box.Text:lower():gsub("[,%s]", "")
            local digits, rest = text:match("^(%-?[%d%.]+)(.*)$")
            local typed = tonumber(text) or tonumber(digits)
            local unit = tostring(options.Unit or ""):lower():gsub("%s", "")
            local plain = unit == rest or rest ~= "k" and unit:sub(1, 1) == rest
            typed = typed and typed * (not plain and scale[rest] or 1)
            if typed and box.Text ~= before and not item.Locked then
                item:Set(typed)
            end
            item:Refresh()
        end)
        watch(scope, item, function()
            basic(frame, label, item)
            local at = (item.Value - options.Min) / (options.Max - options.Min)
            fill.Size = UDim2.fromScale(at, 1)
            knob.Position = UDim2.fromScale(at, 0.5)
            Safe.Put(box, "TextEditable", not item.Locked)
            if not box:IsFocused() then
                box.Text = item:Word(Util.Commas(item.Value) .. tostring(options.Unit or ""), item.Value)
            end
        end)
    end

    local function field(scope, frame, width, props)
        props.AnchorPoint = Vector2.new(1, 0.5)
        props.Corner = 6
        props.Position = UDim2.new(1, -14, 0.5, 0)
        props.Size = UDim2.new(width.Scale, width.Offset, 0, Fit.Row(big() and 36 or 28))
        props.Paint = props.Paint or { BackgroundColor3 = "bg", TextColor3 = "text" }
        return props
    end

    local function options(scope, hub, item, anchor)
        local line = Fit.Row(big() and 42 or 32)
        local values = item.Values
        local people = item.Options.Players
        local searchable = #values > 8
        local extra = searchable and line + 6 or 0
        local step = line * Surface.Factor(hub)
        local width = math.max(anchor.AbsoluteSize.X / Surface.Factor(hub), Fit.Wide(165))
        Popup.Open(
            hub,
            anchor,
            width,
            math.min(math.max(#values, 1), 8) * line + 10 + extra,
            function(pop, frame, height)
                local shown = values
                local list = pop:Make("ScrollingFrame", {
                    Paint = { ScrollBarImageColor3 = "dim" },
                    Position = UDim2.fromOffset(5, 5 + extra),
                    Size = UDim2.new(1, -10, 1, -10 - extra),
                }, frame)
                local none = pop:Make("TextLabel", {
                    Paint = { TextColor3 = "dim" },
                    Position = UDim2.fromOffset(5, 5 + extra),
                    Size = UDim2.new(1, -10, 0, line),
                    Text = people and "Nobody else is here" or "Nothing to pick",
                    TextXAlignment = top,
                    Visible = false,
                }, frame)
                local rows = {}
                local function draw()
                    Safe.Put(list, "CanvasSize", UDim2.fromOffset(0, #shown * line))
                    none.Visible = #shown == 0
                    local first = math.clamp(
                        Safe.Read(list, "CanvasPosition", Vector2.zero).Y // step,
                        0,
                        math.max(0, #shown - 1)
                    )
                    for index, entry in rows do
                        local value = shown[first + index]
                        entry.Button.Visible = value ~= nil
                        entry.Value = value
                        if value then
                            local full = item.Options.Max and #item.Value >= item.Options.Max
                            local on = item.Options.Many and item:Has(value) or item.Value == value
                            entry.Button.Position = UDim2.fromOffset(0, (first + index - 1) * line)
                            entry.Button.Text = value
                            Scope.Face(entry.Button, on)
                            entry.Mark.Visible = on
                            Safe.Put(entry.Button, "TextTransparency", full and not on and 0.6 or 0)
                        end
                    end
                end
                for index = 1, math.ceil(height / line) + 1 do
                    local entry = {}
                    entry.Button = pop:Make("TextButton", {
                        BackgroundTransparency = 1,
                        Corner = 5,
                        Pad = { 0, 10, 0, 18 },
                        Paint = { BackgroundColor3 = "line", TextColor3 = "text" },
                        Size = UDim2.new(1, -4, 0, line),
                        TextTruncate = cut,
                        TextXAlignment = left,
                    }, list)
                    entry.Mark = pop:Make("Frame", {
                        AnchorPoint = Vector2.new(0, 0.5),
                        Corner = 2,
                        Paint = { BackgroundColor3 = "lamp" },
                        Position = UDim2.new(0, -12, 0.5, 0),
                        Size = UDim2.fromOffset(4, 14),
                    }, entry.Button)
                    pop:Connect(entry.Button.MouseEnter, function()
                        Safe.Put(entry.Button, "BackgroundTransparency", 0)
                    end)
                    pop:Connect(entry.Button.MouseLeave, function()
                        Safe.Put(entry.Button, "BackgroundTransparency", 1)
                    end)
                    pop:Connect(entry.Button.Activated, function()
                        local value = entry.Value
                        if not value or item.Locked then
                            return
                        end
                        if item.Options.Many then
                            local picked = table.clone(item.Value)
                            local at = table.find(picked, value)
                            if not at and item.Options.Max and #picked >= item.Options.Max then
                                return
                            end
                            if at then
                                table.remove(picked, at)
                            else
                                table.insert(picked, value)
                            end
                            if type(item.Wanted) == "table" then
                                table.move(item.Wanted, 1, #item.Wanted, #picked + 1, picked)
                            end
                            item:Set(picked)
                        else
                            if item.Value == value and item.Options.Optional then
                                item:Set("")
                            else
                                item:Set(value)
                            end
                            Popup.Close(hub)
                        end
                    end)
                    rows[index] = entry
                end
                Safe.Changed(pop, list, "CanvasPosition", draw)
                local word = ""
                local function filter()
                    values = item.Values
                    shown = values
                    if word ~= "" then
                        shown = {}
                        for _, value in values do
                            if value:lower():find(word, 1, true) then
                                table.insert(shown, value)
                            end
                        end
                    end
                end
                if searchable then
                    local find = pop:Make("TextBox", {
                        Corner = 5,
                        Pad = { 0, 10, 0, 10 },
                        Paint = { BackgroundColor3 = "bg", TextColor3 = "text", PlaceholderColor3 = "dim" },
                        PlaceholderText = "Search",
                        Position = UDim2.fromOffset(5, 5),
                        Size = UDim2.new(1, -10, 0, line),
                    }, frame)
                    pop:Connect(find:GetPropertyChangedSignal("Text"), function()
                        word = find.Text:lower()
                        filter()
                        Safe.Put(list, "CanvasPosition", Vector2.zero)
                        draw()
                    end)
                end
                watch(pop, item, function()
                    if item.Values ~= values then
                        filter()
                    end
                    draw()
                end)
            end
        )
    end

    function build.pick(scope, item, parent, order, hub)
        local frame, label = row(scope, item, parent, order, UDim.new(0.52, 14))
        local button = scope:Make(
            "TextButton",
            field(scope, frame, UDim.new(0.5, 0), {
                Pad = { 0, 24, 0, 10 },
                TextTruncate = cut,
                TextXAlignment = left,
            }),
            frame
        )
        scope:Make("ImageLabel", {
            AnchorPoint = Vector2.new(1, 0.5),
            Image = use("icons").Find("chevron-down") or "",
            Paint = { ImageColor3 = "dim" },
            Position = UDim2.new(1, 18, 0.5, 0),
            Size = UDim2.fromOffset(15, 15),
        }, button)
        scope:Connect(button.Activated, function()
            if item.Locked then
                return
            end
            if item.Options.Source then
                item:Reload()
                if scope.Dead then
                    return
                end
            end
            options(scope, hub, item, button)
        end)
        hub.Tip.Bind(scope, button, function()
            if item.Options.Many and #item.Value > 0 then
                return table.concat(item.Value, ", ")
            end
            local shown = type(item.Value) == "string" and item.Value ~= ""
            return shown and not button.TextFits and item.Value or item.Tip
        end)
        watch(scope, item, function()
            basic(frame, label, item)
            local value = item.Value
            if item.Options.Many then
                value = #value == 0 and (item.Options.Empty or "None")
                    or #value <= 2 and table.concat(value, ", ")
                    or #value .. " picked"
            end
            local display = item.Options.Display
            if display then
                local ok, text = Level.Call(display, item)
                value = ok and text ~= nil and tostring(text) or value
            end
            button.Text = value == "" and (item.Options.Empty or "None") or value
            Safe.Put(button, "TextTransparency", item.Locked and 0.5 or 0)
        end)
    end

    local function choice(outer, item, parent, order)
        local scope = Scope.new(outer)
        scope.Hub = outer.Hub
        local letters, room = 0, 16 / Fit.Wide(1000) * 1150
        for _, value in item.Values do
            letters += #value
        end
        local wide = letters > room or #item.Values > 3
        local frame, label = row(scope, item, parent, order, wide and UDim.new() or UDim.new(0.52, 14))
        local high = Fit.Row(big() and 38 or 30)
        if wide then
            scope:Make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center }, frame)
            scope:Make("UIPadding", { PaddingBottom = UDim.new(0, 6) }, frame)
        end
        local holder = scope:Make("Frame", {
            AnchorPoint = wide and Vector2.zero or Vector2.new(1, 0.5),
            Corner = 6,
            LayoutOrder = 2,
            Pad = { 2, 2, 2, 2 },
            Paint = { BackgroundColor3 = "bg" },
            Position = wide and UDim2.new() or UDim2.new(1, -14, 0.5, 0),
            Size = wide and UDim2.new(1, -28, 0, high) or UDim2.new(0.5, 0, 0, high),
        }, frame)
        scope:Make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal }, holder)
        local buttons = {}
        for index, value in item.Values do
            local button = scope:Make("TextButton", {
                Corner = 4,
                LayoutOrder = index,
                Paint = { BackgroundColor3 = "raise", TextColor3 = "text" },
                Size = UDim2.fromScale(1 / #item.Values, 1),
                Text = value,
                TextTruncate = cut,
                TextXAlignment = top,
            }, holder)
            buttons[value] = button
            scope:Connect(button.Activated, function()
                if not item.Locked then
                    item:Set(value)
                end
            end)
        end
        outer.Frame = frame
        return scope,
            function()
                basic(frame, label, item)
                for value, button in buttons do
                    local on = value == item.Value
                    Safe.Put(button, "BackgroundTransparency", on and 0 or 1)
                    Scope.Face(button, on)
                    Safe.Put(button, "TextTransparency", item.Locked and 0.5 or on and 0 or 0.3)
                end
            end
    end

    function build.choice(scope, item, parent, order)
        local part, show, values
        watch(scope, item, function()
            if item.Values ~= values then
                values = item.Values
                if part then
                    part:Sweep()
                end
                part, show = choice(scope, item, parent, order)
            end
            show()
        end)
    end

    local function box(scope, item, parent, order, width, read, write, align)
        local frame, label = row(scope, item, parent, order, UDim.new(width.Scale, width.Offset + 28))
        local input = scope:Make(
            "TextBox",
            field(scope, frame, width, {
                ClipsDescendants = true,
                Pad = { 0, 10, 0, 10 },
                Paint = { BackgroundColor3 = "bg", TextColor3 = "text", PlaceholderColor3 = "dim" },
                PlaceholderText = item.Options.Empty or "",
                TextTruncate = cut,
                TextXAlignment = align,
            }),
            frame
        )
        local before
        scope:Connect(input.Focused, function()
            Safe.Put(input, "TextTruncate", Enum.TextTruncate.None)
            input.Text = item.Kind == "number" and tostring(item.Value) or item.Value
            before = input.Text
        end)
        if item.Options.Live then
            scope:Connect(input:GetPropertyChangedSignal("Text"), function()
                if input:IsFocused() and not item.Locked then
                    write(input.Text)
                end
            end)
        end
        scope:Connect(input.FocusLost, function()
            Safe.Put(input, "TextTruncate", cut)
            if not item.Locked and input.Text ~= before then
                write(input.Text)
            end
            item:Refresh()
        end)
        watch(scope, item, function()
            basic(frame, label, item)
            Safe.Put(input, "TextEditable", not item.Locked)
            if not input:IsFocused() then
                input.Text = read()
            end
        end)
    end

    function build.number(scope, item, parent, order)
        box(scope, item, parent, order, UDim.new(0, Fit.Wide(103)), function()
            return Util.Commas(item.Value)
        end, function(text)
            local typed = text:lower():gsub("[,%s]", "")
            local digits, suffix = typed:match("^(%-?[%d%.]+)([kmb]?)$")
            local value = digits and tonumber(digits)
            if value then
                item:Set(value * (scale[suffix] or 1))
            end
        end, right)
    end

    function build.text(scope, item, parent, order)
        box(scope, item, parent, order, UDim.new(0.5, 0), function()
            return item.Options.Secret and ("•"):rep(math.min(#item.Value, 12)) or item.Value
        end, function(text)
            item:Set(text)
        end, left)
    end

    function build.key(scope, item, parent, order, hub)
        local frame, label = row(scope, item, parent, order, UDim.new(0, Fit.Wide(103)))
        keyButton(scope, hub, item, frame, 14)
        watch(scope, item, function()
            basic(frame, label, item)
        end)
    end

    function build.button(scope, item, parent, order, hub)
        local height = Fit.Row(big() and 44 or 34)
        local danger = item.Options.Style == "danger" or item.Options.Confirm or item.Options.Risk
        local frame = scope:Make("Frame", {
            AutomaticSize = tall,
            BackgroundTransparency = 1,
            LayoutOrder = order,
            Pad = { 3, item.Half == 1 and 3 or 14, 3, item.Half == 2 and 3 or item.Owner and 26 or 14 },
            Size = UDim2.new(item.Half and 0.5 or 1, 0, 0, height + 6),
        })
        local button = scope:Make("TextButton", {
            AutomaticSize = tall,
            Bold = true,
            ClipsDescendants = true,
            Corner = 6,
            Pad = { 0, 10, 0, 10 },
            Paint = { BackgroundColor3 = "raise", TextColor3 = danger and "bad" or "text" },
            Size = UDim2.new(1, 0, 0, height),
            TextWrapped = true,
            TextXAlignment = top,
        }, frame)
        local paint = scope.Painted[#scope.Painted]
        frame.Parent = parent
        local chip = chips(scope, hub, item, frame, 0)
        Rowmenu.Bind(scope, item, button)
        local function run()
            if not hub.Holding then
                item:Press()
            end
        end
        if item.Options.Confirm then
            local fill = scope:Make("Frame", {
                BackgroundTransparency = 0.7,
                Paint = { BackgroundColor3 = "bad" },
                Position = UDim2.fromOffset(-10, 0),
                Size = UDim2.fromScale(0, 1),
            }, button)
            local hold, from
            local function stop()
                if hold then
                    pcall(task.cancel, hold)
                    hold = nil
                end
                if not scope.Dead then
                    scope:Tween(fill, 0.1, { Size = UDim2.fromScale(0, 1) })
                end
            end
            Pointer.Drag(scope, button, {
                Start = function(input)
                    if item.Locked then
                        return false
                    end
                    from = Vector2.new(input.Position.X, input.Position.Y)
                    scope:Tween(fill, 0.8, { Size = UDim2.new(1, 20, 1, 0) })
                    hold = task.delay(0.8, function()
                        hold = nil
                        if Surface.Shown(hub, button) then
                            run()
                        end
                    end)
                    return true
                end,
                Move = function(input)
                    if hold and (Vector2.new(input.Position.X, input.Position.Y) - from).Magnitude > 12 then
                        stop()
                    end
                end,
                Stop = stop,
            })
        else
            scope:Connect(button.Activated, run)
        end
        scope:Connect(button.MouseEnter, function()
            scope:Repaint(paint, "BackgroundColor3", "line")
        end)
        scope:Connect(button.MouseLeave, function()
            scope:Repaint(paint, "BackgroundColor3", "raise")
        end)
        local function reason()
            return item.Locked == "true" and "Locked" or item.Locked
        end
        hub.Tip.Bind(scope, button, function()
            return reason() or item.Tip
        end)
        watch(scope, item, function()
            frame.Visible = item:Visible()
            button.Size = UDim2.new(1, -chip(), 0, height)
            button.Text = item.Locked and Screen.Touch and item.Text .. "\n" .. reason() or item.Text
            Safe.Put(button, "TextTransparency", item.Locked and 0.5 or 0)
        end)
    end

    local function hueBar()
        local points = {}
        for index = 0, 6 do
            table.insert(points, ColorSequenceKeypoint.new(index / 6, Color3.fromHSV(index / 6 % 1, 1, 1)))
        end
        return ColorSequence.new(points)
    end

    local function palette(hub, item, anchor)
        local withAlpha = item.Alpha ~= nil
        Popup.Open(hub, anchor, 230, 202 + Fit.Row(30) + (withAlpha and 24 or 0), function(pop, frame)
            local h, s, v = item.Value:ToHSV()
            local square = pop:Make("TextButton", {
                BackgroundColor3 = Color3.fromHSV(h, 1, 1),
                Corner = 6,
                Position = UDim2.fromOffset(10, 10),
                Size = UDim2.new(1, -20, 0, 140),
            }, frame)
            local function shade(color, rotation)
                local layer =
                    pop:Make("Frame", { BackgroundColor3 = color, Corner = 6, Size = UDim2.fromScale(1, 1) }, square)
                pop:Make("UIGradient", {
                    Rotation = rotation,
                    Transparency = NumberSequence.new(rotation == 0 and 0 or 1, rotation == 0 and 1 or 0),
                }, layer)
            end
            shade(Color3.new(1, 1, 1), 0)
            shade(Color3.new(), 90)
            local function dot(parent)
                local mark = pop:Make("Frame", {
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    BackgroundColor3 = Color3.new(1, 1, 1),
                    Corner = 7,
                    Size = UDim2.fromOffset(12, 12),
                    ZIndex = 5,
                }, parent)
                pop:Make("UIStroke", { Color = Color3.new(), Thickness = 1.5 }, mark)
                return mark
            end
            local spot = dot(square)
            local function bar(y, colors)
                local track = pop:Make("TextButton", {
                    BackgroundColor3 = Color3.new(1, 1, 1),
                    Corner = 6,
                    Position = UDim2.fromOffset(10, y),
                    Size = UDim2.new(1, -20, 0, 14),
                }, frame)
                local gradient = pop:Make("UIGradient", { Color = colors }, track)
                return track, dot(track), gradient
            end
            local hue, hueDot = bar(160, hueBar())
            local alpha, alphaDot, alphaColor
            if withAlpha then
                alpha, alphaDot, alphaColor = bar(184, ColorSequence.new(Color3.new(), Color3.new(1, 1, 1)))
            end
            local hex = pop:Make("TextBox", {
                Corner = 5,
                Paint = { BackgroundColor3 = "bg", TextColor3 = "text" },
                Position = UDim2.new(0, 10, 1, -10 - Fit.Row(30)),
                Size = UDim2.new(1, -20, 0, Fit.Row(30)),
                TextXAlignment = top,
            }, frame)
            local function draw()
                Safe.Put(square, "BackgroundColor3", Color3.fromHSV(h, 1, 1))
                spot.Position = UDim2.fromScale(s, 1 - v)
                hueDot.Position = UDim2.fromScale(h, 0.5)
                if alpha then
                    alphaDot.Position = UDim2.fromScale(item.Alpha, 0.5)
                    Safe.Put(alphaColor, "Color", ColorSequence.new(Theme.Colors.bg, item.Value))
                end
                if not hex:IsFocused() then
                    hex.Text = item:Saved()
                end
            end
            local function drag(object, move)
                local function at(input)
                    if item.Locked then
                        return
                    end
                    local size = object.AbsoluteSize
                    local point = Vector2.new(input.Position.X, input.Position.Y) - object.AbsolutePosition
                    move(
                        math.clamp(point.X / math.max(1, size.X), 0, 1),
                        math.clamp(point.Y / math.max(1, size.Y), 0, 1)
                    )
                    draw()
                end
                Pointer.Drag(pop, object, { Start = at, Move = at })
            end
            drag(square, function(x, y)
                s, v = x, 1 - y
                item:Set(Color3.fromHSV(h, s, v))
            end)
            drag(hue, function(x)
                h = math.min(x, 0.999)
                item:Set(Color3.fromHSV(h, s, v))
            end)
            if alpha then
                drag(alpha, function(x)
                    item:SetAlpha(x)
                end)
            end
            local before
            pop:Connect(hex.Focused, function()
                before = hex.Text
            end)
            pop:Connect(hex.FocusLost, function()
                if not item.Locked and hex.Text ~= before and item:Set(hex.Text) then
                    h, s, v = item.Value:ToHSV()
                end
                draw()
            end)
            watch(pop, item, function()
                if Color3.fromHSV(h, s, v):ToHex() ~= item.Value:ToHex() then
                    h, s, v = item.Value:ToHSV()
                end
                draw()
            end)
        end)
    end

    function build.color(scope, item, parent, order, hub)
        local frame, label = row(scope, item, parent, order, UDim.new(0, 70))
        local swatch = scope:Make("TextButton", {
            AnchorPoint = Vector2.new(1, 0.5),
            Corner = 5,
            Position = UDim2.new(1, -14, 0.5, 0),
            Size = UDim2.fromOffset(big() and 48 or 36, big() and 32 or 20),
        }, frame)
        scope:Make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Paint = { Color = "line" } }, swatch)
        scope:Connect(swatch.Activated, function()
            if not item.Locked then
                palette(hub, item, swatch)
            end
        end)
        watch(scope, item, function()
            basic(frame, label, item)
            Safe.Put(swatch, "BackgroundColor3", item.Value)
            Safe.Put(swatch, "BackgroundTransparency", item.Alpha and 1 - item.Alpha or 0)
        end)
    end

    Controls.Row = row
    Controls.Watch = watch
    Controls.Build = build
    Controls.Big = big
    Controls.Basic = basic
    Controls.Capture = capture

    function Controls.Draw(owner, item, parent, order, hub, page)
        local scope = Scope.new(owner)
        scope.Hub = hub
        scope.Page = page
        scope.Item = item
        local make = build[item.Kind]
        if make then
            make(scope, item, parent, order, hub)
        end
        return scope
    end

    return Controls
end

Modules.data = function()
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
            return nil,
                ("%s mixes a list with names or has gaps. Use a full list, or text for every name."):format(name)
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
        self =
            setmetatable({ Hub = hub, Defaults = plain, Values = {}, Path = hub.Config.Folder .. "/data.json" }, Data)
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
                ("Emberpine: Add only works with numbers, and %s is a %s"):format(
                    name,
                    type(if type(now) ~= "number" then now else amount)
                )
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
end

Modules.dialog = function()
    local Env = use("env")
    local Fit = use("fit")
    local Scope = use("scope")
    local Screen = use("screen")
    local Surface = use("surface")
    local Job = use("jobs")
    local Util = use("util")
    local Level = use("level")

    local Dialog = {}

    local tall = Enum.AutomaticSize.Y

    local function card(hub, title, text)
        local scope = Scope.new(hub.Scope)
        local back = scope:Make("TextButton", {
            BackgroundColor3 = Color3.new(),
            BackgroundTransparency = 0.45,
            Modal = true,
            Size = UDim2.fromScale(1, 1),
            ZIndex = 60,
        })
        local frame = scope:Make("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Active = true,
            AutomaticSize = tall,
            Corner = 10,
            Pad = { 16, 18, 18, 18 },
            Paint = { BackgroundColor3 = "surf" },
            Position = UDim2.fromScale(0.5, 0.5),
        }, back)
        Surface.Scale(hub, scope, frame)
        hub.Cards = (hub.Cards or 0) + 1
        scope:Add(function()
            hub.Cards -= 1
        end)
        scope:Make("UIListLayout", { Padding = UDim.new(0, 8) }, frame)
        scope:Make("TextLabel", {
            AutomaticSize = tall,
            Bold = true,
            LayoutOrder = 1,
            Paint = { TextColor3 = "text" },
            Size = UDim2.fromScale(1, 0),
            RichText = true,
            Text = Util.Escape(title),
            TextSize = 22,
            TextWrapped = true,
        }, frame)
        local list = scope:Make("ScrollingFrame", {
            AutomaticCanvasSize = tall,
            LayoutOrder = 2,
            Paint = { ScrollBarImageColor3 = "dim" },
            Size = UDim2.new(1, 0, 0, 20),
        }, frame)
        local body = scope:Make("TextLabel", {
            AutomaticSize = tall,
            Paint = { TextColor3 = "dim" },
            RichText = true,
            Size = UDim2.new(1, -8, 0, 0),
            TextWrapped = true,
        }, list)
        local function fit()
            local area, factor = Surface.Area(hub), Surface.Factor(hub)
            frame.Size = UDim2.fromOffset(math.min(Fit.Wide(330), area.X / factor - 24), 0)
            local rest = (frame.AbsoluteSize.Y - (list.Visible and list.AbsoluteSize.Y or 0)) / factor
            local room = math.max(40, area.Y / factor - 24 - rest)
            list.Size = UDim2.new(1, 0, 0, math.min(body.AbsoluteSize.Y / factor, room))
        end
        local function say(words)
            body.Text = Util.Escape(words or "")
            list.Visible = body.Text ~= ""
            fit()
        end
        say(text)
        back.Parent = hub.Gui
        fit()
        scope:Connect(body:GetPropertyChangedSignal("AbsoluteSize"), fit)
        scope:Connect(frame:GetPropertyChangedSignal("AbsoluteSize"), fit)
        Screen.Watch(scope, fit)
        hub:Listen("look", scope, fit)
        return scope, frame, say
    end

    local function buttons(scope, frame, list, pressed)
        local holder = scope:Make(
            "Frame",
            {
                BackgroundTransparency = 1,
                LayoutOrder = 9,
                Pad = { 6, 0, 0, 0 },
                Size = UDim2.new(1, 0, 0, 8 + Fit.Row(34)),
            },
            frame
        )
        scope:Make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8) }, holder)
        for index, name in list do
            local button = scope:Make("TextButton", {
                Bold = true,
                Corner = 6,
                LayoutOrder = index,
                Paint = {
                    BackgroundColor3 = index == 1 and "lamp" or "raise",
                    TextColor3 = index == 1 and "ink" or "text",
                },
                Size = UDim2.new(1 / #list, -8 * (#list - 1) / #list, 1, 0),
                Text = name,
                TextTruncate = Enum.TextTruncate.AtEnd,
                TextXAlignment = Enum.TextXAlignment.Center,
            }, holder)
            scope:Connect(button.Activated, function()
                pressed(name)
            end)
        end
    end

    local function entry(scope, frame, empty)
        return scope:Make("TextBox", {
            Corner = 6,
            LayoutOrder = 5,
            Pad = { 0, 10, 0, 10 },
            Paint = { BackgroundColor3 = "bg", TextColor3 = "text", PlaceholderColor3 = "dim" },
            PlaceholderText = empty or "",
            Size = UDim2.new(1, 0, 0, Fit.Row(36)),
            ClipsDescendants = true,
        }, frame)
    end

    local function hold(hub, scope, result)
        local thread = coroutine.running()
        local owner = Job.Of(thread)
        local job = owner and owner.Scope
        if owner and not owner.Live then
            scope:Sweep()
            return table.unpack(result, 1, 2)
        end
        local function drop()
            scope:Sweep()
        end
        scope:Add(function()
            if job then
                job.Held[drop] = nil
            end
            if coroutine.status(thread) == "suspended" then
                task.defer(thread, table.unpack(result, 1, 2))
            end
        end)
        if job then
            job:Add(drop)
            owner.Asking += 1
            scope:Add(function()
                owner.Asking -= 1
                owner.Seen = os.clock()
            end)
        end
        return coroutine.yield()
    end

    function Dialog.Ask(hub, options)
        if hub.Closed then
            return nil
        end
        if type(options) == "string" then
            options = { Title = options }
        end
        assert(type(options) == "table", 'Emberpine: Hub:Ask needs a question, like Hub:Ask("Sell everything?")')
        local scope, frame = card(hub, options.Title or hub.Title, options.Text)
        local input = options.Input and entry(scope, frame, type(options.Input) == "string" and options.Input or "")
        local result = {}
        buttons(scope, frame, options.Buttons or { options.Yes or "Yes", options.No or "No" }, function(name)
            result[1], result[2] = name, input and input.Text
            scope:Sweep()
        end)
        return hold(hub, scope, result)
    end

    function Dialog.Key(hub, options)
        assert(
            type(options) == "table" and type(options.Check) == "function",
            "Emberpine: Hub:Key needs a Check function that returns true for a good key"
        )
        if hub.Closed then
            return false
        end
        local path = hub.Config.Folder .. "/key.txt"
        local function good(key)
            local ok, result = Level.Call(options.Check, key)
            if not ok then
                hub:Log("Key: " .. tostring(result))
            end
            return ok and result == true
        end
        if Env.Files and options.Remember ~= false and Env.Has(path) then
            local ok, key = pcall(readfile, path)
            if ok and good(key) then
                return true
            end
            if hub.Closed then
                return false
            end
        end
        local scope, frame, say = card(hub, options.Title or "Enter your key", options.Text)
        local input = entry(scope, frame, "Paste your key here")
        local result, busy = { false }, false
        local list = { "Check Key" }
        if options.Link then
            table.insert(list, "Copy Link")
        end
        table.insert(list, "Close")
        buttons(scope, frame, list, function(name)
            if name == "Close" then
                scope:Sweep()
            elseif name == "Copy Link" then
                say(Env.Copy(options.Link) and "Link copied. Paste it in your browser." or tostring(options.Link))
            elseif not busy then
                busy = true
                local key = input.Text:gsub("^%s+", ""):gsub("%s+$", "")
                say("Checking")
                task.spawn(function()
                    local passed = good(key)
                    busy = false
                    if scope.Dead then
                        return
                    end
                    if passed then
                        if Env.Files and options.Remember ~= false then
                            pcall(writefile, path, key)
                        end
                        result[1] = true
                        scope:Sweep()
                    else
                        say("That key did not work. Check it and try again.")
                    end
                end)
            end
        end)
        return hold(hub, scope, result)
    end

    return Dialog
end

Modules.display = function()
    local Env = use("env")
    local Theme = use("theme")
    local Scope = use("scope")
    local Screen = use("screen")
    local Util = use("util")
    local Icons = use("icons")
    local Surface = use("surface")
    local Fit = use("fit")
    local Safe = use("safe")

    local build = {}

    local center, right = Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
    local tall = Enum.AutomaticSize.Y
    local cut = Enum.TextTruncate.AtEnd

    local function watch(...)
        return use("controls").Watch(...)
    end

    local function tip(scope, frame)
        if scope.Item.Kind ~= "code" then
            scope.Hub.Tip.Bind(scope, frame, function()
                return scope.Item.Tip
            end)
        end
    end

    local function block(scope, parent, order, props)
        props.AutomaticSize = props.AutomaticSize or tall
        props.BackgroundTransparency = 1
        props.LayoutOrder = order
        props.Size = props.Size or UDim2.fromScale(1, 0)
        local frame = scope:Make("Frame", props, parent)
        scope.Frame = frame
        tip(scope, frame)
        return frame
    end

    local function words(scope, parent, props)
        props.AutomaticSize = tall
        props.Size = props.Size or UDim2.fromScale(1, 0)
        props.RichText, props.TextWrapped = true, true
        props.Paint = props.Paint or { TextColor3 = "text" }
        return scope:Make("TextLabel", props, parent)
    end

    function build.label(scope, item, parent, order)
        local label = words(
            scope,
            parent,
            {
                LayoutOrder = order,
                Pad = { 3, 14, 5, item.Owner and 26 or 14 },
                Paint = { TextColor3 = "dim" },
                RichText = true,
            }
        )
        local paint = scope.Painted[#scope.Painted]
        scope.Frame = label
        tip(scope, label)
        local roles = { good = "good", bad = "bad", accent = "lamp", strong = "text" }
        watch(scope, item, function()
            label.Visible = item:Visible()
            label.Text = item.Text
            scope:Repaint(
                paint,
                "TextColor3",
                item.State == "problem" and "bad"
                    or item.State == "working" and "text"
                    or roles[item.Options.State]
                    or "dim"
            )
        end)
    end

    function build.paragraph(scope, item, parent, order)
        local frame = block(scope, parent, order, { Pad = { 4, 14, 8, 14 } })
        scope:Make("UIListLayout", { Padding = UDim.new(0, 2) }, frame)
        if item.Options.Title then
            words(scope, frame, { Bold = true, Text = Util.Escape(item.Options.Title) })
        end
        local body =
            words(scope, frame, { LayoutOrder = 2, Paint = { TextColor3 = item.Options.Markdown and "text" or "dim" } })
        watch(scope, item, function()
            frame.Visible = item:Visible()
            local text = Util.Body(item.Options.Body) or item.Text
            body.Text = item.Options.Markdown and Util.Markdown(text) or Util.Escape(text)
        end)
    end

    function build.code(scope, item, parent, order, hub)
        local frame = block(scope, parent, order, { Pad = { 4, 14, 6, 14 } })
        local button = scope:Make("TextButton", {
            AutomaticSize = tall,
            Corner = 6,
            Pad = { 8, 10, 8, 10 },
            Paint = { BackgroundColor3 = "bg", TextColor3 = "text" },
            Size = UDim2.fromScale(1, 0),
            RichText = true,
            TextSize = 16,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, frame)
        pcall(function()
            button.FontFace = Font.new("rbxasset://fonts/families/RobotoMono.json")
        end)
        scope:Connect(button.Activated, function()
            hub:Say(
                Env.Copy(Util.Body(item.Options.Body) or item.Text) and "Copied" or "This executor cannot copy",
                nil,
                "good",
                2
            )
        end)
        hub.Tip.Bind(scope, button, function()
            return item.Tip or "Click to copy."
        end)
        watch(scope, item, function()
            frame.Visible = item:Visible()
            button.Text = Util.Escape(Util.Body(item.Options.Body) or item.Text)
        end)
    end

    function build.divider(scope, item, parent, order)
        local frame = block(scope, parent, order, { AutomaticSize = Enum.AutomaticSize.None })
        local label = scope:Make("TextLabel", {
            Paint = { TextColor3 = "dim" },
            Position = UDim2.fromOffset(14, 0),
            Size = UDim2.new(1, -28, 1, 0),
            TextSize = 17,
            TextTruncate = cut,
        }, frame)
        local mark =
            scope:Make("Frame", { Paint = { BackgroundColor3 = "line" }, Size = UDim2.new(1, -28, 0, 1) }, frame)
        watch(scope, item, function()
            local named = item.Text ~= ""
            frame.Visible = item:Visible()
            frame.Size = UDim2.new(1, 0, 0, named and Fit.Row(24) or 11)
            label.Visible, label.Text = named, item.Text
            mark.Position = UDim2.new(0, 14, 1, named and -2 or -6)
        end)
    end

    function build.progress(scope, item, parent, order, hub)
        local frame = block(scope, parent, order, { Pad = { 5, 14, 9, 14 } })
        scope:Make("UIListLayout", { Padding = UDim.new(0, 5) }, frame)
        local head = scope:Make(
            "Frame",
            { AutomaticSize = tall, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 0) },
            frame
        )
        local label = words(scope, head, { Size = UDim2.new(1, -Fit.Wide(96) - 4, 0, 0) })
        local value = scope:Make("TextLabel", {
            AnchorPoint = Vector2.new(1, 0),
            Bold = true,
            Paint = { TextColor3 = "text" },
            Position = UDim2.fromScale(1, 0),
            Size = UDim2.fromOffset(Fit.Wide(96), Fit.Wide(29)),
            TextTruncate = cut,
            TextXAlignment = right,
            TextYAlignment = Enum.TextYAlignment.Top,
        }, head)
        local track = scope:Make(
            "Frame",
            { Corner = 4, LayoutOrder = 2, Paint = { BackgroundColor3 = "bg" }, Size = UDim2.new(1, 0, 0, 8) },
            frame
        )
        local fill = scope:Make(
            "Frame",
            { Corner = 4, Paint = { BackgroundColor3 = "lamp" }, Size = UDim2.fromScale(0, 1) },
            track
        )
        watch(scope, item, function()
            frame.Visible = item:Visible()
            local most = item.Options.Max or 100
            local amount = item.Amount or tonumber(item.Options.Value) or 0
            local at = most > 0 and math.clamp(amount / most, 0, 1) or 0
            label.Text = Util.Escape(item.Status and item.Text .. "\n" .. item.Status or item.Text)
            value.Text = item:Word(math.floor(at * 100 + 1e-6) .. "%", amount, most)
            fill.Visible = at > 0
            scope:Tween(fill, 0.2, { Size = UDim2.fromScale(at, 1) })
        end)
    end

    function build.graph(scope, item, parent, order, hub)
        local height = item.Options.Height or 84
        local frame = block(scope, parent, order, { Pad = { 5, 14, 8, 14 } })
        scope:Make("UIListLayout", { Padding = UDim.new(0, 4) }, frame)
        local head = scope:Make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, Fit.Row(28)) }, frame)
        local label = scope:Make(
            "TextLabel",
            { Paint = { TextColor3 = "text" }, Size = UDim2.new(1, -Fit.Wide(106) - 4, 1, 0), TextTruncate = cut },
            head
        )
        local value = scope:Make("TextLabel", {
            AnchorPoint = Vector2.new(1, 0),
            Bold = true,
            Paint = { TextColor3 = "lamp" },
            Position = UDim2.fromScale(1, 0),
            Size = UDim2.new(0, Fit.Wide(106), 1, 0),
            TextTruncate = cut,
            TextXAlignment = right,
        }, head)
        local plot = scope:Make(
            "Frame",
            {
                ClipsDescendants = true,
                Corner = 6,
                LayoutOrder = 2,
                Paint = { BackgroundColor3 = "bg" },
                Size = UDim2.new(1, 0, 0, height),
            },
            frame
        )
        local high = scope:Make(
            "TextLabel",
            {
                Paint = { TextColor3 = "dim" },
                Position = UDim2.fromOffset(7, 2),
                Size = UDim2.new(1, -14, 0, Fit.Row(20)),
                TextSize = 16,
            },
            plot
        )
        local low = scope:Make(
            "TextLabel",
            {
                Paint = { TextColor3 = "dim" },
                Position = UDim2.new(0, 7, 1, -2 - Fit.Row(20)),
                Size = UDim2.new(1, -14, 0, Fit.Row(20)),
                TextSize = 16,
            },
            plot
        )
        local lines = {}
        local function show(number)
            return item:Word(Util.Short(number) .. tostring(item.Options.Unit or ""), number)
        end
        local function draw()
            frame.Visible = item:Visible()
            label.Text = item.Text
            local points = item.Points or {}
            local width = plot.AbsoluteSize.X / Surface.Factor(hub)
            value.Text = #points > 0 and show(points[#points]) or "No data yet"
            local least, most = math.huge, -math.huge
            for _, point in points do
                least, most = math.min(least, point), math.max(most, point)
            end
            high.Visible, low.Visible = #points > 1, #points > 1
            if #points > 1 then
                high.Text, low.Text = show(most), show(least)
            end
            local span = most - least
            local function at(index)
                local x = 8 + (index - 1) / (math.max(item.Options.Points or 40, 2) - 1) * (width - 16)
                local y = span > 0 and (points[index] - least) / span or 0.5
                return Vector2.new(x, height - 14 - y * (height - 28))
            end
            for index = 1, math.max(#points - 1, #lines) do
                local line = lines[index]
                if index < #points and width > 20 then
                    if not line then
                        line = scope:Make(
                            "Frame",
                            { AnchorPoint = Vector2.new(0.5, 0.5), Paint = { BackgroundColor3 = "lamp" } },
                            plot
                        )
                        lines[index] = line
                    end
                    local a, b = at(index), at(index + 1)
                    local gap = b - a
                    line.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
                    line.Size = UDim2.fromOffset(gap.Magnitude + 1, 2)
                    Safe.Put(line, "Rotation", math.deg(math.atan2(gap.Y, gap.X)))
                    line.Visible = true
                elseif line then
                    line.Visible = false
                end
            end
        end
        scope:Connect(plot:GetPropertyChangedSignal("AbsoluteSize"), draw)
        watch(scope, item, draw)
    end

    function build.stats(scope, item, parent, order)
        local names = item.Options.Names
        local function cell()
            local columns = math.min(#names, item.Place.Side ~= "top" and 3 or Screen.Size.X < 620 and 2 or 4)
            return UDim2.new(1 / columns, 0, 0, Fit.Wide(48))
        end
        local frame = block(scope, parent, order, { Pad = { 2, 14, 6, 14 } })
        local grid = scope:Make("UIGridLayout", {
            CellPadding = UDim2.new(),
            CellSize = cell(),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }, frame)
        Screen.Watch(scope, function()
            Safe.Put(grid, "CellSize", cell())
        end)
        local cells = {}
        for index, name in names do
            local cell = scope:Make("Frame", { BackgroundTransparency = 1, LayoutOrder = index }, frame)
            scope:Make(
                "TextLabel",
                {
                    Paint = { TextColor3 = "dim" },
                    Size = UDim2.new(1, -6, 0, Fit.Wide(22)),
                    Text = name,
                    TextSize = 18,
                    TextTruncate = cut,
                },
                cell
            )
            cells[name] = scope:Make("TextLabel", {
                Bold = true,
                Paint = { TextColor3 = "text" },
                Position = UDim2.fromOffset(0, Fit.Wide(20)),
                Size = UDim2.new(1, -6, 0, Fit.Wide(27)),
                TextSize = 21,
                TextTruncate = cut,
            }, cell)
        end
        watch(scope, item, function()
            frame.Visible = item:Visible()
            for name, cell in cells do
                cell.Text = item.Cells and item.Cells[name] or "-"
            end
        end)
    end

    function build.table(scope, item, parent, order)
        local columns = item.Options.Columns
        local count = #columns
        local first = count == 1 and 1 or math.max(0.34, 1.4 / (count + 0.4))
        local rest = count > 1 and (1 - first) / (count - 1) or 0
        local frame = block(scope, parent, order, { Pad = { 2, 14, 8, 14 } })
        scope:Make("UIListLayout", {}, frame)
        local note = words(scope, frame, { LayoutOrder = 1, Paint = { TextColor3 = "lamp" }, Pad = { 0, 0, 4, 0 } })
        local function line(index, height)
            local holder = scope:Make(
                "Frame",
                { BackgroundTransparency = 1, LayoutOrder = index, Size = UDim2.new(1, 0, 0, height) },
                frame
            )
            local cells = {}
            for column = 1, count do
                cells[column] = scope:Make("TextLabel", {
                    Paint = { TextColor3 = "text" },
                    Position = UDim2.fromScale(column == 1 and 0 or first + rest * (column - 2), 0),
                    Size = UDim2.new(column == 1 and first or rest, column == 1 and -4 or 0, 1, 0),
                    TextTruncate = cut,
                    TextXAlignment = column == 1 and Enum.TextXAlignment.Left or right,
                }, holder)
            end
            return {
                Frame = holder,
                Cells = cells,
                Paints = table.move(scope.Painted, #scope.Painted - count + 1, #scope.Painted, 1, {}),
            }
        end
        local head = line(2, Fit.Row(26))
        for column, name in columns do
            head.Cells[column].Text = name
            Safe.Put(head.Cells[column], "TextSize", Fit.Size(18))
            scope:Repaint(head.Paints[column], "TextColor3", "dim")
        end
        scope:Make(
            "Frame",
            { LayoutOrder = 3, Paint = { BackgroundColor3 = "line" }, Size = UDim2.new(1, 0, 0, 1) },
            frame
        )
        local lines = {}
        watch(scope, item, function()
            frame.Visible = item:Visible()
            note.Visible = item.Note ~= nil
            note.Text = Util.Escape(item.Note or "")
            local rows = item.Lines or {}
            if #rows == 0 then
                rows = { { item.Options.Empty or "Nothing yet" } }
            end
            for index = 1, math.max(#rows, #lines) do
                local row = rows[index]
                if row ~= nil and type(row) ~= "table" then
                    row = { row }
                end
                local drawn = lines[index]
                if row and not drawn then
                    drawn = line(3 + index, Fit.Row(27))
                    lines[index] = drawn
                end
                if drawn then
                    drawn.Frame.Visible = row ~= nil
                end
                if row then
                    local best = item.Best ~= nil and row[1] == item.Best
                    local bare = not item.Lines or #item.Lines == 0
                    local short = count > 1 and not bare
                    for column = 2, count do
                        short = short and row[column] == nil
                    end
                    drawn.Cells[1].Size = UDim2.new(bare and 1 or first, bare and 0 or -4, 1, 0)
                    for column, cell in drawn.Cells do
                        local text = row[column]
                        if short and column == count then
                            text = item.Options.Empty or "No data"
                        end
                        cell.Text = text == nil and "" or tostring(text)
                        Scope.Face(cell, best)
                        scope:Repaint(
                            drawn.Paints[column],
                            "TextColor3",
                            best and "lamp" or (bare or short and column > 1) and "dim" or "text"
                        )
                        if column == count and count > 2 then
                            cell.Size = short and UDim2.fromScale(1 - first, 1) or UDim2.fromScale(rest, 1)
                            cell.Position = short and UDim2.fromScale(first, 0) or UDim2.fromScale(1 - rest, 0)
                        end
                    end
                end
            end
        end)
    end

    function build.list(scope, item, parent, order)
        local most = item.Options.Rows or 8
        local frame = block(scope, parent, order, { Pad = { 2, 14, 8, 14 } })
        scope:Make("UIListLayout", {}, frame)
        local empty = words(
            scope,
            frame,
            { Paint = { TextColor3 = "dim" }, Text = Util.Escape(item.Options.Empty or "Nothing yet") }
        )
        local rows = {}
        watch(scope, item, function()
            frame.Visible = item:Visible()
            local lines = item.Lines or {}
            empty.Visible = #lines == 0
            for index = 1, math.min(most, math.max(#lines, #rows)) do
                local entry, drawn = lines[index], rows[index]
                if entry and not drawn then
                    drawn = {
                        Frame = scope:Make(
                            "Frame",
                            {
                                AutomaticSize = tall,
                                BackgroundTransparency = 1,
                                LayoutOrder = index,
                                Size = UDim2.new(1, 0, 0, Fit.Row(28)),
                            },
                            frame
                        ),
                    }
                    drawn.Text = words(scope, drawn.Frame, { Size = UDim2.new(1, -Fit.Wide(74), 0, Fit.Row(28)) })
                    drawn.Side = scope:Make("TextLabel", {
                        AnchorPoint = Vector2.new(1, 0),
                        Paint = { TextColor3 = "dim" },
                        Position = UDim2.fromScale(1, 0),
                        Size = UDim2.fromOffset(Fit.Wide(74), Fit.Row(28)),
                        TextSize = 18,
                        TextTruncate = cut,
                        TextXAlignment = right,
                    }, drawn.Frame)
                    rows[index] = drawn
                end
                if drawn then
                    drawn.Frame.Visible = entry ~= nil
                    if entry then
                        drawn.Text.Text, drawn.Side.Text = Util.Escape(entry[1]), tostring(entry[2] or "")
                    end
                end
            end
        end)
    end

    function build.image(scope, item, parent, order)
        local frame = block(scope, parent, order, { Pad = { 4, 14, 8, 14 } })
        scope:Make("UIListLayout", { Padding = UDim.new(0, 4) }, frame)
        local picture = scope:Make(
            "ImageLabel",
            { Corner = 6, ScaleType = Enum.ScaleType.Fit, Size = UDim2.new(1, 0, 0, item.Options.Height or 120) },
            frame
        )
        if item.Options.Caption then
            words(
                scope,
                frame,
                {
                    LayoutOrder = 2,
                    Paint = { TextColor3 = "dim" },
                    Text = Util.Escape(item.Options.Caption),
                    TextXAlignment = center,
                }
            )
        end
        local warned
        watch(scope, item, function()
            frame.Visible = item:Visible()
            local name = item.Options.Image
            local image = Icons.Find(name)
            Safe.Put(picture, "Image", image or "")
            if not image and name ~= nil and name ~= "" and name ~= warned then
                warned = name
                local near = Icons.Near(tostring(name))
                item.Hub:Warn(
                    ('there is no icon called "%s".%s'):format(
                        tostring(name),
                        near and (' Did you mean "%s"?'):format(near) or ""
                    )
                )
            end
        end)
    end

    function build.viewport(scope, item, parent, order, hub)
        local frame = block(scope, parent, order, { Pad = { 4, 14, 8, 14 } })
        local view = scope:Make("ViewportFrame", {
            BorderSizePixel = 0,
            Corner = 6,
            Paint = { BackgroundColor3 = "bg" },
            Size = UDim2.new(1, 0, 0, item.Options.Height or 150),
        }, frame)
        local camera = scope:Make("Camera", { FieldOfView = 40 }, view)
        Safe.Put(view, "CurrentCamera", camera)
        local shown, copy, middle, away
        local angle = 0.6
        local function aim()
            if copy then
                camera.CFrame = CFrame.new(middle)
                    * CFrame.Angles(0, angle, 0)
                    * CFrame.Angles(-0.25, 0, 0)
                    * CFrame.new(0, 0, away)
            end
        end
        watch(scope, item, function()
            frame.Visible = item:Visible()
            local object = item.Options.Object
            if object == shown then
                return
            end
            shown = object
            if copy then
                copy:Destroy()
                copy = nil
            end
            if typeof(object) ~= "Instance" then
                return
            end
            local before = object.Archivable
            object.Archivable = true
            copy = object:Clone()
            object.Archivable = before
            if not copy then
                return
            end
            local size
            if copy:IsA("Model") then
                local box
                box, size = copy:GetBoundingBox()
                middle = box.Position
            elseif copy:IsA("BasePart") then
                middle, size = copy.Position, copy.Size
            else
                copy:Destroy()
                copy = nil
                hub:Warn("a viewport can only show a Model or a Part")
                return
            end
            away = size.Magnitude / 2 / math.tan(math.rad(20)) * 1.1
            copy.Parent = view
            aim()
        end)
        if item.Options.Spin and Env.Run then
            scope:Connect(Env.Run.Heartbeat, function(step)
                if copy and Surface.Shown(hub, frame) then
                    angle += step * 0.6
                    aim()
                end
            end)
        end
    end

    function build.custom(scope, item, parent, order)
        local object = item.Options.Object
        local frame = block(scope, parent, order, { Pad = { 2, 14, 6, 14 } })
        local holder = scope:Make("Frame", {
            AutomaticSize = item.Options.Height and Enum.AutomaticSize.None or tall,
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, item.Options.Height or 0),
        }, frame)
        if typeof(object) == "Instance" then
            object.Parent = holder
        end
        scope:Add(function()
            if typeof(object) == "Instance" and not item.Hub.Closed then
                object.Parent = nil
            end
        end)
        watch(scope, item, function()
            frame.Visible = item:Visible()
            item.Holder = holder
            if item.Options.Height then
                holder.Size = UDim2.new(1, 0, 0, item.Options.Height)
            end
            if item.Options.Object ~= object then
                if typeof(object) == "Instance" then
                    object.Parent = nil
                end
                object = item.Options.Object
                if typeof(object) == "Instance" then
                    object.Parent = holder
                end
            end
        end)
    end

    function build.players(scope, item, parent, order, hub)
        local options = item.Options
        local short, high, wide = Fit.Row(40), Fit.Row(28), Fit.Wide(66)
        local line = short
        local frame = block(scope, parent, order, { Pad = { 2, 14, 8, 14 } })
        local list = scope:Make("ScrollingFrame", {
            AutomaticCanvasSize = tall,
            Paint = { ScrollBarImageColor3 = "dim" },
            Size = UDim2.new(1, 0, 0, line),
        }, frame)
        scope:Make("UIListLayout", { SortOrder = Enum.SortOrder.Name }, list)
        local none = scope:Make(
            "TextLabel",
            { Paint = { TextColor3 = "dim" }, Size = UDim2.new(1, 0, 0, high), Text = "Nobody else is here" },
            frame
        )
        local buttons = options.Buttons or options.Pressed and { { "Pick", options.Pressed } } or {}
        local rows = {}
        local function measure()
            local count, many = 0, #buttons
            local stacked = many * wide > list.AbsoluteSize.X / Surface.Factor(hub) * 0.6
            line = stacked and short + high + 6 or short
            for _, row in rows do
                count += 1
                row.Holder.Size = UDim2.new(1, -6, 0, line)
                row.Label.Size = UDim2.new(1, stacked and -40 or -40 - many * wide, 0, short)
                for index, button in row.Buttons do
                    if stacked then
                        button.Position = UDim2.new((index - 1) / many, 36 - 36 * (index - 1) / many, 0, short)
                        button.Size = UDim2.new(1 / many, -36 / many - 4, 0, high)
                    else
                        button.Position = UDim2.new(1, (index - many - 1) * wide + 4, 0, (short - high) // 2)
                        button.Size = UDim2.fromOffset(wide - 4, high)
                    end
                end
            end
            none.Visible = count == 0
            list.Size = UDim2.new(1, 0, 0, math.min(count, 6) * line)
        end
        local function fade(row)
            Safe.Put(row.Label, "TextTransparency", item.Locked and 0.5 or 0)
            for _, button in row.Buttons do
                Safe.Put(button, "TextTransparency", item.Locked and 0.5 or 0)
            end
        end
        local function drop(player)
            if rows[player] then
                rows[player]:Sweep()
                rows[player] = nil
                measure()
            end
        end
        local function put(player)
            if rows[player] or player == Env.Player and not options.Me then
                return
            end
            local row = Scope.new(scope)
            rows[player] = row
            local holder = row:Make(
                "Frame",
                { BackgroundTransparency = 1, Name = player.DisplayName:lower(), Size = UDim2.new(1, -6, 0, line) }
            )
            row:Make("ImageLabel", {
                AnchorPoint = Vector2.new(0, 0.5),
                BackgroundTransparency = 0,
                Corner = 14,
                Image = ("rbxthumb://type=AvatarHeadShot&id=%d&w=48&h=48"):format(player.UserId),
                Paint = { BackgroundColor3 = "bg" },
                Position = UDim2.fromOffset(0, short // 2),
                Size = UDim2.fromOffset(28, 28),
            }, holder)
            local name = row:Make("TextLabel", {
                Paint = { TextColor3 = "text" },
                Position = UDim2.fromOffset(36, 0),
                RichText = true,
                TextTruncate = cut,
            }, holder)
            row.Holder, row.Label, row.Buttons = holder, name, {}
            row.Update = function()
                local text = Util.Escape(player.DisplayName)
                if options.Distance ~= false then
                    local mine, theirs = Env.Player.Character, player.Character
                    if mine and theirs and mine.PrimaryPart and theirs.PrimaryPart then
                        local far = math.floor((mine:GetPivot().Position - theirs:GetPivot().Position).Magnitude)
                        text ..= ('  <font size="%d" color="%s">%s studs</font>'):format(
                            Fit.Size(17),
                            Theme.Hex("dim"),
                            Util.Commas(far)
                        )
                    end
                end
                name.Text = text
            end
            row.Update()
            for index, entry in buttons do
                local button = row:Make("TextButton", {
                    Corner = 5,
                    Paint = { BackgroundColor3 = "raise", TextColor3 = "text" },
                    Text = entry[1],
                    TextSize = 18,
                    TextTruncate = cut,
                    TextXAlignment = center,
                }, holder)
                row.Buttons[index] = button
                hub.Tip.Bind(row, button, function()
                    return item.Locked == "true" and "Locked" or item.Locked or item.Tip
                end)
                row:Connect(button.Activated, function()
                    if item.Locked then
                        return
                    end
                    hub:Call(item.Text ~= "" and item.Text or tostring(entry[1]), entry[2], player)
                end)
            end
            fade(row)
            holder.Parent = list
            measure()
        end
        for _, player in Env.Players:GetPlayers() do
            put(player)
        end
        scope:Connect(Env.Players.PlayerAdded, put)
        scope:Connect(Env.Players.PlayerRemoving, drop)
        scope:Connect(list:GetPropertyChangedSignal("AbsoluteSize"), measure)
        measure()
        if options.Distance ~= false then
            scope:Add(task.spawn(function()
                while not scope.Dead do
                    task.wait(1)
                    if Surface.Shown(hub, frame) then
                        for _, row in rows do
                            row.Update()
                        end
                    end
                end
            end))
        end
        watch(scope, item, function()
            frame.Visible = item:Visible()
            for _, row in rows do
                fade(row)
            end
        end)
    end

    return build
end

Modules.dock = function()
    local Env = use("env")
    local Scope = use("scope")
    local Screen = use("screen")
    local Surface = use("surface")
    local Pointer = use("pointer")
    local Lamp = use("lamp")
    local Util = use("util")
    local Theme = use("theme")
    local Safe = use("safe")
    local Menus = use("menus")
    local Fit = use("fit")

    local Dock = {}
    Dock.__index = Dock

    local tall = Enum.AutomaticSize.Y

    function Dock.new(hub)
        local self = setmetatable({ Hub = hub, Rows = {} }, Dock)
        for _, name in { "open", "marks", "look", "ready", "content" } do
            hub:Listen(name, hub.Scope, function()
                self:Update()
            end)
        end
        local function again()
            if self.Frame then
                self.Scope:Sweep()
                self.Frame, self.Rows, self.Dragging = nil, {}, false
            end
            self:Update()
        end
        Screen.Watch(hub.Scope, again)
        hub:Listen("text", hub.Scope, again)
        return self
    end

    function Dock:Draw()
        local hub = self.Hub
        local scope = Scope.new(hub.Scope)
        self.Scope = scope
        local touch = Screen.Touch
        local frame = scope:Make("Frame", {
            Active = true,
            AutomaticSize = tall,
            Corner = 8,
            Name = "List",
            Paint = { BackgroundColor3 = "bg" },
            Size = UDim2.fromOffset(Fit.Wide(touch and 160 or 200), 0),
            ZIndex = 8,
        })
        self.Frame = frame
        scope:Make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Paint = { Color = "line" } }, frame)
        Surface.Scale(hub, scope, frame)
        scope:Make("UIListLayout", {}, frame)
        local head = scope:Make("TextButton", {
            BackgroundTransparency = 1,
            Bold = true,
            LayoutOrder = -5000,
            Pad = { 0, 12, 0, 16 },
            Paint = { TextColor3 = "text" },
            Size = UDim2.new(1, 0, 0, Fit.Row(touch and 42 or 34)),
            Text = hub.Title,
            TextTruncate = Enum.TextTruncate.AtEnd,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, frame)
        scope:Make("Frame", {
            AnchorPoint = Vector2.new(0, 0.5),
            Corner = 2,
            Paint = { BackgroundColor3 = "lamp" },
            Position = UDim2.new(0, -16, 0.5, 0),
            Size = UDim2.fromOffset(4, 18),
        }, head)
        hub:Listen("title", scope, function()
            head.Text = hub.Title
        end)
        hub.Tip.Bind(scope, head, function()
            return "Click to open the menu. Drag to move this."
        end)
        self:Grab(scope, head, function()
            hub:Toggle(true)
        end)
        scope:Connect(frame:GetPropertyChangedSignal("AbsoluteSize"), function()
            self:Place()
        end)
        frame.Parent = hub.Gui
    end

    function Dock:Grab(scope, object, tap)
        local hub, frame = self.Hub, self.Frame
        local from, start, moved
        Pointer.Drag(scope, object, {
            Start = function(input)
                from, start, moved = input.Position, frame.Position, false
                self.Dragging = true
            end,
            Move = function(input)
                local gap = input.Position - from
                if moved or gap.Magnitude > 6 then
                    moved = true
                    local size = frame.AbsoluteSize
                    local x, y = Surface.Clamp(hub, start.X.Offset + gap.X, start.Y.Offset + gap.Y, size.X, size.Y)
                    frame.Position = UDim2.fromOffset(x, y)
                end
            end,
            Stop = function(lost)
                self.Dragging = false
                if hub.Closed or scope.Dead then
                    return
                end
                if moved then
                    hub:SetLook("Dock", { X = frame.Position.X.Offset, Y = frame.Position.Y.Offset })
                elseif not lost then
                    tap()
                end
            end,
        })
    end

    function Dock:Place()
        local hub, frame = self.Hub, self.Frame
        if not frame or self.Dragging then
            return
        end
        local area, size = Surface.Area(hub), frame.AbsoluteSize
        local scale = Fit.Scales[frame]
        local now = Safe.Read(scale, "Scale", 1)
        local fits = math.min(Surface.Factor(hub), (area.Y - 12) * now / math.max(size.Y, 1))
        if math.abs(fits - now) > 0.005 then
            Safe.Put(scale, "Scale", fits)
            size = size * (fits / now)
        end
        local place = hub.Look.Dock or {}
        local x, y =
            Surface.Clamp(hub, tonumber(place.X) or area.X, tonumber(place.Y) or (area.Y - size.Y) / 2, size.X, size.Y)
        if x < 420 and y < 260 and not hub.Look.Dock then
            y = math.min(270, area.Y - size.Y - 6)
        end
        if not hub.Look.Dock then
            x, y = Menus.Stack(hub, x, y, size.X, size.Y)
        end
        frame.Position = UDim2.fromOffset(math.round(x), math.round(y))
        self:Tell()
    end

    function Dock:Tell()
        local frame = self.Frame
        local at, size = frame.Position, frame.AbsoluteSize
        local now = frame.Visible and ("%d %d %d %d"):format(at.X.Offset, at.Y.Offset, size.X, size.Y) or ""
        if self.Told ~= now then
            self.Told = now
            Menus.Shifted(self.Hub)
        end
    end

    function Dock:Row(item, pinned)
        local hub = self.Hub
        local scope = Scope.new(self.Scope)
        local row = { Scope = scope, Pinned = pinned }
        row.Label = scope:Make(pinned and "TextButton" or "TextLabel", {
            AutomaticSize = tall,
            BackgroundTransparency = 1,
            Pad = { 4, pinned and 50 or 10, 6, 16 },
            Paint = { TextColor3 = "text" },
            RichText = true,
            Size = UDim2.new(1, 0, 0, Fit.Row(pinned and Screen.Touch and 46 or 32)),
            TextSize = 18,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, self.Frame)
        row.Paint = scope.Painted[#scope.Painted]
        row.Lamp = Lamp.new(
            scope,
            { Corner = 2, Position = UDim2.fromOffset(-16, 3), Size = UDim2.new(0, 4, 1, -4) },
            row.Label
        )
        if pinned then
            local switch = scope:Make("Frame", {
                AnchorPoint = Vector2.new(1, 0.5),
                Corner = 5,
                Name = "Switch",
                Paint = { BackgroundColor3 = "line" },
                Position = UDim2.new(1, 40, 0.5, 1),
                Size = UDim2.fromOffset(28, 16),
            }, row.Label)
            local back = scope.Painted[#scope.Painted]
            local knob = scope:Make("Frame", {
                AnchorPoint = Vector2.new(0, 0.5),
                Corner = 3,
                Paint = { BackgroundColor3 = "dim" },
                Size = UDim2.fromOffset(10, 10),
            }, switch)
            local face = scope.Painted[#scope.Painted]
            function row.Show(on)
                scope:Repaint(back, "BackgroundColor3", on and "lamp" or "line")
                scope:Repaint(face, "BackgroundColor3", on and "ink" or "dim")
                knob.Position = UDim2.new(0, on and 15 or 3, 0.5, 0)
            end
            self:Grab(scope, row.Label, function()
                if not item.Locked then
                    item:Set(not item.Value)
                end
            end)
            hub.Tip.Bind(scope, row.Label, function()
                return item.Tip
            end)
        end
        return row
    end

    function Dock:Update()
        local hub = self.Hub
        if hub.Closed or not Screen.Ready then
            return
        end
        local list, pinned = {}, {}
        for _, item in hub.Look.List and hub:Pins() or {} do
            table.insert(list, item)
            pinned[item] = true
        end
        local active = {}
        for _, item in hub.Look.List and hub:Active() or {} do
            if not pinned[item] then
                table.insert(active, item)
            end
        end
        local show = not hub.Open
            and hub.Started
            and (#list + #active > 0 or Safe.Read(Env.Input, "TouchEnabled", false))
        if not show then
            if self.Frame then
                self.Frame.Visible = false
                self:Tell()
            end
            return
        end
        if not self.Frame then
            self:Draw()
        end
        local seen, most = {}, Screen.Phone and 5 or 9
        table.sort(active, function(a, b)
            if (a.State == "problem") ~= (b.State == "problem") then
                return a.State == "problem"
            end
            return (a.Since or 0) < (b.Since or 0)
        end)
        most = #list > 0 and math.max(most, #list + (Screen.Phone and 1 or 2)) or most
        table.move(active, 1, math.min(#active, most - #list), #list + 1, list)
        for index, item in list do
            seen[item] = true
            local row = self.Rows[item]
            if row and row.Pinned ~= pinned[item] then
                row.Scope:Sweep()
                row = nil
            end
            if not row then
                row = self:Row(item, pinned[item])
                self.Rows[item] = row
            end
            row.Scope:Repaint(row.Paint, "TextColor3", (item.Value or not pinned[item]) and "text" or "dim")
            Safe.Put(row.Label, "TextTransparency", item.Locked and pinned[item] and 0.5 or 0)
            Safe.Put(row.Label, "LayoutOrder", item.State == "problem" and not pinned[item] and index - 1000 or index)
            local note = (not Screen.Phone or item.State == "problem") and item.Status or nil
            row.Label.Text = Util.Escape(item.Text)
                .. (
                    note
                        and ('\n<font size="%d" color="%s">%s</font>'):format(
                            Fit.Size(17),
                            Theme.Hex(item.State == "problem" and "bad" or "dim"),
                            Util.Escape(note)
                        )
                    or ""
                )
            row.Lamp(item.Value and item.State or "off")
            if row.Show then
                row.Show(item.Value)
            end
        end
        for item, row in table.clone(self.Rows) do
            if not seen[item] then
                row.Scope:Sweep()
                self.Rows[item] = nil
            end
        end
        self.Frame.Visible = true
        self:Place()
    end

    return Dock
end

Modules.env = function()
    local names = {
        Players = "Players",
        Input = "UserInputService",
        Text = "TextService",
        Tween = "TweenService",
        Http = "HttpService",
        Gui = "GuiService",
        Run = "RunService",
        Teleport = "TeleportService",
    }

    local function service(name)
        local ok, found = pcall(function()
            return game:GetService(name)
        end)
        if not ok or not found then
            return nil
        end
        local copied, copy = pcall(function()
            return cloneref(found)
        end)
        return copied and typeof(copy) == typeof(found) and copy or found
    end

    local Env = setmetatable({}, {
        __index = function(self, key)
            local value
            if names[key] then
                value = service(names[key]) or false
            elseif key == "Player" then
                value = self.Players and self.Players.LocalPlayer or nil
            elseif key == "Files" then
                value = type(writefile) == "function"
                    and type(readfile) == "function"
                    and type(isfile) == "function"
                    and type(makefolder) == "function"
                    and self.Http ~= false
            elseif key == "Shared" then
                local ok, shared = pcall(function()
                    return getgenv()
                end)
                value = ok and type(shared) == "table" and shared
                    or type(_G) == "table" and not table.isfrozen(_G) and _G
                    or {}
            end
            if value ~= nil then
                rawset(self, key, value)
            end
            return value
        end,
    })

    Env.Service = service

    function Env.Root()
        local ok, holder = pcall(function()
            return gethui()
        end)
        if ok and holder then
            return holder
        end
        return service("CoreGui")
    end

    function Env.Place(gui)
        local ok = pcall(function()
            gui.Parent = assert(Env.Root(), "no place for the menu")
        end)
        if not ok then
            gui.Parent = Env.Player:WaitForChild("PlayerGui")
        end
    end

    function Env.Name()
        local made = {}
        for index = 1, math.random(9, 16) do
            made[index] = ("%x"):format(math.random(0, 15))
        end
        return table.concat(made)
    end

    function Env.Copy(text)
        local put = setclipboard or toclipboard
        if not put then
            return false
        end
        return (pcall(put, text))
    end

    function Env.Queue()
        return queue_on_teleport or queueonteleport or syn and syn.queue_on_teleport
    end

    local chat
    function Env.Chatting()
        local ok, focused = pcall(function()
            chat = chat or service("TextChatService"):FindFirstChildOfClass("ChatInputBarConfiguration")
            return chat.IsFocused
        end)
        if not ok or focused ~= true then
            return false
        end
        local seen, typing = pcall(function()
            local found
            for _, box in service("CoreGui"):FindFirstChild("ExperienceChat"):GetDescendants() do
                if box:IsA("TextBox") then
                    found = true
                    if box:IsFocused() then
                        return true
                    end
                end
            end
            return not found
        end)
        return not seen or typing
    end

    function Env.Folder(path)
        local ok, found = pcall(function()
            return isfolder(path)
        end)
        if ok and found == true then
            return true
        end
        return (pcall(makefolder, path)) or not ok
    end

    function Env.Has(path)
        local ok, found = pcall(isfile, path)
        if not ok then
            return (pcall(readfile, path))
        end
        return found == true
    end

    function Env.Encode(value)
        return Env.Http:JSONEncode(value)
    end

    function Env.Decode(text)
        local ok, value = pcall(Env.Http.JSONDecode, Env.Http, text)
        if ok and type(value) == "table" then
            return value
        end
        return nil
    end

    return Env
end

Modules.fit = function()
    local Env = use("env")
    local Safe = use("safe")
    local Theme = use("theme")
    local Util = use("util")

    local Fit = { Scales = setmetatable({}, { __mode = "k" }), Text = 100 }

    local normal = 1.15
    local ratio = normal

    Fit.Sizes = { S = 88, M = 100, L = 115, XL = 150 }

    function Fit.Percent(value, low, high)
        value = Fit.Sizes[value] or tonumber(value)
        return value and value == value and math.clamp(math.round(value), low, high) or nil
    end

    function Fit.Use(percent)
        Fit.Text, ratio = percent, percent / 100 * normal
    end

    function Fit.Ratio()
        return ratio
    end

    function Fit.Size(size)
        return math.max(1, math.round(size * ratio))
    end

    function Fit.Row(height)
        return math.round(height + 29 * (ratio - 1))
    end

    function Fit.Wide(width)
        return math.round(width * ratio)
    end

    Util.Size = Fit.Size

    local capped = setmetatable({}, { __mode = "k" })
    local waiting = {}
    local busy = false
    local text = { TextLabel = true, TextButton = true, TextBox = true }

    function Fit.Big()
        local ok, big = pcall(function()
            return Env.Gui.PreferredTextSize.Name ~= "Medium"
        end)
        return ok and big
    end

    function Fit.Still()
        local ok, still = pcall(function()
            return Env.Gui.ReducedMotionEnabled
        end)
        return ok and still == true
    end

    local function cap(object, big)
        local limit = capped[object]
        local ok, size, grows = pcall(function()
            local way = object.AutomaticSize
            return object.TextSize, way == Enum.AutomaticSize.Y or way == Enum.AutomaticSize.XY
        end)
        if not big or not ok or grows then
            if limit then
                limit:Destroy()
                capped[object] = nil
            end
            return
        end
        local step = object.Parent
        while step and step.ClassName ~= "ScreenGui" do
            size *= Fit.Scales[step] and Safe.Read(Fit.Scales[step], "Scale", 1) or 1
            step = step.Parent
        end
        if not limit then
            limit = Safe.New("UITextSizeConstraint")
            capped[object] = limit
        end
        Safe.Put(limit, "MaxTextSize", math.max(1, math.round(size)))
        limit.Parent = object
    end

    local function flush()
        local list, big = waiting, Fit.Big()
        waiting, busy = {}, false
        for object in list do
            if object.Parent then
                cap(object, big)
            end
        end
    end

    local function later()
        if not busy then
            busy = true
            task.defer(flush)
        end
    end

    function Fit.Add(object)
        if Fit.Big() then
            waiting[object] = true
            later()
        end
    end

    function Fit.All()
        for scope in Theme.Scopes do
            for object in scope.Made do
                if typeof(object) == "Instance" and text[object.ClassName] then
                    waiting[object] = true
                end
            end
        end
        later()
    end

    function Fit.Start(hub)
        if next(capped) or Fit.Big() then
            Fit.All()
        end
        hub:Listen("look", hub.Scope, function()
            if Fit.Big() then
                Fit.All()
            end
        end)
        if Env.Gui then
            Safe.Changed(hub.Scope, Env.Gui, "PreferredTextSize", Fit.All)
        end
    end

    return Fit
end

Modules.guard = function()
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
end

Modules.hub = function()
    local Env = use("env")
    local Scope = use("scope")
    local Item = use("item")
    local Config = use("config")
    local Theme = use("theme")
    local Screen = use("screen")
    local Util = use("util")
    local Window = use("window")
    local Dock = use("dock")
    local Toast = use("toast")
    local Tip = use("tip")
    local Attach = use("attach")
    local Settings = use("settings")
    local Section = use("section")
    local Dialog = use("dialog")
    local Safe = use("safe")
    local Level = use("level")
    local Fit = use("fit")
    local Back = use("back")
    local Data = use("data")
    local Menus = use("menus")

    local Hub = {}

    Hub.__index = Hub
    local live = {}
    local shared = { "Theme", "Accent", "Visibility", "Motion", "Text" }
    Hub.Guarded = "hub"

    local function running()
        local store = Env.Shared.EmberpineHubs
        if type(store) ~= "table" then
            store = {}
            Env.Shared.EmberpineHubs = store
        end
        return store
    end

    local known = {
        "About",
        "Bar",
        "Configs",
        "Height",
        "Id",
        "Name",
        "OpenKey",
        "Renamed",
        "Save",
        "Script",
        "Server",
        "Settings",
        "SideList",
        "Size",
        "StartHidden",
        "TextSize",
        "Theme",
        "Title",
        "Version",
        "Visibility",
        "Width",
    }

    local function openKey(value)
        if typeof(value) == "EnumItem" then
            value = value.Name
        end
        if value == "MouseButton2" or value == "MouseButton3" then
            return value
        end
        local ok, key = pcall(function()
            return Enum.KeyCode[value]
        end)
        return type(value) == "string" and ok and key and value ~= "Unknown" and value or nil
    end

    local function pressed(input)
        local kind = input.UserInputType
        if kind == Enum.UserInputType.MouseButton2 or kind == Enum.UserInputType.MouseButton3 then
            return kind.Name
        end
        return kind == Enum.UserInputType.Keyboard and input.KeyCode.Name or Util.PadKey(input)
    end

    local function look(saved)
        local picked = {}
        if type(saved) ~= "table" then
            return picked
        end
        if Theme.Sets[saved.Theme] then
            picked.Theme = saved.Theme
        end
        if saved.Theme == picked.Theme and type(saved.Accent) == "string" and saved.Accent:match("^%x%x%x%x%x%x$") then
            picked.Accent = saved.Accent
        end
        picked.Visibility = tonumber(saved.Visibility)
        picked.Size = Fit.Percent(saved.Size, 60, 150)
        picked.Text = Fit.Percent(saved.Text, 70, 160)
        picked.Key = openKey(saved.Key)
        if type(saved.Pause) == "string" and openKey(saved.Pause:match("^(%w+):%a+$")) then
            picked.Pause = saved.Pause
        end
        if type(saved.Pins) == "table" then
            picked.Pins = Config.Entries(saved.Pins, "boolean")
        end
        for _, name in { "List", "Tips", "Messages", "Motion", "OffScreen" } do
            if type(saved[name]) == "boolean" then
                picked[name] = saved[name]
            end
        end
        for _, name in { "Place", "Dock" } do
            local place = saved[name]
            if type(place) == "table" and tonumber(place.X) and tonumber(place.Y) then
                picked[name] = place
            end
        end
        return picked
    end

    function Hub.new(options, plain)
        if type(options) == "string" then
            options = { Title = options }
        end
        options = options or {}
        assert(type(options) == "table", "Emberpine.new needs a name or a table of options")
        options = table.clone(options)
        local title = tostring(options.Title or options.Name or options.Id or "Emberpine")
        local full = tostring(options.Id or title)
        local id = Util.FileName(full):gsub(" ", "")
        if #full:gsub("[^%w%-_ ]", "") > 32 or full:find("[\128-\255]") then
            id = id:sub(1, 23) .. "-" .. Util.Mark(full)
        end
        assert(id ~= "", "Emberpine.new needs an Id or Title with letters in it")

        local old = running()[id]
        if old then
            local ok, problem = pcall(old)
            if not ok then
                warn("Emberpine: the old copy did not close cleanly: " .. tostring(problem))
            end
        end

        local hub = setmetatable({
            Id = id,
            Title = title,
            Options = options,
            Scope = Scope.new(),
            Items = {},
            Order = {},
            Tabs = {},
            Logs = {},
            History = {},
            Signals = {},
            CloseList = {},
            Look = {},
            Panels = {},
            Nicks = {},
            Signs = {},
            Old = plain == true,
            Paused = false,
            Started = false,
            Closed = false,
            Open = options.StartHidden ~= true,
        }, Hub)

        hub.Shut = Level.Cover(function()
            hub:Unload()
        end)
        running()[id] = hub.Shut

        hub.Config = Config.new(hub, "Emberpine/" .. id)
        if type(options.Theme) == "table" then
            options.Theme = Theme.Make("Custom", options.Theme)
        end
        local saved = look(hub.Config.Meta.Look)
        for _, other in live do
            for _, name in shared do
                if other.Picked[name] ~= nil then
                    saved[name] = other.Picked[name]
                    if name == "Theme" then
                        saved.Accent = nil
                    end
                end
            end
        end
        hub.Picked = saved
        hub.Look = {
            Theme = saved.Theme or Theme.Sets[options.Theme] and options.Theme or "Pine",
            Accent = saved.Accent,
            Visibility = math.clamp(saved.Visibility or tonumber(options.Visibility) or 100, 30, 100),
            Size = saved.Size or Fit.Percent(options.Size, 60, 150) or 100,
            Text = saved.Text or Fit.Percent(options.TextSize, 70, 160) or live[1] and live[1].Look.Text or 100,
            Key = saved.Key or openKey(options.OpenKey) or "RightControl",
            List = if saved.List ~= nil then saved.List else options.SideList ~= false,
            Tips = saved.Tips ~= false,
            Messages = saved.Messages ~= false,
            Motion = if saved.Motion ~= nil then saved.Motion else not Fit.Still(),
            OffScreen = saved.OffScreen == true,
            Place = saved.Place,
            Dock = saved.Dock,
            Pause = saved.Pause,
            Pins = saved.Pins,
        }
        for name in options do
            if not table.find(known, name) then
                local near = Util.Closest(name, known)
                hub:Warn(
                    ("Emberpine.new has no option %q.%s"):format(
                        tostring(name),
                        near and (" Did you mean %q?"):format(near) or ""
                    )
                )
            end
        end
        if options.Theme ~= nil and not Theme.Sets[options.Theme] then
            local near = Util.Closest(options.Theme, Theme.Order)
            hub:Warn(
                ("there is no theme called %q.%s"):format(
                    tostring(options.Theme),
                    near and (" Did you mean %q?"):format(near) or ""
                )
            )
        end
        local size, text = Fit.Percent(options.Size, 60, 150), Fit.Percent(options.TextSize, 70, 160)
        if options.Size ~= nil and (not size or size ~= (Fit.Sizes[options.Size] or tonumber(options.Size))) then
            hub:Warn('Size is a number from 60 to 150, or "S", "M", "L" or "XL"')
        end
        if options.TextSize ~= nil and (not text or text ~= tonumber(options.TextSize)) then
            hub:Warn("TextSize is a number from 70 to 160")
        end
        if options.OpenKey ~= nil and not openKey(options.OpenKey) then
            hub:Warn(
                ("there is no key called %q, so the menu opens with %s"):format(tostring(options.OpenKey), hub.Look.Key)
            )
        end
        Theme.Motion = hub.Look.Motion
        Theme.Use(hub.Look.Theme, hub.Look.Accent)
        Theme.Fade(hub.Look.Visibility / 100)
        local grown = Fit.Text ~= hub.Look.Text
        Fit.Use(hub.Look.Text)
        for _, other in live do
            for _, name in shared do
                other.Look[name] = hub.Look[name]
            end
            other:Signal("look")
            if grown then
                other:Signal("text")
            end
        end
        table.insert(live, hub)
        hub.Scope:Add(function()
            table.remove(live, table.find(live, hub))
        end)
        Screen.Start(Scope.new(hub.Scope))

        hub.Gui = hub.Scope:Make("ScreenGui", {
            Name = Env.Name(),
            ResetOnSpawn = false,
            IgnoreGuiInset = true,
            DisplayOrder = 900,
            ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        })
        Env.Place(hub.Gui)
        hub.Scope:Connect(hub.Gui:GetPropertyChangedSignal("AbsoluteSize"), function()
            hub:Signal("look")
        end)

        Safe.Listen(hub.Scope, function(name, problem)
            hub:Log(("Skipped %s: %s"):format(name, problem))
        end)
        Fit.Start(hub)

        Tip.Attach(hub)
        Toast.Attach(hub)
        hub.Dock = Dock.new(hub)
        hub.Window = Window.new(hub)
        Menus.Attach(hub)

        local function repaint()
            for _, item in hub.Order do
                item:Refresh()
            end
            hub.Window:Counts()
        end
        Theme.Listeners[repaint] = true
        hub.Scope:Add(function()
            Theme.Listeners[repaint] = nil
        end)

        hub.Scope:Connect(Env.Input.InputBegan, function(input, handled)
            hub:Pressed(input, handled)
        end)
        hub.Scope:Connect(Env.Input.InputEnded, function(input)
            local name = pressed(input)
            if name then
                hub:Release(name)
            end
        end)
        hub.Scope:Connect(Env.Input.WindowFocusReleased, function()
            hub:Release()
        end)
        if Env.Player and Env.Player.OnTeleport then
            hub.Scope:Connect(Env.Player.OnTeleport, function()
                hub.Config:Flush()
                if hub.LookTimer then
                    hub:SaveLook()
                end
            end)
        end
        if options.Settings ~= false then
            Settings.Build(hub)
        end
        hub:Later()
        return hub
    end

    function Hub:Later()
        if self.Started or self.Closed then
            return
        end
        if self.StartTimer then
            pcall(task.cancel, self.StartTimer)
        end
        self.StartTimer = task.delay(0.5, function()
            self.StartTimer = nil
            self:Ready()
        end)
    end

    function Hub:Tab(name, icon, options)
        if type(name) == "table" then
            options = name
            name, icon = options.Name or options.Text or options.Title, options.Icon
        end
        assert(type(name) == "string", 'Emberpine: a tab needs a name, like Hub:Tab("Farm", "sword")')
        local tab = Section.Tab(self, name, icon, options or {})
        table.insert(self.Tabs, tab)
        table.sort(self.Tabs, function(a, b)
            if a.Last ~= b.Last then
                return b.Last == true
            end
            return a.Index < b.Index
        end)
        self:Signal("tabs")
        self:Later()
        return tab
    end

    function Hub:Register(kind, id, options, place, home, alias)
        if id ~= nil then
            if self.Items[id] then
                error(("Emberpine: two controls are called %q. Give one of them its own Id."):format(id), 4)
            end
        end
        local item = Item.new(self, kind, id, options)
        item.Place, item.Home, item.Alias = place, home, alias
        if id ~= nil then
            self.Items[id] = item
        end
        table.insert(self.Order, item)
        if self.Paused and item.Value == true and item:Pausable() then
            item.Value, item.Rest = false, true
        end
        if self.Started then
            local waiting
            if id and options.Save ~= false then
                waiting = self.Config:Take(item)
            end
            if waiting ~= nil then
                item:Load(waiting)
            end
            task.defer(function()
                if
                    not self.Closed
                    and not item.Turn
                    and not item.Options.Quiet
                    and (not item:AtDefault() or item.Value == true)
                then
                    item:Fire()
                end
            end)
        else
            self:Later()
        end
        return item
    end

    function Hub:Find(id)
        local item = self.Items[id] or self.Items[(tostring(id):gsub("%s", ""))]
        if not item then
            local names = {}
            for name in self.Items do
                table.insert(names, name)
            end
            local near = Util.Closest(id, names)
            error(
                ("Emberpine: there is no control called %q.%s"):format(
                    tostring(id),
                    near and (" Did you mean %q?"):format(near) or ""
                ),
                3
            )
        end
        return item
    end

    function Hub:Get(id)
        return self:Find(id):Get()
    end

    function Hub:Set(id, value)
        return self:Find(id):Set(value)
    end

    function Hub:Touched(item)
        if self.Closed then
            return
        end
        item:Redraw()
        if item.Own then
            self.Config:SetKey(item.Own, item:Saved())
        end
        if item.Kind == "key" and (item.Own or item.Options.Toggles) then
            (item.Own or item.Options.Toggles):Refresh()
        end
        if not self.Started then
            return
        end
        if item.Options.Save ~= false then
            self.Config:Touch()
        end
        item:Fire()
    end

    function Hub:Marked(item, before)
        if item.State == "problem" and before ~= "problem" and item.Options.Alert ~= false and item.Status then
            self:Say(item.Text, item.Status, "bad")
        end
        self:Signal("marks")
    end

    function Hub:Apply(map, keep)
        local changed = {}
        self.Config.Unknown = {}
        for id, value in map do
            if not self.Items[id] then
                self.Config.Unknown[id] = value
            end
        end
        for _, item in self.Order do
            if item.Value ~= nil and item.Options.Save ~= false then
                local value = map[item.Id]
                if value == nil then
                    value = item.Default
                end
                if (map[item.Id] ~= nil or not keep) and item:Load(value) then
                    table.insert(changed, item)
                end
            end
        end
        for _, item in table.clone(self.Order) do
            self:Bind(item)
        end
        for _, item in self.Order do
            item:Refresh()
        end
        if self.Started then
            self:FireAll(changed)
        end
    end

    function Hub:Sign(item)
        if self.Old or item.Options.Menu == false then
            return
        end
        local sign, count = item.Trail, 1
        while self.Signs[sign] do
            count += 1
            sign = item.Trail .. "~" .. count
        end
        self.Signs[sign], item.Sign = item, sign
        if self.Started then
            local keys = self.Config.Keys
            local index = self.Config:Match(keys, item)
            for _, other in index and keys[index][1] == sign and table.clone(self.Order) or {} do
                local key = other.KeyItem
                if key and key.Own and key.Value ~= "None" and not self.Config:Match(keys, other) then
                    self:DropKey(other)
                end
            end
            self:Bind(item)
        end
    end

    function Hub:Keyed(item)
        return item.Sign ~= nil and not item.Options.Confirm and (not item.KeyItem or item.KeyItem.Own ~= nil)
    end

    function Hub:Bind(item)
        if not self:Keyed(item) then
            return
        end
        local config = self.Config
        local index = config:Match(config.Keys, item)
        if not index then
            self:DropKey(item)
            return
        end
        local key = item.KeyItem or self:GiveKey(item)
        key:Load(config.Keys[index][2])
        if key.Value == "None" then
            self:DropKey(item)
        else
            key:Refresh()
        end
    end

    function Hub:GiveKey(item)
        local toggles = item.Kind == "toggle"
        local key = Item.new(self, "key", nil, {
            Default = "None",
            Mode = toggles and "Toggle" or nil,
            Pressed = not toggles and function()
                item:Press()
            end or nil,
            Save = false,
            Text = item.Text .. " Key",
            Toggles = toggles and item or nil,
        })
        key.Own, key.Place = item, item.Place
        item.KeyItem = key
        table.insert(self.Order, key)
        return key
    end

    function Hub:DropKey(item)
        local key = item.KeyItem
        if not key or not key.Own then
            return
        end
        item.KeyItem = nil
        local at = table.find(self.Order, key)
        if at then
            table.remove(self.Order, at)
        end
        if key.Held then
            item:Set(false)
        end
        item:Refresh()
    end

    function Hub:Rival(key)
        if key.Value == "None" or self.Old then
            return nil
        end
        if key.Id ~= "Emberpine.Key" and key.Value == self.Look.Key then
            return "Open Menu"
        end
        for _, other in self.Order do
            if other.Kind == "key" and other ~= key and other.Id ~= "Emberpine.Key" and other.Value == key.Value then
                return (other.Options.Toggles or other.Own or other).Text
            end
        end
        return nil
    end

    function Hub:Pinned(item)
        if self.Old or item.Kind ~= "toggle" or item.Options.Risk then
            return false
        end
        local pins = self.Look.Pins
        local index = self.Config:Match(pins, item)
        if index then
            return pins[index][2]
        end
        return item.Options.Pin == true
    end

    function Hub:Pins()
        local list, most = {}, Screen.Phone and 5 or 8
        for _, item in self.Order do
            if #list < most and self:Pinned(item) and item:Visible() then
                table.insert(list, item)
            end
        end
        return list, most
    end

    function Hub:Pin(item, on)
        if on then
            local list, most = self:Pins()
            if #list >= most and not table.find(list, item) then
                self:Say("The side list is full", ("It holds %d pins. Take one off first."):format(most))
                return
            end
        end
        local pins = self.Look.Pins
        self:SetLook("Pins", Config.Put(pins, self.Config:Match(pins, item), item, on))
    end

    function Hub:Pause(on)
        on = on ~= false
        if self.Closed or self.Pausing or self.Paused == on then
            return
        end
        self.Paused, self.Pausing = on, true
        local list = {}
        for _, item in self.Order do
            if item.Kind == "toggle" and (on and item.Value == true or item.Rest) and item:Pausable() then
                table.insert(list, item)
                local key = item.KeyItem
                if on and key and key.Held then
                    key.Held = nil
                else
                    item.Rest = on or nil
                end
            end
        end
        for _, item in list do
            if self.Closed then
                return
            end
            item:Set(not on)
            item:Refresh()
        end
        self.Pausing = nil
        local switch = self.Items["Emberpine.Pause"]
        if switch then
            switch:Set(on)
        end
        self:Signal("marks")
        if not self.Open and self.Started then
            self:Say(on and "Paused" or "Not paused anymore", nil, "info", 2)
        end
    end

    function Hub:FireAll(items)
        local turns = {}
        for _, item in items do
            turns[item] = item.Turn or 0
        end
        for _, toggles in { false, true } do
            for _, item in items do
                if self.Closed then
                    return
                end
                if (item.Kind == "toggle") == toggles and (item.Turn or 0) == turns[item] then
                    item:Fire()
                end
            end
        end
    end

    function Hub:Call(name, run, ...)
        return task.spawn(function(...)
            local ok, problem = Level.Trace(run, ...)
            if not ok then
                self:Log(name .. ": " .. problem)
            end
        end, ...)
    end

    function Hub:Ready()
        if self.Started or self.Closed then
            return self
        end
        if self.StartTimer then
            pcall(task.cancel, self.StartTimer)
            self.StartTimer = nil
        end
        self:Apply(self.Config:Begin(), true)
        self.Started = true
        local changed = {}
        for _, item in self.Order do
            if item.Value ~= nil and not item:AtDefault() or item.Value == true then
                table.insert(changed, item)
            end
        end
        self:FireAll(changed)
        Back.Begin(self)
        self.Config:Flush()
        self:Signal("config")
        self:Signal("ready")
        return self
    end

    function Hub:Listen(name, scope, listener)
        local list = self.Signals[name]
        if not list then
            list = {}
            self.Signals[name] = list
        end
        list[listener] = true
        scope:Add(function()
            list[listener] = nil
        end)
    end

    function Hub:Signal(name)
        if self.Closed then
            return
        end
        self.Queued = self.Queued or {}
        if self.Queued[name] then
            return
        end
        self.Queued[name] = true
        task.defer(function()
            self.Queued[name] = nil
            if self.Closed then
                return
            end
            for listener in table.clone(self.Signals[name] or {}) do
                listener()
            end
        end)
    end

    function Hub:Active()
        local list = {}
        for _, item in self.Order do
            if
                item.Kind == "toggle"
                and item.Value == true
                and (item.Options.Run or item.Status or item.Options.Listed)
            then
                table.insert(list, item)
            end
        end
        return list
    end

    function Hub:Pressed(input, handled)
        local name = pressed(input)
        local capture = Env.Shared.EmberpineCapture
        local chord = Env.Shared.EmberpineChord
        if not name or capture and capture.Live() or chord and (not chord.Last or chord.Last == name) then
            return
        end
        if Env.Input:GetFocusedTextBox() or Env.Chatting() then
            return
        end
        if name == self.Look.Key then
            self:Toggle()
            return
        end
        if handled then
            return
        end
        for _, item in self.Order do
            if self.Closed then
                return
            end
            if item.Kind == "key" and not item.Locked and item.Value == name and item.Value ~= "None" then
                local options = item.Options
                if options.Toggles then
                    local target = options.Toggles
                    if not target.Locked then
                        if item.Mode ~= "Hold" then
                            target:Set(not target.Value)
                        else
                            item.Held = name
                            target:Set(true)
                        end
                    end
                elseif options.Hold then
                    item.Held = name
                    self:Call(item.Text, options.Hold, true)
                end
                if options.Pressed and not self.Closed then
                    self:Call(item.Text, options.Pressed)
                end
            end
        end
    end

    function Hub:Release(name)
        for _, item in self.Order do
            if item.Held and (name == nil or item.Held == name) then
                item.Held = nil
                if item.Options.Toggles then
                    item.Options.Toggles:Set(false)
                elseif item.Options.Hold then
                    self:Call(item.Text, item.Options.Hold, false)
                end
            end
        end
    end

    function Hub:SetTitle(title)
        self.Title = tostring(title)
        self:Signal("title")
    end

    function Hub:Toggle(open)
        if open == nil then
            open = not self.Open
        end
        if open and self.Busy and self.Busy() then
            return
        end
        self.Open = open
        if open then
            Menus.Front(self)
        end
        self:Signal("open")
    end

    function Hub:Select(tab)
        if type(tab) == "string" then
            for _, other in self.Tabs do
                if other.Name == tab then
                    self.Window:Select(other)
                    return
                end
            end
            error(("Emberpine: there is no tab called %q"):format(tab), 2)
        end
        self.Window:Select(tab)
    end

    function Hub:Say(title, text, kind, seconds)
        local options = type(title) == "table" and title or type(text) == "table" and text or nil
        if options then
            title = options.Title or type(title) == "string" and title or self.Title
            text, kind, seconds = options.Text or options.Content, options.Kind, options.Time
        end
        local muted = self.Closed or self.Look.Messages == false and kind ~= "bad" and not (options and options.Always)
        return self.Toast:Push(title, text, kind, seconds, options, muted)
    end

    function Hub:Notify(options, text)
        if type(options) == "table" then
            return self:Say(options)
        else
            return self:Say(options, text)
        end
    end

    function Hub:Ask(options)
        return Dialog.Ask(self, options)
    end

    function Hub:Key(options)
        return Dialog.Key(self, options)
    end

    function Hub:Log(text)
        table.insert(self.Logs, Util.Stamp() .. "  " .. tostring(text))
        if #self.Logs > 200 then
            table.remove(self.Logs, 1)
        end
        self:Signal("log")
    end

    function Hub:Warn(text)
        warn("Emberpine: " .. text)
        self:Log(text)
    end

    function Hub:Record(text)
        table.insert(self.History, { Util.Stamp(), tostring(text) })
        if #self.History > 50 then
            table.remove(self.History, 1)
        end
        self:Signal("history")
    end

    function Hub:Run(name, run)
        return Back.new(self, name, run)
    end

    function Hub:Data(defaults)
        return Data.new(self, defaults)
    end

    function Hub:Attach(options)
        return Attach.new(self, options)
    end

    function Hub:Badge(object, options)
        return Attach.Badge(self, self.Scope, object, options)
    end

    function Hub:Theme(name)
        if self.Closed then
            return
        end
        local remade = type(name) == "table"
        if remade then
            name = Theme.Make(name.Name or "Custom", name)
        end
        if not Theme.Sets[name] then
            local near = Util.Closest(name, Theme.Order)
            error(
                ("Emberpine: there is no theme called %q.%s"):format(
                    tostring(name),
                    near and (" Did you mean %q?"):format(near) or ""
                ),
                2
            )
        end
        self:SetLook("Theme", name)
        if remade then
            Theme.Use(name)
            self:Signal("look")
        end
    end

    function Hub:SetLook(name, value)
        if self.Closed then
            return
        end
        if name == "Size" then
            value = Fit.Percent(value, 60, 150) or self.Look.Size
        elseif name == "Text" then
            value = Fit.Percent(value, 70, 160) or self.Look.Text
        end
        local stale = name == "Theme"
            and (self.Look.Accent or Theme.Accent or Theme.Name ~= value or self.Picked.Theme ~= value)
        if self.Look[name] == value and not stale then
            return
        end
        local changed = table.find(shared, name) and table.clone(live) or { self }
        for _, hub in changed do
            hub.Look[name], hub.Picked[name] = value, value
            if name == "Theme" then
                hub.Look.Accent, hub.Picked.Accent = nil, nil
            end
        end
        if name == "Theme" or name == "Accent" then
            Theme.Use(self.Look.Theme, self.Look.Accent)
        elseif name == "Visibility" then
            Theme.Fade(value / 100)
        elseif name == "Motion" then
            Theme.Motion = value
        elseif name == "Text" then
            Fit.Use(value)
        end
        for _, hub in changed do
            hub:Signal("look")
            if name == "Text" then
                hub:Signal("text")
            end
            hub:LookLater()
        end
    end

    function Hub:LookLater()
        if self.LookTimer then
            return
        end
        self.LookTimer = task.delay(1, function()
            self.LookTimer = nil
            self:SaveLook()
        end)
    end

    function Hub:SaveLook()
        if self.LookTimer then
            pcall(task.cancel, self.LookTimer)
            self.LookTimer = nil
        end
        self.Config.Meta.Look = self.Picked
        self.Config:SaveMeta()
    end

    function Hub:OnClose(listener)
        if self.Closed then
            self:Call("OnClose", listener)
            return
        end
        table.insert(self.CloseList, listener)
    end

    function Hub:Unload()
        if self.Closed then
            return
        end
        self.Closing = true
        if self.StartTimer then
            pcall(task.cancel, self.StartTimer)
        end
        local ok, problem = pcall(function()
            self:Release()
            if self.Started then
                self.Config:Flush()
            end
            if self.LookTimer then
                self:SaveLook()
            end
        end)
        if not ok then
            warn("Emberpine: " .. tostring(problem))
        end
        if self.Closed then
            return
        end
        self.Closed = true
        for _, item in self.Order do
            if
                item.Kind == "toggle"
                and (item.Value == true or item.Since)
                and self.Started
                and item.Place.Tab ~= self.SettingsTab
            then
                item.Value = false
                local ok, problem = pcall(item.Fire, item)
                if not ok then
                    warn("Emberpine: " .. tostring(problem))
                end
            end
        end
        Back.End(self)
        for _, listener in self.CloseList do
            task.spawn(function()
                local ok, problem = Level.Call(listener)
                if not ok then
                    warn("Emberpine: " .. tostring(problem))
                end
            end)
        end
        self.Scope:Sweep()
        if running()[self.Id] == self.Shut then
            running()[self.Id] = nil
        end
    end

    return Hub
end

Modules.icons = function()
    local Icons = {}

    local packed =
        "accessibility=10709751939 activity=10709752035 air-vent=10709752131 airplay=10709752254 alarm-check=10709752405 alarm-clock=10709752630 alarm-clock-off=10709752508 alarm-minus=10709752732 alarm-plus=10709752825 album=10709752906 alert-circle=10709752996 alert-octagon=10709753064 alert-triangle=10709753149 align-center=10709753570 align-center-horizontal=10709753272 align-center-vertical=10709753421 align-end-horizontal=10709753692 align-end-vertical=10709753808 align-horizontal-distribute-center=10747779791 align-horizontal-distribute-end=10747784534 align-horizontal-distribute-start=10709754118 align-horizontal-justify-center=10709754204 align-horizontal-justify-end=10709754317 align-horizontal-justify-start=10709754436 align-horizontal-space-around=10709754590 align-horizontal-space-between=10709754749 align-justify=10709759610 align-left=10709759764 align-right=10709759895 align-start-horizontal=10709760051 align-start-vertical=10709760244 align-vertical-distribute-center=10709760351 align-vertical-distribute-end=10709760434 align-vertical-distribute-start=10709760612 align-vertical-justify-center=10709760814 align-vertical-justify-end=10709761003 align-vertical-justify-start=10709761176 align-vertical-space-around=10709761324 align-vertical-space-between=10709761434 anchor=10709761530 angry=10709761629 annoyed=10709761722 aperture=10709761813 apple=10709761889 archive=10709762233 archive-restore=10709762058 armchair=10709762327 arrow-big-down=10747796644 arrow-big-left=10709762574 arrow-big-right=10709762727 arrow-big-up=10709762879 arrow-down=10709767827 arrow-down-circle=10709763034 arrow-down-left=10709767656 arrow-down-right=10709767750 arrow-left=10709768114 arrow-left-circle=10709767936 arrow-left-right=10709768019 arrow-right=10709768347 arrow-right-circle=10709768226 arrow-up=10709768939 arrow-up-circle=10709768432 arrow-up-down=10709768538 arrow-up-left=10709768661 arrow-up-right=10709768787 asterisk=10709769095 at-sign=10709769286 award=10709769406 axe=10709769508 axis-3d=10709769598 baby=10709769732 backpack=10709769841 baggage-claim=10709769935 banana=10709770005 banknote=10709770178 bar-chart=10709773755 bar-chart-2=10709770317 bar-chart-3=10709770431 bar-chart-4=10709770560 bar-chart-horizontal=10709773669 barcode=10747360675 baseline=10709773863 bath=10709773963 battery=10709774640 battery-charging=10709774068 battery-full=10709774206 battery-low=10709774370 battery-medium=10709774513 beaker=10709774756 bed=10709775036 bed-double=10709774864 bed-single=10709774968 beer=10709775167 bell=10709775704 bell-minus=10709775241 bell-off=10709775320 bell-plus=10709775448 bell-ring=10709775560 bike=10709775894 binary=10709776050 bitcoin=10709776126 bluetooth=10709776655 bluetooth-connected=10709776240 bluetooth-off=10709776344 bluetooth-searching=10709776501 bold=10747813908 bomb=10709781460 bone=10709781605 book=10709781824 book-open=10709781717 bookmark=10709782154 bookmark-minus=10709781919 bookmark-plus=10709782044 bot=10709782230 box=10709782497 box-select=10709782342 boxes=10709782582 briefcase=10709782662 brush=10709782758 bug=10709782845 building=10709783051 building-2=10709782939 bus=10709783137 cake=10709783217 calculator=10709783311 calendar=10709789505 calendar-check=10709783474 calendar-check-2=10709783392 calendar-clock=10709783577 calendar-days=10709783673 calendar-heart=10709783835 calendar-minus=10709783959 calendar-off=10709788784 calendar-plus=10709788937 calendar-range=10709789053 calendar-search=10709789200 calendar-x=10709789407 calendar-x-2=10709789329 camera=10709789686 camera-off=10747822677 car=10709789810 carrot=10709789960 cast=10709790097 charge=10709790202 check=10709790644 check-circle=10709790387 check-circle-2=10709790298 check-square=10709790537 chef-hat=10709790757 cherry=10709790875 chevron-down=10709790948 chevron-first=10709791015 chevron-last=10709791130 chevron-left=10709791281 chevron-right=10709791437 chevron-up=10709791523 chevrons-down=10709796864 chevrons-down-up=10709791632 chevrons-left=10709797151 chevrons-left-right=10709797006 chevrons-right=10709797382 chevrons-right-left=10709797274 chevrons-up=10709797622 chevrons-up-down=10709797508 chrome=10709797725 circle=10709798174 circle-dot=10709797837 circle-ellipsis=10709797985 circle-slashed=10709798100 citrus=10709798276 clapperboard=10709798350 clipboard=10709799288 clipboard-check=10709798443 clipboard-copy=10709798574 clipboard-edit=10709798682 clipboard-list=10709798792 clipboard-signature=10709798890 clipboard-type=10709798999 clipboard-x=10709799124 clock=10709805144 clock-1=10709799535 clock-10=10709799718 clock-11=10709799818 clock-12=10709799962 clock-2=10709803876 clock-3=10709803989 clock-4=10709804164 clock-5=10709804291 clock-6=10709804435 clock-7=10709804599 clock-8=10709804784 clock-9=10709804996 cloud=10709806740 cloud-cog=10709805262 cloud-drizzle=10709805371 cloud-fog=10709805477 cloud-hail=10709805596 cloud-lightning=10709805727 cloud-moon=10709805942 cloud-moon-rain=10709805838 cloud-off=10709806060 cloud-rain=10709806277 cloud-rain-wind=10709806166 cloud-snow=10709806374 cloud-sun=10709806631 cloud-sun-rain=10709806475 cloudy=10709806859 clover=10709806995 code=10709810463 code-2=10709807111 codepen=10709810534 codesandbox=10709810676 coffee=10709810814 cog=10709810948 coins=10709811110 columns=10709811261 command=10709811365 compass=10709811445 component=10709811595 concierge-bell=10709811706 connection=10747361219 contact=10709811834 contrast=10709811939 cookie=10709812067 copy=10709812159 copyleft=10709812251 copyright=10709812311 corner-down-left=10709812396 corner-down-right=10709812485 corner-left-down=10709812632 corner-left-up=10709812784 corner-right-down=10709812939 corner-right-up=10709813094 corner-up-left=10709813185 corner-up-right=10709813281 cpu=10709813383 croissant=10709818125 crop=10709818245 cross=10709818399 crosshair=10709818534 crown=10709818626 cup-soda=10709818763 curly-braces=10709818847 currency=10709818931 database=10709818996 delete=10709819059 diamond=10709819149 dice-1=10709819266 dice-2=10709819361 dice-3=10709819508 dice-4=10709819670 dice-5=10709819801 dice-6=10709819896 dices=10723343321 diff=10723343416 disc=10723343537 divide=10723343805 divide-circle=10723343636 divide-square=10723343737 dollar-sign=10723343958 download=10723344270 download-cloud=10723344088 droplet=10723344432 droplets=10734883356 drumstick=10723344737 edit=10734883598 edit-2=10723344885 edit-3=10723345088 egg=10723345518 egg-fried=10723345347 electricity=10723345749 electricity-off=10723345643 equal=10723345990 equal-not=10723345866 eraser=10723346158 euro=10723346372 expand=10723346553 external-link=10723346684 eye=10723346959 eye-off=10723346871 factory=10723347051 fan=10723354359 fast-forward=10723354521 feather=10723354671 figma=10723354801 file=10723374641 file-archive=10723354921 file-audio=10723355148 file-audio-2=10723355026 file-axis-3d=10723355272 file-badge=10723355622 file-badge-2=10723355451 file-bar-chart=10723355887 file-bar-chart-2=10723355746 file-box=10723355989 file-check=10723356210 file-check-2=10723356100 file-clock=10723356329 file-code=10723356507 file-cog=10723356830 file-cog-2=10723356676 file-diff=10723357039 file-digit=10723357151 file-down=10723357322 file-edit=10723357495 file-heart=10723357637 file-image=10723357790 file-input=10723357933 file-json=10723364435 file-json-2=10723364361 file-key=10723364605 file-key-2=10723364515 file-line-chart=10723364725 file-lock=10723364957 file-lock-2=10723364861 file-minus=10723365254 file-minus-2=10723365086 file-output=10723365457 file-pie-chart=10723365598 file-plus=10723365877 file-plus-2=10723365766 file-question=10723365987 file-scan=10723366167 file-search=10723366550 file-search-2=10723366340 file-signature=10723366741 file-spreadsheet=10723366962 file-symlink=10723367098 file-terminal=10723367244 file-text=10723367380 file-type=10723367606 file-type-2=10723367509 file-up=10723367734 file-video=10723373884 file-video-2=10723367834 file-volume=10723374172 file-volume-2=10723374030 file-warning=10723374276 file-x=10723374544 file-x-2=10723374378 files=10723374759 film=10723374981 filter=10723375128 fingerprint=10723375250 flag=10723375890 flag-off=10723375443 flag-triangle-left=10723375608 flag-triangle-right=10723375727 flame=10723376114 flashlight=10723376471 flashlight-off=10723376365 flask-conical=10734883986 flask-round=10723376614 flip-horizontal=10723376884 flip-horizontal-2=10723376745 flip-vertical=10723377138 flip-vertical-2=10723377026 flower=10747830374 flower-2=10723377305 focus=10723377537 folder=10723387563 folder-archive=10723384478 folder-check=10723384605 folder-clock=10723384731 folder-closed=10723384893 folder-cog=10723385213 folder-cog-2=10723385036 folder-down=10723385338 folder-edit=10723385445 folder-heart=10723385545 folder-input=10723385721 folder-key=10723385848 folder-lock=10723386005 folder-minus=10723386127 folder-open=10723386277 folder-output=10723386386 folder-plus=10723386531 folder-search=10723386787 folder-search-2=10723386674 folder-symlink=10723386930 folder-tree=10723387085 folder-up=10723387265 folder-x=10723387448 folders=10723387721 form-input=10723387841 forward=10723388016 frame=10723394389 framer=10723394565 frown=10723394681 fuel=10723394846 function-square=10723395041 gamepad=10723395457 gamepad-2=10723395215 gauge=10723395708 gavel=10723395896 gem=10723396000 ghost=10723396107 gift=10723396402 gift-card=10723396225 git-branch=10723396676 git-branch-plus=10723396542 git-commit=10723396812 git-compare=10723396954 git-fork=10723397049 git-merge=10723397165 git-pull-request=10723397431 git-pull-request-closed=10723397268 git-pull-request-draft=10734884302 glass=10723397788 glass-2=10723397529 glass-water=10723397678 glasses=10723397895 globe=10723404337 globe-2=10723398002 grab=10723404472 graduation-cap=10723404691 grape=10723404822 grid=10723404936 grip-horizontal=10723405089 grip-vertical=10723405236 hammer=10723405360 hand=10723405649 hand-metal=10723405508 hard-drive=10723405749 hard-hat=10723405859 hash=10723405975 haze=10723406078 headphones=10723406165 heart=10723406885 heart-crack=10723406299 heart-handshake=10723406480 heart-off=10723406662 heart-pulse=10723406795 help-circle=10723406988 hexagon=10723407092 highlighter=10723407192 history=10723407335 home=10723407389 hourglass=10723407498 ice-cream=10723414308 image=10723415040 image-minus=10723414487 image-off=10723414677 image-plus=10723414827 import=10723415205 inbox=10723415335 indent=10723415494 indian-rupee=10723415642 infinity=10723415766 info=10723415903 inspect=10723416057 italic=10723416195 japanese-yen=10723416363 joystick=10723416527 key=10723416652 keyboard=10723416765 lamp=10723417513 lamp-ceiling=10723416922 lamp-desk=10723417016 lamp-floor=10723417131 lamp-wall-down=10723417240 lamp-wall-up=10723417356 landmark=10723417608 languages=10723417703 laptop=10723423881 laptop-2=10723417797 lasso=10723424235 lasso-select=10723424058 laugh=10723424372 layers=10723424505 layout=10723425376 layout-dashboard=10723424646 layout-grid=10723424838 layout-list=10723424963 layout-template=10723425187 leaf=10723425539 library=10723425615 life-buoy=10723425685 lightbulb=10723425852 lightbulb-off=10723425762 line-chart=10723426393 link=10723426722 link-2=10723426595 link-2-off=10723426513 list=10723433811 list-checks=10734884548 list-end=10723426886 list-minus=10723426986 list-music=10723427081 list-ordered=10723427199 list-plus=10723427334 list-start=10723427494 list-video=10723427619 list-x=10723433655 loader=10723434070 loader-2=10723433935 locate=10723434557 locate-fixed=10723434236 locate-off=10723434379 lock=10723434711 log-in=10723434830 log-out=10723434906 luggage=10723434993 magnet=10723435069 mail=10734885430 mail-check=10723435182 mail-minus=10723435261 mail-open=10723435342 mail-plus=10723435443 mail-question=10723435515 mail-search=10734884739 mail-warning=10734885015 mail-x=10734885247 mails=10734885614 map=10734886202 map-pin=10734886004 map-pin-off=10734885803 maximize=10734886735 maximize-2=10734886496 medal=10734887072 megaphone=10734887454 megaphone-off=10734887311 meh=10734887603 menu=10734887784 message-circle=10734888000 message-square=10734888228 mic=10734888864 mic-2=10734888430 mic-off=10734888646 microscope=10734889106 microwave=10734895076 milestone=10734895310 minimize=10734895698 minimize-2=10734895530 minus=10734896206 minus-circle=10734895856 minus-square=10734896029 monitor=10734896881 monitor-off=10734896360 monitor-speaker=10734896512 moon=10734897102 more-horizontal=10734897250 more-vertical=10734897387 mountain=10734897956 mountain-snow=10734897665 mouse=10734898592 mouse-pointer=10734898476 mouse-pointer-2=10734898194 mouse-pointer-click=10734898355 move=10734900011 move-3d=10734898756 move-diagonal=10734899164 move-diagonal-2=10734898934 move-horizontal=10734899414 move-vertical=10734899821 music=10734905958 music-2=10734900215 music-3=10734905665 music-4=10734905823 navigation=10734906744 navigation-2=10734906332 navigation-2-off=10734906144 navigation-off=10734906580 network=10734906975 newspaper=10734907168 octagon=10734907361 option=10734907649 outdent=10734907933 package=10734909540 package-2=10734908151 package-check=10734908384 package-minus=10734908626 package-open=10734908793 package-plus=10734909016 package-search=10734909196 package-x=10734909375 paint-bucket=10734909847 paintbrush=10734910187 paintbrush-2=10734910030 palette=10734910430 palmtree=10734910680 paperclip=10734910927 party-popper=10734918735 pause=10734919336 pause-circle=10735024209 pause-octagon=10734919143 pen-tool=10734919503 pencil=10734919691 percent=10734919919 person-standing=10734920149 phone=10734921524 phone-call=10734920305 phone-forwarded=10734920508 phone-incoming=10734920694 phone-missed=10734920845 phone-off=10734921077 phone-outgoing=10734921288 pie-chart=10734921727 piggy-bank=10734921935 pin=10734922324 pin-off=10734922180 pipette=10734922497 pizza=10734922774 plane=10734922971 play=10734923549 play-circle=10734923214 plus=10734924532 plus-circle=10734923868 plus-square=10734924219 podcast=10734929553 pointer=10734929723 pound-sterling=10734929981 power=10734930466 power-off=10734930257 printer=10734930632 puzzle=10734930886 quote=10734931234 radio=10734931596 radio-receiver=10734931402 rectangle-horizontal=10734931777 rectangle-vertical=10734932081 recycle=10734932295 redo=10734932822 redo-2=10734932586 refresh-ccw=10734933056 refresh-cw=10734933222 refrigerator=10734933465 regex=10734933655 repeat=10734933966 repeat-1=10734933826 reply=10734934252 reply-all=10734934132 rewind=10734934347 rocket=10734934585 rocking-chair=10734939942 rotate-3d=10734940107 rotate-ccw=10734940376 rotate-cw=10734940654 rss=10734940825 ruler=10734941018 russian-ruble=10734941199 sailboat=10734941354 save=10734941499 scale=10734941912 scale-3d=10734941739 scaling=10734942072 scan=10734942565 scan-face=10734942198 scan-line=10734942351 scissors=10734942778 screen-share=10734943193 screen-share-off=10734942967 scroll=10734943448 search=10734943674 send=10734943902 separator-horizontal=10734944115 separator-vertical=10734944326 server=10734949856 server-cog=10734944444 server-crash=10734944554 server-off=10734944668 settings=10734950309 settings-2=10734950020 share=10734950813 share-2=10734950553 sheet=10734951038 shield=10734951847 shield-alert=10734951173 shield-check=10734951367 shield-close=10734951535 shield-off=10734951684 shirt=10734952036 shopping-bag=10734952273 shopping-cart=10734952479 shovel=10734952773 shower-head=10734952942 shrink=10734953073 shrub=10734953241 shuffle=10734953451 sidebar=10734954301 sidebar-close=10734953715 sidebar-open=10734954000 sigma=10734954538 signal=10734961133 signal-high=10734954807 signal-low=10734955080 signal-medium=10734955336 signal-zero=10734960878 siren=10734961284 skip-back=10734961526 skip-forward=10734961809 skull=10734962068 slack=10734962339 slash=10734962600 slice=10734963024 sliders=10734963400 sliders-horizontal=10734963191 smartphone=10734963940 smartphone-charging=10734963671 smile=10734964441 smile-plus=10734964188 snowflake=10734964600 sofa=10734964852 sort-asc=10734965115 sort-desc=10734965287 speaker=10734965419 sprout=10734965572 square=10734965702 star=10734966248 star-half=10734965897 star-off=10734966097 stethoscope=10734966384 sticker=10734972234 sticky-note=10734972463 stop-circle=10734972621 stretch-horizontal=10734972862 stretch-vertical=10734973130 strikethrough=10734973290 subscript=10734973457 sun=10734974297 sun-dim=10734973645 sun-medium=10734973778 sun-moon=10734973999 sun-snow=10734974130 sunrise=10734974522 sunset=10734974689 superscript=10734974850 swiss-franc=10734975024 switch-camera=10734975214 sword=10734975486 swords=10734975692 syringe=10734975932 table=10734976230 table-2=10734976097 tablet=10734976394 tag=10734976528 tags=10734976739 target=10734977012 tent=10734981750 terminal=10734982144 terminal-square=10734981995 text-cursor=10734982395 text-cursor-input=10734982297 thermometer=10734983134 thermometer-snowflake=10734982571 thermometer-sun=10734982771 thumbs-down=10734983359 thumbs-up=10734983629 ticket=10734983868 timer=10734984606 timer-off=10734984138 timer-reset=10734984355 toggle-left=10734984834 toggle-right=10734985040 tornado=10734985247 toy-brick=10747361919 train=10747362105 trash=10747362393 trash-2=10747362241 tree-deciduous=10747362534 tree-pine=10747362748 trees=10747363016 trending-down=10747363205 trending-up=10747363465 triangle=10747363621 trophy=10747363809 truck=10747364031 tv=10747364593 tv-2=10747364302 type=10747364761 umbrella=10747364971 underline=10747365191 undo=10747365484 undo-2=10747365359 unlink=10747365771 unlink-2=10747397871 unlock=10747366027 upload=10747366434 upload-cloud=10747366266 usb=10747366606 user=10747373176 user-check=10747371901 user-cog=10747372167 user-minus=10747372346 user-plus=10747372702 user-x=10747372992 users=10747373426 utensils=10747373821 utensils-crossed=10747373629 venetian-mask=10747374003 verified=10747374131 vibrate=10747374489 vibrate-off=10747374269 video=10747374938 video-off=10747374721 view=10747375132 voicemail=10747375281 volume=10747376008 volume-1=10747375450 volume-2=10747375679 volume-x=10747375880 wallet=10747376205 wand=10747376565 wand-2=10747376349 watch=10747376722 waves=10747376931 webcam=10747381992 wifi=10747382504 wifi-off=10747382268 wind=10747382750 wrap-text=10747383065 wrench=10747383470 x=10747384394 x-circle=10747383819 x-octagon=10747384037 x-square=10747384217 zoom-in=10747384552 zoom-out=10747384679"

    local ids = {}
    for name, id in packed:gmatch("([%w%-]+)=(%d+)") do
        ids[name] = "rbxassetid://" .. id
    end

    local other = {
        house = "home",
        cog = "settings",
        bag = "backpack",
        warning = "alert-triangle",
        sword = "swords",
        store = "shopping-cart",
        shop = "shopping-cart",
        zap = "cloud-lightning",
        player = "user",
        players = "users",
    }

    function Icons.Find(name)
        if name == nil or name == "" then
            return nil
        end
        if type(name) == "number" or tostring(name):match("^%d+$") then
            return "rbxassetid://" .. name
        end
        if type(name) ~= "string" then
            return nil
        end
        if name:find("://", 1, true) then
            return name
        end
        name = name:lower():gsub("^lucide%-", "")
        return ids[name] or ids[other[name] or ""]
    end

    function Icons.Near(name)
        local names = {}
        for known in ids do
            table.insert(names, known)
        end
        table.sort(names)
        return use("util").Closest(name, names)
    end

    return Icons
end

Modules.item = function()
    local Job = use("jobs")
    local Util = use("util")
    local Level = use("level")
    local Guard = use("guard")
    local Env = use("env")

    local Item = {}
    Item.__index = Item
    Item.Guarded = "control"

    local clean = {}

    function clean.toggle(_, value)
        if type(value) == "boolean" then
            return value
        end
        return nil
    end

    local function number(item, value)
        value = tonumber(value)
        if not value or value ~= value then
            return nil
        end
        local options = item.Options
        local fixed = math.clamp(value, options.Min or -math.huge, options.Max or math.huge)
        if item.Loading and fixed ~= value and math.abs(value) < math.huge then
            item.Wanted = value
        end
        value = fixed
        if math.abs(value) == math.huge then
            return nil
        end
        return value
    end

    clean.number = number

    function clean.slider(item, value)
        value = number(item, value)
        if not value then
            return nil
        end
        local step, low = item.Options.Step or 1, item.Options.Min
        local snapped = low + math.round((value - low) / step) * step
        return math.clamp(tonumber(("%.14g"):format(snapped)), low, item.Options.Max)
    end

    function clean.text(item, value)
        value = type(value) == "number" and tostring(value) or value
        if type(value) ~= "string" then
            return nil
        end
        value = Util.Mend(value)
        local most = item.Options.Max or 200
        if utf8.len(value) > most then
            value = value:sub(1, utf8.offset(value, most + 1) - 1)
        end
        return value
    end

    function clean.key(item, value)
        if value == nil or value == "" or value == "None" then
            return "None"
        end
        if typeof(value) == "EnumItem" then
            value = value.Name
        end
        if type(value) ~= "string" then
            return nil
        end
        local name, mode = value:match("^(%w+):(%a+)$")
        value = name or value
        local good = value == "None"
        if value == "MouseButton2" or value == "MouseButton3" then
            good = not item.Options.KeysOnly
        elseif not good then
            local ok, key = pcall(function()
                return Enum.KeyCode[value]
            end)
            good = ok and key ~= nil
        end
        if not good then
            return nil
        end
        if item.Options.Toggles and (mode == "Hold" or mode == "Toggle") then
            item.Mode = mode
        end
        return value
    end

    function clean.choice(item, value)
        value = type(value) == "number" and tostring(value) or value
        if table.find(item.Values, value) then
            return value
        end
        item.Wanted = type(value) == "string" and value ~= "" and value or nil
        return nil
    end

    function clean.pick(item, value)
        if not item.Options.Many then
            value = type(value) == "number" and tostring(value) or value
            if value ~= nil and type(value) ~= "string" then
                return nil
            end
            if value == nil or value == "" then
                return (item.Options.Optional or item.Options.Players) and "" or nil
            end
            if table.find(item.Values, value) then
                return value
            end
            item.Wanted = value
            return nil
        end
        if type(value) == "string" or type(value) == "number" then
            value = { value }
        end
        if type(value) ~= "table" then
            return nil
        end
        local wanted, picked, missing = {}, {}, {}
        for key, entry in value do
            if entry == true and type(key) == "string" then
                wanted[key] = true
            elseif type(entry) == "string" or type(entry) == "number" then
                wanted[tostring(entry)] = true
            end
        end
        for _, name in item.Values do
            if wanted[name] then
                table.insert(picked, name)
                wanted[name] = nil
            end
        end
        for name in wanted do
            table.insert(missing, name)
        end
        while item.Options.Max and #picked > item.Options.Max do
            local last = #picked
            for index = #picked, 1, -1 do
                if item.Keep and not table.find(item.Keep, picked[index]) then
                    last = index
                    break
                end
            end
            table.remove(picked, last)
        end
        table.sort(missing)
        item.Wanted = #missing > 0 and missing or nil
        return picked
    end

    function clean.color(item, value)
        if typeof(value) == "Color3" then
            return value
        end
        if type(value) ~= "string" then
            return nil
        end
        local hex = value:match("^#?(%x+)$")
        if not hex or #hex ~= 6 and #hex ~= 8 then
            return nil
        end
        if #hex == 8 then
            item.Alpha = tonumber(hex:sub(7), 16) / 255
        end
        return Color3.fromHex(hex:sub(1, 6))
    end

    local function whole(alpha)
        return math.round(math.clamp(tonumber(alpha) or 1, 0, 1) * 255) / 255
    end

    local function same(a, b)
        if type(a) ~= "table" or type(b) ~= "table" then
            return a == b
        end
        if #a ~= #b then
            return false
        end
        for index, value in a do
            if b[index] ~= value then
                return false
            end
        end
        return true
    end

    local starts = {
        toggle = function()
            return false
        end,
        slider = function(options)
            return options.Min
        end,
        number = function(options)
            return options.Min or math.min(0, options.Max or 0)
        end,
        text = function()
            return ""
        end,
        key = function()
            return "None"
        end,
        color = function()
            return Color3.new(1, 1, 1)
        end,
        choice = function(options)
            return options.Values[1]
        end,
        pick = function(options)
            if options.Many then
                return {}
            end
            return (options.Optional or options.Players) and "" or options.Values[1] or ""
        end,
    }

    function Item.new(hub, kind, id, options)
        local item = setmetatable({
            Hub = hub,
            Kind = kind,
            Id = id,
            Options = options,
            Text = options.Text or id or "",
            Mode = options.Mode,
            Values = options.Values and table.clone(options.Values),
            Views = {},
            Listeners = {},
            Children = {},
            Shown = options.Shown ~= false,
            State = "off",
        }, use("shows")[kind] or Item)
        item:SetTip(options.Tip)
        if starts[kind] then
            local value = options.Default
            if value ~= nil then
                value = clean[kind](item, value)
                if value == nil and kind ~= "pick" then
                    error(("Emberpine: %s has a Default that does not fit"):format(tostring(id)), 4)
                end
            end
            if value == nil then
                value = starts[kind](options)
            end
            item.Value, item.Default = value, value
            if kind == "color" then
                item.Alpha = options.Alpha and whole(options.Alpha)
                item.Default = item:Saved()
            elseif item.Mode then
                item.Default = item:Saved()
            end
        end
        if kind == "table" and type(options.Rows) == "table" then
            item.Lines = options.Rows
        end
        if options.Changed then
            item:On(options.Changed)
        end
        return item
    end

    function Item:Get()
        return type(self.Value) == "table" and table.clone(self.Value) or self.Value
    end

    function Item:Has(name)
        return type(self.Value) == "table" and table.find(self.Value, tostring(name)) ~= nil
    end

    function Item:On(listener)
        table.insert(self.Listeners, listener)
        return self
    end

    function Item:Assign(value)
        if self.Options.Players then
            self.Values = self.Options.Source() or self.Values
        end
        self.Wanted = nil
        local alpha, mode = self.Alpha, self.Mode
        local fixed = clean[self.Kind](self, value)
        if not self.Options.Alpha then
            self.Alpha = nil
        end
        if fixed == nil or same(fixed, self.Value) and self.Alpha == alpha and self.Mode == mode then
            return false, fixed ~= nil
        end
        self.Value = fixed
        return true, true
    end

    function Item:Fallback()
        if type(self.Default) == "table" or table.find(self.Values, self.Default) then
            return self.Default
        end
        return (self.Options.Optional or self.Options.Players) and "" or self.Values[1] or ""
    end

    function Item:Pausable()
        return self.Kind == "toggle" and self.Options.Pause ~= false and self.Place.Tab ~= self.Hub.SettingsTab
    end

    function Item:Load(value)
        if self.Hub.Paused and self:Pausable() then
            if type(value) ~= "boolean" then
                value = self.Default
            end
            if value and not self.Value then
                self.Rest = true
                return false
            end
            self.Rest = nil
        end
        self.Loading = true
        local changed, fits = self:Assign(value)
        self.Loading = nil
        if fits then
            return changed
        end
        if self.Kind ~= "pick" and self.Kind ~= "choice" then
            return (self:Assign(self.Default))
        end
        local plain = self:Fallback()
        if same(plain, self.Value) then
            return false
        end
        self.Value = plain
        return true
    end

    function Item:Peek(value)
        local kept = { "Alpha", "Mode", "Rest", "Value", "Values", "Wanted" }
        local before, was = self:Saved(), {}
        for _, name in kept do
            was[name] = self[name]
        end
        self:Load(value)
        local after, stays = self:Saved(), same(was.Value, self.Value)
        for _, name in kept do
            self[name] = was[name]
        end
        return not same(before, after), after, stays
    end

    function Item:Set(value)
        if self.Hub.Closed then
            return false
        end
        if not clean[self.Kind] then
            Level.Fail(('Emberpine: "%s" has no value to set'):format(tostring(self.Text)))
        end
        if self.Rest and not self.Hub.Pausing and type(value) == "boolean" then
            self.Rest = nil
            if self.Options.Save ~= false and self.Hub.Started then
                self.Hub.Config:Touch()
            end
            self:Refresh()
        end
        local wanted = self.Wanted
        if not self:Assign(value) then
            if type(self.Wanted) == "string" and (wanted ~= nil or self.Value ~= "" and not self:AtDefault()) then
                self.Wanted = wanted
                return false
            end
            if not same(self.Wanted, wanted) and self.Options.Save ~= false and self.Hub.Started then
                self.Hub.Config:Touch()
            end
            return false
        end
        self.Hub:Touched(self)
        return true
    end

    function Item:Reset()
        if not clean[self.Kind] then
            return false
        end
        local changed = self:Set(self.Default)
        if not changed and (self.Kind == "pick" or self.Kind == "choice") and not self:AtDefault() then
            return self:Set(self:Fallback())
        end
        return changed
    end

    function Item:SetAlpha(alpha)
        alpha = whole(alpha)
        if self.Options.Alpha and self.Alpha ~= alpha and not self.Hub.Closed then
            self.Alpha = alpha
            self.Hub:Touched(self)
        end
    end

    function Item:AtDefault()
        if self.Kind == "color" or self.Mode then
            return self:Saved() == self.Default
        end
        return same(self.Value, self.Default)
    end

    function Item:Saved()
        if self.Kind == "color" then
            return "#" .. self.Value:ToHex() .. (self.Alpha and ("%02x"):format(math.round(self.Alpha * 255)) or "")
        end
        if self.Kind == "toggle" and self.KeyItem and self.KeyItem.Held then
            return false
        end
        if self.Rest then
            return true
        end
        if self.Mode then
            return self.Value .. ":" .. self.Mode
        end
        if self.Wanted == nil then
            return self.Value
        end
        if type(self.Wanted) == "table" then
            local all = table.clone(self.Value)
            table.move(self.Wanted, 1, #self.Wanted, #all + 1, all)
            return all
        end
        return self.Wanted
    end

    function Item:SetMode(mode)
        if self.Mode and self.Mode ~= mode then
            self.Mode = mode
            self.Hub:Touched(self)
            if self.Options.Toggles then
                self.Options.Toggles:Refresh()
                if mode == "Hold" and not self.Held and not self.Options.Toggles.Locked then
                    self.Options.Toggles:Set(false)
                end
            end
        end
    end

    function Item:SetRange(low, high)
        if self.Kind ~= "slider" and self.Kind ~= "number" then
            error("Emberpine: only sliders and numbers have a range", 2)
        end
        if type(low) ~= "number" or type(high) ~= "number" or low >= high then
            error("Emberpine: SetRange needs a smaller and a bigger number, like :SetRange(1, 250)", 2)
        end
        self.Options.Min, self.Options.Max = low, high
        if self:Load(if self.Wanted ~= nil then self.Wanted else self.Value) then
            self.Hub:Touched(self)
        else
            self:Refresh()
        end
    end

    function Item:Reload()
        local names, problem = self.Options.Source()
        if not names then
            self.Hub:Log(self.Text .. ": " .. tostring(problem))
            return
        end
        self:SetValues(names, true)
    end

    function Item:Player()
        if self.Kind ~= "pick" or not self.Options.Players then
            Level.Fail("Emberpine: only a Dropdown with Players = true has a player")
        end
        local many, found, wanted = self.Options.Many, {}, self.Wanted
        for _, player in wanted ~= nil and Env.Players:GetPlayers() or {} do
            local name = Util.Person(player)
            if name == wanted or type(wanted) == "table" and table.find(wanted, name) then
                self:Reload()
                break
            end
        end
        for _, player in Env.Players:GetPlayers() do
            local name = Util.Person(player)
            if not many and self.Value == name then
                return player
            elseif many and table.find(self.Value, name) then
                table.insert(found, player)
            end
        end
        return many and found or nil
    end

    function Item:SetValues(values, stay)
        if self.Hub.Closed then
            return
        end
        if self.Kind ~= "pick" and self.Kind ~= "choice" then
            error("Emberpine: only a Dropdown or a Choice has values", 2)
        end
        if type(values) == "function" then
            self.Options.Source = function()
                return Util.Names(values)
            end
            self:Reload()
            return
        end
        if type(values) ~= "table" then
            error('Emberpine: SetValues needs a list, like :SetValues({ "Wolf", "Bear" })', 2)
        end
        if not stay and not self.Options.Players then
            self.Options.Source = nil
        end
        local keep, waiting = self:Saved(), self.Wanted
        self.Values = {}
        for _, value in values do
            table.insert(self.Values, tostring(value))
        end
        local before, default = self.Value, self.Options.Default
        if default ~= nil then
            default = clean[self.Kind](self, default)
            if default ~= nil and (type(default) ~= "table" or #default > #self.Default) then
                self.Default = default
            end
        end
        self.Wanted, self.Keep = nil, type(before) == "table" and before or nil
        local fixed = clean[self.Kind](self, keep)
        self.Keep = nil
        if fixed == nil and stay then
            fixed = before
            self.Wanted = (before == "" or waiting ~= nil) and self.Wanted or nil
        end
        if fixed == nil then
            fixed = self:Fallback()
        end
        self.Value = fixed
        if same(before, fixed) then
            self:Refresh()
        else
            self.Hub:Touched(self)
        end
    end

    function Item:Refresh()
        for view in table.clone(self.Views) do
            local ok, problem = pcall(view, self)
            if not ok and self.Broken ~= problem then
                self.Broken = problem
                self.Hub:Log(tostring(self.Text) .. ": " .. tostring(problem))
            end
        end
    end

    function Item:Redraw()
        self:Refresh()
        for _, child in self.Children do
            child:Redraw()
        end
    end

    function Item:Word(plain, ...)
        local format = self.Options.Format
        if not format then
            return plain
        end
        local ok, text = Level.Call(format, ...)
        if ok then
            return tostring(text)
        end
        if not self.Faulty then
            self.Faulty = true
            self.Hub:Log(self.Text .. ": " .. tostring(text))
        end
        return plain
    end

    function Item:SetText(text)
        text = tostring(text)
        if self.Text ~= text then
            self.Text = text
            self:Refresh()
            if self.Kind == "toggle" then
                self.Hub:Signal("marks")
            end
        end
    end

    function Item:SetTip(text)
        local risk = self.Options.Risk
        if risk == true then
            risk = "This can be risky."
        end
        self.Tip = risk and (text and risk .. "\n" .. text or risk) or text
    end

    function Item:Show(shown)
        shown = shown ~= false
        if self.Shown ~= shown then
            self.Shown = shown
            self:Redraw()
            self.Hub:Signal("marks")
        end
    end

    function Item:Visible()
        return self.Shown and (not self.Owner or self.Owner.Value == true and self.Owner:Visible())
    end

    function Item:Lock(reason)
        self.Locked = reason and tostring(reason) or nil
        self:Refresh()
        if self.Kind == "toggle" then
            self.Hub:Signal("marks")
        end
    end

    function Item:Mark(state, text)
        text = text ~= nil and tostring(text) or nil
        if self.State == state and self.Status == text then
            return
        end
        local before = self.State
        self.State, self.Status = state, text
        self:Refresh()
        self.Hub:Marked(self, before)
    end

    function Item:Working(text)
        self:Mark("working", text)
    end

    function Item:Waiting(text)
        self:Mark("waiting", text)
    end

    function Item:Problem(text)
        self:Mark("problem", text)
    end

    function Item:Idle()
        self:Mark(self.Value == true and "on" or "off", nil)
    end

    function Item:Finish(text, bad)
        if self.Kind == "toggle" and self.Value == true then
            self:Set(false)
        end
        if text then
            self.Hub:Say(self.Text, text, bad and "bad" or "good")
            self.Hub:Record(self.Text .. ": " .. text)
        end
    end

    function Item:Press()
        local pressed, hub = self.Options.Pressed, self.Hub
        if not pressed or self.Locked or hub.Closed then
            return
        end
        task.spawn(function()
            local ok, problem = Level.Trace(pressed, Guard.Wrap(self))
            if not ok then
                hub:Log(self.Text .. ": " .. problem)
                hub:Say(self.Text, "That did not work. See the log.", "bad")
            end
        end)
    end

    function Item:Drive()
        local on = self.Value == true
        if on == (self.Since ~= nil) then
            return
        end
        if on then
            self.Since = os.clock()
            self:Mark("on", nil)
            if self.Options.Run then
                self.Job = Job.new(self)
                self.Job:Start(self.Options.Run)
            end
        else
            self.Since = nil
            local job = self.Job
            self.Job = nil
            if job then
                job:Stop()
            end
            if self.Since then
                return
            end
            self:Mark("off", nil)
        end
    end

    function Item:Fire()
        local turn, closed = (self.Turn or 0) + 1, self.Hub.Closed
        self.Turn = turn
        if self.Kind == "toggle" then
            self:Drive()
        end
        for _, listener in table.clone(self.Listeners) do
            if self.Turn ~= turn or self.Hub.Closed ~= closed then
                return
            end
            self.Hub:Call(self.Text, listener, self:Get(), Guard.Wrap(self))
        end
    end

    for _, name in
        {
            "Toggle",
            "Slider",
            "Pick",
            "Dropdown",
            "Choice",
            "Number",
            "Text",
            "Input",
            "Key",
            "Keybind",
            "Color",
            "ColorPicker",
            "Button",
            "Label",
            "Paragraph",
            "Markdown",
            "Code",
            "Divider",
            "Progress",
            "Graph",
            "Stats",
            "Table",
            "List",
            "Image",
            "Viewport",
            "Players",
            "Custom",
        }
    do
        local method = name == "Text" and "TextBox" or name
        Item[method] = function(self, first, second)
            assert(self.Kind == "toggle", "Emberpine: only a toggle can have controls under it")
            return use("section").Makers[name](self.Place, self, first, second)
        end
    end

    return Item
end

Modules.jobs = function()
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
        return setmetatable(
            { Item = item, Live = true, Waits = {}, Scope = Scope.new(), Errors = 0, Seen = 0, Asking = 0 },
            Job
        )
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
end

Modules.lamp = function()
    local Safe = use("safe")

    local Lamp = {}

    local steps = {}
    for index = 0, 6 do
        local at = index / 7
        table.insert(steps, NumberSequenceKeypoint.new(at, index % 2))
        table.insert(steps, NumberSequenceKeypoint.new(index == 6 and 1 or at + 1 / 7 - 0.001, index % 2))
    end
    local dashes = NumberSequence.new(steps)

    function Lamp.new(scope, props, parent)
        props.Paint = { BackgroundColor3 = "lamp" }
        props.Visible = false
        local frame = scope:Make("Frame", props)
        local entry = scope.Painted[#scope.Painted]
        local dash
        frame.Parent = parent
        return function(state)
            frame.Visible = state ~= "off"
            scope:Repaint(entry, "BackgroundColor3", state == "problem" and "bad" or "lamp")
            if state == "waiting" and not dash then
                dash = Safe.New("UIGradient")
                Safe.Put(dash, "Rotation", 90)
                Safe.Put(dash, "Transparency", dashes)
                dash.Parent = frame
            end
            if dash then
                Safe.Put(dash, "Enabled", state == "waiting")
            end
        end,
            frame
    end

    return Lamp
end

Modules.level = function()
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
            if
                type(run) == "function"
                and not (" " .. (except or "") .. " "):find(" " .. tostring(name) .. " ", 1, true)
            then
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
end

Modules.live = function()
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
end

Modules.main = function()
    local Hub = use("hub")
    local Guard = use("guard")
    local Theme = use("theme")
    local Util = use("util")
    local Env = use("env")
    local Builder = use("builder")
    local Level = use("level")

    local Emberpine = {
        Version = "1.4.2",
        License = "Emberpine, Copyright (c) 2026 Pops, MIT License. "
            .. "Icons: Lucide (ISC License, Copyright (c) Lucide Icons and Contributors; parts from Feather, MIT License, Copyright (c) Cole Bemis). "
            .. "Icon ids: Fluent (MIT License, Copyright (c) 2023 dawid). "
            .. "Full texts: https://github.com/LostMorality/Emberpine",
        Player = Env.Player,
        Short = Util.Short,
        Commas = Util.Commas,
        Time = Util.Time,
        Clock = Util.Clock,
        Themes = Theme.Order,
    }

    function Emberpine.new(options)
        return Guard.Wrap(Level.Run(Hub.new, options))
    end

    Emberpine.Window = Emberpine.new

    function Emberpine.Obsidian()
        local Obsidian = use("obsidian")
        return Level.Run(Obsidian.Library), Level.Run(Obsidian.SaveManager), Level.Run(Obsidian.ThemeManager)
    end

    function Emberpine.BuildTime()
        return Builder.Worst, Builder.Idle()
    end

    return Emberpine
end

Modules.menus = function()
    local Env = use("env")
    local Surface = use("surface")

    local Menus = {}

    local version, base, step = 1, 900, 32

    local function store()
        local shared = Env.Shared.EmberpineMenus
        if shared == nil then
            shared = { Version = version, Count = 0, List = {} }
            Env.Shared.EmberpineMenus = shared
        end
        if
            type(shared) == "table"
            and shared.Version == version
            and type(shared.List) == "table"
            and type(shared.Count) == "number"
        then
            return shared
        end
        return nil
    end

    local function ask(entry, name, ...)
        local ok, result = pcall(entry[name], ...)
        return ok and result or nil
    end

    local function inside(area, x, y)
        return area ~= nil and x >= area.X and y >= area.Y and x <= area.X + area.W and y <= area.Y + area.H
    end

    local function layers(shared)
        for index, entry in shared.List do
            ask(entry, "Layer", base + index - 1)
        end
    end

    function Menus.Front(hub)
        local shared, mine = store(), hub.Entry
        local at = shared and mine and table.find(shared.List, mine)
        if at and at < #shared.List then
            table.insert(shared.List, table.remove(shared.List, at))
            layers(shared)
        end
    end

    local function clicked(hub, input)
        local shared = store()
        local at = shared and table.find(shared.List, hub.Entry)
        if not at then
            return
        end
        local origin = hub.Gui.AbsolutePosition
        local x, y = input.Position.X - origin.X, input.Position.Y - origin.Y
        if not inside(hub.Entry.Window(), x, y) then
            return
        end
        for index = at + 1, #shared.List do
            if ask(shared.List[index], "Covers", x, y) then
                return
            end
        end
        Menus.Front(hub)
    end

    local function shape(hub, frame)
        if hub.Closed or not frame or not frame.Visible then
            return nil
        end
        local spot, size = Surface.Spot(hub, frame)
        return { X = spot.X, Y = spot.Y, W = size.X, H = size.Y }
    end

    function Menus.Shifted(hub)
        local shared = store()
        for _, entry in shared and hub.Entry and table.clone(shared.List) or {} do
            if entry.Index > hub.Entry.Index then
                ask(entry, "Moved")
            end
        end
    end

    function Menus.Attach(hub)
        local shared = store()
        if not shared then
            return
        end
        shared.Count += 1
        hub.Entry = {
            Covers = function(x, y)
                return not hub.Closed
                    and (
                        hub.Popup ~= nil
                        or (hub.Cards or 0) > 0
                        or inside(hub.Entry.Window(), x, y)
                        or inside(hub.Entry.List(), x, y)
                    )
            end,
            Index = shared.Count,
            Layer = function(order)
                hub.Gui.DisplayOrder = order
            end,
            List = function()
                return shape(hub, hub.Dock and hub.Dock.Frame)
            end,
            Moved = function()
                if not hub.Closed then
                    hub.Dock:Place()
                end
            end,
            Window = function()
                return shape(hub, hub.Window and hub.Window.Frame)
            end,
        }
        table.insert(shared.List, hub.Entry)
        layers(shared)
        hub.Scope:Add(function()
            local at = table.find(shared.List, hub.Entry)
            if at then
                table.remove(shared.List, at)
            end
            layers(shared)
            Menus.Shifted(hub)
        end)
        hub.Scope:Connect(Env.Input.InputBegan, function(input)
            local kind = input.UserInputType
            if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
                clicked(hub, input)
            end
        end)
    end

    local function others(hub, name, early)
        local shared, list = store(), {}
        for _, entry in shared and hub.Entry and shared.List or {} do
            if entry ~= hub.Entry and (not early or entry.Index < hub.Entry.Index) then
                local area = ask(entry, name)
                if area then
                    table.insert(list, area)
                end
            end
        end
        return list
    end

    function Menus.Slip(hub, x, y, width, height)
        local list = others(hub, "Window")
        for turn = 0, 10 do
            local atX, atY = Surface.Clamp(hub, x + turn * step, y + turn * step, width, height)
            local free = true
            for _, area in list do
                if math.abs(area.X - atX) < step - 8 and math.abs(area.Y - atY) < step - 8 then
                    free = false
                    break
                end
            end
            if free then
                return turn * step
            end
        end
        return 0
    end

    function Menus.Stack(hub, x, y, width, height)
        local list, room = others(hub, "List", true), Surface.Area(hub)
        local function free(atX, atY)
            if atX < 6 or atY < 6 or atX + width > room.X - 6 or atY + height > room.Y - 6 then
                return false
            end
            for _, area in list do
                if
                    atX < area.X + area.W
                    and area.X < atX + width
                    and atY < area.Y + area.H
                    and area.Y < atY + height
                then
                    return false
                end
            end
            return true
        end
        if #list == 0 or free(x, y) then
            return x, y
        end
        for _, area in list do
            if free(x, area.Y + area.H + 6) then
                return x, area.Y + area.H + 6
            end
        end
        for _, area in list do
            if free(x, area.Y - height - 6) then
                return x, area.Y - height - 6
            end
        end
        for _, area in list do
            if free(area.X - width - 6, y) then
                return area.X - width - 6, y
            end
        end
        return x, y
    end

    return Menus
end

Modules.obsidian = function()
    local Controls = use("controls")
    local Fit = use("fit")
    local Env = use("env")
    local Hub = use("hub")
    local Icons = use("icons")
    local Pointer = use("pointer")
    local Safe = use("safe")
    local Scope = use("scope")
    local Section = use("section")
    local Surface = use("surface")
    local Theme = use("theme")
    local Toast = use("toast")
    local Util = use("util")
    local Level = use("level")

    local Obsidian = {}

    local function nothing() end

    local function quiet(names, target)
        for name in names:gmatch("%a+") do
            target[name] = nothing
        end
    end

    local function trim(text)
        return text:match("^%s*(.-)%s*$")
    end

    local function plain(text)
        text = tostring(text):gsub("<[/%a!][^<>]*>", "")
        return (text:gsub("&lt;", "<"):gsub("&gt;", ">"):gsub("&quot;", '"'):gsub("&apos;", "'"):gsub("&amp;", "&"))
    end

    local function named(...)
        for index = 1, select("#", ...) do
            local text = select(index, ...)
            if text ~= nil and tostring(text) ~= "" then
                return tostring(text)
            end
        end
        return " "
    end

    local function drop(list, thing)
        local at = table.find(list, thing)
        if at then
            table.remove(list, at)
        end
    end

    local function count(list)
        local total = 0
        for _ in list do
            total += 1
        end
        return total
    end

    local function cut(text, most)
        if #text <= most then
            return text
        end
        text = text:sub(1, most)
        for _ = 1, 3 do
            if utf8.len(text) then
                break
            end
            text = text:sub(1, -2)
        end
        return text
    end

    local function set(object, property, value)
        pcall(function()
            object[property] = value
        end)
    end

    local mouse = { MB1 = "MouseButton1", MB2 = "MouseButton2", MB3 = "MouseButton3" }
    local fromMouse = { MouseButton1 = "MB1", MouseButton2 = "MB2", MouseButton3 = "MB3" }
    local extras = {
        LAlt = "LeftAlt",
        RAlt = "RightAlt",
        LCtrl = "LeftControl",
        RCtrl = "RightControl",
        LShift = "LeftShift",
        RShift = "RightShift",
        Tab = "Tab",
        CapsLock = "CapsLock",
    }
    local modes = { "Always", "Toggle", "Hold" }
    local fromExtra = {}
    for short, name in extras do
        fromExtra[name] = short
    end

    local function keyCode(name)
        if type(name) ~= "string" or name == "" or name == "None" or name == "Unknown" then
            return nil
        end
        if mouse[name] then
            return Enum.UserInputType[mouse[name]]
        end
        local ok, code = pcall(function()
            return Enum.KeyCode[name]
        end)
        return ok and code or nil
    end

    local function keyName(value, bad)
        if typeof(value) == "EnumItem" then
            value = value.Name
        end
        if value == nil or value == "" or value == "None" then
            return "None"
        end
        value = fromMouse[value] or value
        return keyCode(value) and value or bad or "None"
    end

    local function modifiers(list)
        local good = {}
        for _, name in type(list) == "table" and list or {} do
            if typeof(name) == "EnumItem" then
                name = fromExtra[name.Name]
            end
            if extras[name] and not table.find(good, name) then
                table.insert(good, name)
            end
        end
        return good
    end

    local function inputName(input)
        local kind = input.UserInputType
        if kind == Enum.UserInputType.Keyboard then
            return input.KeyCode.Name
        end
        return fromMouse[kind.Name]
    end

    local function array(list)
        for key in list do
            if type(key) ~= "number" or key < 1 or key % 1 ~= 0 then
                return false
            end
        end
        return true
    end

    local function title(value)
        if typeof(value) == "Instance" or type(value) == "table" and type(value.Name) == "string" then
            return value.Name
        end
        return tostring(value)
    end

    local function divider(value)
        return type(value) == "table" and value.DropdownDivider == true
    end

    local parts = {
        Base = "TextButton",
        BoxHolder = "Frame",
        Button = "TextButton",
        Container = "Frame",
        Holder = "Frame",
        Label = "TextLabel",
        TextLabel = "TextLabel",
    }

    local function part(owner, name)
        if not parts[name] or rawget(owner, "Destroyed") then
            return nil
        end
        local object = Instance.new(parts[name])
        rawset(owner, name, object)
        return object
    end

    local made = 0
    local function fresh()
        made += 1
        return "Obsidian" .. made
    end

    local gone = { Kind = "gone", Text = "", Options = {} }

    local function views(hub)
        local list = { hub.Window.Results }
        for _, view in hub.Window.Pages do
            table.insert(list, view)
        end
        for dialog in hub.Boxes or {} do
            table.insert(list, dialog)
        end
        return list
    end

    local function discard(item)
        local hub = item.Hub
        item.Shown = false
        drop(hub.Order, item)
        if hub.Items[item.Id] == item then
            hub.Items[item.Id] = nil
        end
        local at = table.find(item.Place.Items, item)
        if at then
            item.Place.Items[at] = gone
        end
        for _, view in views(hub) do
            if view.Rows[item] then
                view.Rows[item]:Sweep()
                view.Rows[item] = nil
            end
        end
        hub:Signal("marks")
    end

    local Element = {}

    function Element:Forget()
        if self.Type == "Toggle" and self.Item and self.Item.Rest and not self.Hub.Pausing then
            self.Item.Rest = nil
        end
    end

    function Element:Seen()
        if not self.Wants then
            return false
        end
        if self.Owner then
            return self.Owner:Seen()
        end
        if self.Main then
            return self.Main:Seen()
        end
        return self.Group:Seen()
    end

    function Element:Muted()
        return self.Disabled or self.Owner ~= nil and self.Owner.Disabled
    end

    function Element:Stuck()
        if self.Disabled then
            return true
        end
        if self.Owner then
            return self.Owner:Stuck()
        end
        return self.Group:Stuck()
    end

    function Element:Settle()
        if self.Item then
            self.Item:Show(self:Seen() and not (self.Type == "Label" and #self.Addons > 0))
        end
        for _, addon in self.Addons do
            addon:Settle()
        end
        if self.Settings then
            self.Settings:Settle()
        end
        if self.SubButton then
            self.SubButton:Settle()
        end
    end

    function Element:Freeze()
        if self.Item then
            local stuck = self:Stuck()
            self.Item:SetTip(self.Tooltip or self.Hint)
            self.Item:Lock(stuck and named(self.DisabledTooltip and plain(self.DisabledTooltip), "Locked") or nil)
        end
        for _, addon in self.Addons do
            addon:Freeze()
        end
        if self.Settings then
            self.Settings:Freeze()
        end
    end

    function Element:SetText(text)
        self.Text = text
        if self.Type == "Label" then
            self.Item:SetText(text or "")
            for _, addon in self.Addons do
                addon.Item:SetText(named(plain(text or ""), addon.Title, addon.Idx))
            end
        elseif self.Type ~= "KeyPicker" or self.Owner.Type ~= "Label" then
            self.Item:SetText(named(plain(text or "")))
        end
    end

    function Element:SetVisible(shown)
        self.Wants = shown ~= false
        self:Settle()
    end

    function Element:SetDisabled(disabled)
        self.Blocked = disabled == true
        self:Freeze()
        for _, addon in self.Addons do
            if addon.Late and not self.Disabled then
                addon.Late = nil
                addon:Update()
            end
        end
        if self.Type == "Toggle" or self.Type == "Dropdown" then
            self.Library:UpdateDependencyBoxes()
        end
    end

    function Element:SetTooltip(text, disabled)
        self.Tooltip, self.DisabledTooltip = text, disabled or self.DisabledTooltip
        self:Freeze()
    end

    function Element:OnChanged(listener)
        self.Changed = listener
    end

    function Element:OnClick(listener)
        self.Clicked = listener
    end

    function Element:RunChanged()
        if self:Muted() then
            return
        end
        local library = self.Library
        if self.Type == "KeyPicker" then
            local codes = {}
            for _, name in self.Modifiers do
                table.insert(codes, Enum.KeyCode[extras[name]])
            end
            library:SafeCallback(self.ChangedCallback, keyCode(self.Now), codes)
            library:SafeCallback(self.Changed, keyCode(self.Now), codes)
            return
        end
        library:SafeCallback(self.Callback, self.Now)
        library:SafeCallback(self.Changed, self.Now)
    end

    local draws = {}

    function draws.Toggle(self, item)
        item.Value = self.Now and true or false
        item:Drive()
    end

    function draws.Slider(self, item)
        local options = item.Options
        options.Min, options.Max = self.Min, self.Max > self.Min and self.Max or self.Min + 1
        item.Value = math.clamp(self.Now, options.Min, options.Max)
    end

    function draws.Input(self, item)
        item.Value = tostring(self.Now)
    end

    function draws.ColorPicker(self, item)
        local hue, sat, vib = self.Now:ToHSV()
        if self.Hue ~= hue or self.Sat ~= sat or self.Vib ~= vib then
            self.Now = Color3.fromHSV(self.Hue, self.Sat, self.Vib)
        end
        item.Value = self.Now
        if item.Options.Alpha then
            item.Alpha = 1 - math.clamp(self.Transparency, 0, 1)
        end
    end

    function draws.KeyPicker(self, item)
        self.DisplayValue = #self.Modifiers > 0 and table.concat(self.Modifiers, " + ") .. " + " .. self.Now or self.Now
        item.Value = self.DisplayValue
        item.Mode = self.Mode ~= "Press" and self.Mode or nil
        self.Library.Follow(self)
    end

    function draws.Dropdown(self, item)
        if not self.Multi then
            item.Value = self.Now ~= nil and self.Marks[self.Now] or ""
            return
        end
        local shown = {}
        for _, label in item.Values do
            if self.Now and self.Now[self.Picks[label]] then
                table.insert(shown, label)
            end
        end
        item.Value = shown
    end

    function Element:Draw()
        local item, draw = self.Item, draws[self.Type]
        if not item or self.Hub.Closed or self.Destroyed then
            return
        end
        if draw then
            draw(self, item)
        end
        item:Refresh()
    end

    Element.Display = Element.Draw
    Element.UpdateColors = Element.Draw

    function Element:Update()
        self:Draw()
        if self.Type == "ColorPicker" then
            self:RunChanged()
        elseif self.Type == "KeyPicker" and self.SyncToggleState and not self.Owner.Disabled then
            local state = self:GetState()
            if self.Mode == "Hold" then
                self.Down = state or nil
            end
            if self.Owner.Value ~= state then
                self.Owner:SetValue(state)
            end
        end
    end

    local sets = {}

    function sets.Toggle(self, value)
        self.Now = value and true or false
        self:Forget()
        for _, addon in self.Addons do
            if addon.SyncToggleState then
                addon.Toggled = self.Now
            end
        end
        self:Draw()
        self.Library:UpdateDependencyBoxes()
        self:RunChanged()
    end

    function sets.Slider(self, value)
        value = tonumber(value)
        if not value or value ~= value or value == self.Now then
            return
        end
        self.Now = math.clamp(value, self.Min, math.max(self.Min, self.Max))
        self:Draw()
        self:RunChanged()
    end

    function sets.Input(self, text)
        text = text == nil and "" or tostring(text)
        local reset = tostring(self.EmptyReset or "---")
        if self.AllowEmpty == false and trim(text) == "" then
            text = reset
        end
        if tonumber(self.MaxLength) then
            text = cut(text, self.MaxLength)
        end
        if self.Numeric and text ~= "" and not tonumber(text) then
            text = self.Now
        end
        if
            type(self.VerifyValue) == "function"
            and text ~= reset
            and self.Library:SafeCallback(self.VerifyValue, text) ~= true
        then
            text = reset
        end
        self.Now = text
        self:Draw()
        self:RunChanged()
    end

    function sets.ColorPicker(self, value, transparency)
        if typeof(value) == "table" then
            value = Color3.fromHSV(value[1], value[2], value[3])
        end
        if typeof(value) ~= "Color3" then
            return
        end
        self.Transparency = self.Clear and tonumber(transparency) or 0
        self:SetHSVFromRGB(value)
        self.Now = value
        self:Update()
    end

    function sets.KeyPicker(self, value)
        if type(value) ~= "table" then
            value = { value }
        end
        self.Now = keyName(value[1], "Unknown")
        if type(value[3]) == "table" then
            self.Modifiers = modifiers(value[3])
        end
        if table.find(self.Modes, value[2]) then
            self.Mode = value[2]
        end
        self:Update()
        self:RunChanged()
    end

    function sets.Dropdown(self, value)
        if self.Multi then
            if value == "" or value == nil then
                value = {}
            elseif type(value) ~= "table" or self:Has(value) then
                value = { [value] = true }
            end
            local picked = {}
            for key, active in value do
                if type(active) ~= "boolean" or type(key) == "number" and not self:Has(key) and self:Has(active) then
                    picked[self:Match(active)] = true
                elseif active and self:Has(self:Match(key)) then
                    picked[self:Match(key)] = true
                end
            end
            self.Now = picked
        elseif self:Has(self:Match(value)) then
            self.Now = self:Match(value)
        elseif not value then
            self.Now = nil
        end
        self:Draw()
        self.Library:UpdateDependencyBoxes()
        self:RunChanged()
    end

    function Element:SetValue(...)
        local change = sets[self.Type]
        if change then
            change(self, ...)
        end
    end

    Element.SetValueRGB = Element.SetValue

    function Element:SetHSVFromRGB(color)
        self.Hue, self.Sat, self.Vib = color:ToHSV()
    end

    function Element:Round(value)
        local places = tonumber(self.Rounding) or 0
        if places <= 0 then
            return math.floor(value)
        end
        return tonumber(("%." .. math.floor(places) .. "f"):format(value)) or value
    end

    local takes = {}

    function takes.Toggle(self, item)
        self:SetValue(item.Value)
    end

    function takes.Slider(self, item)
        local value = math.clamp(self:Round(item.Value), self.Min, math.max(self.Min, self.Max))
        local same = value == self.Now
        self.Now = value
        self:Draw()
        if not same then
            self:RunChanged()
        end
    end

    function takes.Input(self, item)
        local text = item.Value
        if self.Finished and self.Watched then
            return
        end
        if text == self.Now or self.Numeric and text ~= "" and not tonumber(text) and tonumber(text .. "0") then
            return
        end
        self:SetValue(text)
    end

    function takes.ColorPicker(self, item)
        self.Now = item.Value
        self.Transparency = self.Clear and 1 - (item.Alpha or 1) or 0
        self:SetHSVFromRGB(self.Now)
        self:RunChanged()
    end

    function takes.Dropdown(self, item)
        if self.Multi then
            local left = {}
            for _, label in item.Value do
                left[self.Picks[label]] = true
            end
            local clicked = false
            for value in self.Marks do
                clicked = clicked or not self:Off(value) and left[value] ~= (self.Now[value] or nil)
            end
            if not clicked then
                self:Draw()
                return
            end
            local before = table.clone(self.Now)
            for value in self.Marks do
                if not self:Off(value) then
                    self.Now[value] = left[value]
                end
            end
            if next(self.Now) == nil and not self.AllowNull then
                self.Now = before
            end
        else
            local value = self.Picks[item.Value]
            if value == nil then
                if self.Now ~= nil and self:Off(self.Now) then
                    self:Draw()
                    return
                end
                if self.AllowNull then
                    self.Now = nil
                end
            elseif self:Off(value) then
                self:Draw()
                return
            else
                self.Now = value
            end
        end
        self:Draw()
        self.Library:UpdateDependencyBoxes()
        self:RunChanged()
    end

    function takes.KeyPicker(self, item)
        if item.Mode and item.Mode ~= self.Mode then
            if table.find(self.Modes, item.Mode) then
                self.Mode = item.Mode
            end
            self:Update()
            return
        end
        local name = keyName(item.Value)
        if not self:Allows(name) then
            self:Draw()
            return
        end
        local library, with = self.Library, {}
        if name ~= "None" then
            for short, code in extras do
                if code ~= name and library.Keys[code] then
                    table.insert(with, short)
                end
            end
        end
        self.Toggled = self.Owner.Type == "Toggle" and self.Owner.Value or false
        library.Chord, Env.Shared.EmberpineChord = nil, nil
        if fromExtra[name] then
            library.Chord = { Picker = self, Names = { fromExtra[name] }, Key = name, With = with }
            Env.Shared.EmberpineChord = library.Chord
            return
        end
        self:SetValue({ name, self.Mode, with })
    end

    function Element:Allows(name)
        local extra = fromExtra[name]
        if name == "None" then
            return true
        end
        local good, bad =
            extra and self.WhitelistedModifiers or self.Whitelisted,
            extra and self.BlacklistedModifiers or self.Blacklisted
        name = extra or name
        if type(good) == "table" and #good > 0 and not table.find(good, name) then
            return false
        end
        return not (type(bad) == "table" and table.find(bad, name))
    end

    function Element:Has(value)
        if value == nil or divider(value) then
            return false
        end
        if array(self.Values) then
            return table.find(self.Values, value) ~= nil
        end
        return self.Values[value] ~= nil
    end

    function Element:Match(value)
        if self.SpecialType and type(value) == "string" then
            for _, object in self.Values do
                if title(object) == value then
                    return object
                end
            end
        end
        return value
    end

    function Element:Off(value)
        local list = self.DisabledValues
        return table.find(list, value) ~= nil
            or self.Values[value] ~= nil and table.find(list, self.Values[value]) ~= nil
    end

    function Element:List()
        local values = self.Values
        local simple = array(values)
        local keys, first, last = {}, {}, {}
        for key in values do
            table.insert(keys, key)
        end
        table.sort(keys, function(a, b)
            if type(a) == type(b) and (type(a) == "number" or type(a) == "string") then
                return a < b
            end
            return tostring(a) < tostring(b)
        end)
        local format = self.FormatListValue or self.FormatValue
        self.Picks, self.Marks = {}, {}
        for _, key in keys do
            local raw = values[key]
            local value = key
            if simple then
                value = raw
            end
            if divider(raw) or self.Marks[value] then
                continue
            end
            local text
            if type(format) == "function" then
                local ok, given = pcall(format, raw)
                text = ok and given or nil
            end
            if text == nil then
                text = (self.SpecialType or typeof(raw) == "Instance") and title(raw) or tostring(raw)
                if self.SpecialType == "Player" and type(raw) ~= "string" then
                    local ok, other = pcall(function()
                        return raw.DisplayName
                    end)
                    if ok and other and other ~= text then
                        text = other .. " @" .. text
                    end
                end
            end
            local off = self:Off(value)
            text = named(plain(text)) .. (off and " (off)" or "")
            local label, copy = text, 1
            while self.Picks[label] ~= nil do
                copy += 1
                label = ("%s (%d)"):format(text, copy)
            end
            self.Picks[label], self.Marks[value] = value, label
            table.insert(off and not self.KeepDisabledValuePosition and last or first, label)
        end
        table.move(last, 1, #last, #first + 1, first)
        return first
    end

    function Element:Closed()
        local format = self.FormatDisplayValue
        if type(format) ~= "function" then
            if type(self.FormatValue) == "function" or type(self.FormatListValue) ~= "function" then
                return nil
            end
            format = title
        end
        local simple, parts = array(self.Values), {}
        if not self.Multi then
            local raw = self.Now
            if raw ~= nil and not simple then
                raw = self.Values[raw]
            end
            if raw == nil then
                return nil
            end
            return plain(format(title(raw)))
        end
        for _, label in self.Item.Values do
            local value = self.Picks[label]
            if value ~= nil and self.Now[value] then
                local raw = value
                if not simple then
                    raw = self.Values[value]
                end
                table.insert(parts, plain(format(raw)))
            end
        end
        return #parts > 0 and table.concat(parts, ", ") or nil
    end

    function Element:BuildDropdownList()
        if self.Item then
            self.Item.Values = self:List()
            self:Draw()
        end
    end

    function Element:SetValues(values)
        self.Values = type(values) == "table" and values or {}
        local changed = false
        if self.Multi then
            for value in table.clone(self.Now) do
                if not self:Has(value) then
                    self.Now[value] = nil
                    changed = true
                end
            end
        elseif self.Now ~= nil and not self:Has(self.Now) then
            self.Now = nil
            changed = true
        end
        self:BuildDropdownList()
        if changed then
            self.Library:UpdateDependencyBoxes()
            self:RunChanged()
        end
    end

    function Element:AddValues(values)
        if values == nil then
            return
        end
        if type(values) ~= "table" then
            values = { values }
        end
        local all = self.Values
        if array(all) then
            for _, value in values do
                table.insert(all, value)
            end
        else
            local simple = array(values)
            for key, value in values do
                if simple then
                    key = value
                end
                all[key] = value
            end
        end
        self:BuildDropdownList()
    end

    function Element:SetDisabledValues(values)
        self.DisabledValues = type(values) == "table" and values or {}
        self:BuildDropdownList()
    end

    function Element:AddDisabledValues(values)
        for _, value in type(values) == "table" and values or { values } do
            table.insert(self.DisabledValues, value)
        end
        self:BuildDropdownList()
    end

    function Element:GetActiveValues(number)
        local list = {}
        if self.Multi then
            for value in self.Now do
                table.insert(list, value)
            end
        elseif self.Now ~= nil then
            table.insert(list, self.Now)
        end
        return number == true and #list or list
    end

    function Element:Limit(low, high)
        self.Min, self.Max = low, high
        local value = math.clamp(self.Now, low, math.max(low, high))
        local changed = value ~= self.Now
        self.Now = value
        self:Draw()
        if changed then
            self:RunChanged()
        end
    end

    function Element:SetMin(value)
        value = tonumber(value)
        if value then
            self:Limit(value, self.Max)
        end
    end

    function Element:SetMax(value)
        value = tonumber(value)
        if value then
            self:Limit(self.Min, value)
        end
    end

    function Element:SetSuffix(text)
        self.Suffix = text
        self:Draw()
    end

    function Element:SetPrefix(text)
        self.Prefix = text
        self:Draw()
    end

    function Element:Ready()
        local keys = self.Library.Keys
        for _, name in self.Modifiers do
            if not keys[extras[name]] then
                return false
            end
        end
        return not (mouse[self.Now] and self.Hub.Open) and not Env.Input:GetFocusedTextBox() and not Env.Chatting()
    end

    function Element:GetState()
        if self.Mode == "Always" then
            return true
        elseif self.Mode == "Hold" then
            return self.Library.Keys[self.Now] == true
                and self:Ready()
                and not Env.Shared.EmberpineCapture
                and not self.Library.Chord
        end
        return self.Toggled == true
    end

    function Element:Strike()
        if self.Mode == "Hold" then
            self.Down = true
        else
            if self.Mode == "Toggle" then
                self.Toggled = not self.Toggled
            end
            self:DoClick(true)
        end
        self:Update()
    end

    function Element:DoClick(struck)
        local owner, library = self.Owner, self.Library
        if self.Type ~= "KeyPicker" or owner.Disabled or Env.Shared.EmberpineCapture then
            return
        end
        if self.Mode == "Press" then
            if self.Toggled and self.WaitForCallback == true then
                return
            end
            self.Toggled = true
        end
        library:SafeCallback(self.Callback, self.Toggled)
        library:SafeCallback(self.Clicked, self.Toggled)
        if owner.Func then
            library:SafeCallback(owner.Func, self.Toggled)
        end
        if
            library.ToggleKeybind == self
            and not (struck == true and self.Hub.Look.Key == self.Now and not mouse[self.Now] and #self.Modifiers == 0)
        then
            library:Toggle()
        end
        if self.Mode == "Press" then
            self.Toggled = false
        end
    end

    function Element:SetMenuVisibility(shown)
        self.MenuVisible = shown == true
    end

    function Element:Begin(item)
        self.Item = item
        item.Options.Quiet = true
        local take = takes[self.Type]
        if self.Type == "KeyPicker" then
            item.Again = function()
                if not self.Hub.Closed and not self.Destroyed and not self:Stuck() then
                    take(self, item)
                end
            end
        end
        if take then
            item:On(function()
                if self.Hub.Closed or self.Destroyed then
                    return
                end
                if self:Stuck() then
                    self:Draw()
                else
                    take(self, item)
                end
            end)
        end
        self:Draw()
        self:Settle()
        self:Freeze()
        return self
    end

    function Element:Shelve(shelf)
        self.Shelf = shelf
        if self.Idx ~= nil then
            shelf[self.Idx] = self
        elseif shelf == self.Library.Labels or shelf == self.Library.Buttons then
            table.insert(shelf, self)
        end
        return self
    end

    function Element:Destroy()
        if self.Destroyed then
            return
        end
        self.Destroyed = true
        for _, addon in table.clone(self.Addons) do
            addon:Destroy()
        end
        if self.Settings then
            self.Settings:Destroy()
        end
        if self.SubButton then
            self.SubButton:Destroy()
        end
        if self.Main then
            self.Main.SubButton = nil
        end
        local owner, shelf = self.Owner, self.Shelf
        drop(owner and owner.Addons or self.Group.Elements, self)
        drop(self.Library.Pickers, self)
        if shelf and self.Idx ~= nil then
            if shelf[self.Idx] == self then
                shelf[self.Idx] = nil
            end
        elseif shelf then
            drop(shelf, self)
        end
        if self.Item then
            discard(self.Item)
        end
        if self.Object and self.Type ~= "UIPassthrough" then
            self.Object:Destroy()
        end
        if owner and not owner.Destroyed then
            owner:Settle()
        end
    end

    function Element:Caption(info)
        if self.Type == "Label" then
            return named(plain(self.Text), info.Text, info.Title)
        end
        return nil
    end

    function Element:AddKeyPicker(idx, info)
        if self.Destroyed then
            return nil
        end
        info = info or {}
        local picker = self.Group:Make("KeyPicker", idx, info, self)
        picker.Now = keyName(info.Default)
        picker.Modifiers = modifiers(info.DefaultModifiers)
        picker.Modes = {}
        for _, mode in type(info.Modes) == "table" and info.Modes or {} do
            if table.find(modes, mode) then
                table.insert(picker.Modes, mode)
            end
        end
        if #picker.Modes == 0 then
            picker.Modes = table.clone(modes)
        end
        picker.Mode = info.Mode or "Toggle"
        if self.Func or info.Mode == "Press" then
            picker.Mode, picker.Modes, picker.SyncToggleState = "Press", { "Press" }, false
        elseif not table.find(modes, picker.Mode) then
            picker.Mode = "Toggle"
        end
        picker.SyncToggleState = picker.SyncToggleState == true and self.Type == "Toggle"
        if picker.SyncToggleState then
            picker.Modes = { "Toggle", "Hold" }
            picker.Mode = picker.Mode == "Always" and "Toggle" or picker.Mode
        end
        picker.Toggled = picker.SyncToggleState and self.Now or false
        picker.NoUI = info.NoUI == true
        picker.MenuVisible = not picker.NoUI
        picker.Text = info.Text or "KeyPicker"
        picker.Default, picker.DefaultModifiers = picker.Now, table.clone(picker.Modifiers)
        table.insert(self.Library.Pickers, picker)
        picker:Begin(self.Group.Section:Key({
            Id = fresh(),
            Save = false,
            Text = self:Caption(info) or named(info.Text and plain(info.Text), plain(named(self.Text, idx)) .. " Key"),
        }))
        picker:Shelve(self.Library.Options)
        self:Settle()
        return self
    end

    function Element:AddColorPicker(idx, info)
        if self.Destroyed then
            return nil
        end
        info = info or {}
        local picker = self.Group:Make("ColorPicker", idx, info, self)
        picker.Now = typeof(info.Default) == "Color3" and info.Default or Color3.new(1, 1, 1)
        picker.Default = picker.Now
        picker.Clear = tonumber(info.Transparency) ~= nil
        picker.Transparency = picker.Clear and tonumber(info.Transparency) or 0
        picker:SetHSVFromRGB(picker.Now)
        picker:Begin(self.Group.Section:Color({
            Alpha = picker.Clear and 1 - picker.Transparency or nil,
            Default = picker.Now,
            Id = fresh(),
            Save = false,
            Text = self:Caption(info)
                or named(info.Title and plain(info.Title), plain(named(self.Text, idx)) .. " Color"),
        }))
        picker:Shelve(self.Library.Options)
        self:Settle()
        return self
    end

    function Element:SetHeight(height)
        height = tonumber(height)
        if height and height > 0 then
            self.Height = height
            self.Item.Options.Height = height
            self.Item:Refresh()
        end
    end

    function Element:SetInstance(object)
        self.Instance, self.Object = object, object
        self.Item.Options.Object = object
        self.Item:Refresh()
    end

    function Element:SetImage(image)
        local icon = self.Library:GetCustomIcon(image)
        if icon and self.Object then
            self.Image = icon.Url
            set(self.Object, "Image", icon.Url)
        end
    end

    for method, property in
        {
            SetColor = "ImageColor3",
            SetRectOffset = "ImageRectOffset",
            SetRectSize = "ImageRectSize",
            SetScaleType = "ScaleType",
            SetTransparency = "ImageTransparency",
        }
    do
        local field = method:sub(4)
        Element[method] = function(self, value)
            if self.Object then
                self[field] = value
                set(self.Object, property, value)
            end
        end
    end

    quiet("SetIcon SetValueImages AddValueImages SetDragSelect RecalculateListSize RefreshPool", Element)

    local View = {}

    function View:Middle()
        return self.Object:GetPivot().Position
    end

    function View:Focus()
        local object = self.Object
        if not object then
            return
        end
        local size = object:IsA("Model") and object:GetExtentsSize() or object.Size
        local away = size.Magnitude / 2 / math.sin(math.rad(self.Camera.FieldOfView / 2)) * 1.05
        local middle = self:Middle()
        self.Camera.CFrame = CFrame.lookAt(middle + Vector3.new(0.5, 0.35, 0.8).Unit * away, middle)
    end

    function View:SetObject(object, clone)
        if typeof(object) ~= "Instance" then
            return
        end
        if clone then
            local before = object.Archivable
            object.Archivable = true
            local copy = object:Clone()
            object.Archivable = before
            object = copy
        end
        if self.Object and self.Object ~= object then
            self.Object:Destroy()
        end
        self.Object = object
        object.Parent = self.Frame
    end

    function View:SetCamera(camera)
        if typeof(camera) == "Instance" and camera:IsA("Camera") then
            self.Camera = camera
            self.Frame.CurrentCamera = camera
        end
    end

    function View:SetCameraCFrame(frame)
        self.Camera.CFrame = frame
    end

    function View:GetCameraCFrame()
        return self.Camera.CFrame
    end

    function View:Rotate(yaw, pitch)
        if not self.Object then
            return
        end
        local middle = self:Middle()
        local offset = self.Camera.CFrame.Position - middle
        local away = offset.Magnitude
        if away == 0 then
            return
        end
        local turn = math.atan2(offset.X, offset.Z) + math.rad(yaw or 0)
        local tilt = math.clamp(math.asin(math.clamp(offset.Y / away, -1, 1)) - math.rad(pitch or 0), -1.5, 1.5)
        local flat = math.cos(tilt) * away
        self.Camera.CFrame = CFrame.lookAt(
            middle + Vector3.new(math.sin(turn) * flat, math.sin(tilt) * away, math.cos(turn) * flat),
            middle
        )
    end

    function View:GetDistance()
        return self.Object and (self.Camera.CFrame.Position - self:Middle()).Magnitude or 0
    end

    function View:SetDistance(away)
        if not self.Object or type(away) ~= "number" or away <= 0 then
            return
        end
        local middle = self:Middle()
        local offset = self.Camera.CFrame.Position - middle
        local way = offset.Magnitude > 0 and offset.Unit or Vector3.new(0, 0, 1)
        self.Camera.CFrame = CFrame.lookAt(middle + way * away, middle)
    end

    function View:Zoom(amount)
        self:SetDistance(math.max(0.1, self:GetDistance() - (tonumber(amount) or 0)))
    end

    function View:LookAt(target)
        if target or self.Object then
            self.Camera.CFrame = CFrame.lookAt(self.Camera.CFrame.Position, target or self:Middle())
        end
    end

    function View:SetFieldOfView(angle)
        self.Camera.FieldOfView = math.clamp(tonumber(angle) or 70, 1, 120)
    end

    function View:SetInteractive(on)
        self.Interactive = on == true
        self.Frame.Active = self.Interactive
    end

    local Clip = {}

    function Clip:SetVideo(video)
        self.Video = video
    end

    function Clip:SetLooped(on)
        self.Looped = on
    end

    function Clip:SetVolume(volume)
        self.Volume = volume
    end

    function Clip:SetPlaying(on)
        self.Playing = on
    end

    function Clip:Play()
        self.Playing = true
    end

    function Clip:Pause()
        self.Playing = false
    end

    function Clip:SetHeight(height)
        self.Height = height
    end

    local kinds = { Viewport = View, Video = Clip }
    local live = { Disabled = true, Value = true, Visible = true }

    local shape = {
        __index = function(self, key)
            if key == "Value" then
                return rawget(self, "Now")
            elseif key == "Disabled" then
                return rawget(self, "Blocked")
            elseif key == "Visible" then
                return self:Seen()
            end
            local kind = kinds[rawget(self, "Type")]
            local found = kind and kind[key]
            if found == nil then
                found = Element[key]
            end
            if found == nil then
                return part(self, key)
            end
            return found
        end,
        __newindex = function(self, key, value)
            if key == "Value" then
                rawset(self, "Now", value)
                if self.Type == "ColorPicker" and typeof(value) == "Color3" then
                    self:SetHSVFromRGB(value)
                end
                self:Forget()
                self:Draw()
            elseif key == "Disabled" then
                self:SetDisabled(value)
            elseif key == "Visible" then
                self:SetVisible(value)
            else
                rawset(self, key, value)
            end
        end,
    }

    local Group = {}

    function Group:Seen()
        return self.Visible ~= false
            and (self.Owner == nil or self.Owner:Seen())
            and (self.Parent == nil or self.Parent:Seen())
    end

    function Group:Stuck()
        return self.Owner ~= nil and self.Owner:Stuck() or self.Parent ~= nil and self.Parent:Stuck()
    end

    function Group:Settle()
        if self.Boxed then
            local hidden = self.Lazy == true or not self:Seen()
            if self.Away ~= hidden then
                self.Away = hidden
                self:Place()
            end
        end
        for _, element in self.Elements do
            element:Settle()
        end
        for _, inner in self.Inner do
            inner:Settle()
        end
    end

    function Group:Place()
        local section, tab, hub = self.Section, self.Tab, self.Hub
        local list = tab.Tab.Sections
        section.Title = not self.Away and self.Heading or nil
        if self.Away then
            drop(list, section)
        elseif not table.find(list, section) then
            local at = 1
            for _, other in self.Top and {} or tab.Groups do
                if other == self then
                    break
                end
                at = (table.find(list, other.Section) or at - 1) + 1
            end
            table.insert(list, at, section)
        end
        hub:Signal("titles")
        hub:Signal("content")
        self:Cover()
    end

    function Group:Cover()
        local section, hub = self.Section, self.Hub
        local view = hub.Window.Pages[self.Tab.Tab]
        if not view or hub.Closed then
            return
        end
        local card, waiting
        for _, item in section.Items do
            local scope = item ~= gone and view.Rows[item]
            if scope then
                for object in scope.Made do
                    if object.Parent and not scope.Made[object.Parent] and object:IsA("GuiObject") then
                        card = object.Parent.Parent
                    end
                end
            elseif item ~= gone then
                waiting = true
            end
            if card then
                break
            end
        end
        if card then
            card.Visible = not self.Away
            if self.Top then
                Safe.Put(card, "LayoutOrder", -1)
            end
        elseif waiting and not self.Waiting and (view.Done[section] or hub.Open and view.Frame.Visible) then
            self.Waiting = true
            task.delay(0.1, function()
                self.Waiting = nil
                self:Cover()
            end)
        end
    end

    function Group:Freeze()
        for _, element in self.Elements do
            element:Freeze()
        end
        for _, inner in self.Inner do
            inner:Freeze()
        end
    end

    function Group:Make(kind, idx, info, owner)
        local library = self.Library
        local element = setmetatable({}, shape)
        for name, value in info do
            if type(name) == "string" and not live[name] and Element[name] == nil then
                rawset(element, name, value)
            end
        end
        for name, value in
            {
                Addons = {},
                Blocked = info.Disabled == true,
                Callback = info.Callback or nothing,
                Changed = info.Changed or nothing,
                Clicked = info.Clicked or nothing,
                Destroyed = false,
                Group = self,
                Hub = self.Hub,
                Library = library,
                Type = kind,
                Wants = info.Visible ~= false,
            }
        do
            rawset(element, name, value)
        end
        element.Idx, element.Owner = idx, owner
        if info.Risky then
            element.Risky = true
        end
        table.insert(owner and owner.Addons or self.Elements, element)
        if self.Lazy then
            self.Lazy = nil
            self:Settle()
        end
        return element
    end

    local function split(idx, info)
        if type(idx) == "table" then
            return idx.Idx or idx.Id, idx
        end
        return idx, type(info) == "table" and info or {}
    end

    local function common(element, info)
        element.Text = named(info.Text, element.Idx)
        return {
            Id = fresh(),
            Risk = info.Risky and "The script's maker marked this as risky." or nil,
            Save = false,
            Text = named(plain(info.Text == nil and element.Idx or info.Text)),
        }
    end

    function Group:AddToggle(idx, info)
        idx, info = split(idx, info)
        local element = self:Make("Toggle", idx, info)
        local options = common(element, info)
        element.Now = info.Default and true or false
        element.Default = element.Now
        options.Default = element.Now
        options.Listed = info.Listed ~= false and not self.Loose
        local item = self.Section:Toggle(options)
        if item.Rest then
            element.Now = false
        end
        element:Begin(item)
        return element:Shelve(self.Library.Toggles)
    end

    Group.AddCheckbox = Group.AddToggle

    function Group:AddSlider(idx, info)
        idx, info = split(idx, info)
        local element = self:Make("Slider", idx, info)
        local options = common(element, info)
        local low, high = tonumber(info.Min) or 0, tonumber(info.Max) or 100
        element.Min, element.Max = low, high
        element.Rounding, element.Prefix, element.Suffix =
            tonumber(info.Rounding) or 0, info.Prefix or "", info.Suffix or ""
        element.Now = tonumber(info.Default) or low
        element.Default = element.Now
        options.Min, options.Max = low, high > low and high or low + 1
        options.Step = 1e-9
        options.Format = function(value)
            if value == math.clamp(element.Now, element.Item.Options.Min, element.Item.Options.Max) then
                value = element.Now
            else
                value = element:Round(value)
            end
            if type(element.FormatDisplayValue) == "function" then
                local ok, text = pcall(element.FormatDisplayValue, element, value)
                if ok and text then
                    return plain(text)
                end
            end
            return plain((element.Prefix or "") .. Util.Commas(value) .. (element.Suffix or ""))
        end
        element:Begin(self.Section:Slider(options))
        return element:Shelve(self.Library.Options)
    end

    local function people(all, leaving)
        local list = {}
        for _, player in Env.Players:GetPlayers() do
            if player ~= leaving and (all or player ~= Env.Player) then
                table.insert(list, player)
            end
        end
        table.sort(list, function(a, b)
            return a.Name:lower() < b.Name:lower()
        end)
        return list
    end

    local crews
    local function teams()
        local list = {}
        pcall(function()
            crews = crews or Env.Service("Teams")
            list = crews:GetTeams()
            table.sort(list, function(a, b)
                return a.Name:lower() < b.Name:lower()
            end)
        end)
        return list
    end

    function Group:AddDropdown(idx, info)
        idx, info = split(idx, info)
        local element = self:Make("Dropdown", idx, info)
        local options = common(element, info)
        element.Multi, element.AllowNull = info.Multi == true, info.AllowNull == true
        element.DisabledValues = type(info.DisabledValues) == "table" and info.DisabledValues or {}
        element.Values = type(info.Values) == "table" and info.Values or {}
        if info.SpecialType == "Player" then
            element.Values, element.AllowNull = people(info.ExcludeLocalPlayer ~= true), true
        elseif info.SpecialType == "Team" then
            element.Values, element.AllowNull = teams(), true
        end
        local start, resolved = info.Default, {}
        if type(start) == "table" then
            for _, value in start do
                if element:Has(element:Match(value)) then
                    table.insert(resolved, element:Match(value))
                end
            end
        elseif type(start) == "number" and element.Values[start] ~= nil then
            if not divider(element.Values[start]) then
                if array(element.Values) then
                    start = element.Values[start]
                end
                table.insert(resolved, start)
            end
        elseif element:Has(element:Match(start)) then
            table.insert(resolved, element:Match(start))
        end
        if element.Multi then
            element.Now = {}
            for _, value in resolved do
                element.Now[value] = true
            end
        else
            element.Now = resolved[1]
        end
        element.Default, element.DefaultValues = resolved, element.Values
        options.Many, options.Optional = element.Multi, true
        options.Values = element:List()
        options.Display = function()
            return element.Item and element:Closed()
        end
        element:Begin(self.Section:Pick(options))
        return element:Shelve(self.Library.Options)
    end

    function Group:AddInput(idx, info)
        idx, info = split(idx, info)
        local element = self:Make("Input", idx, info)
        local options = common(element, info)
        element.Finished = info.Finished == true or type(info.VerifyValue) == "function"
        element.Now = info.Default == nil and "" or tostring(info.Default)
        options.Default = ""
        options.Empty = info.Placeholder and plain(info.Placeholder)
        options.Live = not element.Finished
        options.Max = math.huge
        element:Begin(self.Section:Text(options))
        element.Default = element.Now
        if type(element.VerifyValue) == "function" then
            local reset = tostring(element.EmptyReset or "---")
            if element.Now ~= reset and self.Library:SafeCallback(element.VerifyValue, element.Now) ~= true then
                element:SetValue(reset)
                element.Default = reset
            end
        end
        return element:Shelve(self.Library.Options)
    end

    function Group:AddLabel(first, second, third)
        local idx, info
        if type(first) == "table" then
            idx, info = first.Idx, first
        elseif type(second) == "table" then
            idx, info = first, second
        else
            idx, info = third, { Text = first, DoesWrap = second }
        end
        local element = self:Make("Label", idx, info)
        element.Text = tostring(info.Text or "")
        element:Begin(self.Section:Label({ Text = element.Text }))
        return element:Shelve(self.Library.Labels)
    end

    function Group:AddButton(first, second, third)
        local idx, info
        if type(first) == "table" then
            idx, info = first.Idx, first
        elseif type(second) == "table" then
            idx, info = first, second
        else
            idx, info = third, { Text = first, Func = second }
        end
        local element = self:Make("Button", idx, info)
        element.Text = named(info.Text, idx)
        element.Func = info.Func or info.Callback or nothing
        element.Hint = info.DoubleClick and "Hold it down to confirm." or nil
        element:Begin(self.Section:Button({
            Confirm = info.DoubleClick == true or nil,
            Pressed = function()
                if not element.Disabled then
                    self.Library:SafeCallback(element.Func)
                end
            end,
            Style = info.Risky and "danger" or nil,
            Text = named(plain(element.Text)),
        }))
        return element:Shelve(self.Library.Buttons)
    end

    function Element:AddButton(...)
        local other = self.Group:AddButton(...)
        if other and not self.Item.Half then
            self.Item.Half, other.Item.Half = 1, 2
            self.SubButton, other.Main = other, self
            self.Item:Refresh()
            other:Settle()
        end
        return other
    end

    function Element:AddSettings()
        if self.Destroyed then
            return nil
        end
        if not self.Settings or self.Settings.Destroyed then
            self.Settings = self.Group:Within({ Owner = self, Type = "Settings" })
            self.Settings.Parent = nil
            quiet("SetWidth Open Close Toggle Update", self.Settings)
        end
        return self.Settings
    end

    function Group:AddDivider(info)
        local text = type(info) == "table" and info.Text or type(info) == "string" and info or nil
        local element = self:Make("Divider", nil, {})
        element.Text = text
        return element:Begin(self.Section:Divider({ Text = text and plain(text) or nil }))
    end

    function Group:Frame(kind, idx, info, height, object)
        local element = self:Make(kind, idx, info)
        element.Height = tonumber(info.Height) or height
        if object ~= nil then
            element.Object = object
        end
        return element
    end

    function Group:AddImage(idx, info)
        idx, info = split(idx, info)
        local object = Instance.new("ImageLabel")
        local element = self:Frame("Image", idx, info, 200, object)
        Safe.Put(object, "BackgroundTransparency", 1)
        object.BorderSizePixel = 0
        object.ScaleType = Enum.ScaleType.Fit
        object.Size = UDim2.fromScale(1, 1)
        element.Color = info.Color or Color3.new(1, 1, 1)
        element.Transparency = tonumber(info.Transparency) or 0
        element:SetImage(info.Image)
        for method, value in
            {
                SetColor = info.Color,
                SetRectOffset = info.RectOffset,
                SetRectSize = info.RectSize,
                SetScaleType = info.ScaleType,
                SetTransparency = info.Transparency,
            }
        do
            element[method](element, value)
        end
        element:Begin(self.Section:Custom({ Height = element.Height, Object = object }))
        return element:Shelve(self.Library.Options)
    end

    function Group:AddViewport(idx, info)
        idx, info = split(idx, info)
        local frame = Instance.new("ViewportFrame")
        Safe.Put(frame, "BackgroundTransparency", 1)
        frame.BorderSizePixel = 0
        frame.Size = UDim2.fromScale(1, 1)
        local element = self:Frame("Viewport", idx, info, 200)
        element.Object, element.Frame = nil, frame
        element.Camera = typeof(info.Camera) == "Instance" and info.Camera or Instance.new("Camera")
        if not element.Camera.Parent then
            element.Camera.Parent = frame
        end
        element:SetCamera(element.Camera)
        element:SetInteractive(info.Interactive)
        if typeof(info.Object) == "Instance" then
            element:SetObject(info.Object, info.Clone ~= false)
            if info.AutoFocus ~= false then
                pcall(element.Focus, element)
            end
        end
        local last
        Pointer.Drag(self.Hub.Scope, frame, {
            Start = function(input)
                last = input.Position
                return element.Interactive == true and not element.Destroyed
            end,
            Move = function(input)
                local gap = input.Position - last
                last = input.Position
                element:Rotate(-gap.X * 0.5, -gap.Y * 0.5)
            end,
        })
        local page
        local function leave()
            if page then
                page.ScrollingEnabled = true
                page = nil
            end
        end
        local scope = self.Hub.Scope
        scope:Connect(frame.MouseEnter, function()
            leave()
            page = element.Interactive == true and frame:FindFirstAncestorWhichIsA("ScrollingFrame") or nil
            if page then
                page.ScrollingEnabled = false
            end
        end)
        scope:Connect(frame.MouseLeave, leave)
        scope:Connect(frame.Destroying, leave)
        local function wheel(input)
            if element.Interactive == true and input.UserInputType == Enum.UserInputType.MouseWheel then
                element:Zoom(input.Position.Z * 2)
            end
        end
        scope:Connect(frame.InputBegan, wheel)
        scope:Connect(frame.InputChanged, wheel)
        element:Begin(self.Section:Custom({ Height = element.Height, Object = frame }))
        return element:Shelve(self.Library.Options)
    end

    function Group:AddUIPassthrough(idx, info)
        idx, info = split(idx, info)
        local element = self:Frame("UIPassthrough", idx, info, 24, info.Instance)
        element:Begin(self.Section:Custom({ Height = element.Height, Object = info.Instance }))
        return element:Shelve(self.Library.Options)
    end

    function Group:AddVideo(idx, info)
        idx, info = split(idx, info)
        local element = self:Frame("Video", idx, info, 200)
        element.Playing, element.Looped, element.Volume =
            info.Playing == true, info.Looped == true, tonumber(info.Volume) or 1
        element:Begin(self.Section:Label({ Text = "Videos are not supported here." }))
        return element:Shelve(self.Library.Options)
    end

    local groupShape = {
        __index = function(self, key)
            if key == "Collapsed" then
                return self.Section.Closed == true
            elseif key == "Container" and not rawget(self, "Destroyed") then
                local frame = Instance.new("Frame")
                Safe.Put(frame, "AutomaticSize", Enum.AutomaticSize.Y)
                Safe.Put(frame, "BackgroundTransparency", 1)
                frame.Size = UDim2.fromScale(1, 0)
                local list = Instance.new("UIListLayout")
                list.Padding = UDim.new(0, 8)
                list.SortOrder = Enum.SortOrder.LayoutOrder
                list.Parent = frame
                rawset(self, "Container", frame)
                self:Make("Custom", nil, {}):Begin(self.Section:Custom({ Object = frame }))
                return frame
            end
            local found = Group[key]
            if found == nil then
                return part(self, key)
            end
            return found
        end,
    }

    local function newGroup(fields)
        fields.DependencyBoxes = {}
        fields.Destroyed = false
        fields.Elements = {}
        fields.Inner = {}
        if fields.Visible == nil then
            fields.Visible = true
        end
        return setmetatable(fields, groupShape)
    end

    function Group:Within(fields)
        fields.Hub, fields.Library, fields.Section, fields.Tab = self.Hub, self.Library, self.Section, self.Tab
        fields.Loose, fields.Parent = self.Loose, self
        local group = newGroup(fields)
        if not fields.Owner then
            table.insert(self.Inner, group)
        end
        return group
    end

    function Group:AddDependencyBox()
        local box = self:Within({ Dependencies = {}, Type = "DependencyBox", Visible = false })
        table.insert(self.DependencyBoxes, box)
        table.insert(self.Library.DependencyBoxes, box)
        return box
    end

    Group.AddDependencyGroupbox = Group.AddDependencyBox

    function Group:Update()
        if not self.Dependencies then
            return
        end
        local open = true
        for _, need in self.Dependencies do
            local element, wanted = need[1], need[2]
            local value = element.Value
            if element.Disabled then
                open = false
            elseif element.Type == "Toggle" then
                open = open and value == wanted
            elseif element.Type == "Dropdown" then
                if element.Multi then
                    open = open and value[wanted] == true
                else
                    open = open and value == wanted
                end
            end
        end
        if self.Visible ~= open then
            self.Visible = open
            self:Settle()
        end
    end

    function Group:SetupDependencies(needs)
        for _, need in needs do
            if type(need) ~= "table" or need[1] == nil or need[2] == nil then
                Level.Fail("Emberpine: each dependency needs a control and a value, like { Toggles.Farm, true }")
            end
        end
        self.Dependencies = needs
        self:Update()
    end

    function Group:AddTabbox(info)
        info = type(info) == "table" and info or { Name = info }
        return self.Tab:Tabbox(info, self.Section.Side == "right" and 2 or 1, self)
    end

    function Group:SetCollapsed(closed)
        if self.Fixed ~= true then
            self.Section:Collapse(closed == true)
        end
    end

    function Group:ToggleCollapsed()
        self:SetCollapsed(not self.Collapsed)
    end

    function Group:SetVisible(shown)
        self.Visible = shown ~= false
        self:Settle()
    end

    function Group:Hide()
        if self.Tabbox then
            return
        end
        self:SetVisible(false)
    end

    function Group:Show()
        if self.Tabbox then
            self.Tabbox.ActiveTab = self
            self.Section:Collapse(false)
            return
        end
        self:SetVisible(true)
    end

    function Group:SetDescription(text)
        self.Description = text
        local shown = text ~= nil and text ~= ""
        if not self.Note then
            if not shown then
                return
            end
            self.Note = self:Make("Label", nil, {})
            self.Note:Begin(self.Section:Label({ Text = "" }))
        end
        self.Note:SetText(text or "")
        self.Note:SetVisible(shown)
    end

    function Group:Destroy()
        if self.Destroyed then
            return
        end
        for _, element in table.clone(self.Elements) do
            element:Destroy()
        end
        for _, inner in table.clone(self.Inner) do
            inner:Destroy()
        end
        self.Visible = false
        self:Settle()
        self.Destroyed = true
        drop(self.Library.DependencyBoxes, self)
        if self.Parent then
            drop(self.Parent.Inner, self)
            drop(self.Parent.DependencyBoxes, self)
        end
        if self.Boxed then
            drop(self.Tab.Groups, self)
            for name, group in self.Tab.Groupboxes do
                if group == self then
                    self.Tab.Groupboxes[name] = nil
                end
            end
        end
    end

    local adders = {}
    for name, run in Group do
        if name:sub(1, 3) == "Add" then
            adders[name] = function(self, ...)
                if self.Destroyed then
                    return nil
                end
                return run(self, ...)
            end
        end
    end
    for name, run in adders do
        Group[name] = run
    end

    quiet(
        "Resize SetMaxHeight AddBlank SetPoppedOut TogglePoppedOut RefreshPopOutPlaceholder SetMaxPopOutHeight SetPopOutWidth UpdateCorners RefreshBoxHolderLayout",
        Group
    )

    local function loose(hub, library, name)
        local tab = { Hub = hub, Name = name, Pages = {}, Sections = {} }
        local section = setmetatable({ Folds = false, Hub = hub, Items = {}, Tab = tab }, Section)
        return newGroup({ Hub = hub, Library = library, Loose = true, Section = section })
    end

    local Tab = {}

    function Tab:Box(title, side, fields)
        fields = fields or {}
        title = title ~= nil and trim(plain(title)) or ""
        fields.Boxed, fields.Hub, fields.Library, fields.Tab = true, self.Hub, self.Library, self
        fields.Section = self.Tab:Section(title ~= "" and title or nil, side, { Folds = fields.Fixed ~= true })
        fields.Away, fields.Heading = false, fields.Section.Title
        local group = newGroup(fields)
        table.insert(self.Groups, group)
        if fields.Parent then
            table.insert(fields.Parent.Inner, group)
        end
        group:Settle()
        return group
    end

    local function sideOf(side)
        side = type(side) == "string" and side:lower() or side
        return (side == 2 or side == "right") and "Right" or "Left"
    end

    function Tab:AddGroupbox(info)
        info = type(info) == "table" and info or { Name = info }
        local name = info.Name or info.Title or "Groupbox"
        local group = self:Box(
            name,
            sideOf(info.Side),
            { Fixed = info.DisableCollapsing == true, Name = name, Type = "Groupbox" }
        )
        self.Groupboxes[name] = group
        if info.Description then
            group:SetDescription(info.Description)
        end
        if info.Visible == false then
            group:Hide()
        end
        if info.Collapsed == true then
            group:SetCollapsed(true)
        end
        return group
    end

    local function boxed(side)
        return function(self, name, icon, shown, closed, fixed)
            return self:AddGroupbox({
                Collapsed = closed,
                DisableCollapsing = fixed,
                IconName = icon,
                Name = name,
                Side = side,
                Visible = shown,
            })
        end
    end

    Tab.AddLeftGroupbox = boxed(1)
    Tab.AddRightGroupbox = boxed(2)

    function Tab:Tabbox(info, side, parent)
        local tab = self
        local box = {
            Destroyed = false,
            MaxHeight = info.MaxHeight,
            Name = info.Name,
            Tabs = {},
            Type = "Tabbox",
            Visible = true,
        }
        local total = 0
        function box:AddTab(name)
            if self.Destroyed then
                return nil
            end
            total += 1
            name = name ~= nil and trim(tostring(name)) ~= "" and name or tostring(total)
            local group =
                tab:Box(name, sideOf(side), { Name = name, Parent = parent, Tabbox = self, Type = "TabboxTab" })
            self.Tabs[name] = group
            self.ActiveTab = self.ActiveTab or group
            return group
        end
        function box:Destroy()
            self.Destroyed = true
            for _, group in self.Tabs do
                group:Destroy()
            end
            for name, other in tab.Tabboxes do
                if other == self then
                    tab.Tabboxes[name] = nil
                end
            end
        end
        quiet(
            "Resize SetMaxHeight UpdateCorners SetPoppedOut TogglePoppedOut RefreshPopOutPlaceholder SetMaxPopOutHeight SetPopOutWidth",
            box
        )
        if info.Name then
            self.Tabboxes[info.Name] = box
        else
            table.insert(self.Tabboxes, box)
        end
        Level.Wrap(box)
        return box
    end

    function Tab:AddTabbox(info)
        info = type(info) == "table" and info or { Name = info }
        return self:Tabbox(info, info.Side)
    end

    function Tab:AddLeftTabbox(name)
        return self:Tabbox({ Name = name }, 1)
    end

    function Tab:AddRightTabbox(name)
        return self:Tabbox({ Name = name }, 2)
    end

    local tabShape = {}

    local function newTab(window, hubTab, fields)
        for name, value in
            {
                DependencyGroupboxes = {},
                Destroyed = false,
                Groupboxes = {},
                Groups = {},
                Hub = window.Library.Hub,
                Library = window.Library,
                Listed = true,
                Sides = {},
                SubTabCount = 0,
                SubTabs = {},
                Tab = hubTab,
                Tabboxes = {},
                WarningBox = { IsNormal = false, LockSize = false, Text = "", Title = "Warning", Visible = false },
                Window = window,
            }
        do
            fields[name] = value
        end
        return setmetatable(fields, tabShape)
    end

    local function tabInfo(...)
        local first, icon, about, order = ...
        if type(first) == "table" then
            return {
                Description = first.Description,
                Icon = first.Icon,
                Name = tostring(first.Name or first.Title or "Tab"),
                Order = tonumber(first.Order),
                Tooltip = first.Tooltip,
            }
        end
        return { Description = about, Icon = icon, Name = tostring(first or "Tab"), Order = tonumber(order) }
    end

    local function icon(name)
        local kind = type(name)
        return (kind == "string" or kind == "number") and Icons.Find(name) and name or nil
    end

    function Tab:AddSubTab(...)
        local info = tabInfo(...)
        local page = self.Tab:Page(plain(info.Name), icon(info.Icon))
        self.SubTabCount += 1
        info.Order = info.Order or self.SubTabCount
        page.Index = info.Order
        info.ParentTab = self
        local inner = newTab(self.Window, page, info)
        table.insert(self.SubTabs, inner)
        inner:Arrange()
        self.Library.Tabs[self.Name .. "/" .. info.Name] = inner
        return inner
    end

    function Tab:Arrange()
        local parent = self.ParentTab
        local list = parent and parent.Tab.Pages or self.Hub.Tabs
        local place = {}
        for index, tab in list do
            place[tab] = index
        end
        table.sort(list, function(a, b)
            if a.Last ~= b.Last then
                return b.Last == true
            elseif a.Index ~= b.Index then
                return a.Index < b.Index
            end
            return place[a] < place[b]
        end)
        self.Hub:Signal("tabs")
    end

    function Tab:SetOrder(order)
        order = tonumber(order)
        if order then
            self.Order, self.Tab.Index = order, order
            self:Arrange()
        end
    end

    function Tab:SetVisible(shown)
        shown = shown ~= false
        if self.Destroyed or self.Listed == shown then
            return
        end
        self.Listed = shown
        self.Tab:Show(shown)
    end

    function Tab:Show()
        if not self.Destroyed then
            self.Hub:Select(self.Tab)
        end
    end

    function Tab:Hide()
        local library = self.Library
        if library.ActiveTab ~= self then
            return
        end
        for _, tab in library.Order do
            if tab ~= self and tab.Listed then
                tab:Show()
                return
            end
        end
    end

    function Tab:Destroy()
        if self.Destroyed then
            return
        end
        local library = self.Library
        self:SetVisible(false)
        self.Destroyed = true
        for _, inner in table.clone(self.SubTabs) do
            inner:Destroy()
        end
        for _, group in table.clone(self.Groups) do
            group:Destroy()
        end
        if self.ParentTab then
            drop(self.ParentTab.SubTabs, self)
            drop(self.ParentTab.Tab.Pages, self.Tab)
        elseif self.Tab ~= self.Hub.SettingsTab then
            drop(self.Hub.Tabs, self.Tab)
        end
        self.Hub:Signal("tabs")
        drop(library.Order, self)
        for name, tab in library.Tabs do
            if tab == self then
                library.Tabs[name] = nil
            end
        end
    end

    function Tab:Home()
        if not self.Main then
            self.Main = self:Box(nil, "Full", {})
        end
        return self.Main
    end

    for name in Group do
        if name:sub(1, 3) == "Add" and not Tab[name] then
            Tab[name] = function(self, ...)
                if self.Destroyed then
                    return nil
                end
                local home = self:Home()
                return home[name](home, ...)
            end
        end
    end

    function Tab:AddKeyBox(first, second)
        local listener, expected = first, nil
        if type(first) ~= "function" then
            listener, expected = second, tostring(first)
        end
        if type(listener) ~= "function" then
            Level.Fail("Emberpine: AddKeyBox needs a function that gets the typed key")
        end
        local home, library = self:Home(), self.Library
        local input = home:Make("Input", nil, {})
        input.Now, input.Text = "", "Key"
        input:Begin(
            home.Section:Text({
                Empty = "Paste your key",
                Id = fresh(),
                Live = true,
                Max = math.huge,
                Save = false,
                Text = "Key",
            })
        )
        local button = home:Make("Button", nil, {})
        button.Text = "Check Key"
        button.Func = function()
            if expected then
                library:SafeCallback(listener, input.Now == expected, input.Now)
            else
                library:SafeCallback(listener, input.Now)
            end
        end
        button:Begin(home.Section:Button({ Pressed = button.Func, Text = button.Text }))
    end

    function Tab:UpdateWarningBox(info)
        local box = self.WarningBox
        for _, name in { "IsNormal", "LockSize", "Visible" } do
            if type(info[name]) == "boolean" then
                box[name] = info[name]
            end
        end
        for _, name in { "Title", "Text" } do
            if info[name] ~= nil then
                box[name] = tostring(info[name])
            end
        end
        if not self.Warning then
            local group = self:Box(nil, "Full", { Top = true })
            drop(self.Tab.Sections, group.Section)
            table.insert(self.Tab.Sections, 1, group.Section)
            self.Warning = group:Make("Label", nil, {})
            self.Warning:Begin(group.Section:Label({ Text = "" }))
        end
        self.Warning.Item.Options.State = box.IsNormal and "strong" or "bad"
        self.Warning:SetText(("<b>%s</b>\n%s"):format(box.Title, box.Text))
        self.Warning.Group:SetVisible(box.Visible)
    end

    function Tab:SetTooltip(text)
        self.Tooltip = text
    end

    quiet("Resize Hover RefreshSides SetMaxHeight UpdateCorners UpdateTabInfo", Tab)

    function tabShape.__index(self, key)
        if key == "ActiveSubTab" then
            local first
            for _, page in self.Tab.Pages do
                for _, inner in self.SubTabs do
                    if inner.Tab == page and inner.Listed then
                        if page == self.Tab.Current then
                            return inner
                        end
                        first = first or inner
                    end
                end
            end
            return first
        elseif key == "Container" and not rawget(self, "Destroyed") then
            return self:Home().Container
        elseif key == "Elements" then
            return self:Home().Elements
        end
        local found = Tab[key]
        if found == nil then
            return part(self, key)
        end
        return found
    end

    local function press(scope, parent, name, given)
        local style = given.Variant or "Primary"
        return scope:Make("TextButton", {
            AutomaticSize = Enum.AutomaticSize.X,
            Bold = true,
            Corner = 6,
            LayoutOrder = tonumber(given.Order) or 0,
            Pad = { 0, 14, 0, 14 },
            Paint = {
                BackgroundColor3 = style == "Primary" and "lamp" or "raise",
                TextColor3 = style == "Primary" and "ink" or style == "Destructive" and "bad" or "text",
            },
            Size = UDim2.fromOffset(60, Fit.Row(34)),
            Text = plain(given.Title or name),
            TextXAlignment = Enum.TextXAlignment.Center,
        }, parent)
    end

    local function dialogs(library, hub, idx, info)
        local scope = Scope.new(hub.Scope)
        local dialog = loose(hub, library, "Dialog")
        dialog.Type, dialog.OutsideClickDismiss = "Dialog", info.OutsideClickDismiss ~= false
        dialog.Rows = {}
        hub.Boxes = hub.Boxes or {}
        hub.Boxes[dialog] = true
        local footer = {}
        local back = scope:Make("TextButton", {
            BackgroundColor3 = Color3.new(),
            BackgroundTransparency = 0.45,
            Modal = true,
            Size = UDim2.fromScale(1, 1),
            Visible = hub.Open,
            ZIndex = 45,
        })
        local frame = scope:Make("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Active = true,
            AutomaticSize = Enum.AutomaticSize.Y,
            Corner = 10,
            Pad = { 16, 4, 14, 4 },
            Paint = { BackgroundColor3 = "surf" },
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(math.min(400, Surface.Area(hub).X / Surface.Factor(hub) - 24), 0),
        }, back)
        Surface.Scale(hub, scope, frame)
        scope:Make("UIListLayout", { Padding = UDim.new(0, 8) }, frame)
        local function words(order, size, color, own)
            local label = scope:Make("TextLabel", {
                AutomaticSize = Enum.AutomaticSize.Y,
                Bold = size == 22,
                LayoutOrder = order,
                Pad = { 0, 14, 0, 14 },
                Paint = { TextColor3 = color },
                RichText = true,
                Size = UDim2.fromScale(1, 0),
                TextSize = size,
                TextWrapped = true,
            }, frame)
            if typeof(own) == "Color3" then
                label.TextColor3 = own
            end
            return label
        end
        local head = words(1, 22, "text", info.TitleColor)
        local text = words(2, 19, "dim", info.DescriptionColor)
        local body = scope:Make("Frame", {
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            LayoutOrder = 3,
            Size = UDim2.fromScale(1, 0),
        }, frame)
        scope:Make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Wraps = true }, body)
        local row = scope:Make("Frame", {
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            LayoutOrder = 9,
            Pad = { 4, 14, 0, 14 },
            Size = UDim2.fromScale(1, 0),
        }, frame)
        scope:Make("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            HorizontalAlignment = Enum.HorizontalAlignment.Right,
            Padding = UDim.new(0, 8),
            Wraps = true,
        }, row)

        function dialog:SetTitle(title)
            head.Text = tostring(title or "")
        end

        function dialog:SetDescription(about)
            text.Text = tostring(about or "")
            text.Visible = text.Text ~= ""
        end

        function dialog:Dismiss()
            if self.Destroyed then
                return
            end
            Group.Destroy(self)
            hub.Boxes[self] = nil
            if library.ActiveDialog == self then
                library.ActiveDialog = nil
            end
            if idx ~= nil and library.Dialogues[idx] == self then
                library.Dialogues[idx] = nil
            end
            scope:Sweep()
        end
        dialog.Destroy = dialog.Dismiss

        function dialog:RemoveFooterButton(name)
            if footer[name] then
                footer[name].Scope:Sweep()
                footer[name] = nil
            end
        end

        function dialog:SetButtonDisabled(name, disabled)
            local button = footer[name]
            if button then
                button.Off = disabled == true
                Safe.Put(button.Object, "TextTransparency", button.Off and 0.6 or 0)
            end
        end

        function dialog:SetButtonOrder(name, order)
            if footer[name] then
                footer[name].Object.LayoutOrder = tonumber(order) or 0
            end
        end

        function dialog:AddFooterButton(name, given)
            self:RemoveFooterButton(name)
            given = given or {}
            local own = Scope.new(scope)
            local button = { Object = press(own, row, name, given), Scope = own }
            footer[name] = button
            own:Connect(button.Object.Activated, function()
                if button.Off or self.Destroyed then
                    return
                end
                library:SafeCallback(given.Callback, self)
                if info.AutoDismiss ~= false then
                    self:Dismiss()
                end
            end)
            local wait = tonumber(given.WaitTime) or 0
            if wait > 0 then
                self:SetButtonDisabled(name, true)
                own:Add(task.delay(wait, function()
                    if footer[name] == button then
                        self:SetButtonDisabled(name, false)
                    end
                end))
            end
        end

        local drawn = 0
        local function fill()
            while drawn < #dialog.Section.Items do
                drawn += 1
                local item = dialog.Section.Items[drawn]
                dialog.Rows[item] = Controls.Draw(scope, item, body, drawn, hub)
            end
        end
        hub:Listen("content", scope, fill)
        hub:Listen("open", scope, function()
            back.Visible = hub.Open
        end)
        scope:Connect(back.Activated, function()
            if dialog.OutsideClickDismiss then
                dialog:Dismiss()
            end
        end)
        dialog:SetTitle(info.Title or "Dialog")
        dialog:SetDescription(info.Description)
        for name, given in info.FooterButtons or {} do
            if type(name) == "number" and given.Id then
                name = given.Id
            end
            dialog:AddFooterButton(name, given)
        end
        back.Parent = hub.Gui
        if idx ~= nil then
            library.Dialogues[idx] = dialog
        end
        library.ActiveDialog = dialog
        Level.Wrap(dialog)
        return dialog
    end

    local Note = {}
    Note.__index = Note

    function Note:Words()
        local title, text = self.Title, self.Description
        if title == nil or title == "" then
            title, text = text or "", nil
        end
        text = text and plain(text) or ""
        if tonumber(self.Steps) then
            text ..= (text ~= "" and "\n" or "") .. ("Step %s of %s"):format(tostring(self.Step), tostring(self.Steps))
        end
        return plain(title), text
    end

    function Note:Post(toast, muted)
        local left = math.huge
        if self.Ends then
            left = math.max(0.1, self.Ends - os.clock())
        end
        local title, text = self:Words()
        local alone = not self.Ends or self.Steps or self.Changed
        self.Entry = toast:Push(title, text, nil, left, { Alone = alone }, muted)
        self.Entry.Fixed = self.Fixed
        if self.Entry.Closed and self.Ends then
            task.delay(left, self.Destroy, self, "timer")
        end
    end

    function Note:Redraw()
        if not self.Destroyed then
            local entry = self.Entry
            self.Changed = true
            for other in self.Library.Notifications do
                if other ~= self and other.Entry == entry and not entry.Closed then
                    self:Post(entry.Toast)
                    return
                end
            end
            local ends = entry.Until
            entry:Set(self:Words())
            entry.Until, entry.Key = ends, {}
        end
    end

    function Note:ChangeTitle(text)
        self.Title = tostring(text)
        self:Redraw()
    end

    function Note:ChangeDescription(text)
        self.Description = tostring(text)
        self:Redraw()
    end

    function Note:ChangeStep(step)
        if tonumber(self.Steps) then
            self.Step = math.clamp(tonumber(step) or 0, 0, tonumber(self.Steps))
            self:Redraw()
        end
    end

    function Note:Destroy(reason)
        if self.Destroyed then
            return
        end
        self.Destroyed = true
        local library, entry = self.Library, self.Entry
        library.Notifications[self] = nil
        if self.Link then
            self.Link:Disconnect()
        end
        if typeof(self.Time) == "Instance" then
            pcall(self.Time.Destroy, self.Time)
        end
        local shared = false
        for other in library.Notifications do
            shared = shared or other.Entry == entry
        end
        if entry and not shared then
            entry:Close()
        end
        if self.Callback then
            task.spawn(library.SafeCallback, library, self.Callback, reason or "script")
        end
    end

    quiet("Resize", Note)

    local function scheme(target)
        local colors = Theme.Colors
        target.BackgroundColor = colors.bg
        target.MainColor = colors.raise
        target.AccentColor = colors.lamp
        target.OutlineColor = colors.line
        target.FontColor = colors.text
        target.RedColor, target.Red = colors.bad, colors.bad
        target.DestructiveColor = colors.bad
        target.DarkColor, target.Dark = Color3.new(), Color3.new()
        target.WhiteColor, target.White = Color3.new(1, 1, 1), Color3.new(1, 1, 1)
        target.Font = Scope.Regular
        target.BackgroundImage = target.BackgroundImage or ""
        return target
    end

    local helpers = {}

    function helpers:DropdownDivider(title)
        return { DropdownDivider = true, Title = title }
    end

    function helpers:Validate(given, template)
        if type(given) ~= "table" then
            return template
        end
        for name, value in template or {} do
            if type(name) == "number" then
                continue
            end
            if type(value) == "table" then
                given[name] = self:Validate(given[name], value)
            elseif given[name] == nil then
                given[name] = value
            end
        end
        return given
    end

    function helpers:GetIcon(name)
        local kind = type(name)
        local image = (kind == "string" or kind == "number") and Icons.Find(name) or nil
        return image
                and {
                    IconName = tostring(name),
                    ImageRectOffset = Vector2.zero,
                    ImageRectSize = Vector2.zero,
                    Url = image,
                }
            or nil
    end

    helpers.GetCustomIcon = helpers.GetIcon

    function helpers:GetBetterColor(color, add)
        local step = add * 2 / 255
        return Color3.new(
            math.clamp(color.R + step, 0, 1),
            math.clamp(color.G + step, 0, 1),
            math.clamp(color.B + step, 0, 1)
        )
    end

    function helpers:GetLighterColor(color)
        local h, s, v = color:ToHSV()
        return Color3.fromHSV(h, math.max(0, s - 0.1), math.min(1, v + 0.1))
    end

    function helpers:GetDarkerColor(color)
        local h, s, v = color:ToHSV()
        return Color3.fromHSV(h, s, v / 2)
    end

    function helpers:GetKeyString(code)
        if code.EnumType == Enum.KeyCode and code.Value > 33 and code.Value < 127 then
            return string.char(code.Value)
        end
        return code.Name
    end

    function helpers:GetTextBounds(text, font, size, width)
        local ok, bounds = pcall(function()
            local params = Instance.new("GetTextBoundsParams")
            params.Text, params.RichText, params.Font, params.Size = text, true, font, size
            params.Width = width or workspace.CurrentCamera.ViewportSize.X - 32
            return Env.Text:GetTextBoundsAsync(params)
        end)
        if ok and bounds then
            return math.ceil(bounds.X), math.ceil(bounds.Y)
        end
        return math.ceil(#tostring(text) * size / 2), size
    end

    function helpers:MouseIsOverFrame(frame, point)
        local at, size = frame.AbsolutePosition, frame.AbsoluteSize
        return point.X >= at.X and point.X <= at.X + size.X and point.Y >= at.Y and point.Y <= at.Y + size.Y
    end

    function helpers:IsInsideFrame(outer, inner)
        local at, size = inner.AbsolutePosition, inner.AbsoluteSize
        return self:MouseIsOverFrame(outer, at) and self:MouseIsOverFrame(outer, at + size)
    end

    local function piece(class, props, parent)
        local object = Instance.new(class)
        for name, value in props do
            set(object, name, value)
        end
        object.Parent = parent
        return object
    end

    function helpers:MakeCover(holder)
        return piece("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, holder)
    end

    function helpers:MakeLine(frame, info)
        info = info or {}
        return piece("Frame", {
            AnchorPoint = info.AnchorPoint or Vector2.zero,
            BackgroundColor3 = self.Scheme.OutlineColor,
            BorderSizePixel = 0,
            LayoutOrder = info.LayoutOrder or 0,
            Position = info.Position or UDim2.new(),
            Size = info.Size or UDim2.new(1, 0, 0, 1),
            ZIndex = info.ZIndex or 1,
        }, frame)
    end

    function helpers:AddOutline(frame)
        local border = Enum.ApplyStrokeMode.Border
        return piece("UIStroke", { ApplyStrokeMode = border, Color = self.Scheme.OutlineColor }, frame),
            piece("UIStroke", { ApplyStrokeMode = border, Color = self.Scheme.DarkColor, Thickness = 1.5 }, frame)
    end

    function helpers:MakeOutline(frame, corner, order)
        local holder =
            piece("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = order or 1 }, frame)
        self:AddOutline(holder)
        if tonumber(corner) then
            piece("UICorner", { CornerRadius = UDim.new(0, corner) }, holder)
        end
        return holder, holder
    end

    function helpers:AddBlank(frame, size)
        return piece("Frame", { BackgroundTransparency = 1, Size = size or UDim2.new() }, frame)
    end

    function helpers:CreateIcon(icon, props, button)
        local object = piece(button and "ImageButton" or "ImageLabel", { BackgroundTransparency = 1 })
        for name, value in props or {} do
            if name ~= "Parent" then
                set(object, name, type(value) == "string" and self.Scheme[value] or value)
            end
        end
        self:ApplyIcon(object, icon)
        object.Parent = props and props.Parent
        return object
    end

    function helpers:ApplyIcon(target, icon)
        if type(icon) ~= "table" then
            icon = self:GetCustomIcon(icon)
        end
        set(target, "Image", icon and icon.Url or "")
        return target
    end

    function helpers:ApplyLucideIcon(target, icon, turn)
        self:ApplyIcon(target, icon)
        set(target, "Rotation", turn or 0)
    end

    quiet(
        "SetWatermark SetWatermarkVisibility SetFont SetIconModule SetBackgroundImage UpdateSearch UpdateAddons UpdateNotificationPositions ResetCursorIcon ResetCursorCross ChangeCursorIcon ChangeCursorIconColor ChangeCursorIconSize ChangeCursorCrossColor PlayTabAnimation MakeResizable MakeBoxPopOut",
        helpers
    )

    for _, class in { Element, View, Clip, Group, Tab, Note } do
        Level.Wrap(class)
    end

    Level.Wrap(helpers)

    function Obsidian.Library()
        local touch = Safe.Read(Env.Input, "TouchEnabled", false) and not Safe.Read(Env.Input, "MouseEnabled", true)
        local Library = {
            Animations = {},
            Buttons = {},
            CantDragForced = false,
            ContextMenus = {},
            CornerRadius = 6,
            Corners = {},
            Cursor = {},
            DependencyBoxes = {},
            Dialogues = {},
            DPIScale = 1,
            DraggableElements = {},
            ForceCheckbox = false,
            GlobalSearch = false,
            ImageManager = {
                GetAsset = function()
                    return ""
                end,
            },
            IsLightTheme = false,
            IsMobile = touch,
            IsRobloxFocused = true,
            KeybindToggles = {},
            Keys = {},
            Labels = {},
            LocalPlayer = Env.Player,
            MinSize = Vector2.new(440, 300),
            NotifyOnError = false,
            NotifySide = "Right",
            Notifications = {},
            NotifyTweenInfo = TweenInfo.new(0.25),
            Options = {},
            Order = {},
            OriginalMinSize = Vector2.new(440, 300),
            Pickers = {},
            Registry = {},
            Scales = {},
            ScalesOffset = {},
            Scheme = scheme({}),
            Searching = false,
            SearchText = "",
            ShowCustomCursor = true,
            ShowToggleFrameInKeybinds = true,
            Signals = {},
            SpecificCorners = {},
            TabButtons = {},
            Tabs = {},
            TextScale = Fit.Ratio(),
            TextScaleSignals = {},
            Toggles = {},
            TweenInfo = TweenInfo.new(0.1),
            Unloaded = false,
            UnloadSignals = {},
        }
        for _, name in
            {
                "ColorPickerTransition",
                "DropdownTransition",
                "GroupboxTween",
                "KeyPickerTransition",
                "RotatingChevronTween",
                "TabTransition",
            }
        do
            Library[name .. "Info"] = TweenInfo.new(0.2)
        end
        pcall(function()
            Library.DevicePlatform = Env.Input:GetPlatform()
        end)
        quiet("AddAsset DownloadAsset", Library.ImageManager)
        quiet(
            "ResetCross ResetIcon ResetCursor ChangeCrossColor ChangeIcon ChangeIconColor ChangeIconSize",
            Library.Cursor
        )
        local hub, early, bind, finished, rehost
        local noted, windows, names = 0, {}, {}

        local function bare(id)
            return (tostring(id):gsub("[^%w\128-\255]", ""):lower())
        end

        function Library:SafeCallback(listener, ...)
            if type(listener) ~= "function" then
                return
            end
            local results = table.pack(Level.Trace(listener, ...))
            if results[1] then
                return table.unpack(results, 2, results.n)
            end
            if hub then
                hub:Log(results[2])
            end
            if Library.NotifyOnError then
                Library:Notify((results[2]:match("^[^\n]*")))
            end
            return nil
        end

        function Library:UpdateDependencyBoxes()
            for _, box in table.clone(Library.DependencyBoxes) do
                box:Update()
            end
        end

        local function recolor(only)
            scheme(Library.Scheme)
            for object, props in only and { [only] = Library.Registry[only] } or Library.Registry do
                for property, name in props do
                    local value
                    if type(name) == "function" then
                        local ok, given = Level.Call(name)
                        value = ok and given or nil
                    else
                        value = Library.Scheme[name]
                    end
                    if value ~= nil then
                        set(object, property, value)
                    end
                end
            end
        end

        function Library:UpdateColorsUsingRegistry()
            recolor()
        end

        function Library:AddToRegistry(object, props)
            Library.Registry[object] = props
            recolor(object)
        end

        function Library:RemoveFromRegistry(object)
            Library.Registry[object] = nil
        end

        local function hook(toast)
            local close = toast.Close
            toast.Close = function(self, entry)
                close(self, entry)
                local late = entry.Until and os.clock() >= entry.Until - 0.01
                for note in table.clone(Library.Notifications) do
                    if note.Entry == entry then
                        note:Destroy(late and "timer" or "user")
                    end
                end
            end
            return toast
        end

        local function board()
            if hub then
                return hub.Toast
            end
            if not early then
                early = {
                    Closed = false,
                    Listen = Hub.Listen,
                    Log = nothing,
                    Look = { Messages = true, Size = 100, Text = 100 },
                    Scope = Scope.new(),
                    Signals = {},
                }
                early.Gui = early.Scope:Make("ScreenGui", {
                    DisplayOrder = 900,
                    IgnoreGuiInset = true,
                    Name = Env.Name(),
                    ResetOnSpawn = false,
                    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
                })
                Env.Place(early.Gui)
                Toast.Attach(early)
                hook(early.Toast)
                Library:SetNotifySide(Library.NotifySide)
            end
            return early.Toast
        end

        local function adopt()
            hook(hub.Toast)
            if not early then
                return
            end
            local old = early
            early = nil
            local notes = {}
            for note in Library.Notifications do
                table.insert(notes, note)
            end
            table.sort(notes, function(a, b)
                return a.Index < b.Index
            end)
            for _, note in notes do
                note:Post(hub.Toast, hub.Look.Messages == false)
            end
            if rehost then
                rehost()
            end
            old.Closed = true
            old.Scope:Sweep()
        end

        function Library:Notify(...)
            local info, seconds, sound, volume = ...
            if type(info) ~= "table" then
                info = { Description = tostring(info), SoundId = sound, Time = seconds, Volume = volume }
            end
            noted += 1
            local note = setmetatable({
                Index = noted,
                Callback = type(info.Callback) == "function" and info.Callback or nil,
                Description = info.Description ~= nil and tostring(info.Description) or nil,
                Destroyed = false,
                Library = Library,
                Persist = info.Persist == true,
                Step = tonumber(info.Steps),
                Steps = info.Steps,
                Time = info.Time or 5,
                Title = info.Title ~= nil and tostring(info.Title) or nil,
            }, Note)
            if typeof(note.Time) == "Instance" then
                note.Link = note.Time.Destroying:Connect(function()
                    note:Destroy("timer")
                end)
            elseif not note.Persist then
                note.Ends = os.clock() + (tonumber(note.Time) or 5)
            end
            note:Post(board(), hub ~= nil and (hub.Closed or hub.Look.Messages == false))
            Library.Notifications[note] = note
            if info.SoundId then
                pcall(function()
                    local id = info.SoundId
                    local noise = Instance.new("Sound")
                    noise.SoundId = type(id) == "number" and "rbxassetid://" .. id or id
                    noise.Volume = tonumber(info.Volume) or 3
                    noise.PlayOnRemove = true
                    noise.Parent = game:GetService("SoundService")
                    noise:Destroy()
                end)
            end
            return note
        end

        function Library:SetNotifySide(side)
            side = tostring(side)
            Library.NotifySide = side
            local toast = hub and not hub.Closed and hub.Toast or early and early.Toast
            if toast then
                local word = side:lower()
                local left, top = word:find("left") ~= nil, word:find("top") ~= nil
                local holder = toast.Holder
                Safe.Put(holder, "AnchorPoint", Vector2.new(left and 0 or 1, top and 0 or 1))
                holder.Position = UDim2.new(left and 0 or 1, left and 14 or -14, top and 0 or 1, top and 14 or -14)
            end
        end

        function Library:SetDPIScale(percent)
            percent = tonumber(percent)
            if not percent then
                return
            end
            Library.DPIScale = percent / 100
            if hub and not hub.Closed then
                hub.Look.Size = Fit.Percent(percent, 60, 150)
                hub:Signal("look")
            end
        end

        function Library:MakeDraggable(object, handle)
            if not hub or typeof(object) ~= "Instance" then
                return
            end
            local from, start
            Pointer.Drag(hub.Scope, typeof(handle) == "Instance" and handle or object, {
                Start = function(input)
                    from, start = input.Position, object.Position
                    return not Library.CantDragForced
                end,
                Move = function(input)
                    local gap = input.Position - from
                    object.Position =
                        UDim2.new(start.X.Scale, start.X.Offset + gap.X, start.Y.Scale, start.Y.Offset + gap.Y)
                end,
            })
        end

        local waiting, slots = {}, setmetatable({}, { __mode = "k" })

        local function float(text, image, size, run, button)
            button = button or { Connections = {}, Destroyed = false }
            if not hub or hub.Closed then
                button.Button = Instance.new("TextButton")
                local early = { text, image, size, run, button }
                if not hub then
                    table.insert(waiting, early)
                end
                function button:SetText(words)
                    early[1] = words
                end
                function button:SetIcon(name)
                    early[2] = early[2] and name
                end
                function button:SetIconSize(pixels)
                    early[3] = pixels
                end
                function button:Destroy()
                    self.Destroyed = true
                    drop(waiting, early)
                end
                Level.Wrap(button)
                return button
            end
            local slot, taken = 0, {}
            for _, other in Library.DraggableElements do
                taken[slots[other] or -1] = true
            end
            while taken[slot] do
                slot += 1
            end
            local scope = Scope.new(hub.Scope)
            local function high()
                return image and 44 or Fit.Row(40)
            end
            local function home()
                return UDim2.fromOffset(6, 6 + math.max(50, Fit.Row(46)) * slot)
            end
            local rest = home()
            local object = scope:Make("TextButton", {
                AutomaticSize = Enum.AutomaticSize.X,
                Bold = true,
                Corner = 8,
                Pad = { 0, 12, 0, 12 },
                Paint = { BackgroundColor3 = "bg", TextColor3 = "text" },
                Position = rest,
                Size = UDim2.fromOffset(44, high()),
                Text = image and "" or plain(text or "Button"),
                TextXAlignment = Enum.TextXAlignment.Center,
                ZIndex = 9,
            }, hub.Gui)
            button.Button = object
            slots[object] = slot
            table.insert(Library.DraggableElements, object)
            local picture
            if image then
                picture = scope:Make("ImageLabel", {
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Image = Icons.Find(image) or "",
                    Position = UDim2.fromScale(0.5, 0.5),
                    Size = UDim2.fromOffset(size or 24, size or 24),
                }, object)
            end
            hub:Listen("text", scope, function()
                Safe.Put(object, "TextSize", Fit.Size(19))
                object.Size = UDim2.fromOffset(44, high())
                if object.Position == rest then
                    rest = home()
                    object.Position = rest
                end
            end)
            local from, start, moved
            Pointer.Drag(scope, object, {
                Start = function(input)
                    from, start, moved = input.Position, object.Position, false
                end,
                Move = function(input)
                    local gap = input.Position - from
                    if not Library.CantDragForced and (moved or gap.Magnitude > 6) then
                        moved = true
                        object.Position =
                            UDim2.new(start.X.Scale, start.X.Offset + gap.X, start.Y.Scale, start.Y.Offset + gap.Y)
                    end
                end,
                Stop = function(lost)
                    if not lost and not moved and not scope.Dead then
                        task.spawn(Library.SafeCallback, Library, run, button)
                    end
                end,
            })
            function button:SetText(words)
                object.Text = plain(words)
            end
            function button:SetIcon(name)
                if picture and Icons.Find(name) then
                    picture.Image = Icons.Find(name)
                end
            end
            function button:SetIconSize(pixels)
                if picture then
                    picture.Size = UDim2.fromOffset(pixels, pixels)
                end
            end
            function button:Destroy()
                self.Destroyed = true
                drop(Library.DraggableElements, object)
                scope:Sweep()
            end
            Level.Wrap(button)
            return button
        end

        function Library:AddDraggableButton(first, run)
            if type(first) == "table" then
                first, run = first.Text, first.Callback or first.Func
            end
            return float(first, nil, nil, run)
        end

        function Library:AddDraggableImageButton(first, size, run)
            if type(first) == "table" then
                first, size, run = first.Icon, first.IconSize, first.Callback or first.Func
            end
            return float(nil, first or "circle", tonumber(size), run)
        end

        function Library:AddDraggableLabel(given)
            local label = { Connections = {}, Destroyed = false, Label = Instance.new("TextLabel") }
            label.Label.Text = tostring(type(given) == "table" and given.Text or given or "")
            function label:SetText(text)
                set(self.Label, "Text", tostring(text))
            end
            function label:SetVisible(shown)
                set(self.Label, "Visible", shown)
            end
            function label:Destroy()
                self.Destroyed = true
                self.Label:Destroy()
            end
            quiet("SetIcon SetIconPosition", label)
            Level.Wrap(label)
            return label
        end

        function Library:AddDraggableMenu(name)
            local label = Instance.new("TextLabel")
            label.Text = tostring(name or "")
            return Instance.new("Frame"), Instance.new("Frame"), label, Instance.new("Frame"), Instance.new("UIPadding")
        end

        function Library:AddContextMenu(holder)
            local menu = { Active = false, Holder = holder, Menu = Instance.new("ScrollingFrame") }
            quiet("SetSize SetPosition", menu)
            function menu:Open()
                self.Active = true
            end
            function menu:Close()
                self.Active = false
            end
            function menu:Toggle()
                self.Active = not self.Active
            end
            function menu:Destroy()
                self.Active = false
                self.Menu:Destroy()
            end
            return menu
        end

        function Library:AddTooltip(text, disabled, object)
            local tip = { Disabled = false }
            local scope = hub and Scope.new(hub.Scope)
            if hub and not hub.Closed and typeof(object) == "Instance" then
                hub.Tip.Bind(scope, object, function()
                    local words = tip.Disabled and disabled or not tip.Disabled and text or nil
                    return words and plain(words)
                end)
            end
            function tip:Destroy()
                if scope then
                    scope:Sweep()
                end
            end
            return tip
        end

        function Library:CreateLoading(info)
            if Library.ActiveLoading then
                return Library.ActiveLoading
            end
            info = info or {}
            local stand = {}
            setmetatable(stand, {
                __index = function()
                    return function()
                        return stand
                    end
                end,
            })
            local loading = {
                CurrentStep = tonumber(info.CurrentStep) or 0,
                Destroyed = false,
                IsError = false,
                ShowSidebar = info.ShowSidebar == true,
                Sidebar = stand,
                TotalSteps = tonumber(info.TotalSteps) or 10,
            }
            loading.TotalSteps = math.max(0, loading.TotalSteps)
            local message, about, problem = "Loading", nil, "Something went wrong."
            local choices, card = {}, nil
            local note = Library:Notify({ Persist = true, Title = info.Title or "Loading" })
            note.Fixed, note.Entry.Fixed = true, true
            local function show()
                if loading.IsError then
                    note:ChangeDescription(problem)
                    return
                end
                local step = ("%s of %s"):format(tostring(loading.CurrentStep), tostring(loading.TotalSteps))
                note:ChangeDescription(message .. (about and "\n" .. about or "") .. "\n" .. step)
            end
            local function offer()
                if card then
                    card:Sweep()
                    card = nil
                end
                if loading.Destroyed or not loading.IsError or #choices == 0 then
                    return
                end
                local toast = board()
                card = Scope.new(toast.Hub.Scope)
                local frame = card:Make("Frame", {
                    AutomaticSize = Enum.AutomaticSize.Y,
                    Corner = 8,
                    LayoutOrder = 1000000,
                    Pad = { 10, 10, 10, 10 },
                    Paint = { BackgroundColor3 = "bg" },
                    Size = UDim2.fromScale(1, 0),
                }, toast.Holder)
                card:Make("UIListLayout", {
                    FillDirection = Enum.FillDirection.Horizontal,
                    HorizontalAlignment = Enum.HorizontalAlignment.Right,
                    Padding = UDim.new(0, 8),
                    Wraps = true,
                }, frame)
                for _, choice in choices do
                    card:Connect(press(card, frame, choice.Name, choice.Given).Activated, function()
                        Library:SafeCallback(choice.Given.Callback, loading)
                    end)
                end
            end
            rehost = offer
            function loading:SetErrorButtons(buttons)
                choices = {}
                for name, given in type(buttons) == "table" and buttons or {} do
                    if type(given) == "table" then
                        table.insert(choices, { Given = given, Name = tostring(name) })
                    end
                end
                table.sort(choices, function(a, b)
                    return a.Name < b.Name
                end)
                offer()
            end
            function loading:SetMessage(text)
                message = tostring(text)
                show()
            end
            function loading:SetDescription(text)
                about = text ~= nil and text ~= "" and tostring(text) or nil
                show()
            end
            function loading:SetCurrentStep(step)
                self.CurrentStep = math.clamp(tonumber(step) or 0, 0, self.TotalSteps)
                show()
            end
            function loading:SetTotalSteps(steps)
                self.TotalSteps = math.max(0, tonumber(steps) or self.TotalSteps)
                self:SetCurrentStep(self.CurrentStep)
            end
            function loading:ShowErrorPage(on)
                self.IsError = on == true
                show()
                offer()
            end
            function loading:SetErrorMessage(text)
                problem = tostring(text)
                show()
            end
            function loading:ShowSidebarPage(on)
                self.ShowSidebar = on == true
            end
            function loading:Destroy()
                if self.Destroyed then
                    return
                end
                self.Destroyed = true
                Library.ActiveLoading, rehost = nil, nil
                offer()
                note:Destroy()
                if hub and not hub.Closed and not hub.Open then
                    Library:Toggle(true)
                end
            end
            loading.Continue = loading.Destroy
            for _, name in { "WindowHeight", "WindowWidth", "ContentWidth", "SidebarWidth" } do
                loading[name] = tonumber(info[name])
                loading["Set" .. name] = function(self, size)
                    self[name] = size
                end
            end
            quiet(
                "UpdateLayout RecalculateLoadingHeight RecalculateErrorHeight SetLoadingIcon SetLoadingIconTweenTime SetLoadingIconColor",
                loading
            )
            if hub and hub.Open then
                Library:Toggle(false)
            end
            Level.Wrap(loading)
            Library.ActiveLoading = loading
            loading:SetCurrentStep(loading.CurrentStep)
            return loading
        end

        function Library:Toggle(open)
            if not hub or hub.Closed then
                return
            end
            if type(open) ~= "boolean" then
                open = not hub.Open
            end
            hub:Toggle(open)
        end

        function Library:OnUnload(listener)
            table.insert(Library.UnloadSignals, listener)
        end

        function Library:OnTextScale(listener)
            table.insert(Library.TextScaleSignals, listener)
        end

        local function rescale()
            if Library.Unloaded or Library.TextScale == Fit.Ratio() then
                return
            end
            Library.TextScale = Fit.Ratio()
            for _, listener in table.clone(Library.TextScaleSignals) do
                Library:SafeCallback(listener, Library.TextScale)
            end
        end

        function Library:GiveSignal(connection)
            local kind = typeof(connection)
            if kind == "RBXScriptConnection" or kind == "RBXScriptSignal" or kind == "table" then
                table.insert(Library.Signals, connection)
            end
            return connection
        end

        local themed = function()
            recolor()
        end

        local function finish()
            if finished then
                return
            end
            finished = true
            Library.Unloaded = true
            if Library.Chord and Env.Shared.EmberpineChord == Library.Chord then
                Env.Shared.EmberpineChord = nil
            end
            Theme.Listeners[themed] = nil
            for _, connection in Library.Signals do
                pcall(function()
                    connection:Disconnect()
                end)
            end
            for _, listener in table.clone(Library.UnloadSignals) do
                Library:SafeCallback(listener)
            end
            if Library.ActiveLoading then
                Library.ActiveLoading:Destroy()
            end
            if early then
                early.Closed = true
                early.Scope:Sweep()
            end
            for note in table.clone(Library.Notifications) do
                note:Destroy()
            end
            for _, window in windows do
                if not window.Closed then
                    window:Unload()
                end
            end
            for _, name in
                {
                    "Buttons",
                    "DependencyBoxes",
                    "Dialogues",
                    "DraggableElements",
                    "Keys",
                    "Labels",
                    "Options",
                    "Order",
                    "Pickers",
                    "Registry",
                    "Signals",
                    "Tabs",
                    "TextScaleSignals",
                    "Toggles",
                    "UnloadSignals",
                }
            do
                table.clear(Library[name])
            end
            Library.ScreenGui, Library.KeybindFrame, Library.KeybindContainer, Library.KeybindMenu = nil, nil, nil, nil
            if Env.Shared.Library == Library then
                Env.Shared.Library = nil
            end
        end

        function Library:Unload()
            finish()
        end

        function Library.Follow(picker)
            if bind ~= picker or not hub or hub.Closed then
                return
            end
            if
                picker.Now ~= "None"
                and picker.Now ~= "Unknown"
                and not mouse[picker.Now]
                and #picker.Modifiers == 0
            then
                hub:SetLook("Key", picker.Now)
            else
                hub.Look.Key = picker.DisplayValue
                hub:Signal("look")
            end
        end

        local function release()
            for _, picker in table.clone(Library.Pickers) do
                if Library.Unloaded then
                    return
                end
                if picker.Down and not picker:GetState() then
                    picker.Down = nil
                    picker.Late = picker.Owner.Disabled or nil
                    task.spawn(picker.Update, picker)
                end
            end
        end

        local function unchord(last)
            local mine = Library.Chord
            Library.Chord = nil
            if mine then
                mine.Last = last or ""
            end
            task.defer(function()
                if mine and Env.Shared.EmberpineChord == mine then
                    Env.Shared.EmberpineChord = nil
                end
            end)
        end

        local function chord(name)
            local mine = Library.Chord
            local short = fromExtra[name]
            if short then
                if not table.find(mine.Names, short) and mine.Picker:Allows(name) then
                    table.insert(mine.Names, short)
                end
            elseif name == "Escape" then
                unchord(name)
                mine.Picker:Draw()
            elseif mine.Picker:Allows(name) then
                unchord(name)
                mine.Picker:SetValue({ name, mine.Picker.Mode, mine.Names })
            end
        end

        local function press(input)
            local name = inputName(input)
            if name == "Escape" and Library.ActiveDialog and Library.ActiveDialog.OutsideClickDismiss then
                Library.ActiveDialog:Dismiss()
                return
            end
            if not name then
                return
            end
            Library.Keys[name] = true
            if Env.Shared.EmberpineCapture or Library.Unloaded then
                return
            end
            if Library.Chord then
                chord(name)
                return
            end
            local other = Env.Shared.EmberpineChord
            if other and (not other.Last or other.Last == name) then
                return
            end
            for _, picker in table.clone(Library.Pickers) do
                if Library.Unloaded then
                    return
                end
                if
                    picker.Now == name
                    and picker.Mode ~= "Always"
                    and not picker.Disabled
                    and not picker.Owner.Disabled
                    and picker:Ready()
                then
                    task.spawn(picker.Strike, picker)
                end
            end
        end

        local function rowOf(box)
            for _, element in Library.Options do
                if element.Type == "Input" then
                    for _, view in views(element.Item.Hub) do
                        local scope = view.Rows[element.Item]
                        if scope and scope.Frame and box:IsDescendantOf(scope.Frame) then
                            return element
                        end
                    end
                end
            end
            return nil
        end

        local function watch(box)
            local element = rowOf(box)
            if not element or element.Watched then
                return
            end
            element.Watched = true
            local link
            link = box.FocusLost:Connect(function(enter)
                link:Disconnect()
                task.defer(function()
                    element.Watched = nil
                end)
                if element.Finished and enter and not element:Stuck() then
                    element:SetValue(box.Text)
                else
                    element:Draw()
                end
            end)
        end

        local function listen()
            local scope, input = hub.Scope, Env.Input
            scope:Connect(input.InputBegan, press)
            scope:Connect(input.InputEnded, function(change)
                local name = inputName(change)
                if name then
                    Library.Keys[name] = nil
                    local mine = Library.Chord
                    if mine and mine.Key == name then
                        unchord()
                        if not mine.Picker.Destroyed then
                            mine.Picker:SetValue({ name, mine.Picker.Mode, mine.With })
                        end
                    end
                    release()
                end
            end)
            scope:Connect(input.WindowFocusReleased, function()
                Library.IsRobloxFocused = false
                local mine = Library.Chord
                unchord()
                if mine and not mine.Picker.Destroyed then
                    mine.Picker:Draw()
                end
                table.clear(Library.Keys)
                release()
            end)
            pcall(function()
                scope:Connect(input.WindowFocused, function()
                    Library.IsRobloxFocused = true
                end)
            end)
            pcall(function()
                scope:Connect(input.TextBoxFocused, watch)
            end)
            local function refill(kind, make)
                for _, element in table.clone(Library.Options) do
                    if element.Type == "Dropdown" and element.SpecialType == kind then
                        task.spawn(element.SetValues, element, make(element))
                    end
                end
            end
            local function crowd(leaving)
                refill("Player", function(element)
                    return people(element.ExcludeLocalPlayer ~= true, leaving)
                end)
            end
            scope:Connect(Env.Players.PlayerAdded, function()
                crowd()
            end)
            scope:Connect(Env.Players.PlayerRemoving, crowd)
            teams()
            if crews then
                for _, name in { "ChildAdded", "ChildRemoved" } do
                    scope:Connect(crews[name], function()
                        refill("Team", teams)
                    end)
                end
            end
        end

        local function binds()
            local frame = Instance.new("Frame")
            Safe.Put(frame, "BackgroundTransparency", 1)
            frame.Position = UDim2.new(0, 6, 0.5, 0)
            frame.Visible = hub.Look.List
            frame.Parent = hub.Gui
            hub.Scope:Add(frame)
            local last = frame.Visible
            hub.Scope:Connect(frame:GetPropertyChangedSignal("Visible"), function()
                last = frame.Visible
                if hub.Look.List ~= frame.Visible then
                    hub.Look.List = frame.Visible
                    hub:Signal("look")
                end
            end)
            hub:Listen("look", hub.Scope, function()
                if frame.Visible == last and last ~= hub.Look.List then
                    last = hub.Look.List
                    frame.Visible = last
                end
            end)
            local spare = Instance.new("Frame")
            spare.Visible = false
            local menu = {
                Collapsed = false,
                Container = Instance.new("Frame"),
                Frame = frame,
                SettingsContainer = Instance.new("Frame"),
                SettingsFrame = spare,
                SettingsOpen = false,
                VisibilityControl = false,
            }
            spare.Position = UDim2.fromOffset(6, 6)
            function menu:SetCollapsed(on)
                self.Collapsed = on == true
            end
            function menu:ToggleCollapsed()
                self.Collapsed = not self.Collapsed
            end
            function menu:SetSettingsOpen(on)
                self.SettingsOpen = on == true and self.VisibilityControl
            end
            function menu:ToggleSettings()
                self:SetSettingsOpen(not self.SettingsOpen)
            end
            function menu:SetVisibilityControl(on)
                self.VisibilityControl = on == true
                self.SettingsOpen = self.SettingsOpen and self.VisibilityControl
            end
            function menu:Destroy()
                Library.KeybindMenu = nil
            end
            quiet("RefreshSettings", menu)
            Library.KeybindFrame, Library.KeybindContainer, Library.KeybindMenu = frame, menu.Container, menu
        end

        function Library:CreateWindow(info)
            info = type(info) == "table" and info or {}
            local title = named(info.Title and plain(info.Title), "Script")
            local open = keyName(info.ToggleKeybind)
            local id = info.Id or (title:find("[\128-\255]") and title or title:gsub("[^%w]", "")) .. "Menu"
            local base, turn = id, 1
            while names[bare(id)] do
                turn += 1
                id = base .. turn
            end
            names[bare(id)] = true
            local mine = Hub.new({
                Configs = false,
                Id = id,
                OpenKey = open ~= "None" and not mouse[open] and open or "RightControl",
                Server = false,
                StartHidden = info.AutoShow == false or Library.ActiveLoading ~= nil,
                Title = title,
            }, true)
            hub = mine
            table.insert(windows, mine)
            hub.Busy = function()
                return Library.ActiveLoading ~= nil
            end
            hub:Ready()
            Library.Hub, Library.ScreenGui = hub, hub.Gui
            hub:Listen("text", hub.Scope, rescale)
            rescale()
            Theme.Listeners[themed] = true
            recolor()
            adopt()
            hub:OnClose(finish)
            if #windows == 1 then
                listen()
            end
            binds()
            local queued = waiting
            waiting = {}
            for _, early in queued do
                float(early[1], early[2], early[3], early[4], early[5])
            end
            Library:SetNotifySide(info.NotifySide or Library.NotifySide)
            if Library.DPIScale ~= 1 then
                Library:SetDPIScale(Library.DPIScale * 100)
            end
            if tonumber(info.CornerRadius) then
                Library.CornerRadius = info.CornerRadius
            end
            if info.ShowCustomCursor ~= nil then
                Library.ShowCustomCursor = info.ShowCustomCursor
            end

            local compact, wide = info.SidebarCompacted == true or info.Compact == true, 164
            local Window = { Library = Library, Tabs = Library.Tabs }
            local function enter(given)
                local own = given.Name == "Settings" and mine.SettingsTab
                local hubTab = own or mine:Tab(plain(given.Name), icon(given.Icon))
                local tab = newTab(Window, hubTab, given)
                if given.Order then
                    tab:SetOrder(given.Order)
                end
                Library.Tabs[given.Name] = tab
                table.insert(Library.Order, tab)
                return tab
            end
            function Window:AddTab(...)
                return enter(tabInfo(...))
            end
            function Window:AddKeyTab(...)
                local given = tabInfo(...)
                given.Icon, given.IsKeyTab = given.Icon or "key", true
                return enter(given)
            end
            function Window:AddCustomTab(...)
                local given = tabInfo(...)
                given.IsCustomTab = true
                local tab = enter(given)
                local frame = Instance.new("Frame")
                Safe.Put(frame, "BackgroundTransparency", 1)
                frame.Size = UDim2.fromScale(1, 1)
                local home = tab:Home()
                home:Make("Custom", nil, {}):Begin(home.Section:Custom({ Height = 400, Object = frame }))
                rawset(tab, "Container", frame)
                return frame, tab
            end
            function Window:ChangeTitle(text)
                mine:SetTitle(plain(text))
            end
            function Window:Toggle(shown)
                if not mine.Closed then
                    mine:Toggle(if type(shown) == "boolean" then shown else not mine.Open)
                end
            end
            function Window:AddDialog(idx, given)
                idx, given = split(idx, given)
                return dialogs(Library, mine, idx, given)
            end
            function Window:GetSidebarWidth()
                return compact and 48 or wide
            end
            function Window:SetSidebarWidth(width)
                wide = tonumber(width) or wide
            end
            function Window:IsSidebarCompacted()
                return compact
            end
            function Window:SetCompact(on)
                compact = on == true
            end
            function Window:SetFooter(text)
                self.Footer = text
            end
            function Window:SetCornerRadius(radius)
                Library.CornerRadius = math.min(tonumber(radius) or Library.CornerRadius, 20)
            end
            quiet(
                "SetBackgroundImage SetAnimations SetAlwaysOnTop SetSnapping ShowTabInfo HideTabInfo RefreshTitleSize",
                Window
            )
            Level.Wrap(Window)
            setmetatable(Window, {
                __index = function(_, key)
                    if key == "MainFrame" then
                        return mine.Window.Frame or mine.Gui
                    end
                    return nil
                end,
            })
            Library.Window = Window
            return Window
        end

        local live = {
            ActiveTab = function()
                for _, tab in Library.Order do
                    if hub and tab.Tab == hub.Window.Tab then
                        return tab
                    end
                end
                return Library.Order[1]
            end,
            Toggled = function()
                return hub ~= nil and not hub.Closed and hub.Open
            end,
            ToggleKeybind = function()
                return bind or keyCode(hub and hub.Look.Key) or Enum.KeyCode.RightControl
            end,
        }
        Level.Wrap(Library, "SafeCallback")
        setmetatable(Library, {
            __index = function(_, key)
                local read = live[key]
                if read then
                    return read()
                end
                return helpers[key]
            end,
            __newindex = Level.Cover(function(_, key, value)
                if key == "ToggleKeybind" then
                    local picker = type(value) == "table" and value.Type == "KeyPicker"
                    bind = picker and value or nil
                    if picker then
                        Library.Follow(value)
                        local own = hub and hub.Items["Emberpine.Key"]
                        if own then
                            own:Show(false)
                        end
                    elseif hub and keyName(value) ~= "None" and not mouse[keyName(value)] then
                        hub:SetLook("Key", keyName(value))
                    end
                elseif key == "Toggled" then
                    Library:Toggle(value == true)
                else
                    rawset(Library, key, value)
                end
            end),
        })
        Env.Shared.Library = Library
        return Library
    end

    local function saved(value)
        if type(value) == "string" or type(value) == "number" or type(value) == "boolean" or value == nil then
            return value
        end
        local ok, name = pcall(function()
            return value.Name
        end)
        return ok and type(name) == "string" and name or tostring(value)
    end

    local function pack(place)
        return {
            X = { Offset = place.X.Offset, Scale = place.X.Scale },
            Y = { Offset = place.Y.Offset, Scale = place.Y.Scale },
        }
    end

    local function unpackPlace(place)
        local ok, made = pcall(function()
            return UDim2.new(place.X.Scale, place.X.Offset, place.Y.Scale, place.Y.Offset)
        end)
        return ok and made or nil
    end

    local function kept(element)
        return element.Value or element.Item ~= nil and element.Item.Rest == true
    end

    local writers = {
        Toggle = function(element)
            return { value = kept(element) }
        end,
        Slider = function(element)
            return { value = tostring(element.Value) }
        end,
        Dropdown = function(element)
            if not element.Multi then
                return { multi = false, value = saved(element.Now) }
            end
            local list, map, words = {}, {}, true
            for value in element.Now do
                value = saved(value)
                words = words and type(value) == "string"
                table.insert(list, value)
                map[value] = true
            end
            return { multi = true, value = words and map or list }
        end,
        Input = function(element)
            return { text = tostring(element.Value) }
        end,
        KeyPicker = function(element)
            local on = element.Toggled
            if element.SyncToggleState and element.Mode == "Toggle" then
                on = kept(element.Owner)
            end
            return { key = element.Value, mode = element.Mode, modifiers = element.Modifiers, toggled = on }
        end,
        ColorPicker = function(element)
            return { transparency = element.Transparency, value = element.Value:ToHex() }
        end,
    }

    function Obsidian.SaveManager()
        local Save = {
            Folder = "ObsidianLibSettings",
            Ignore = {},
            LoadingOrder = {},
            Made = {},
            SubFolder = "",
            UseLoadingOrder = false,
        }

        local function folder()
            return Save.Folder .. "/settings" .. (Save.SubFolder ~= "" and "/" .. Save.SubFolder or "")
        end

        local function path(name)
            return folder() .. "/" .. name .. ".json"
        end

        local function bad(name)
            return type(name) ~= "string"
                or name:gsub("%s", "") == ""
                or name:lower() == "autoload"
                or name:find('[/\\:%*%?"<>|]') ~= nil
        end

        function Save:SetLibrary(library)
            Save.Library = library
        end

        function Save:SetLoadingOrder(on, order)
            Save.UseLoadingOrder = on == true
            Save.LoadingOrder = type(order) == "table" and order or Save.LoadingOrder
        end

        function Save:SetIgnoreIndexes(list)
            for _, idx in list or {} do
                Save.Ignore[idx] = true
            end
        end

        function Save:IgnoreThemeSettings()
            Save:SetIgnoreIndexes({
                "BackgroundColor",
                "MainColor",
                "AccentColor",
                "OutlineColor",
                "FontColor",
                "FontFace",
                "BackgroundImage",
                "ThemeManager_ThemeList",
                "ThemeManager_CustomThemeList",
                "ThemeManager_CustomThemeName",
                "ThemeManager_ThemeJSON",
            })
        end

        function Save:GetPaths()
            local list, built = {}, nil
            for name in folder():gmatch("[^/]+") do
                built = built and built .. "/" .. name or name
                table.insert(list, built)
            end
            return list
        end

        function Save:CheckFolderTree()
            if not Env.Files then
                return false
            end
            for _, name in Save:GetPaths() do
                local ok, found = pcall(isfolder, name)
                if not (ok and found) then
                    pcall(makefolder, name)
                end
            end
            return true
        end
        Save.BuildFolderTree = Save.CheckFolderTree

        function Save:CheckSubFolder(create)
            if Save.SubFolder == "" or not Env.Files then
                return false
            end
            if create then
                return Save:CheckFolderTree()
            end
            local ok, found = pcall(isfolder, folder())
            return ok and found == true
        end

        function Save:SetFolder(name)
            Save.Folder = name
            Save:CheckFolderTree()
        end

        function Save:SetSubFolder(name)
            Save.SubFolder = name or ""
            Save:CheckFolderTree()
        end

        function Save:RefreshConfigList()
            local names = {}
            if Env.Files and type(listfiles) == "function" then
                local ok, files = pcall(listfiles, folder())
                for _, file in ok and files or {} do
                    local name = file:match("([^/\\]+)%.json$")
                    if name and name:lower() ~= "autoload" then
                        table.insert(names, name)
                    end
                end
            end
            local listed = {}
            for _, name in names do
                listed[name:lower()] = true
            end
            for name in Save.Made do
                if not listed[name:lower()] and Env.Has(path(name)) then
                    listed[name:lower()] = true
                    table.insert(names, name)
                end
            end
            table.sort(names)
            return names
        end

        function Save:SaveJSON(name)
            local library, objects = Save.Library, {}
            for _, shelf in { library.Toggles, library.Options } do
                for idx, element in shelf do
                    local write = writers[element.Type]
                    if write and not Save.Ignore[idx] then
                        local data = write(element)
                        data.idx, data.type = idx, element.Type
                        table.insert(objects, data)
                    end
                end
            end
            for tabName, tab in library.Tabs do
                for boxName, box in tab.Groupboxes do
                    if type(boxName) == "string" and not Save.Ignore[boxName] then
                        table.insert(
                            objects,
                            {
                                collapsed = box.Collapsed,
                                idx = boxName,
                                poppedOut = false,
                                tabIdx = tabName,
                                type = "Groupbox",
                            }
                        )
                    end
                end
            end
            local data = { name = name or "", objects = objects, timestamp = os.date("%d.%m.%Y %H:%M:%S") }
            local frame, menu = library.KeybindFrame, library.KeybindMenu
            if frame then
                local hidden = {}
                for idx, element in library.Options do
                    if element.Type == "KeyPicker" and not element.NoUI and element.MenuVisible == false then
                        hidden[idx] = true
                    end
                end
                data.keybindMenu = {
                    collapsed = menu ~= nil and menu.Collapsed == true,
                    hidden = hidden,
                    position = pack(frame.Position),
                    settingsOpen = false,
                    settingsPosition = menu and menu.SettingsFrame and pack(menu.SettingsFrame.Position) or nil,
                    visible = frame.Visible,
                }
            end
            local ok, text = pcall(Env.Encode, data)
            if not ok then
                return "", false, "Could not pack this config"
            end
            return text, true
        end

        local function loadKeys(given)
            local library = Save.Library
            local frame, menu = library.KeybindFrame, library.KeybindMenu
            if type(given) ~= "table" or not frame then
                return
            end
            frame.Visible = given.visible == true
            frame.Position = unpackPlace(given.position) or frame.Position
            local switch = library.Toggles.KeybindMenuOpen
            if switch then
                task.spawn(switch.SetValue, switch, frame.Visible)
            end
            if menu then
                menu:SetCollapsed(given.collapsed == true)
                menu:SetSettingsOpen(false)
            end
            for idx, element in library.Options do
                if type(given.hidden) == "table" and element.Type == "KeyPicker" and not element.NoUI then
                    element:SetMenuVisibility(given.hidden[idx] ~= true)
                end
            end
        end

        local function rests(element)
            local item = element.Item
            if element.Value or not item or not element.Hub.Paused or not item:Pausable() then
                return false
            end
            item.Rest = true
            item:Refresh()
            return true
        end

        local function loadOne(data)
            local library = Save.Library
            if data.type == "Groupbox" then
                local tab = library.Tabs[data.tabIdx]
                local box = tab and tab.Groupboxes[data.idx]
                if box and box.Collapsed ~= (data.collapsed == true) then
                    box:SetCollapsed(data.collapsed == true)
                end
                return
            end
            local element = (data.type == "Toggle" and library.Toggles or library.Options)[data.idx]
            if not element or element.Type ~= data.type then
                return
            end
            local paused = element.Hub.Paused
            if data.type == "Toggle" and data.value and rests(element) then
                return
            end
            if data.type == "KeyPicker" then
                element:SetValue({ data.key, data.mode, data.modifiers })
                if element.Mode == "Toggle" and paused and element.SyncToggleState then
                    if data.toggled == true then
                        rests(element.Owner)
                    elseif data.toggled == false and element.Owner.Item.Rest then
                        element.Owner:SetValue(false)
                    end
                elseif element.Mode == "Toggle" and data.toggled ~= nil then
                    element.Toggled = data.toggled == true
                    element:Update()
                end
            elseif data.type == "ColorPicker" then
                local ok, color = pcall(Color3.fromHex, data.value)
                if ok then
                    element:SetValueRGB(color, data.transparency)
                end
            elseif data.type == "Input" then
                if data.text == element.Value then
                    element:RunChanged()
                elseif type(data.text) == "string" then
                    element:SetValue(data.text)
                end
            else
                element:SetValue(data.value)
            end
        end

        function Save:LoadJSON(text, late)
            local data = type(text) == "string" and Env.Decode(text)
            if not data or type(data.objects) ~= "table" then
                return false, "That config is broken"
            end
            local list = {}
            for index, given in data.objects do
                if type(given) == "table" and given.idx ~= nil and not Save.Ignore[given.idx] then
                    local rank = Save.UseLoadingOrder and table.find(Save.LoadingOrder, given.type) or math.huge
                    table.insert(list, { Data = given, Index = index, Rank = rank })
                end
            end
            table.sort(list, function(a, b)
                if a.Rank ~= b.Rank then
                    return a.Rank < b.Rank
                end
                return a.Index < b.Index
            end)
            loadKeys(data.keybindMenu)
            for _, entry in list do
                local run = late and task.defer or task.spawn
                run(loadOne, entry.Data)
            end
            return true
        end

        function Save:Save(name)
            if bad(name) then
                return false, "That name cannot be used for a config"
            end
            if not Env.Files then
                return false, "This executor cannot save files"
            end
            Save:CheckFolderTree()
            local text, ok, problem = Save:SaveJSON(name)
            if not ok then
                return false, problem
            end
            local wrote, failure = pcall(writefile, path(name), text)
            if not wrote then
                return false, "Could not save: " .. tostring(failure)
            end
            Save.Made[name] = true
            return true
        end

        function Save:Load(name, late)
            if bad(name) or not Env.Files or not Env.Has(path(name)) then
                return false, "There is no config with that name"
            end
            local ok, text = pcall(readfile, path(name))
            if not ok then
                return false, "Could not open that config"
            end
            return Save:LoadJSON(text, late)
        end

        function Save:Delete(name)
            if bad(name) or not Env.Files or not Env.Has(path(name)) then
                return false, "There is no config with that name"
            end
            if type(delfile) ~= "function" then
                return false, "This executor cannot delete files"
            end
            local ok, problem = pcall(delfile, path(name))
            if ok and Save:GetAutoloadConfig() == "none" then
                Save:DeleteAutoLoadConfig()
            end
            return ok, not ok and tostring(problem) or nil
        end

        function Save:GetAutoloadConfig()
            local spot = folder() .. "/autoload.txt"
            if not Env.Files or not Env.Has(spot) then
                return "none", false, "No config loads on start"
            end
            local ok, name = pcall(readfile, spot)
            if ok and name == "" then
                return "none", false, "No config loads on start"
            end
            if not ok or bad(name) or not Env.Has(path(name)) then
                return "none", false, "There is no config with that name"
            end
            Save.AutoloadConfig = name
            return name, true
        end

        function Save:SaveAutoloadConfig(name)
            if bad(name) or not Env.Files or not Env.Has(path(name)) then
                return false, "There is no config with that name to load on start"
            end
            local ok, problem = pcall(writefile, folder() .. "/autoload.txt", name)
            Save.AutoloadConfig = ok and name or Save.AutoloadConfig
            return ok, not ok and tostring(problem) or nil
        end

        function Save:DeleteAutoLoadConfig()
            local spot = folder() .. "/autoload.txt"
            if not Env.Files or not Env.Has(spot) then
                return false, "No config loads on start"
            end
            local ok, problem
            if type(delfile) == "function" then
                ok, problem = pcall(delfile, spot)
            else
                ok, problem = pcall(writefile, spot, "")
            end
            if not ok then
                return false, tostring(problem)
            end
            Save.AutoloadConfig = nil
            return true
        end

        function Save:LoadAutoloadConfig()
            local name, found, problem = Save:GetAutoloadConfig()
            if not found then
                if problem ~= "No config loads on start" then
                    Save.Library:Notify("Could not load the config: " .. tostring(problem))
                end
                return
            end
            local ok, failure = Save:Load(name, true)
            Save.Library:Notify(ok and "Loaded " .. name or "Could not load " .. name .. ": " .. tostring(failure))
        end

        function Save:BuildConfigSection(tab)
            local library = Save.Library
            if not library then
                Level.Fail("Emberpine: call SaveManager:SetLibrary(Library) first")
            end
            local box = tab:AddRightGroupbox("Configuration", "folder-cog")
            Save:SetIgnoreIndexes({ "SaveManager_ConfigList", "SaveManager_ConfigName", "SaveManager_Start" })
            local first, started = Save:GetAutoloadConfig()
            local list = box:AddDropdown("SaveManager_ConfigList", {
                AllowNull = true,
                Default = started and first or nil,
                Text = "Config",
                Tooltip = "Pick a saved setup.",
                Values = Save:RefreshConfigList(),
            })
            local name = box:AddInput(
                "SaveManager_ConfigName",
                { Placeholder = "New name", Text = "Name", Tooltip = "Type a name, then press Save." }
            )
            local start
            local function say(ok, problem, done)
                library:Notify(ok and done or "That did not work: " .. tostring(problem), 3)
            end
            local function sync()
                local current, found = Save:GetAutoloadConfig()
                start.Value = found and current == list.Value
            end
            box:AddButton({
                Text = "Save",
                Tooltip = "Saves your setup. Uses the name above if you typed one.",
                Func = function()
                    local target = name.Value ~= "" and name.Value or list.Value
                    local ok, problem = Save:Save(target)
                    if ok then
                        local names = Save:RefreshConfigList()
                        for _, other in names do
                            target = other:lower() == target:lower() and other or target
                        end
                        list:SetValues(names)
                        list:SetValue(target)
                        name:SetValue("")
                    end
                    say(ok, problem, "Saved " .. tostring(target))
                end,
            }):AddButton({
                Text = "Load",
                Tooltip = "Loads the picked setup.",
                Func = function()
                    local ok, problem = Save:Load(list.Value)
                    say(ok, problem, "Loaded " .. tostring(list.Value))
                end,
            })
            start = box:AddToggle("SaveManager_Start", {
                Default = started,
                Listed = false,
                Text = "Load On Start",
                Tooltip = "Uses this config every time the script runs.",
                Callback = function(on)
                    if not on then
                        Save:DeleteAutoLoadConfig()
                        return
                    end
                    local ok, problem = Save:SaveAutoloadConfig(list.Value)
                    if not ok then
                        say(ok, problem)
                        sync()
                    end
                end,
            })
            library.Toggles.SaveManager_Start = nil
            list:OnChanged(sync)
            box:AddButton({
                DoubleClick = true,
                Text = "Hold to Delete",
                Tooltip = "Deletes this config for good.",
                Func = function()
                    local target = list.Value
                    local ok, problem = Save:Delete(target)
                    list:SetValues(Save:RefreshConfigList())
                    say(ok, problem, "Deleted " .. tostring(target))
                end,
            })
            return box
        end

        Level.Wrap(Save)
        return Save
    end

    function Obsidian.ThemeManager()
        local themes = { AppliedToTab = false, Folder = "ObsidianLibSettings" }
        themes.BuiltInThemes = {
            Default = {
                1,
                {
                    AccentColor = "7d55ff",
                    BackgroundColor = "0f0f0f",
                    BackgroundImage = "",
                    FontColor = "ffffff",
                    MainColor = "191919",
                    OutlineColor = "282828",
                },
            },
        }
        local reason = "This menu uses its own themes. Pick one in Settings."

        function themes:SetLibrary(library)
            themes.Library = library
        end

        function themes:SetFolder(name)
            themes.Folder = name
        end

        function themes:CreateThemeManager(box)
            themes.AppliedToTab = true
            local library = themes.Library or box.Library
            if not themes.Attic then
                local attic = loose(library.Hub, library, "Themes")
                attic.Visible = false
                themes.Attic = attic
                local colors = attic:AddLabel("Colors")
                for _, name in { "BackgroundColor", "MainColor", "AccentColor", "OutlineColor", "FontColor" } do
                    colors:AddColorPicker(name, { Default = library.Scheme[name] })
                end
                drop(library.Labels, colors)
                local fonts =
                    { "BuilderSans", "Code", "Fantasy", "Gotham", "Jura", "Roboto", "RobotoMono", "SourceSans" }
                attic:AddDropdown("FontFace", { Default = "Code", Text = "Font", Values = fonts })
                attic:AddInput("BackgroundImage", { Text = "Picture" })
                local names = {}
                for name in themes.BuiltInThemes do
                    table.insert(names, name)
                end
                table.sort(names)
                attic:AddDropdown("ThemeManager_ThemeList", { Default = "Default", Text = "Theme", Values = names })
                attic:AddDropdown(
                    "ThemeManager_CustomThemeList",
                    { AllowNull = true, Text = "Own Themes", Values = {} }
                )
                attic:AddInput("ThemeManager_CustomThemeName", { Text = "Theme Name" })
                attic:AddInput("ThemeManager_ThemeJSON", { Text = "Theme Code" })
            end
            return box
        end

        function themes:CreateGroupBox(tab)
            local box = tab:AddLeftGroupbox("Themes", "paintbrush")
            box.Lazy = true
            box:Settle()
            return box
        end

        function themes:ApplyToTab(tab)
            return themes:CreateThemeManager(themes:CreateGroupBox(tab))
        end

        function themes:ApplyToGroupbox(box)
            return themes:CreateThemeManager(box)
        end

        function themes:GetPaths()
            return {}
        end

        function themes:ReloadCustomThemes()
            return {}
        end

        function themes:GetDefaultTheme()
            return "none", false, "No start theme picked"
        end

        function themes:GetContrastReport()
            return { PairName = "", Passes = true, Ratio = math.huge }
        end

        function themes:SaveJSON()
            return "{}", true
        end

        for _, name in { "BuildFolderTree", "CheckFolderTree", "ApplyTheme", "ApplyThemeData", "LoadJSON" } do
            themes[name] = function()
                return true
            end
        end
        for _, name in { "SaveCustomTheme", "Delete", "SaveDefault", "DeleteDefaultTheme" } do
            themes[name] = function()
                return false, reason
            end
        end
        quiet("LoadDefault SetDefaultTheme ThemeUpdate UpdateContrastWarning GetCustomTheme", themes)
        Env.Shared.ObsidianThemeManager = themes
        Level.Wrap(themes)
        return themes
    end

    return Obsidian
end

Modules.pointer = function()
    local Env = use("env")

    local Pointer = { Owner = nil }

    local press = {
        [Enum.UserInputType.MouseButton1] = true,
        [Enum.UserInputType.Touch] = true,
    }

    function Pointer.Drag(scope, object, handlers)
        scope:Connect(object.InputBegan, function(input)
            if
                not press[input.UserInputType]
                or Pointer.Owner
                or input.UserInputState == Enum.UserInputState.Change
            then
                return
            end
            local touch = input.UserInputType == Enum.UserInputType.Touch
            local owner = {}
            Pointer.Owner = owner
            if handlers.Start then
                local ok, accepted = pcall(handlers.Start, input)
                if not ok or accepted == false then
                    Pointer.Owner = nil
                    if not ok then
                        warn("Emberpine: " .. tostring(accepted))
                    end
                    return
                end
            end
            local moved, ended, left

            local function finish(lost)
                if Pointer.Owner ~= owner then
                    return
                end
                Pointer.Owner = nil
                scope:Remove(moved)
                scope:Remove(ended)
                scope:Remove(left)
                scope:Remove(finish)
                if handlers.Stop then
                    handlers.Stop(lost == true)
                end
            end

            scope:Add(finish)
            moved = scope:Connect(Env.Input.InputChanged, function(change)
                if
                    (touch and change == input)
                    or (not touch and change.UserInputType == Enum.UserInputType.MouseMovement)
                then
                    handlers.Move(change)
                end
            end)
            ended = scope:Connect(Env.Input.InputEnded, function(change)
                if change == input or (not touch and change.UserInputType == input.UserInputType) then
                    finish()
                end
            end)
            left = scope:Connect(Env.Input.WindowFocusReleased, function()
                finish(true)
            end)
        end)
    end

    return Pointer
end

Modules.popup = function()
    local Scope = use("scope")
    local Surface = use("surface")
    local Screen = use("screen")
    local Safe = use("safe")

    local Popup = {}

    function Popup.Open(hub, anchor, width, height, build)
        Popup.Close(hub)
        hub.Tip.Hide()
        local scope = Scope.new(hub.Scope)
        hub.Popup = scope
        scope:Add(function()
            if hub.Popup == scope then
                hub.Popup = nil
            end
        end)
        local back = scope:Make("TextButton", {
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            ZIndex = 50,
        })
        scope:Connect(back.Activated, function()
            if not hub.Holding then
                Popup.Close(hub)
            end
        end)
        local factor = Surface.Factor(hub)
        local spot, size = Surface.Spot(hub, anchor)
        local area = Surface.Area(hub)
        height = math.min(height, (area.Y - 24) / factor)
        local x = spot.X + size.X - width * factor
        local y = spot.Y + size.Y + 4
        if y + height * factor > area.Y - 6 then
            y = spot.Y - height * factor - 4
        end
        x, y = Surface.Clamp(hub, x, y, width * factor, height * factor)
        local frame = scope:Make("Frame", {
            Active = true,
            Corner = 8,
            Paint = { BackgroundColor3 = "raise" },
            Position = UDim2.fromOffset(x, y),
            Size = UDim2.fromOffset(width, height),
            ZIndex = 51,
        }, back)
        local edge = scope:Make("UIStroke", { Paint = { Color = "line" } }, frame)
        Safe.Put(edge, "ApplyStrokeMode", Enum.ApplyStrokeMode.Border)
        Surface.Scale(hub, scope, frame)
        build(scope, frame, height)
        back.Parent = hub.Gui
        Screen.Watch(scope, function()
            Popup.Close(hub)
        end)
        hub:Listen("look", scope, function()
            if Surface.Factor(hub) ~= factor then
                Popup.Close(hub)
            end
        end)
        scope:Add(task.spawn(function()
            while not scope.Dead do
                task.wait(0.1)
                if not scope.Dead and not Surface.Shown(hub, anchor) then
                    task.defer(scope.Sweep, scope)
                    return
                end
            end
        end))
        return scope
    end

    function Popup.Close(hub)
        local open = hub.Popup
        hub.Popup = nil
        if open then
            open:Sweep()
        end
    end

    return Popup
end

Modules.report = function()
    local Env = use("env")
    local Safe = use("safe")
    local Screen = use("screen")

    local Report = {}

    local function say(run)
        local ok, first, second = pcall(run)
        if not ok or first == nil or first == "" then
            return "unknown"
        end
        return tostring(first) .. (second ~= nil and second ~= "" and " " .. tostring(second) or "")
    end

    local function missing()
        local list = {}
        for _, entry in
            {
                { "cloneref", cloneref },
                { "delfile", delfile },
                { "getgenv", getgenv },
                { "gethui", gethui },
                { "isfile", isfile },
                { "isfolder", isfolder },
                { "listfiles", listfiles },
                { "makefolder", makefolder },
                { "queue_on_teleport", Env.Queue() },
                { "readfile", readfile },
                { "setclipboard", setclipboard or toclipboard },
                { "writefile", writefile },
            }
        do
            if type(entry[2]) ~= "function" then
                table.insert(list, entry[1])
            end
        end
        for name, key in
            { GuiService = "Gui", HttpService = "Http", TeleportService = "Teleport", TweenService = "Tween" }
        do
            if not Env[key] then
                table.insert(list, name)
            end
        end
        if not Font or not use("scope").Regular then
            table.insert(list, "Font")
        end
        table.sort(list)
        return list
    end

    local function joined(list)
        return #list > 0 and table.concat(list, ", ") or "nothing"
    end

    local function hide(text, word, stand)
        word = tostring(word or "")
        if word == "" then
            return text
        end
        local pattern = word:gsub("%p", "%%%0")
        pattern = (word:match("^[%w_]") and "%f[%w_]" or "") .. pattern .. (word:match("[%w_]$") and "%f[^%w_]" or "")
        return (text:gsub(pattern, stand))
    end

    function Report.Clean(text)
        text =
            text:gsub("%f[%a]%a:[\\/][^\n:\"'*?<>|]*[\\/]", ""):gsub("/Users/[^/\n]+/", "/"):gsub("/home/[^/\n]+/", "/")
        pcall(function()
            text = hide(text, game.JobId, "server")
        end)
        pcall(function()
            for _, player in Env.Players:GetPlayers() do
                if player ~= Env.Player then
                    text = hide(text, player.Name, "someone")
                end
            end
        end)
        local me = Env.Player
        if me then
            for _, key in { "Name", "DisplayName", "UserId" } do
                local word = Safe.Read(me, key, "")
                if key ~= "UserId" or #tostring(word) > 3 then
                    text = hide(text, word, "player")
                end
            end
        end
        return text
    end

    function Report.Text(hub)
        local lines = {
            "Emberpine 1.4.2",
            "Script: " .. Report.Clean(hub.Title),
            "Executor: " .. say(function()
                return (identifyexecutor or getexecutorname)()
            end),
            "Roblox: " .. say(function()
                return version()
            end),
            "Device: " .. (Screen.Touch and "phone" or "PC"),
            "Missing: " .. joined(missing()),
            "Skipped: " .. joined(Safe.Skipped),
            "",
            #hub.Logs > 0 and Report.Clean(table.concat(hub.Logs, "\n")) or "The log is empty",
        }
        return table.concat(lines, "\n")
    end

    return Report
end

Modules.rowmenu = function()
    local Safe = use("safe")
    local Fit = use("fit")
    local Env = use("env")
    local Scope = use("scope")
    local Screen = use("screen")
    local Popup = use("popup")
    local Pointer = use("pointer")

    local Rowmenu = {}

    local width = 210

    local near = { choice = true, number = true, pick = true, slider = true }

    local function plain(item)
        if item.Rest then
            return item.Default == true
        end
        return item:AtDefault() or near[item.Kind] and select(3, item:Peek(item.Default))
    end

    function Rowmenu.Items(item)
        local hub, kind, list = item.Hub, item.Kind, {}
        if hub.Old or item.Options.Menu == false or item.Place and item.Place.Tab == hub.SettingsTab then
            return list
        end
        local key = item.KeyItem
        if not Screen.Touch and (kind == "toggle" or kind == "button" and not item.Options.Confirm) then
            if not key then
                table.insert(list, { Name = "Set Key", Key = true })
            elseif key.Own then
                table.insert(list, {
                    Name = "Remove Key",
                    Run = function()
                        key:Set("None")
                        hub:DropKey(item)
                    end,
                })
            end
        end
        if kind == "toggle" and not item.Options.Risk and hub.Look.List then
            local pinned = hub:Pinned(item)
            table.insert(list, {
                Name = "Pin to Side List",
                On = pinned,
                Run = function()
                    hub:Pin(item, not pinned)
                end,
            })
        end
        if item.Value ~= nil and not item.Locked and not plain(item) then
            table.insert(list, {
                Name = "Back to Default",
                Run = function()
                    if not item.Locked then
                        item:Reset()
                    end
                end,
            })
        end
        return list
    end

    local function listen(scope, item)
        local hub = item.Hub
        if Env.Shared.EmberpineCapture or item.KeyItem then
            return
        end
        hub:GiveKey(item)
        item:Refresh()
        task.defer(function()
            local key = item.KeyItem
            local started = scope.Chip and key and use("controls").Capture(scope, hub, key, scope.Chip)
            if not started and key and key.Own and key.Value == "None" then
                hub:DropKey(item)
            end
        end)
    end

    function Rowmenu.Open(scope, item, anchor, note)
        local hub = item.Hub
        local list = Rowmenu.Items(item)
        if #list == 0 or scope.Dead or hub.Closed then
            return false
        end
        local line = Fit.Row((Screen.Phone or Screen.Touch) and 44 or 32)
        local top = 0
        if note then
            for part in note:gmatch("[^\n]+") do
                top += math.ceil(#part / 24) * Fit.Wide(24)
            end
            top = math.min(top, Fit.Wide(144)) + 10
        end
        Popup.Open(hub, anchor, Fit.Wide(width), #list * line + 10 + top, function(pop, frame)
            if note then
                pop:Make("TextLabel", {
                    Paint = { TextColor3 = "dim" },
                    Position = UDim2.fromOffset(12, 6),
                    Size = UDim2.new(1, -24, 0, top - 6),
                    Text = note,
                    TextSize = 17,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    TextWrapped = true,
                    TextYAlignment = Enum.TextYAlignment.Top,
                }, frame)
            end
            for index, entry in list do
                local button = pop:Make("TextButton", {
                    BackgroundTransparency = 1,
                    Corner = 5,
                    Pad = { 0, 10, 0, 18 },
                    Paint = { BackgroundColor3 = "line", TextColor3 = "text" },
                    Position = UDim2.fromOffset(5, 5 + top + (index - 1) * line),
                    Size = UDim2.new(1, -10, 0, line),
                    Text = entry.Name,
                    TextXAlignment = Enum.TextXAlignment.Left,
                }, frame)
                if entry.On then
                    pop:Make("Frame", {
                        AnchorPoint = Vector2.new(0, 0.5),
                        Corner = 2,
                        Paint = { BackgroundColor3 = "lamp" },
                        Position = UDim2.new(0, -12, 0.5, 0),
                        Size = UDim2.fromOffset(4, 14),
                    }, button)
                end
                pop:Connect(button.MouseEnter, function()
                    Safe.Put(button, "BackgroundTransparency", 0)
                end)
                pop:Connect(button.MouseLeave, function()
                    Safe.Put(button, "BackgroundTransparency", 1)
                end)
                pop:Connect(button.Activated, function()
                    if hub.Holding then
                        return
                    end
                    Popup.Close(hub)
                    if entry.Key then
                        listen(scope, item)
                    else
                        entry.Run()
                    end
                end)
            end
        end)
        return true
    end

    local function press(scope, item, object, input)
        local hub, from = item.Hub, input.Position
        local wait = Scope.new(scope)
        local opened, timer = false, nil
        local function stop()
            wait:Sweep()
        end
        wait:Add(function()
            if timer then
                pcall(task.cancel, timer)
            end
            if opened then
                task.delay(0.15, function()
                    hub.Holding = nil
                end)
            end
        end)
        local tip = hub.Look.Tips and (item.Tip or item.Kind == "button" and item.Locked) or nil
        timer = task.delay(tip and 1 or 0.5, function()
            timer = nil
            if Pointer.Owner or hub.Popup or not Rowmenu.Open(scope, item, object, tip and tostring(tip)) then
                stop()
                return
            end
            opened, hub.Holding = true, true
        end)
        wait:Connect(Env.Input.InputChanged, function(change)
            if change == input and not opened then
                local x, y = change.Position.X - from.X, change.Position.Y - from.Y
                if x * x + y * y > 100 then
                    stop()
                end
            end
        end)
        wait:Connect(Env.Input.InputEnded, function(change)
            if change == input then
                stop()
            end
        end)
        task.defer(function()
            if not wait.Dead then
                wait:Connect(Env.Input.InputBegan, function(other)
                    if other ~= input then
                        stop()
                    end
                end)
            end
        end)
        wait:Connect(Env.Input.WindowFocusReleased, stop)
        if scope.Page then
            wait:Connect(scope.Page:GetPropertyChangedSignal("CanvasPosition"), function()
                if not opened then
                    stop()
                end
            end)
        end
        return stop
    end

    function Rowmenu.Bind(scope, item, object)
        if item.Hub.Old or item.Options.Menu == false then
            return
        end
        local stop
        scope:Connect(object.InputBegan, function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton2 then
                if not Env.Shared.EmberpineCapture then
                    Rowmenu.Open(scope, item, object)
                end
            elseif
                input.UserInputType == Enum.UserInputType.Touch
                and input.UserInputState ~= Enum.UserInputState.Change
            then
                if stop then
                    stop()
                end
                stop = press(scope, item, object, input)
            end
        end)
    end

    return Rowmenu
end

Modules.safe = function()
    local Safe = { Skipped = {}, Listeners = {} }

    local seen = {}

    local function nothing() end

    local function silent()
        return {
            Connect = function()
                return { Disconnect = nothing }
            end,
        }
    end

    function Safe.Note(name, problem)
        if seen[name] then
            return
        end
        seen[name] = tostring(problem)
        table.insert(Safe.Skipped, name)
        for listener in table.clone(Safe.Listeners) do
            listener(name, seen[name])
        end
    end

    function Safe.Listen(scope, listener)
        for _, name in Safe.Skipped do
            listener(name, seen[name])
        end
        Safe.Listeners[listener] = true
        scope:Add(function()
            Safe.Listeners[listener] = nil
        end)
    end

    local function class(object)
        local ok, name = pcall(function()
            return object.ClassName
        end)
        return ok and tostring(name) or typeof(object)
    end

    local function write(object, property, value)
        object[property] = value
    end

    function Safe.Put(object, property, value)
        local ok, problem = pcall(write, object, property, value)
        if not ok then
            Safe.Note(class(object) .. "." .. property, problem)
        end
        return ok
    end

    local function fill(object, props)
        for property, value in props do
            object[property] = value
        end
    end

    function Safe.Fill(object, props)
        if not pcall(fill, object, props) then
            for property, value in props do
                Safe.Put(object, property, value)
            end
        end
    end

    local function read(object, property)
        return object[property]
    end

    function Safe.Read(object, property, other)
        local ok, value = pcall(read, object, property)
        if not ok then
            Safe.Note(class(object) .. "." .. property, value)
        end
        return if ok and value ~= nil then value else other
    end

    function Safe.Changed(scope, object, property, handler)
        local ok, signal = pcall(function()
            return object:GetPropertyChangedSignal(property)
        end)
        if ok then
            return scope:Connect(signal, handler)
        end
        Safe.Note(class(object) .. "." .. property, signal)
        return nil
    end

    function Safe.New(name)
        local ok, object = pcall(Instance.new, name)
        if ok then
            return object
        end
        if name:sub(1, 2) ~= "UI" then
            error(object, 0)
        end
        Safe.Note(name, object)
        return {
            ClassName = name,
            AbsoluteContentSize = Vector2.zero,
            Destroy = nothing,
            GetPropertyChangedSignal = silent,
        }
    end

    return Safe
end

Modules.scope = function()
    local Theme = use("theme")
    local Env = use("env")
    local Safe = use("safe")
    local Level = use("level")
    local Fit = use("fit")

    local Scope = {}
    Scope.__index = Scope

    local family = "rbxasset://fonts/families/TitilliumWeb.json"
    pcall(function()
        Scope.Regular = Font.new(family)
        Scope.Bold = Font.new(family, Enum.FontWeight.Bold)
    end)

    function Scope.Face(object, bold)
        if not Scope.Regular or not Safe.Put(object, "FontFace", bold and Scope.Bold or Scope.Regular) then
            Safe.Put(object, "Font", Enum.Font.TitilliumWeb)
        end
    end

    local base = {
        Frame = { BorderSizePixel = 0 },
        ScrollingFrame = {
            BorderSizePixel = 0,
            BackgroundTransparency = 1,
            ScrollBarThickness = 4,
            CanvasSize = UDim2.new(),
            ScrollingDirection = Enum.ScrollingDirection.Y,
            ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
        },
        TextLabel = {
            BorderSizePixel = 0,
            BackgroundTransparency = 1,
            TextSize = 19,
            TextXAlignment = Enum.TextXAlignment.Left,
        },
        TextButton = { BorderSizePixel = 0, AutoButtonColor = false, TextSize = 19, Text = "" },
        TextBox = {
            BorderSizePixel = 0,
            TextSize = 19,
            Text = "",
            ClearTextOnFocus = false,
            TextXAlignment = Enum.TextXAlignment.Left,
        },
        ImageLabel = { BorderSizePixel = 0, BackgroundTransparency = 1 },
        UIListLayout = { SortOrder = Enum.SortOrder.LayoutOrder },
    }

    function Scope.new(parent)
        local scope = setmetatable({ Held = {}, Made = {}, Painted = {}, Parent = parent, Dead = false }, Scope)
        Theme.Scopes[scope] = true
        if parent then
            parent.Held[scope] = true
        end
        return scope
    end

    function Scope:Add(thing)
        if self.Dead then
            Scope.Drop(thing)
            return thing
        end
        self.Held[thing] = true
        return thing
    end

    function Scope:Remove(thing)
        if self.Held[thing] then
            self.Held[thing] = nil
            Scope.Drop(thing)
        end
    end

    function Scope:Connect(signal, handler)
        return self:Add(signal:Connect(Level.Home and function(...)
            Level.Raise()
            handler(...)
        end or handler))
    end

    function Scope.Drop(thing)
        local kind = typeof(thing)
        if kind == "Instance" then
            thing:Destroy()
        elseif kind == "RBXScriptConnection" then
            thing:Disconnect()
        elseif kind == "function" then
            local ok, problem = Level.Call(thing)
            if not ok then
                warn("Emberpine cleanup: " .. tostring(problem))
            end
        elseif kind == "thread" then
            pcall(task.cancel, thing)
        elseif kind == "table" then
            local ok, problem = pcall(function()
                local stop = thing.Sweep or thing.Disconnect or thing.Destroy
                stop(thing)
            end)
            if not ok then
                warn("Emberpine cleanup: " .. tostring(problem))
            end
        end
    end

    function Scope:Sweep()
        if self.Dead then
            return
        end
        self.Dead = true
        Theme.Scopes[self] = nil
        if self.Parent then
            self.Parent.Held[self] = nil
        end
        local held = self.Held
        self.Held, self.Made, self.Painted = {}, {}, {}
        local last = {}
        for thing in held do
            if typeof(thing) == "Instance" then
                table.insert(last, thing)
            elseif type(thing) == "function" or type(thing) == "table" then
                Scope.Drop(thing)
            end
        end
        for thing in held do
            local kind = type(thing)
            if kind == "thread" or typeof(thing) == "RBXScriptConnection" then
                Scope.Drop(thing)
            end
        end
        for _, thing in last do
            thing:Destroy()
        end
    end

    function Scope:Paint(object, paint, fade)
        local entry = { object, paint, fade }
        table.insert(self.Painted, entry)
        Theme.Apply(entry)
        return entry
    end

    function Scope:Repaint(entry, property, role)
        if entry[2][property] ~= role then
            entry[2][property] = role
            Safe.Put(entry[1], property, Theme.Colors[role])
        end
    end

    function Scope:Make(class, props, parent)
        local object = Safe.New(class)
        if base[class] then
            Safe.Fill(object, base[class])
        end
        local text = class == "TextLabel" or class == "TextButton" or class == "TextBox"
        if text then
            Scope.Face(object, props.Bold)
        end
        local plain = {}
        for property, value in props do
            if property == "Corner" then
                local corner = Safe.New("UICorner")
                Safe.Put(corner, "CornerRadius", UDim.new(0, value))
                corner.Parent = object
            elseif property == "Pad" then
                local pad = Safe.New("UIPadding")
                Safe.Fill(pad, {
                    PaddingTop = UDim.new(0, value[1]),
                    PaddingRight = UDim.new(0, value[2]),
                    PaddingBottom = UDim.new(0, value[3]),
                    PaddingLeft = UDim.new(0, value[4]),
                })
                pad.Parent = object
            elseif property == "Paint" then
                self:Paint(object, value, props.Fade)
            elseif property ~= "Fade" and property ~= "Bold" then
                plain[property] = value
            end
        end
        if text then
            plain.TextSize = Fit.Size(plain.TextSize or base[class].TextSize)
        end
        Safe.Fill(object, plain)
        object.Parent = parent
        self.Made[object] = true
        if text then
            Fit.Add(object)
        end
        if not parent or not self.Made[parent] then
            self:Add(object)
        end
        return object
    end

    local playing = setmetatable({}, { __mode = "k" })

    function Scope:Tween(object, seconds, goal)
        if not Theme.Motion then
            if playing[object] then
                playing[object]:Cancel()
                playing[object] = nil
            end
            Safe.Fill(object, goal)
            return
        end
        local ok = pcall(function()
            local tween =
                Env.Tween:Create(object, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
            playing[object] = tween
            tween:Play()
        end)
        if not ok then
            Safe.Fill(object, goal)
        end
    end

    return Scope
end

Modules.screen = function()
    local Env = use("env")
    local Safe = use("safe")

    local Screen = { Size = Vector2.new(1280, 720), Ready = false, Phone = false, Listeners = {} }

    local least = Vector2.new(320, 240)
    local running
    local users = 0

    local function measure()
        local camera = workspace.CurrentCamera
        local size = camera and Safe.Read(camera, "ViewportSize", Screen.Size)
        if not size or size.X < least.X or size.Y < least.Y then
            return
        end
        local phone = size.Y < 480 or size.X < 620
        local touch = Safe.Read(Env.Input, "TouchEnabled", false) and not Safe.Read(Env.Input, "MouseEnabled", true)
        if Screen.Ready and size == Screen.Size and phone == Screen.Phone and touch == Screen.Touch then
            return
        end
        Screen.Size, Screen.Phone, Screen.Ready = size, phone, true
        Screen.Touch = touch
        for listener in table.clone(Screen.Listeners) do
            task.spawn(listener)
        end
    end

    function Screen.Start(scope)
        users += 1
        scope:Add(function()
            users -= 1
            if users == 0 then
                running:Sweep()
                running = nil
            end
        end)
        if running then
            measure()
            return
        end
        scope = use("scope").new()
        running = scope
        local link, pending

        local function request()
            if pending then
                return
            end
            pending = true
            task.defer(function()
                pending = false
                if not scope.Dead then
                    measure()
                end
            end)
        end

        local function bind()
            if link then
                scope:Remove(link)
                link = nil
            end
            local camera = workspace.CurrentCamera
            if camera then
                link = Safe.Changed(scope, camera, "ViewportSize", request)
            end
            request()
        end

        scope:Connect(workspace:GetPropertyChangedSignal("CurrentCamera"), bind)
        bind()
        measure()
        scope:Add(task.spawn(function()
            while not scope.Dead do
                task.wait(Screen.Ready and 3 or 0.5)
                measure()
            end
        end))
    end

    function Screen.Watch(scope, listener)
        Screen.Listeners[listener] = true
        scope:Add(function()
            Screen.Listeners[listener] = nil
        end)
    end

    return Screen
end

Modules.section = function()
    local Icons = use("icons")
    local Util = use("util")
    local Env = use("env")
    local Live = use("live")

    local Section = {}
    Section.__index = Section
    Section.Guarded = "section"

    local Tab = {}
    Tab.__index = Tab
    Tab.Guarded = "tab"

    local common = "Text Id Tip Shown Save Alert Owner Risk Menu Words"
    local allowed = {
        toggle = "Default Changed Run Every Key KeyMode Children Listed Stuck Pin Pause",
        slider = "Default Changed Min Max Step Unit Format",
        pick = "Default Changed Values Many Max Optional Players Empty Display",
        choice = "Default Changed Values",
        number = "Default Changed Min Max",
        text = "Default Changed Max Empty Secret Live",
        key = "Default Changed Pressed Hold Toggles KeysOnly",
        color = "Default Changed Alpha",
        button = "Pressed Confirm Icon Style Half",
        label = "State",
        paragraph = "Title Body Markdown",
        code = "Body",
        divider = "",
        progress = "Value Max Format",
        graph = "Points Unit Height Format",
        stats = "Names",
        table = "Columns Empty Rows",
        list = "Rows Empty",
        image = "Image Height Caption",
        viewport = "Object Height Spin",
        players = "Pressed Buttons Me Distance",
        custom = "Object Height",
    }

    local rename = {
        Name = "Text",
        Title = "Text",
        Flag = "Id",
        Callback = "Changed",
        Func = "Changed",
        Value = "Default",
        CurrentValue = "Default",
        CurrentOption = "Default",
        CurrentKeybind = "Default",
        Color = "Default",
        MultipleOptions = "Many",
        PlaceholderText = "Empty",
        Tooltip = "Tip",
        Description = "Tip",
        Desc = "Tip",
        Options = "Values",
        Items = "Values",
        Multi = "Many",
        Increment = "Step",
        Suffix = "Unit",
        Content = "Body",
        Risky = "Risk",
    }

    local valued = {
        toggle = true,
        slider = true,
        pick = true,
        choice = true,
        number = true,
        text = true,
        key = true,
        color = true,
    }

    local pressable = { button = true, key = true, players = true }

    local lists = {}
    for kind, line in allowed do
        local list = {}
        for name in (common .. " " .. line):gmatch("%a+") do
            table.insert(list, name)
        end
        lists[kind] = list
    end

    local function tidy(hub, kind, first, second)
        local options = {}
        if type(first) == "table" then
            options = first
        elseif type(second) == "table" then
            options = table.clone(second)
            if options.Text == nil then
                options.Text = first
            end
        else
            options.Text = first
            if type(second) == "function" then
                options[pressable[kind] and "Pressed" or "Changed"] = second
            elseif second ~= nil then
                options.Default = second
            end
        end
        if kind == "slider" and type(options.Range) == "table" then
            options = table.clone(options)
            options.Min, options.Max, options.Range = options.Range[1], options.Range[2], nil
        end
        local fixed = {}
        for name, value in options do
            local target = name
            if not table.find(lists[kind], name) then
                target = rename[name]
                if target == "Changed" and pressable[kind] then
                    target = "Pressed"
                end
                if not target or not table.find(lists[kind], target) then
                    local near = Util.Closest(name, lists[kind])
                    hub:Warn(
                        ("%s %q has no option %q.%s"):format(
                            kind,
                            tostring(options.Text or options.Name or ""),
                            tostring(name),
                            near and (" Did you mean %q?"):format(near) or ""
                        )
                    )
                    target = nil
                end
            end
            if target and (fixed[target] == nil or target == name) then
                fixed[target] = value
            end
        end
        return fixed
    end

    local function need(condition, message)
        if not condition then
            error("Emberpine: " .. message, 5)
        end
    end

    local check = {}

    local function number(hub, options, name, least, most)
        local value = options[name]
        if value == nil then
            return
        end
        local fixed = tonumber(value)
        if not fixed or fixed ~= fixed then
            hub:Warn(("%s should be a number, not %s"):format(name, tostring(value)))
            options[name] = nil
        else
            options[name] = math.clamp(fixed, least or -math.huge, most or math.huge)
        end
    end

    function check.toggle(options, hub)
        need(options.Run == nil or type(options.Run) == "function", "Run must be a function")
        local mode = options.KeyMode
        need(mode == nil or mode == "Toggle" or mode == "Hold", 'KeyMode is "Toggle" or "Hold"')
        options.Stuck = options.Stuck or nil
        number(hub, options, "Stuck", 1)
        if options.Pin == true and options.Risk then
            hub:Warn(("%s has Risk, so it cannot be pinned"):format(tostring(options.Text)))
        end
    end

    function check.slider(options)
        options.Min, options.Max = options.Min or 0, options.Max or 100
        need(type(options.Min) == "number" and type(options.Max) == "number", "a slider needs numbers for Min and Max")
        need(options.Min < options.Max, ("slider %q needs Min smaller than Max"):format(options.Text))
        options.Step = tonumber(options.Step) or 1
        if options.Step <= 0 then
            options.Step = 1
        end
    end

    local function people()
        local list = {}
        for _, player in Env.Players:GetPlayers() do
            if player ~= Env.Player then
                table.insert(list, Util.Person(player))
            end
        end
        table.sort(list)
        return list
    end

    function check.number(options, hub)
        number(hub, options, "Min")
        number(hub, options, "Max")
        need(
            (options.Min or -math.huge) <= (options.Max or math.huge),
            ("number %q needs Min smaller than Max"):format(options.Text)
        )
    end

    function check.text(options, hub)
        number(hub, options, "Max", 1)
    end

    function check.progress(options, hub)
        number(hub, options, "Max")
    end

    function check.graph(options, hub)
        number(hub, options, "Height", 40)
        number(hub, options, "Points", 2, 500)
    end

    function check.list(options, hub)
        number(hub, options, "Rows", 1, 200)
    end

    function check.image(options, hub)
        number(hub, options, "Height", 1)
    end

    check.viewport, check.custom = check.image, check.image

    function check.pick(options, hub)
        if options.Players then
            options.Values = people
        end
        if type(options.Values) == "function" then
            local source = options.Values
            options.Source = function()
                return Util.Names(source)
            end
            local list, problem = options.Source()
            if not list then
                hub:Warn(tostring(options.Text) .. ": " .. tostring(problem))
            end
            options.Values = list or {}
        end
        need(options.Max == nil or type(options.Max) == "number" and options.Max >= 1, "Max has to be 1 or more")
        options.Values = options.Values or {}
        need(type(options.Values) == "table", ("%q needs a list of Values"):format(options.Text))
        local values = {}
        for _, value in options.Values do
            table.insert(values, tostring(value))
        end
        options.Values = values
        if type(options.Default) == "table" and not options.Many then
            options.Default = options.Default[1]
        end
        if type(options.Default) == "number" and not options.Many then
            local text = tostring(options.Default)
            options.Default = table.find(values, text) and text or values[options.Default]
        end
    end

    function check.choice(options, hub)
        check.pick(options, hub)
        need(#options.Values > 0, ("%q needs at least one of Values"):format(options.Text))
    end

    function check.table(options)
        need(
            type(options.Columns) == "table" and #options.Columns > 0,
            'a table needs Columns, like { "Mode", "Per min" }'
        )
    end

    function check.stats(options)
        need(type(options.Names) == "table" and #options.Names > 0, 'stats need Names, like { "Wins", "Losses" }')
    end

    local function free(section, id, owner, items)
        items = items or section.Hub.Items
        local long = (section.Tab.Name .. "." .. (section.Title or "") .. "."):gsub("%s", "")
        local choices = { id, long .. id }
        if owner then
            table.insert(choices, long .. owner.Id .. "." .. id)
        end
        for _, choice in choices do
            if not items[choice] then
                return choice
            end
        end
        local count = 2
        while items[long .. id .. count] do
            count += 1
        end
        return long .. id .. count
    end

    local function spot(section, over, name)
        return Util.Mark(table.concat({ section.Tab.Name, section.Title or "", over or "", name }, "\n"))
    end

    local function add(section, kind, options, owner)
        local hub = section.Hub
        local live
        if kind == "label" and type(options.Text) == "function" then
            live, options.Text = options.Text, ""
        elseif kind == "paragraph" then
            local slot = options.Body ~= nil and "Body" or "Text"
            if type(options[slot]) == "function" then
                live, options[slot] = options[slot], ""
            end
        end
        options.Text = options.Text ~= nil and tostring(options.Text) or nil
        if valued[kind] then
            need(options.Text and options.Text ~= "", ("a %s needs a name as its first value"):format(kind))
        end
        if check[kind] then
            check[kind](options, hub)
        end
        local id, home
        if valued[kind] then
            id = options.Id and tostring(options.Id) or options.Text:gsub("%s", "")
            if not options.Id then
                home = id
                id = free(section, id, owner)
            end
        elseif options.Id then
            id = tostring(options.Id)
        end
        local over, above = owner and owner.Spot, owner and owner.Trail
        local item = hub:Register(
            kind,
            id,
            options,
            section,
            home and spot(section, over, home),
            home and spot(section, above, home)
        )
        item.Spot = spot(section, over, (item.Text:gsub("%s", "")))
        item.Trail = home and item.Alias or id and "#" .. id or item.Spot
        if live then
            item:Set(live)
        end
        if kind == "button" and not id and not hub.Old then
            item.Nick = free(section, (item.Text:gsub("%s", "")), owner, hub.Nicks)
            hub.Nicks[item.Nick] = item
        end
        if kind == "toggle" or kind == "button" then
            hub:Sign(item)
        end
        if owner then
            item.Owner = owner
            table.insert(owner.Children, item)
        end
        if options.Half then
            local last = section.Items[#section.Items]
            item.Half = last and last.Half == 1 and 2 or 1
        end
        table.insert(section.Items, item)
        if kind == "toggle" and options.Key then
            hub:DropKey(item)
            item.KeyItem = hub:Register("key", free(section, id .. "Key", owner), {
                Text = options.Text .. " Key",
                Default = options.Key == true and "None" or options.Key,
                Mode = options.KeyMode or "Toggle",
                Save = options.Save,
                Toggles = item,
            }, section, home and spot(section, over, home .. "Key"), home and spot(
                section,
                above,
                home .. "Key"
            ))
        end
        if kind == "key" and options.Toggles then
            hub:DropKey(options.Toggles)
            options.Toggles.KeyItem = item
        end
        hub:Signal("content")
        return item
    end

    local makers = {}

    local function maker(name, kind, prepare)
        makers[name] = function(section, owner, first, second)
            if prepare then
                first, second = prepare(first, second)
            end
            return add(section, kind, tidy(section.Hub, kind, first, second), owner)
        end
    end

    local function plain(name)
        return function(first, second)
            if type(first) == "table" and (#first > 0 or next(first) == nil) then
                return { [name] = first }
            end
            return first, second
        end
    end

    maker("Toggle", "toggle")
    maker("Slider", "slider")
    maker("Pick", "pick")
    maker("Choice", "choice")
    maker("Number", "number")
    maker("Text", "text")
    maker("Key", "key")
    maker("Color", "color")
    maker("Button", "button")
    maker("Label", "label")
    maker("Divider", "divider")
    maker("Progress", "progress", function(first, second)
        if type(first) == "table" and first.Value ~= nil then
            first = table.clone(first)
        end
        return first, second
    end)
    maker("Graph", "graph")
    maker("Stats", "stats", plain("Names"))
    maker("Table", "table", plain("Columns"))
    maker("List", "list")
    maker("Image", "image", function(first, second)
        if type(first) == "table" then
            return first
        end
        local options = type(second) == "table" and table.clone(second) or {}
        options.Image = options.Image or first
        return options
    end)
    maker("Viewport", "viewport", function(first, second)
        if typeof(first) == "Instance" then
            local options = type(second) == "table" and table.clone(second) or {}
            options.Object = first
            return options
        end
        return first, second
    end)
    maker("Players", "players")
    maker("Custom", "custom", function(first, second)
        if typeof(first) == "Instance" then
            local options = type(second) == "table" and table.clone(second) or {}
            options.Object = first
            return options
        end
        return first, second
    end)
    local function prose(first, second)
        if type(first) == "string" then
            if type(second) == "table" and #second > 0 then
                return { Title = first, Body = second }
            elseif type(second) == "table" then
                second = table.clone(second)
                if second.Body or second.Content then
                    second.Title = second.Title or first
                else
                    second.Body = first
                end
                return second
            end
            return {
                Title = second ~= nil and first or nil,
                Body = type(second) == "function" and second or second ~= nil and tostring(second) or first,
            }
        elseif type(first) == "function" then
            second = type(second) == "table" and table.clone(second) or {}
            second.Body = first
            return second
        end
        return first
    end
    maker("Paragraph", "paragraph", prose)
    maker("Markdown", "paragraph", function(first, second)
        first = prose(first, second)
        need(type(first) == "table", "Markdown needs some text")
        first = table.clone(first)
        first.Markdown = true
        return first
    end)
    maker("Code", "code", function(first, second)
        if type(first) == "string" then
            if type(second) == "table" then
                second = table.clone(second)
                second.Body = second.Body or second.Content or first
                return second
            end
            return { Body = type(second) == "string" and second or first }
        end
        return first
    end)

    makers.Dropdown = makers.Pick
    makers.Input = makers.Text
    makers.Keybind = makers.Key
    makers.ColorPicker = makers.Color

    Section.Makers = makers

    for name, make in makers do
        Section[name] = function(self, first, second)
            return make(self, nil, first, second)
        end
    end

    function Section:SetTitle(title)
        self.Title = title
        self.Hub:Signal("titles")
    end

    function Section:Collapse(closed)
        self.Closed = closed ~= false
        self.Hub:Signal("titles")
    end

    function Section.Tab(hub, name, icon, options)
        if icon and not Icons.Find(icon) then
            local near = Icons.Near(tostring(icon))
            hub:Warn(
                ('there is no icon called "%s".%s'):format(
                    tostring(icon),
                    near and (' Did you mean "%s"?'):format(near) or ""
                )
            )
        end
        return setmetatable({
            Hub = hub,
            Name = name,
            Icon = icon,
            Sections = {},
            Pages = {},
            Index = #hub.Tabs + 1,
            Last = options.Last == true,
            Badge = options.Badge ~= "" and options.Badge or nil,
        }, Tab)
    end

    function Tab:Section(title, side, options)
        if type(title) == "table" then
            options = title
            title, side = options.Title or options.Text or options.Name, options.Side
        end
        options = options or {}
        if side ~= nil then
            side = tostring(side):lower()
            assert(
                side == "left" or side == "right" or side == "full",
                'Emberpine: a section goes "Left", "Right" or "Full"'
            )
        end
        local section = setmetatable({
            Hub = self.Hub,
            Tab = self,
            Title = title,
            Side = side,
            Items = {},
            Closed = options.Closed == true,
            Folds = options.Folds ~= false,
        }, Section)
        table.insert(self.Sections, section)
        self.Hub:Signal("content")
        self.Hub:Later()
        return section
    end

    function Tab:Page(name, icon)
        assert(type(name) == "string", "Emberpine: a page needs a name")
        local page = Section.Tab(self.Hub, name, icon, {})
        page.Parent = self
        table.insert(self.Pages, page)
        self.Hub:Signal("tabs")
        return page
    end

    function Tab:Main(first, second)
        if not self.Top then
            self.Top = setmetatable({ Hub = self.Hub, Tab = self, Items = {}, Side = "top", Folds = false }, Section)
            table.insert(self.Sections, 1, self.Top)
        end
        local item = self.Top:Toggle(first, second)
        item.Main = true
        self.Hub:Signal("content")
        return item
    end

    function Tab:Stats(names)
        return (self.Top or self:Quick()):Stats(names)
    end

    function Tab:Quick()
        if not self.Loose then
            self.Loose = self:Section()
        end
        return self.Loose
    end

    for name in makers do
        if name ~= "Stats" then
            Tab[name] = function(self, first, second)
                local section = self:Quick()
                return section[name](section, first, second)
            end
        end
    end

    function Tab:SetBadge(text)
        self.Badge = text and text ~= "" and tostring(text) or nil
        self.Hub:Signal("marks")
    end

    function Tab:Show(shown)
        self.Hidden = shown == false
        self.Hub:Signal("tabs")
    end

    function Tab:Select()
        self.Hub:Select(self)
    end

    return Section
end

Modules.settings = function()
    local Env = use("env")
    local Screen = use("screen")
    local Fit = use("fit")
    local Theme = use("theme")
    local Util = use("util")
    local Report = use("report")

    local Settings = {}

    local function said(hub)
        return function(ok, problem, done)
            if ok then
                hub:Say(done, nil, "good", 2)
            else
                hub:Say("That did not work", problem, "bad")
            end
        end
    end

    local function summary(count, on)
        local text = count == 1 and "1 setting changes." or count .. " settings change."
        if #on == 0 then
            return text
        end
        local risky, safe = {}, {}
        for _, item in on do
            table.insert(item.Options.Risk and risky or safe, item.Text .. (item.Options.Risk and " (Risky)" or ""))
        end
        local names = table.move(safe, 1, #safe, #risky + 1, table.clone(risky))
        local shown = table.concat(names, ", ", 1, math.min(5, #names))
        if #names > 5 then
            shown ..= (" and %d more"):format(#names - 5)
            if #risky > 5 then
                shown ..= (" (%d of them risky)"):format(#risky - 5)
            end
        end
        return text .. "\nTurns on: " .. shown
    end

    local function saving(hub, tab)
        local config = hub.Config
        local configs = tab:Section("Configs", "Left")
        local list = configs:Pick("Config", {
            Id = "Emberpine.Config",
            Empty = "No config",
            Optional = false,
            Save = false,
            Tip = "Pick a saved setup to load it.",
            Values = config:List(),
        })
        local name = configs:Text(
            "Name",
            { Id = "Emberpine.Name", Empty = "New name", Max = 32, Save = false, Tip = "Type a name, then press Save." }
        )
        local save =
            configs:Button("Save", { Half = true, Tip = "Saves your setup. Uses the name above if you typed one." })
        local load = configs:Button("Load Again", { Half = true, Tip = "Goes back to the last save." })
        local start = configs:Toggle(
            "Load On Start",
            { Id = "Emberpine.Start", Save = false, Tip = "Uses this config every time the script runs." }
        )
        local auto = configs:Toggle(
            "Save By Itself",
            {
                Default = config.Meta.Auto ~= false,
                Id = "Emberpine.Auto",
                Save = false,
                Tip = "Saves a moment after you change something.",
            }
        )
        local remove = configs:Button("Hold to Delete", { Confirm = true, Tip = "Deletes this config for good." })

        local busy, back = false, nil
        local say = said(hub)
        local sync
        local function loaded(kept, text, made)
            if hub.Closed then
                return
            end
            if back then
                back:Close()
            end
            back = hub:Say(text, {
                Always = true,
                Button = "Undo",
                Kind = "good",
                Pressed = function()
                    local ok, problem = config:Return(kept)
                    if ok and made and made ~= kept.Current then
                        ok, problem = config:Delete(made)
                    end
                    say(ok, problem, "Undone")
                end,
            })
        end
        function sync()
            busy = true
            local names = config:List()
            if config.Current and not table.find(names, config.Current) then
                table.insert(names, config.Current)
            end
            list.Values = names
            list.Value = config.Current or ""
            list:Refresh()
            start:Set(config.Current ~= nil and config.Meta.Start == config.Current)
            busy = false
            local reason = not config.Usable and "This executor cannot save files" or nil
            for _, item in { list, name, save, load, start, auto, remove } do
                if item.Locked ~= reason then
                    item:Lock(reason)
                end
            end
        end
        list:On(function(value)
            if not busy and value ~= "" and value ~= config.Current then
                local kept = config:Keep()
                local ok, problem = config:Load(value)
                if ok then
                    loaded(kept, "Loaded " .. value)
                else
                    say(ok, problem)
                end
                sync()
            end
        end)
        save.Options.Pressed = function()
            local typed = Util.FileName(name.Value)
            if typed == "" and name.Value:find("%S") then
                say(false, "Use plain letters or numbers in the name")
                return
            end
            local ok, problem = config:Save(typed ~= "" and typed or nil)
            name:Set("")
            say(ok, problem, "Saved " .. tostring(config.Current))
        end
        load.Options.Pressed = function()
            local current = config.Current
            if not current then
                say(false, "Pick a config first")
                return
            end
            local kept = config:Keep()
            config.Dirty = false
            local ok, problem = config:Load(current)
            if ok then
                loaded(kept, "Loaded " .. current)
            else
                say(ok, problem)
            end
        end
        start:On(function(on)
            if busy then
                return
            end
            if on and not config.Current then
                say(false, "Save a config first")
                sync()
                return
            end
            if on then
                config.Meta.Start = config.Current
            elseif config.Meta.Start == config.Current then
                config.Meta.Start = nil
            end
            config.Meta.Used = true
            config:SaveMeta()
        end)
        auto:On(function(on)
            config.Meta.Auto = on
            config:SaveMeta()
            if on and config.Dirty then
                config:Flush()
            end
        end)
        remove.Options.Pressed = function()
            if not config.Current then
                say(false, "Pick a config first")
                return
            end
            local gone = config.Current
            local ok, problem = config:Delete(gone)
            say(ok, problem, "Deleted " .. gone)
        end
        hub:Listen("config", hub.Scope, sync)

        local share = tab:Section("Share", "Left")
        share:Button("Copy Share Code", {
            Tip = "Lets a friend paste your setup.",
            Pressed = function()
                say(Env.Copy(config:Share()), "This executor cannot copy", "Copied")
            end,
        })
        local code = share:Text(
            "Paste Code",
            {
                Empty = "Paste here",
                Id = "Emberpine.Code",
                Max = 100000,
                Save = false,
                Tip = "Paste a friend's code and press Enter.",
            }
        )
        local asking = false
        code:On(function(text)
            if text == "" then
                return
            end
            code:Set("")
            if asking then
                return
            end
            local ok, map, _, keys = config:Open(text)
            if not ok then
                say(false, map)
                return
            end
            local count, on = config:Compare(map, keys)
            if count > 0 then
                asking = true
                local answer = hub:Ask({
                    No = "Cancel",
                    Text = summary(count, on),
                    Title = "Use this shared setup?",
                    Yes = "Use It",
                })
                asking = false
                if answer ~= "Use It" or hub.Closed then
                    return
                end
            end
            local kept = config:Keep()
            local done, problem = config:Import(text)
            if done then
                loaded(kept, "Loaded the shared setup", config.Current)
            else
                say(done, problem)
            end
        end)
    end

    local function server(hub, tab)
        local config = hub.Config
        local box = tab:Section("Server", "Left")
        local file = hub.Options.Script
        local queued = false
        if file then
            local again = box:Toggle("Run After Teleport", {
                Default = config.Meta.Again == true,
                Id = "Emberpine.Again",
                Save = false,
                Tip = "Starts this script again when the game moves you.",
            })
            again:On(function(on)
                config.Meta.Again = on
                config:SaveMeta()
            end)
            if type(Env.Queue()) ~= "function" or not Env.Files then
                again:Lock("This executor cannot do that")
            elseif not Env.Has(file) then
                again:Lock("Cannot find " .. file)
            end
        end
        if Env.Player and Env.Player.OnTeleport then
            hub.Scope:Connect(Env.Player.OnTeleport, function()
                local again = hub.Items["Emberpine.Again"]
                if queued or not again or again.Locked or not again.Value then
                    return
                end
                local line = "if not game:IsLoaded() then game.Loaded:Wait() end loadstring(readfile(%q))()"
                local ok, problem = pcall(Env.Queue(), line:format(file))
                queued = ok
                if not ok then
                    hub:Log("Run After Teleport: " .. tostring(problem))
                end
            end)
        end
        if Env.Teleport then
            hub.Scope:Connect(Env.Teleport.TeleportInitFailed, function(player, _, message)
                if player == Env.Player then
                    hub:Say("Teleport failed", tostring(message or ""), "bad")
                end
            end)
        end
        box:Button("Copy Server", {
            Tip = "Copies a line that joins this server. Send it to a friend.",
            Pressed = function()
                local line = ('game:GetService("TeleportService"):TeleportToPlaceInstance(%.0f, "%s")'):format(
                    game.PlaceId,
                    game.JobId
                )
                hub:Say(Env.Copy(line) and "Copied" or "This executor cannot copy", nil, "good", 2)
            end,
        })
        box:Button("Hold to Rejoin", {
            Confirm = true,
            Tip = "Leaves and joins this server again.",
            Pressed = function()
                config:Flush()
                local ok, problem = pcall(function()
                    if #Env.Players:GetPlayers() > 1 then
                        Env.Teleport:TeleportToPlaceInstance(game.PlaceId, game.JobId, Env.Player)
                    else
                        Env.Teleport:Teleport(game.PlaceId, Env.Player)
                    end
                end)
                if not ok then
                    hub:Say("Could not rejoin", tostring(problem), "bad")
                end
            end,
        })
    end

    local function accent(look)
        return look.Accent and Color3.fromHex(look.Accent) or Theme.Sets[look.Theme].lamp
    end

    function Settings.Build(hub)
        local tab = hub:Tab("Settings", "settings", { Last = true })
        hub.SettingsTab = tab
        local config, look = hub.Config, hub.Look

        if hub.Options.Configs ~= false then
            saving(hub, tab)
        end
        local style = tab:Section("Look", "Right")
        local theme = style:Pick(
            "Theme",
            {
                Default = look.Theme,
                Id = "Emberpine.Theme",
                Save = false,
                Tip = "Changes every color.",
                Values = Theme.Order,
            }
        )
        local set = theme.Set
        theme.Set = function(self, value)
            local changed = set(self, value)
            if not changed and value == self.Value then
                hub:SetLook("Theme", value)
            end
            return changed
        end
        local function follow()
            look.Theme = Theme.Name
            if theme.Value ~= Theme.Name and table.find(theme.Values, Theme.Name) then
                theme.Value = Theme.Name
                if not hub.Started then
                    theme.Default = theme.Value
                end
                theme:Refresh()
            end
        end
        Theme.Listeners[follow] = true
        hub.Scope:Add(function()
            Theme.Listeners[follow] = nil
        end)
        theme:On(function(value)
            hub:SetLook("Theme", value)
        end)
        style
            :Color("Your Color", {
                Default = accent(look),
                Id = "Emberpine.Accent",
                Save = false,
                Tip = "Recolors switches and sliders. Pick a theme to undo it.",
            })
            :On(function(value)
                hub:SetLook("Accent", value:ToHex())
            end)
        local visible = style:Slider("Window Visibility", {
            Default = look.Visibility,
            Id = "Emberpine.Visibility",
            Max = 100,
            Min = 30,
            Save = false,
            Tip = "Lower shows more of the game behind the menu.",
            Unit = "%",
        })
        visible:On(function(value)
            hub:SetLook("Visibility", value)
        end)
        local function scale(name, id, low, high, tip)
            local item = style:Slider(name, {
                Default = look[id],
                Id = "Emberpine." .. id,
                Max = high,
                Min = low,
                Save = false,
                Tip = tip,
                Unit = "%",
            })
            local old = item.Set
            item.Set = function(self, value)
                return old(self, Fit.Percent(value, low, high) or value)
            end
            item.Let = function(value)
                hub:SetLook(id, value)
            end
            item:On(function(value)
                if not item.Held then
                    hub:SetLook(id, value)
                end
            end)
        end
        scale("Menu Size", "Size", 60, 150, "Makes the whole menu smaller or bigger. Let go to see it.")
        scale("Text Size", "Text", 70, 160, "Makes only the text smaller or bigger. Let go to see it.")
        style
            :Toggle(
                "Animations",
                { Default = look.Motion, Id = "Emberpine.Motion", Save = false, Tip = "Small slides and fades." }
            )
            :On(function(on)
                hub:SetLook("Motion", on)
            end)
        local loose = style:Toggle("Drag Off Screen", {
            Default = look.OffScreen,
            Id = "Emberpine.OffScreen",
            Save = false,
            Tip = "Lets the menu hang off the sides and the bottom.",
        })
        loose:On(function(on)
            hub:SetLook("OffScreen", on)
        end)
        loose:Show(not Screen.Phone)

        local menu = tab:Section("Menu", "Right")
        local key = menu:Key("Open Menu", {
            Default = look.Key,
            Id = "Emberpine.Key",
            KeysOnly = look.Key:sub(1, 5) ~= "Mouse",
            Save = false,
            Tip = "Click, then press a new key.",
        })
        key:On(function(value)
            if value == "None" then
                key:Set(look.Key)
            else
                hub:SetLook("Key", value)
            end
        end)
        if not hub.Old then
            local pause = menu:Toggle("Pause Everything", {
                Id = "Emberpine.Pause",
                Key = look.Pause or true,
                Save = false,
                Tip = "Turns off what is on. Switch it back to go on.",
            })
            pause:On(function(on)
                hub:Pause(on)
            end)
            pause.KeyItem:On(function()
                local own = pause.KeyItem
                hub:SetLook("Pause", own.Value ~= "None" and own:Saved() or nil)
            end)
        end
        menu:Toggle(
            "Side List",
            {
                Default = look.List,
                Id = "Emberpine.List",
                Save = false,
                Tip = "Shows what is on while the menu is hidden.",
            }
        ):On(function(on)
            hub:SetLook("List", on)
        end)
        menu:Toggle(
            "Messages",
            {
                Default = look.Messages,
                Id = "Emberpine.Messages",
                Save = false,
                Tip = "Small pop-ups. Problems always show.",
            }
        ):On(function(on)
            hub:SetLook("Messages", on)
        end)
        menu
            :Toggle(
                "Tooltips",
                { Default = look.Tips, Id = "Emberpine.Tips", Save = false, Tip = "These little boxes." }
            )
            :On(function(on)
                hub:SetLook("Tips", on)
            end)
        menu:Button("Center", {
            Half = true,
            Tip = "Puts the menu back in the middle.",
            Pressed = function()
                hub.Window.Slip = 0
                hub:SetLook("Dock", nil)
                hub:SetLook("Place", nil)
                hub:Signal("look")
            end,
        })
        menu:Button("Copy Log", {
            Half = true,
            Tip = "Copies recent errors, for asking for help.",
            Pressed = function()
                said(hub)(Env.Copy(Report.Text(hub)), "This executor cannot copy", "Copied")
            end,
        })
        menu:Button("Hold to Unload", {
            Confirm = true,
            Tip = "Turns everything off and removes the menu.",
            Pressed = function()
                hub:Unload()
            end,
        })

        if hub.Options.Server ~= false then
            server(hub, tab)
        end

        hub:Listen("look", hub.Scope, function()
            loose:Show(not Screen.Phone)
            for _, name in
                {
                    "Theme",
                    "Accent",
                    "Visibility",
                    "Size",
                    "Text",
                    "Motion",
                    "Key",
                    "List",
                    "Messages",
                    "Tips",
                    "OffScreen",
                }
            do
                local item, value = hub.Items["Emberpine." .. name], hub.Look[name]
                if name == "Accent" then
                    value = accent(hub.Look)
                end
                if name == "Theme" and not table.find(item.Values, value) then
                    item:SetValues(Theme.Order)
                end
                if not item.Held and item.Value ~= value and item:Assign(value) then
                    if not hub.Started then
                        item.Default = item:Saved()
                    end
                    item:Refresh()
                end
            end
        end)
    end

    return Settings
end

Modules.shows = function()
    local Item = use("item")
    local Util = use("util")
    local Live = use("live")

    local Shows = {}

    local function list(value, message)
        if type(value) ~= "table" then
            error("Emberpine: " .. message, 3)
        end
    end

    local function class(kind)
        local made = setmetatable({}, { __index = Item })
        made.__index = made
        Shows[kind] = made
        return made
    end

    local Label = class("label")

    function Label:Set(text)
        if type(text) == "function" then
            Live.Put(self, "Text", "Label", text, function(value)
                Item.SetText(self, value == nil and "" or value)
            end)
            return
        end
        Live.Drop(self, "Text")
        Item.SetText(self, text)
    end

    Label.SetText = Label.Set

    local Paragraph = class("paragraph")

    local function body(self, value)
        self.Options.Body = Util.Body(value) or ""
        self:Refresh()
    end

    function Paragraph:Set(value)
        if type(value) == "function" then
            Live.Put(self, "Body", tostring(self.Options.Title or "Paragraph"), value, function(found)
                if self.Options.Body ~= (Util.Body(found) or "") then
                    body(self, found)
                end
            end)
            return
        end
        Live.Drop(self, "Body")
        body(self, value)
    end

    Paragraph.SetText = Paragraph.Set

    local Code = class("code")
    Code.Set, Code.SetText = body, body

    local Progress = class("progress")

    function Progress:Set(value, note)
        value = tonumber(value) or 0
        self.Amount = value == value and value or 0
        self.Status = note
        self:Refresh()
    end

    function Progress:SetMax(value)
        self.Options.Max = tonumber(value) or 100
        self:Refresh()
    end

    local Graph = class("graph")

    local function point(value)
        value = tonumber(value) or 0
        return math.abs(value) < math.huge and value or 0
    end

    function Graph:Add(value)
        self.Points = self.Points or {}
        table.insert(self.Points, point(value))
        if #self.Points > (self.Options.Points or 40) then
            table.remove(self.Points, 1)
        end
        self:Refresh()
    end

    function Graph:Set(points)
        list(points, "a graph's Set needs a list of numbers")
        self.Points = {}
        for index = math.max(1, #points - (self.Options.Points or 40) + 1), #points do
            table.insert(self.Points, point(points[index]))
        end
        self:Refresh()
    end

    function Graph:Clear()
        self:Set({})
    end

    local Stats = class("stats")

    local function cell(self, name, value)
        if type(value) ~= "function" then
            Live.Drop(self, name)
            return tostring(value)
        end
        Live.Put(self, name, tostring(name), value, function(found)
            found = found ~= nil and tostring(found) or nil
            if self.Cells[name] ~= found then
                self.Cells[name] = found
                self:Refresh()
            end
        end)
        return self.Cells[name]
    end

    function Stats:Set(name, value)
        self.Cells = self.Cells or {}
        if type(name) == "table" then
            for key, entry in name do
                self.Cells[key] = cell(self, key, entry)
            end
        else
            if not table.find(self.Options.Names, name) then
                local near = Util.Closest(name, self.Options.Names)
                error(
                    ("Emberpine: these stats have no %q.%s"):format(
                        tostring(name),
                        near and (" Did you mean %q?"):format(near) or ""
                    ),
                    2
                )
            end
            value = cell(self, name, value)
            if self.Cells[name] == value then
                return
            end
            self.Cells[name] = value
        end
        self:Refresh()
    end

    local Table = class("table")

    function Table:Set(rows)
        list(rows, 'a table needs a list of rows, like { { "Hard", 17.9 } }')
        self.Lines = rows
        self:Refresh()
    end

    Table.SetRows = Table.Set

    function Table:Highlight(first, note)
        self.Best, self.Note = first, note
        self:Refresh()
    end

    local List = class("list")

    function List:Add(text, side)
        self.Lines = self.Lines or {}
        table.insert(self.Lines, 1, { tostring(text), side and tostring(side) or Util.Stamp() })
        while #self.Lines > math.max(60, self.Options.Rows or 0) do
            table.remove(self.Lines)
        end
        self:Refresh()
    end

    function List:Set(lines)
        list(lines, "a list's Set needs a list of lines")
        self.Lines = {}
        for _, line in lines do
            table.insert(self.Lines, type(line) == "table" and line or { tostring(line), "" })
        end
        self:Refresh()
    end

    function List:Clear()
        self.Lines = {}
        self:Refresh()
    end

    local Image = class("image")

    function Image:Set(image)
        self.Options.Image = image
        self:Refresh()
    end

    local Viewport = class("viewport")

    function Viewport:Set(object)
        self.Options.Object = object
        self:Refresh()
    end

    return Shows
end

Modules.surface = function()
    local Screen = use("screen")
    local Safe = use("safe")
    local Fit = use("fit")

    local Surface = {}

    function Surface.Factor(hub)
        local wanted = hub.Look.Size / 100
        if wanted > 1.15 then
            local area = Surface.Area(hub)
            local fits = math.min((area.X - 24) / 600, (area.Y - 24) / 400)
            return math.min(wanted, math.max(1.15, math.floor(fits * 100) / 100))
        end
        return wanted
    end

    function Surface.Scale(hub, scope, object)
        local scale = Safe.New("UIScale")
        Safe.Put(scale, "Scale", Surface.Factor(hub))
        scale.Parent = object
        Fit.Scales[object] = scale
        local function fit()
            Safe.Put(scale, "Scale", Surface.Factor(hub))
            if hub.Look.Size > 115 and Fit.Big() then
                Fit.All()
            end
        end
        hub:Listen("look", scope, fit)
        Screen.Watch(scope, fit)
        return scale
    end

    function Surface.Shown(hub, object)
        while object and object ~= hub.Gui do
            if object:IsA("GuiObject") and not object.Visible then
                return false
            end
            object = object.Parent
        end
        return object ~= nil
    end

    function Surface.Spot(hub, object)
        local origin = hub.Gui.AbsolutePosition
        return object.AbsolutePosition - origin, object.AbsoluteSize
    end

    function Surface.Area(hub)
        local size = hub.Gui.AbsoluteSize
        if size.X < 100 or size.Y < 100 then
            return Screen.Size
        end
        return size
    end

    function Surface.Clamp(hub, x, y, width, height)
        local area = Surface.Area(hub)
        return math.clamp(x, 6, math.max(6, area.X - width - 6)), math.clamp(y, 6, math.max(6, area.Y - height - 6))
    end

    return Surface
end

Modules.theme = function()
    local Safe = use("safe")

    local Theme = {
        Order = { "Pine", "Clay", "Black", "Violet", "Harbor", "Plum", "Slate", "Contrast" },
        Name = "Pine",
        Visibility = 1,
        Motion = true,
        Scopes = {},
        Listeners = {},
    }

    local roles = { "bg", "rail", "surf", "raise", "line", "text", "dim", "lamp", "ink", "bad", "good" }

    local sets = {
        Pine = "0f1715 121c19 182420 22322c 2c3e37 e9f0ea a3b6ab ffb26b 2a1605 ff8a92 86d6a4",
        Clay = "1f1e1d 262624 30302e 3d3d3a 4a4945 faf9f5 bfbcb0 e08b6c 2b1108 f77f95 9ccb94",
        Black = "000000 000000 0c0c0d 1c1c1f 2b2b2f ededf0 a4a4ac e4e4ea 0a0a0b ff7d85 7fd6a0",
        Violet = "0f0f0f 131313 1a1a1c 27272b 34343a f2f2f5 a9a9b3 a58bff 150a33 ff8a92 86d6a4",
        Harbor = "0e151d 111a24 17222e 21303f 2c3e50 e8eef4 9fb1c2 7fd0e8 06222b ff8a92 86d6a4",
        Plum = "17121a 1c1620 251d2a 33283a 42344a f1eaf3 b8a8be c5b0ff 1c0f3d ff8a92 86d6a4",
        Slate = "131416 18191c 202225 2d3034 3b3f44 eeeff1 adb1b7 b9e07a 1a2606 ff8a92 7fd1c0",
        Contrast = "000000 000000 101010 262626 6a6a6a ffffff dadada ffe14d 000000 ff9aa1 8ff0b0",
    }

    local function parse(line)
        local colors, index = {}, 0
        for hex in line:gmatch("%x+") do
            index += 1
            colors[roles[index]] = Color3.fromHex(hex)
        end
        return colors
    end

    Theme.Sets = {}
    for name, line in sets do
        Theme.Sets[name] = parse(line)
    end
    Theme.Colors = Theme.Sets.Pine

    local function channel(value)
        return value <= 0.03928 and value / 12.92 or ((value + 0.055) / 1.055) ^ 2.4
    end

    local function luminance(color)
        return 0.2126 * channel(color.R) + 0.7152 * channel(color.G) + 0.0722 * channel(color.B)
    end

    function Theme.Contrast(a, b)
        local first, second = luminance(a), luminance(b)
        return (math.max(first, second) + 0.05) / (math.min(first, second) + 0.05)
    end

    local white, black = Color3.new(1, 1, 1), Color3.new()

    local function opposite(back)
        return Theme.Contrast(white, back) > Theme.Contrast(black, back) and white or black
    end

    local function readable(color, back)
        local toward = opposite(back)
        local fixed = color
        for step = 0, 20 do
            fixed = color:Lerp(toward, step / 20)
            if Theme.Contrast(fixed, back) >= 4.5 then
                break
            end
        end
        return fixed
    end

    local function color(value, fallback, part)
        if value == nil then
            return fallback
        end
        if typeof(value) == "Color3" then
            return value
        end
        local ok, made = pcall(Color3.fromHex, value)
        if not ok then
            error(('Emberpine: the theme color %s should look like "ff8800"'):format(part), 0)
        end
        return made
    end

    function Theme.Make(name, seed)
        local back = color(seed.Back, Theme.Sets.Pine.bg, "Back")
        local accent = color(seed.Accent, Theme.Sets.Pine.lamp, "Accent")
        local light = luminance(back) < 0.2
        local text = color(seed.Text, Color3.fromHex(light and "f2f2f5" or "17181a"), "Text")
        local surf = back:Lerp(text, 0.05)
        local lamp = readable(accent, surf)
        Theme.Sets[name] = {
            bg = back,
            rail = back:Lerp(text, 0.02),
            surf = surf,
            raise = back:Lerp(text, 0.12),
            line = back:Lerp(text, 0.18),
            text = readable(text, surf),
            dim = readable(back:Lerp(text, 0.65), surf),
            lamp = lamp,
            ink = opposite(lamp),
            bad = readable(Color3.fromHex("ff8a92"), surf),
            good = readable(Color3.fromHex("86d6a4"), surf),
        }
        if not table.find(Theme.Order, name) then
            table.insert(Theme.Order, name)
        end
        return name
    end

    function Theme.Apply(entry)
        local props = {}
        for property, role in entry[2] do
            props[property] = Theme.Colors[role]
        end
        if entry[3] then
            props.BackgroundTransparency = (1 - Theme.Visibility) * entry[3]
        end
        Safe.Fill(entry[1], props)
    end

    local function blend()
        local colors = table.clone(Theme.Sets[Theme.Name])
        if Theme.Accent then
            colors.lamp = readable(Theme.Accent, colors.surf)
            colors.ink = opposite(colors.lamp)
        end
        local lift = math.clamp((0.9 - Theme.Visibility) * 1.6, 0, 1)
        for _, role in { "dim", "bad", "good" } do
            colors[role] = colors[role]:Lerp(colors.text, role == "dim" and lift or lift * 0.4)
        end
        Theme.Colors = colors
    end

    function Theme.Repaint()
        for scope in Theme.Scopes do
            for _, entry in scope.Painted do
                Theme.Apply(entry)
            end
        end
        for listener in table.clone(Theme.Listeners) do
            listener()
        end
    end

    function Theme.Use(name, accent)
        if not Theme.Sets[name] then
            return false
        end
        Theme.Accent = accent and Color3.fromHex(accent) or nil
        Theme.Name = name
        blend()
        Theme.Repaint()
        return true
    end

    function Theme.Fade(visibility)
        Theme.Visibility = math.clamp(visibility, 0, 1)
        blend()
        Theme.Repaint()
    end

    function Theme.Hex(role)
        return "#" .. Theme.Colors[role]:ToHex()
    end

    return Theme
end

Modules.tip = function()
    local Env = use("env")
    local Scope = use("scope")
    local Surface = use("surface")
    local Safe = use("safe")
    local Fit = use("fit")

    local Tip = {}

    function Tip.Attach(hub)
        local tip = { Hub = hub }
        hub.Tip = tip
        function tip.Hide(owner)
            if owner and tip.Owner ~= owner then
                return
            end
            tip.Owner = nil
            if tip.Timer then
                pcall(task.cancel, tip.Timer)
                tip.Timer = nil
            end
            if tip.Scope then
                tip.Scope:Sweep()
                tip.Scope = nil
            end
        end
        function tip.Show(object, text)
            local scope = Scope.new(hub.Scope)
            tip.Scope = scope
            local label = scope:Make("TextLabel", {
                Name = "Tip",
                AutomaticSize = Enum.AutomaticSize.XY,
                BackgroundTransparency = 0,
                Corner = 6,
                Pad = { 5, 10, 6, 10 },
                Paint = { BackgroundColor3 = "text", TextColor3 = "bg" },
                Text = text,
                TextSize = 18,
                TextWrapped = true,
                ZIndex = 90,
            })
            local limit = Safe.New("UISizeConstraint")
            Safe.Put(
                limit,
                "MaxSize",
                Vector2.new(math.min(Fit.Wide(260), Surface.Area(hub).X / Surface.Factor(hub) - 12), math.huge)
            )
            limit.Parent = label
            Surface.Scale(hub, scope, label)
            label.Visible = false
            label.Parent = hub.Gui
            scope:Add(task.spawn(function()
                while not scope.Dead do
                    task.wait(0.2)
                    if not scope.Dead and not Surface.Shown(hub, object) then
                        task.defer(tip.Hide, object)
                        return
                    end
                end
            end))
            task.defer(function()
                if scope.Dead then
                    return
                end
                local spot, size = Surface.Spot(hub, object)
                local own = label.AbsoluteSize
                local y = spot.Y + size.Y + 6
                if y + own.Y > Surface.Area(hub).Y - 6 then
                    y = spot.Y - own.Y - 6
                end
                local x
                x, y = Surface.Clamp(hub, spot.X + 12, y, own.X, own.Y)
                label.Position = UDim2.fromOffset(x, y)
                label.Visible = true
            end)
        end
        function tip.Bind(scope, object, read)
            local function begin(delay)
                tip.Hide()
                if not hub.Look.Tips then
                    return
                end
                tip.Owner = object
                tip.Timer = task.delay(delay, function()
                    tip.Timer = nil
                    local text = read()
                    if text and text ~= "" and tip.Owner == object and Surface.Shown(hub, object) then
                        tip.Show(object, tostring(text))
                    end
                end)
            end
            scope:Connect(object.MouseEnter, function()
                if Safe.Read(Env.Input, "MouseEnabled", true) then
                    begin(0.35)
                end
            end)
            scope:Connect(object.MouseLeave, function()
                tip.Hide(object)
            end)
            scope:Connect(object.InputBegan, function(input)
                if input.UserInputType == Enum.UserInputType.Touch then
                    begin(0.5)
                end
            end)
            scope:Connect(object.InputEnded, function(input)
                if input.UserInputType == Enum.UserInputType.Touch then
                    tip.Hide(object)
                end
            end)
            scope:Add(function()
                tip.Hide(object)
            end)
        end
    end

    return Tip
end

Modules.toast = function()
    local Scope = use("scope")
    local Fit = use("fit")
    local Screen = use("screen")
    local Surface = use("surface")
    local Level = use("level")

    local Toast = {}
    Toast.__index = Toast

    local most = 3

    function Toast.Attach(hub)
        local self = setmetatable({ Hub = hub, Shown = {}, Waiting = {} }, Toast)
        hub.Toast = self
        local function size()
            return UDim2.fromOffset(
                math.min(Fit.Wide(264), math.floor(Surface.Area(hub).X / Surface.Factor(hub)) - 28),
                0
            )
        end
        self.Holder = hub.Scope:Make("Frame", {
            Name = "Messages",
            AnchorPoint = Vector2.new(1, 1),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Position = UDim2.new(1, -14, 1, -14),
            Size = size(),
            ZIndex = 70,
        }, hub.Gui)
        hub.Scope:Make(
            "UIListLayout",
            { Padding = UDim.new(0, 8), VerticalAlignment = Enum.VerticalAlignment.Bottom },
            self.Holder
        )
        Surface.Scale(hub, hub.Scope, self.Holder)
        for _, name in { "look", "text" } do
            hub:Listen(name, hub.Scope, function()
                self.Holder.Size = size()
            end)
        end
    end

    local Note = {}
    Note.__index = Note
    Note.Guarded = "message"

    function Note:Set(title, text)
        if self.Closed then
            return
        end
        self.Title = title ~= nil and tostring(title) or self.Title
        self.Text = text ~= nil and tostring(text) or self.Text
        self.Key = self.Title .. "\n" .. self.Text
        if self.Until then
            self.Until = os.clock() + self.Time
        end
        if self.Refresh then
            self.Refresh()
        end
    end

    function Note:Close()
        self.Toast:Close(self)
    end

    function Toast:Push(title, text, kind, seconds, options, muted)
        options = options or {}
        title, text = tostring(title or ""), text and tostring(text) or ""
        local key = options.Alone and {} or title .. "\n" .. text
        kind, seconds = kind or "info", tonumber(seconds)
        local old
        for _, list in muted and {} or { self.Shown, self.Waiting } do
            for _, other in list do
                if other.Key ~= key or other.Button ~= options.Button then
                    continue
                end
                if kind == "bad" and other.Kind ~= "bad" then
                    old = other
                else
                    if seconds ~= math.huge or other.Time == math.huge or self:Lasting() < most * 2 then
                        other.Time = seconds or other.Time
                    end
                    other.Until = os.clock() + other.Time
                    other.Pressed = options.Pressed
                    return other
                end
            end
        end
        local entry = setmetatable({
            Button = options.Button,
            Closed = muted == true,
            Key = key,
            Kind = kind,
            Pressed = options.Pressed,
            Text = text,
            Time = seconds or (options.Button and 12 or kind == "bad" and 8 or 4),
            Title = title,
            Toast = self,
        }, Note)
        if muted then
            return entry
        end
        if entry.Kind == "bad" then
            table.insert(self.Waiting, 1, entry)
        else
            table.insert(self.Waiting, entry)
        end
        if old then
            self:Close(old)
        end
        if #self.Waiting > 12 then
            table.remove(self.Waiting).Closed = true
        end
        self:Fill()
        return entry
    end

    function Toast:Lasting()
        local count = 0
        for _, list in { self.Shown, self.Waiting } do
            for _, entry in list do
                count += entry.Time == math.huge and 1 or 0
            end
        end
        return count
    end

    function Toast:Fill()
        local busy, still = 0, 0
        for _, entry in self.Shown do
            if entry.Time == math.huge then
                still += 1
            else
                busy += 1
            end
        end
        for _, entry in table.clone(self.Waiting) do
            local lasting = entry.Time == math.huge
            if lasting and still < most * 2 or not lasting and busy < most then
                table.remove(self.Waiting, table.find(self.Waiting, entry))
                self:Draw(entry)
                busy += lasting and 0 or 1
                still += lasting and 1 or 0
            end
        end
    end

    local colors = { bad = "bad", good = "good", info = "lamp" }

    function Toast:Draw(entry)
        local scope = Scope.new(self.Hub.Scope)
        entry.Scope = scope
        entry.Until = os.clock() + entry.Time
        table.insert(self.Shown, entry)
        self.Count = (self.Count or 0) + 1
        local card = scope:Make("TextButton", {
            AutomaticSize = Enum.AutomaticSize.Y,
            ClipsDescendants = true,
            Corner = 8,
            LayoutOrder = entry.Kind == "bad" and self.Count - 100000 or self.Count,
            Paint = { BackgroundColor3 = "bg" },
            Size = UDim2.new(1, 0, 0, 40),
        })
        scope:Make("Frame", {
            Corner = 2,
            Paint = { BackgroundColor3 = colors[entry.Kind] or "lamp" },
            Position = UDim2.fromOffset(6, 9),
            Size = UDim2.new(0, 4, 1, -18),
        }, card)
        local body = scope:Make("Frame", {
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Pad = { 8, 14, 10, 18 },
            Size = UDim2.fromScale(1, 0),
        }, card)
        scope:Make("UIListLayout", {}, body)
        local head = scope:Make("TextLabel", {
            AutomaticSize = Enum.AutomaticSize.Y,
            Bold = true,
            Paint = { TextColor3 = "text" },
            Size = UDim2.fromScale(1, 0),
            Text = entry.Title,
            TextWrapped = true,
        }, body)
        local more = scope:Make("TextLabel", {
            AutomaticSize = Enum.AutomaticSize.Y,
            LayoutOrder = 2,
            Paint = { TextColor3 = "dim" },
            Size = UDim2.fromScale(1, 0),
            Text = entry.Text,
            TextWrapped = true,
            Visible = entry.Text ~= "",
        }, body)
        entry.Refresh = function()
            head.Text, more.Text, more.Visible = entry.Title, entry.Text, entry.Text ~= ""
        end
        if entry.Button then
            local line = scope:Make("Frame", {
                BackgroundTransparency = 1,
                LayoutOrder = 3,
                Pad = { 8, 0, 0, 0 },
                Size = UDim2.new(1, 0, 0, 4 + Fit.Row(Screen.Touch and 42 or 32)),
            }, body)
            local button = scope:Make("TextButton", {
                Bold = true,
                Corner = 6,
                Paint = { BackgroundColor3 = "lamp", TextColor3 = "ink" },
                Size = UDim2.fromScale(1, 1),
                Text = tostring(entry.Button),
                TextTruncate = Enum.TextTruncate.AtEnd,
            }, line)
            scope:Connect(button.Activated, function()
                local pressed = entry.Pressed
                self:Close(entry)
                if pressed then
                    task.spawn(function()
                        local ok, problem = Level.Call(pressed)
                        if not ok then
                            self.Hub:Log(entry.Title .. ": " .. tostring(problem))
                        end
                    end)
                end
            end)
        end
        card.Parent = self.Holder
        scope:Connect(card.Activated, function()
            if not entry.Fixed then
                self:Close(entry)
            end
        end)
        scope:Add(task.spawn(function()
            while os.clock() < entry.Until do
                task.wait(math.clamp(entry.Until - os.clock(), 0.1, 1))
            end
            task.defer(function()
                self:Close(entry)
            end)
        end))
    end

    function Toast:Close(entry)
        entry.Closed = true
        local waiting = table.find(self.Waiting, entry)
        if waiting then
            table.remove(self.Waiting, waiting)
        end
        local index = table.find(self.Shown, entry)
        if index then
            table.remove(self.Shown, index)
            entry.Scope:Sweep()
            if not self.Hub.Closed then
                self:Fill()
            end
        end
    end

    return Toast
end

Modules.turns = function()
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
end

Modules.util = function()
    local Level = use("level")

    local Util = {}

    function Util.Escape(text)
        return (tostring(text):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
    end

    function Util.Commas(value)
        local sign, whole, rest = tostring(value):match("^(%-?)(%d+)(.*)$")
        if not whole then
            return tostring(value)
        end
        whole = whole:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
        return sign .. whole .. rest
    end

    local suffixes = { "k", "M", "B", "T", "Qa", "Qi" }

    function Util.Short(value)
        value = tonumber(value)
        if not value then
            return "0"
        end
        local size, index = math.abs(value), 0
        while size >= 999.95 and index < #suffixes do
            size /= 1000
            index += 1
        end
        if index == 0 then
            return (("%.1f"):format(value):gsub("%.0$", ""))
        end
        return (value < 0 and "-" or "") .. ("%.1f"):format(size):gsub("%.0$", "") .. suffixes[index]
    end

    function Util.Time(seconds)
        seconds = math.max(0, math.floor(tonumber(seconds) or 0))
        if seconds < 60 then
            return seconds .. "s"
        elseif seconds < 3600 then
            return seconds // 60 .. "m"
        elseif seconds < 86400 then
            local minutes = seconds % 3600 // 60
            return seconds // 3600 .. "h" .. (minutes > 0 and " " .. minutes .. "m" or "")
        end
        local hours = seconds % 86400 // 3600
        return seconds // 86400 .. "d" .. (hours > 0 and " " .. hours .. "h" or "")
    end

    function Util.Clock(seconds)
        seconds = math.max(0, math.floor(seconds))
        return ("%02d:%02d:%02d"):format(seconds // 3600, seconds % 3600 // 60, seconds % 60)
    end

    function Util.Stamp()
        return (os.date("%I:%M %p"):gsub("^0", ""))
    end

    function Util.FileName(text)
        text = tostring(text):gsub("[^%w%-_ ]", ""):gsub("^%s+", ""):gsub("%s+$", "")
        return text:sub(1, 32)
    end

    function Util.Names(source)
        local ok, found = Level.Call(source)
        if not ok then
            return nil, found
        end
        if type(found) ~= "table" then
            return nil, "the Values function has to return a list"
        end
        local list = {}
        for _, value in found do
            table.insert(list, tostring(value))
        end
        return list
    end

    function Util.Person(player)
        return player.DisplayName == player.Name and player.Name or player.DisplayName .. " @" .. player.Name
    end

    function Util.Body(value)
        if type(value) == "table" then
            local lines = {}
            for _, line in value do
                table.insert(lines, tostring(line))
            end
            return table.concat(lines, "\n")
        end
        return value ~= nil and tostring(value) or nil
    end

    function Util.Valid(value)
        if type(value) == "table" then
            for _, entry in value do
                if not Util.Valid(entry) then
                    return false
                end
            end
            return true
        end
        return type(value) ~= "string" or utf8.len(value) ~= nil
    end

    function Util.Mend(text)
        if utf8.len(text) then
            return text
        end
        local parts, at = {}, 1
        while at <= #text do
            local ok, bad = utf8.len(text, at)
            if ok then
                table.insert(parts, text:sub(at))
                break
            end
            table.insert(parts, text:sub(at, bad - 1))
            at = bad + 1
        end
        return table.concat(parts)
    end

    function Util.Mark(text)
        local sum = 5381
        for index = 1, #text do
            sum = (sum * 33 + text:byte(index)) % 4294967296
        end
        return ("%08x"):format(sum)
    end

    local function wrap(tag)
        return function(inner, stars)
            inner ..= stars or ""
            if inner:gsub("<(%a+)>.-</%1>", ""):find("<", 1, true) then
                return nil
            end
            return ("<%s>%s</%s>"):format(tag, inner, tag)
        end
    end

    local function bold(inner, stars)
        inner = (inner .. stars):gsub("%*(.-)%*", wrap("i"))
        return "<b>" .. inner .. "</b>"
    end

    local function spans(text)
        local codes = {}
        text = text:gsub("`(.-)`", function(code)
            table.insert(codes, code)
            return "\1" .. #codes .. "\2"
        end)
        text = text:gsub("%*%*%*(.-)%*%*%*", "<b><i>%1</i></b>")
        text = text:gsub("%*%*(.-)(%**)%*%*", bold)
        text = text:gsub("%*(.-)%*", wrap("i"))
        text = text:gsub("~~(.-)~~", wrap("s"))
        text = text:gsub("\1(%d+)\2", function(index)
            return '<font size="'
                .. Util.Size(16)
                .. '" family="rbxasset://fonts/families/RobotoMono.json">'
                .. codes[tonumber(index)]
                .. "</font>"
        end)
        return text
    end

    function Util.Size(size)
        return size
    end

    function Util.Markdown(source)
        local lines = {}
        for line in (source .. "\n"):gmatch("(.-)\n") do
            line = Util.Escape(line)
            local title = line:match("^#+%s+(.+)$")
            local bullet = line:match("^%s*[%-%*]%s+(.+)$")
            if title then
                table.insert(lines, '<font size="' .. Util.Size(22) .. '"><b>' .. spans(title) .. "</b></font>")
            elseif bullet then
                table.insert(lines, "  •  " .. spans(bullet))
            else
                table.insert(lines, (spans(line)))
            end
        end
        while lines[#lines] == "" do
            table.remove(lines)
        end
        return table.concat(lines, "\n")
    end

    local function distance(word, other)
        local above, row = nil, {}
        for column = 0, #other do
            row[column] = column
        end
        for line = 1, #word do
            local letter, now = word:byte(line), { [0] = line }
            for column = 1, #other do
                local match = other:byte(column)
                local least =
                    math.min(row[column] + 1, now[column - 1] + 1, row[column - 1] + (letter == match and 0 or 1))
                if above and column > 1 and letter == other:byte(column - 1) and word:byte(line - 1) == match then
                    least = math.min(least, above[column - 2] + 1)
                end
                now[column] = least
            end
            above, row = row, now
        end
        return row[#other]
    end

    function Util.Apart(typed, name)
        typed, name = typed:lower():sub(1, 40), name:lower()
        local short = typed:gsub("%s", "")
        local least = distance(short, (name:gsub("%s", "")))
        for part in name:gmatch("%S+") do
            least = math.min(least, distance(short, part) + 0.5)
        end
        return least <= (#short < 4 and 1.5 or math.max(2.5, #short // 3)) and least or nil
    end

    function Util.Pad(value)
        local name = value:match("^Button(%w+)$") or value:match("^DPad(%w+)$")
        return name and "Pad " .. name or value
    end

    function Util.PadKey(input)
        local kind, key = input.UserInputType, input.KeyCode
        if not kind or not kind.Name:find("^Gamepad%d$") or not key then
            return nil
        end
        return Util.Pad(key.Name) ~= key.Name and key.Name or nil
    end

    function Util.Closest(word, choices)
        local best, score
        word = tostring(word):lower()
        for _, choice in choices do
            local apart = distance(word, tostring(choice):lower())
            if not score or apart < score then
                best, score = choice, apart
            end
        end
        if score and score <= math.max(2, #word // 3) then
            return best
        end
        return nil
    end

    return Util
end

Modules.window = function()
    local Env = use("env")
    local Scope = use("scope")
    local Screen = use("screen")
    local Surface = use("surface")
    local Pointer = use("pointer")
    local Builder = use("builder")
    local Controls = use("controls")
    local Icons = use("icons")
    local Popup = use("popup")
    local Lamp = use("lamp")
    local Util = use("util")
    local Safe = use("safe")
    local Menus = use("menus")
    local Fit = use("fit")

    local Window = {}
    Window.__index = Window

    local tall = Enum.AutomaticSize.Y
    local cut = Enum.TextTruncate.AtEnd
    local middle = Enum.TextXAlignment.Center
    local least = Vector2.new(440, 300)

    local function start(name)
        local ok, stop = pcall(utf8.offset, name, 3)
        if ok and not stop then
            return name
        end
        return name:sub(1, (ok and stop or 3) - 1)
    end

    local function hidden(tab)
        return tab.Hidden or tab.Parent ~= nil and tab.Parent.Hidden
    end

    local function pages(tab)
        local list = {}
        if #tab.Sections > 0 then
            table.insert(list, tab)
        end
        for _, page in tab.Pages do
            if not page.Hidden then
                table.insert(list, page)
            end
        end
        return list
    end

    function Window.new(hub)
        local self = setmetatable({ Hub = hub, Pages = {}, Query = "" }, Window)
        hub:Listen("open", hub.Scope, function()
            self:Update()
        end)
        Screen.Watch(hub.Scope, function()
            self:Update()
        end)
        hub:Listen("look", hub.Scope, function()
            self:Fit()
        end)
        hub:Listen("text", hub.Scope, function()
            self:Update()
        end)
        for _, name in { "content", "ready" } do
            hub:Listen(name, hub.Scope, function()
                self:Grow()
            end)
        end
        hub:Listen("tabs", hub.Scope, function()
            self:Rail()
            self:Grow()
            if self.Frame and self.Query ~= "" then
                self:Search(self.Query, true)
            end
        end)
        task.defer(function()
            self:Update()
        end)
        return self
    end

    function Window:Update()
        local hub = self.Hub
        if hub.Closed or not Screen.Ready then
            return
        end
        local mode = (Screen.Phone and "p" or "d") .. (Screen.Touch and "t" or "m")
        local size = Fit.Text
        if self.Frame and (self.Mode ~= mode or self.Size ~= size) then
            self.Back = self.Mode == mode and self:Keep() or nil
            self.Scope:Sweep()
            self.Frame, self.Pages, self.Results, self.Now = nil, {}, nil, nil
            self.Query, self.Dragging = "", false
        end
        self.Mode, self.Size = mode, size
        if hub.Open and not self.Frame then
            self:Draw()
            local back = self.Back
            self.Back = nil
            if back then
                back()
            end
        end
        if self.Frame then
            self.Frame.Visible = hub.Open
            if not hub.Open then
                self.Slip = nil
                Popup.Close(hub)
                hub.Tip.Hide()
            end
            self:Fit()
            self:Foot()
        end
    end

    function Window:Keep()
        local query, page = self.Query, self.Now
        local view = page and self.Pages[page]
        local function sizes(frame)
            return Safe.Read(frame, "CanvasPosition", Vector2.zero).Y,
                Safe.Read(frame, "AbsoluteCanvasSize", Vector2.zero).Y
        end
        local spot, long = 0, 0
        if view then
            spot, long = sizes(view.Frame)
            long -= view.Frame.AbsoluteSize.Y
        end
        return function()
            if query ~= "" then
                self.Find.Text = query
                self:Search(query)
                return
            end
            view = self.Now == page and page and self.Pages[page]
            if not view or spot <= 0 or long <= 0 then
                return
            end
            local frame = view.Frame
            view.Scope:Add(task.spawn(function()
                local last, calm = nil, 0
                for _ = 1, 30 do
                    task.wait()
                    local _, now = sizes(frame)
                    local most = now - frame.AbsoluteSize.Y
                    calm = most == last and calm + 1 or 0
                    last = most
                    if most > 0 then
                        Safe.Put(frame, "CanvasPosition", Vector2.new(0, math.clamp(spot / long, 0, 1) * most))
                        if calm >= 5 then
                            return
                        end
                    end
                end
            end))
        end
    end

    function Window:Draw()
        local hub = self.Hub
        local scope = Scope.new(hub.Scope)
        self.Scope = scope
        local frame = scope:Make("Frame", {
            Active = true,
            Corner = Screen.Phone and 0 or 10,
            Fade = 1,
            Name = "Window",
            Paint = { BackgroundColor3 = "bg" },
            ZIndex = 10,
        })
        self.Frame = frame
        scope:Make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Paint = { Color = "line" } }, frame)
        Surface.Scale(hub, scope, frame)
        scope:Make("TextButton", { BackgroundTransparency = 1, Modal = true, Size = UDim2.new(1, 0, 0, 1) }, frame)

        self.Head = scope:Make(
            "Frame",
            { Active = true, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, Fit.Row(52)) },
            frame
        )
        scope:Make("Frame", {
            AnchorPoint = Vector2.new(0, 0.5),
            Corner = 2,
            Paint = { BackgroundColor3 = "lamp" },
            Position = UDim2.new(0, 16, 0.5, 0),
            Size = UDim2.fromOffset(5, 20),
        }, self.Head)
        self.Brand = scope:Make("TextLabel", {
            Bold = true,
            Paint = { TextColor3 = "text" },
            Position = UDim2.fromOffset(30, 0),
            Size = UDim2.new(0, Fit.Wide(118), 1, 0),
            Text = hub.Title,
            TextSize = 21,
            TextTruncate = cut,
        }, self.Head)
        hub:Listen("title", scope, function()
            self.Brand.Text = hub.Title
        end)
        hub.Tip.Bind(scope, self.Brand, function()
            return hub.Options.About or not self.Brand.TextFits and hub.Title or nil
        end)

        local touch = Controls.Big()
        local size = Fit.Row(touch and 40 or 32)
        self.Bar = scope:Make(
            "Frame",
            { AnchorPoint = Vector2.new(1, 0), BackgroundTransparency = 1, Position = UDim2.fromScale(1, 0) },
            self.Head
        )
        self.Find = scope:Make("TextBox", {
            AnchorPoint = Vector2.new(0, 0.5),
            ClipsDescendants = true,
            Corner = 6,
            Pad = { 0, 10, 0, 34 },
            Paint = { BackgroundColor3 = "surf", PlaceholderColor3 = "dim", TextColor3 = "text" },
            PlaceholderText = "Find a setting",
            Position = UDim2.new(0, 16, 0.5, 0),
        }, self.Bar)
        self.Find.Size = UDim2.new(1, -60, 0, size)
        scope:Make("ImageLabel", {
            AnchorPoint = Vector2.new(0, 0.5),
            Image = Icons.Find("search"),
            Paint = { ImageColor3 = "dim" },
            Position = UDim2.new(0, -24, 0.5, 0),
            Size = UDim2.fromOffset(16, 16),
        }, self.Find)
        local timer
        scope:Connect(self.Find:GetPropertyChangedSignal("Text"), function()
            if timer then
                pcall(task.cancel, timer)
            end
            timer = task.delay(0.12, function()
                timer = nil
                if not scope.Dead then
                    self:Search(self.Find.Text)
                end
            end)
        end)
        self.Chip = scope:Make("TextButton", {
            AnchorPoint = Vector2.new(1, 0.5),
            BackgroundTransparency = 1,
            Corner = 6,
            Paint = { TextColor3 = "text" },
            Position = UDim2.new(1, -50, 0.5, 0),
            RichText = true,
            Size = UDim2.fromOffset(Fit.Wide(150), size),
            TextTruncate = cut,
            TextXAlignment = Enum.TextXAlignment.Right,
        }, self.Bar)
        hub.Tip.Bind(scope, self.Chip, function()
            return "Your saved setup. Click to change it."
        end)
        scope:Connect(self.Chip.Activated, function()
            if os.clock() - (self.Slid or -1) > 0.2 and hub.SettingsTab then
                self:Select(hub.SettingsTab)
            end
        end)
        local function chip()
            local config = hub.Config
            self.Chip.Text = ('<b>%s</b>  <font color="%s">%s</font>'):format(
                Util.Escape(config.Current or "No config"),
                use("theme").Hex("dim"),
                config.State
            )
        end
        hub:Listen("config", scope, chip)
        hub:Listen("look", scope, chip)
        chip()
        local hide = scope:Make("TextButton", {
            AnchorPoint = Vector2.new(1, 0.5),
            BackgroundTransparency = 1,
            Corner = 6,
            Paint = { BackgroundColor3 = "surf" },
            Position = UDim2.new(1, -8, 0.5, 0),
            Size = UDim2.fromOffset(size, size),
        }, self.Bar)
        scope:Make("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Corner = 1,
            Paint = { BackgroundColor3 = "dim" },
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(14, 2),
        }, hide)
        hub.Tip.Bind(scope, hide, function()
            return Screen.Touch and "Hide the menu."
                or "Hide the menu. " .. Util.Pad(hub.Look.Key) .. " opens it again."
        end)
        scope:Connect(hide.MouseEnter, function()
            Safe.Put(hide, "BackgroundTransparency", 0)
        end)
        scope:Connect(hide.MouseLeave, function()
            Safe.Put(hide, "BackgroundTransparency", 1)
        end)
        scope:Connect(hide.Activated, function()
            hub:Toggle(false)
        end)

        self.Side =
            scope:Make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, Fit.Row(52)) }, frame)
        self.Split = scope:Make("Frame", { Paint = { BackgroundColor3 = "line" } }, frame)
        self.Upper = scope:Make("ScrollingFrame", {
            AutomaticCanvasSize = tall,
            Pad = { 0, 8, 0, 8 },
            ScrollBarImageTransparency = 1,
            ScrollBarThickness = 0,
        }, self.Side)
        scope:Make("UIListLayout", { Padding = UDim.new(0, 2) }, self.Upper)
        self.Lower = scope:Make("Frame", {
            AnchorPoint = Vector2.new(0, 1),
            AutomaticSize = tall,
            BackgroundTransparency = 1,
            Pad = { 0, 8, 8, 8 },
            Position = UDim2.fromScale(0, 1),
            Size = UDim2.fromScale(1, 0),
        }, self.Side)
        scope:Make("UIListLayout", { Padding = UDim.new(0, 2) }, self.Lower)
        self.Body = scope:Make("Frame", { BackgroundTransparency = 1, ClipsDescendants = true }, frame)

        self.Base = scope:Make(
            "Frame",
            { AnchorPoint = Vector2.new(0, 1), BackgroundTransparency = 1, Position = UDim2.fromScale(0, 1) },
            frame
        )
        scope:Make("Frame", { Paint = { BackgroundColor3 = "line" }, Size = UDim2.new(1, 0, 0, 1) }, self.Base)
        self.Lead = scope:Make("TextLabel", {
            Paint = { TextColor3 = "dim" },
            Position = UDim2.fromOffset(16, 0),
            RichText = true,
            Size = UDim2.new(0, 140, 1, 0),
            TextTruncate = cut,
        }, self.Base)
        self.Strip = scope:Make("ScrollingFrame", {
            AutomaticCanvasSize = Enum.AutomaticSize.X,
            ScrollBarImageTransparency = 1,
            ScrollBarThickness = 0,
            ScrollingDirection = Enum.ScrollingDirection.X,
        }, self.Base)
        scope:Make(
            "UIListLayout",
            {
                FillDirection = Enum.FillDirection.Horizontal,
                Padding = UDim.new(0, 6),
                VerticalAlignment = Enum.VerticalAlignment.Center,
            },
            self.Strip
        )
        self.Jobs = {}
        hub:Listen("marks", scope, function()
            self:Foot()
            self:Counts()
        end)
        scope:Add(task.spawn(function()
            while not scope.Dead do
                task.wait(1)
                if hub.Open then
                    self:Clock()
                end
            end
        end))

        self:Handles(scope)
        frame.Parent = hub.Gui
        self:Fit()
        self:Rail()
        self:Grow()
    end

    function Window:Hold(x, y, width, height)
        local hub = self.Hub
        if not hub.Look.OffScreen then
            return Surface.Clamp(hub, x, y, width, height)
        end
        local area, factor = Surface.Area(hub), Surface.Factor(hub)
        local side = math.min(width, (Fit.Wide(150) + 60) * factor)
        local low = math.min(height, Fit.Row(52) * factor)
        return math.clamp(x, side - width, math.max(side - width, area.X - side)),
            math.clamp(y, 6, math.max(6, area.Y - low))
    end

    function Window:Handles(scope)
        if Screen.Phone then
            return
        end
        local hub, frame = self.Hub, self.Frame
        local from, start, moved
        local function keep()
            self.Dragging = false
            if not moved then
                if not scope.Dead then
                    self:Fit()
                end
                return
            end
            local at, size = frame.Position, frame.Size
            hub:SetLook("Place", { X = at.X.Offset, Y = at.Y.Offset, W = size.X.Offset, H = size.Y.Offset })
        end
        for object, slack in { [self.Head] = 0, [self.Chip] = 6 } do
            Pointer.Drag(scope, object, {
                Start = function(input)
                    from, start, moved = input.Position, frame.Position, false
                    self.Dragging = true
                end,
                Move = function(input)
                    local gap = input.Position - from
                    if not moved and gap.Magnitude < slack then
                        return
                    end
                    moved = true
                    self.Slid = slack > 0 and math.huge or nil
                    hub.Tip.Hide()
                    local size = frame.AbsoluteSize
                    local x, y = self:Hold(start.X.Offset + gap.X, start.Y.Offset + gap.Y, size.X, size.Y)
                    frame.Position = UDim2.fromOffset(x, y)
                end,
                Stop = function()
                    self.Slid = moved and slack > 0 and os.clock() or nil
                    keep()
                end,
            })
        end
        local grip = scope:Make("TextButton", {
            AnchorPoint = Vector2.new(1, 1),
            BackgroundTransparency = 1,
            Position = UDim2.fromScale(1, 1),
            Size = UDim2.fromOffset(20, 20),
            ZIndex = 5,
        }, frame)
        for index = 1, 2 do
            scope:Make("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Paint = { BackgroundColor3 = "dim" },
                Position = UDim2.fromOffset(9 + index * 2, 9 + index * 2),
                Rotation = -45,
                Size = UDim2.fromOffset(16 - index * 5, 1),
            }, grip)
        end
        local wide
        Pointer.Drag(scope, grip, {
            Start = function(input)
                from, wide, moved = input.Position, frame.Size, false
                self.Dragging = true
            end,
            Move = function(input)
                moved = true
                local gap = (input.Position - from) / Surface.Factor(hub)
                local spot = frame.Position
                local area = Surface.Area(hub)
                local factor = Surface.Factor(hub)
                local right, low = area.X - spot.X.Offset - 6, area.Y - spot.Y.Offset - 6
                if hub.Look.OffScreen then
                    right, low = area.X - 24, area.Y - 24
                end
                local w = math.clamp(wide.X.Offset + gap.X, least.X, math.max(least.X, right / factor))
                local h = math.clamp(wide.Y.Offset + gap.Y, least.Y, math.max(least.Y, low / factor))
                frame.Size = UDim2.fromOffset(math.round(w), math.round(h))
                self:Arrange()
            end,
            Stop = keep,
        })
    end

    function Window:Fit()
        local hub, frame = self.Hub, self.Frame
        if not frame or self.Dragging or self.Size ~= Fit.Text then
            return
        end
        local area, factor = Surface.Area(hub), Surface.Factor(hub)
        if Screen.Phone then
            frame.Position = UDim2.new()
            frame.Size = UDim2.fromOffset(math.ceil(area.X / factor), math.ceil(area.Y / factor))
        else
            local place = hub.Look.Place or {}
            local width = math.min(tonumber(place.W) or tonumber(hub.Options.Width) or 820, (area.X - 24) / factor)
            local height = math.min(tonumber(place.H) or tonumber(hub.Options.Height) or 540, (area.Y - 24) / factor)
            width, height = math.floor(math.max(width, least.X)), math.floor(math.max(height, least.Y))
            local x = tonumber(place.X) or (area.X - width * factor) / 2
            local y = tonumber(place.Y) or (area.Y - height * factor) / 2
            if not place.X and hub.Open then
                self.Slip = self.Slip or Menus.Slip(hub, x, y, width * factor, height * factor)
                x, y = x + self.Slip, y + self.Slip
            end
            x, y = self:Hold(x, y, width * factor, height * factor)
            frame.Position, frame.Size = UDim2.fromOffset(math.round(x), math.round(y)), UDim2.fromOffset(width, height)
        end
        self:Arrange()
    end

    function Window:Arrange()
        local width = self.Frame.Size.X.Offset
        local full = math.max(Fit.Wide(150), 74 + Fit.Wide(86))
        local small = Screen.Phone or width < 600 or width - full < Fit.Wide(250)
        local rail = small and 58 or full
        local head, foot = Fit.Row(52), Fit.Row(Controls.Big() and 48 or 42)
        if self.Hub.Options.Bar == false then
            foot = 0
        end
        if self.Small ~= small then
            self.Small = small
            self:Rail()
        end
        self.Brand.Visible = not small
        self.Bar.Size = UDim2.new(1, -rail, 1, 0)
        local chip = width - rail > Fit.Wide(430)
        self.Chip.Visible = chip and self.Hub.Options.Configs ~= false
        self.Find.Size = UDim2.new(1, chip and -76 - Fit.Wide(150) or -72, 0, Fit.Row(Controls.Big() and 40 or 32))
        self.Side.Size = UDim2.new(0, rail, 1, -head - foot)
        self.Split.Position, self.Split.Size = UDim2.fromOffset(rail, head), UDim2.new(0, 1, 1, -head - foot)
        self.Body.Position, self.Body.Size = UDim2.fromOffset(rail + 1, head), UDim2.new(1, -rail - 1, 1, -head - foot)
        self.Base.Visible = foot > 0
        self.Base.Size = UDim2.new(1, 0, 0, foot)
        self.Lead.Visible = not small or self.Hub.Paused
        self.Lead.Size = UDim2.new(0, small and Fit.Wide(56) or rail - 12, 1, 0)
        self:Status()
        local start = small and (self.Hub.Paused and 24 + Fit.Wide(56) or 12) or rail + 12
        self.Strip.Position, self.Strip.Size = UDim2.fromOffset(start, 1), UDim2.new(1, -start - 26, 1, -1)
        local single = width - rail < Fit.Wide(430)
        if self.Single ~= single then
            self.Single = single
            for _, page in self.Pages do
                for _, pair in page.Pairs do
                    self:Columns(pair)
                end
            end
            if self.Results then
                self:Columns(self.Results.Pairs[1])
            end
        end
    end

    function Window:Columns(pair)
        if not pair then
            return
        end
        local size = self.Single and UDim2.fromScale(1, 0) or UDim2.new(0.5, -6, 0, 0)
        Safe.Put(
            pair.Layout,
            "FillDirection",
            self.Single and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal
        )
        pair.Left.Size, pair.Right.Size = size, size
    end

    function Window:Rail()
        if not self.Frame then
            return
        end
        if self.RailScope then
            self.RailScope:Sweep()
        end
        local scope = Scope.new(self.Scope)
        self.RailScope = scope
        self.Buttons = {}
        local hub = self.Hub
        local height = Fit.Row(Controls.Big() and 44 or 36)
        local low = 0
        for index, tab in hub.Tabs do
            if tab.Hidden then
                continue
            end
            local icon = Icons.Find(tab.Icon)
            local button = scope:Make("TextButton", {
                BackgroundTransparency = 1,
                Corner = 6,
                LayoutOrder = index,
                Paint = { BackgroundColor3 = "raise" },
                Size = UDim2.new(1, 0, 0, height),
            }, tab.Last and self.Lower or self.Upper)
            low += tab.Last and height + 2 or 0
            local entry = { Button = button }
            if icon then
                entry.Icon = scope:Make("ImageLabel", {
                    AnchorPoint = Vector2.new(self.Small and 0.5 or 0, 0.5),
                    Image = icon,
                    Paint = { ImageColor3 = "dim" },
                    Position = self.Small and UDim2.fromScale(0.5, 0.5) or UDim2.new(0, 10, 0.5, 0),
                    Size = UDim2.fromOffset(18, 18),
                }, button)
                entry.IconPaint = scope.Painted[#scope.Painted]
            end
            entry.Label = scope:Make("TextLabel", {
                Paint = { TextColor3 = "dim" },
                Position = UDim2.fromOffset(self.Small and 0 or icon and 38 or 12, 0),
                Size = self.Small and UDim2.fromScale(1, 1) or UDim2.new(1, icon and -64 or -38, 1, 0),
                Text = self.Small and start(tab.Name) or tab.Name,
                TextTruncate = cut,
                TextXAlignment = self.Small and middle or Enum.TextXAlignment.Left,
                Visible = not (self.Small and icon ~= nil),
            }, button)
            entry.LabelPaint = scope.Painted[#scope.Painted]
            entry.Count = scope:Make("TextLabel", {
                AnchorPoint = Vector2.new(1, 0),
                Bold = true,
                Paint = { TextColor3 = "lamp" },
                Position = UDim2.new(1, self.Small and -3 or -10, 0, self.Small and -2 or 0),
                Size = self.Small and UDim2.fromOffset(20, Fit.Row(18)) or UDim2.new(0, 34, 1, 0),
                Text = "",
                TextSize = self.Small and 16 or 19,
                TextXAlignment = Enum.TextXAlignment.Right,
            }, button)
            scope:Connect(button.Activated, function()
                self.Find.Text = ""
                self:Select(tab)
            end)
            hub.Tip.Bind(scope, button, function()
                return self.Small and tab.Name or not entry.Label.TextFits and tab.Name or nil
            end)
            self.Buttons[tab] = entry
        end
        self.Upper.Size = UDim2.new(1, 0, 1, -low - 10)
        self:Pick()
        self:Counts()
    end

    function Window:Pick()
        for tab, entry in self.Buttons or {} do
            local on = tab == self.Tab and self.Query == ""
            Safe.Put(entry.Button, "BackgroundTransparency", on and 0 or 1)
            Scope.Face(entry.Label, on)
            self.RailScope:Repaint(entry.LabelPaint, "TextColor3", on and "text" or "dim")
            if entry.IconPaint then
                self.RailScope:Repaint(entry.IconPaint, "ImageColor3", on and "text" or "dim")
            end
        end
    end

    function Window:Counts()
        if not self.Buttons then
            return
        end
        local counts = {}
        for _, item in self.Hub:Active() do
            local tab = item.Place.Tab
            tab = tab.Parent or tab
            counts[tab] = (counts[tab] or 0) + 1
        end
        for tab, entry in self.Buttons do
            entry.Count.Text = tab.Badge or counts[tab] and tostring(counts[tab]) or ""
        end
        for page, button in self.PageScope and self.Names or {} do
            local badge = page ~= self.Tab and page.Badge
            button.Text = Util.Escape(page.Name)
                .. (
                    badge
                        and ('  <b><font color="%s">%s</font></b>'):format(use("theme").Hex("lamp"), Util.Escape(badge))
                    or ""
                )
        end
    end

    function Window:Select(tab)
        if hidden(tab) then
            return
        end
        local owner = tab.Parent or tab
        owner.Current = tab.Parent and tab or owner.Current
        self.Tab, self.Guess, self.Back = owner, false, nil
        if self.Query ~= "" then
            self.Query = ""
            if self.Find then
                self.Find.Text = ""
            end
        end
        self:Show()
    end

    function Window:Show()
        if not self.Frame then
            return
        end
        self:Pick()
        local tab = self.Tab
        local page = tab
        if tab and #tab.Pages > 0 then
            local list = pages(tab)
            page = table.find(list, tab.Current) and tab.Current or list[1] or tab
        end
        if self.Query ~= "" then
            page = nil
        elseif self.Results then
            self.Results.Scope:Sweep()
            self.Results = nil
        end
        if page ~= self.Now or not page then
            self.Now = page
            Popup.Close(self.Hub)
        end
        self:Tabs(page and tab)
        if page and not self.Pages[page] then
            self.Pages[page] = self:Page(page)
        end
        for other, view in self.Pages do
            view.Frame.Visible = other == page
        end
        if page then
            local frame = self.Pages[page].Frame
            frame.Position = UDim2.fromOffset(0, self.Offset or 0)
            frame.Size = UDim2.new(1, 0, 1, -(self.Offset or 0))
            self:Extend(self.Pages[page], page)
        end
    end

    function Window:Tabs(tab)
        if self.PageScope then
            self.PageScope:Sweep()
            self.PageScope = nil
        end
        self.Offset = 0
        if not tab or #tab.Pages == 0 then
            return
        end
        local scope = Scope.new(self.Scope)
        self.PageScope, self.Names = scope, {}
        local high = Fit.Row(Controls.Big() and 38 or 30)
        self.Offset = high + 8
        local strip = scope:Make("ScrollingFrame", {
            AutomaticCanvasSize = Enum.AutomaticSize.X,
            Position = UDim2.fromOffset(16, 2),
            ScrollBarImageTransparency = 1,
            ScrollBarThickness = 0,
            ScrollingDirection = Enum.ScrollingDirection.X,
            Size = UDim2.new(1, -32, 0, high),
        }, self.Body)
        scope:Make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4) }, strip)
        for index, page in pages(tab) do
            local on = page == self.Now
            local button = scope:Make("TextButton", {
                AutomaticSize = Enum.AutomaticSize.X,
                BackgroundTransparency = on and 0 or 1,
                Bold = on,
                Corner = 6,
                LayoutOrder = index,
                Pad = { 0, 12, 0, 12 },
                Paint = { BackgroundColor3 = "raise", TextColor3 = on and "text" or "dim" },
                RichText = true,
                Size = UDim2.fromScale(0, 1),
            }, strip)
            self.Names[page] = button
            scope:Connect(button.Activated, function()
                tab.Current = page
                self:Show()
            end)
        end
        self:Counts()
    end

    local function redraw(scope, frame)
        local stamp, busy = 0, false
        local function spot()
            return Safe.Read(frame, "CanvasPosition", Vector2.zero).Y
        end
        local function nudge()
            stamp += 1
            if busy then
                return
            end
            busy = true
            scope:Add(task.spawn(function()
                local seen
                repeat
                    seen = stamp
                    task.wait(0.05)
                until seen == stamp
                busy = false
                scope.Held[coroutine.running()] = nil
                local room = Safe.Read(frame, "AbsoluteCanvasSize", Vector2.zero).Y - frame.AbsoluteSize.Y
                local at = spot()
                local step = at + 1 <= room and 1 or -1
                if room < 1 or at + step < 0 or not frame.Visible then
                    return
                end
                Safe.Put(frame, "CanvasPosition", Vector2.new(0, at + step))
                task.wait()
                if math.abs(spot() - at - step) < 0.5 then
                    Safe.Put(frame, "CanvasPosition", Vector2.new(0, at))
                end
            end))
        end
        for _, name in { "AbsoluteCanvasSize", "AbsoluteSize", "Visible" } do
            Safe.Changed(scope, frame, name, nudge)
        end
    end

    function Window:Page()
        local scope = Scope.new(self.Scope)
        local frame = scope:Make("ScrollingFrame", {
            AutomaticCanvasSize = tall,
            Pad = { 4, 12, 14, 16 },
            Paint = { ScrollBarImageColor3 = "dim" },
            Position = UDim2.fromOffset(0, self.Offset or 0),
            Size = UDim2.new(1, 0, 1, -(self.Offset or 0)),
            VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
        }, self.Body)
        scope:Make("UIListLayout", { Padding = UDim.new(0, 12) }, frame)
        redraw(scope, frame)
        return { Scope = scope, Frame = frame, Pairs = {}, Done = {}, Views = {}, Count = 0, Rows = {} }
    end

    function Window:Pair(view)
        view.Count += 1
        local scope = view.Scope
        local holder = scope:Make(
            "Frame",
            { AutomaticSize = tall, BackgroundTransparency = 1, LayoutOrder = view.Count, Size = UDim2.fromScale(1, 0) },
            view.Frame
        )
        local pair = { Weight = { 0, 0 } }
        pair.Layout = scope:Make("UIListLayout", { Padding = UDim.new(0, 12) }, holder)
        for index, name in { "Left", "Right" } do
            pair[name] =
                scope:Make("Frame", { AutomaticSize = tall, BackgroundTransparency = 1, LayoutOrder = index }, holder)
            scope:Make("UIListLayout", { Padding = UDim.new(0, 12) }, pair[name])
        end
        self:Columns(pair)
        table.insert(view.Pairs, pair)
        view.Pair = pair
        return pair
    end

    function Window:Extend(view, tab)
        for index, section in tab.Sections do
            if not view.Done[section] then
                view.Done[section] = true
                local parent, order
                if section.Side == "top" or section.Side == "full" then
                    view.Count += 1
                    parent, order = view.Frame, section.Side == "top" and 0 or view.Count
                    view.Pair = nil
                else
                    local pair = view.Pair or self:Pair(view)
                    local side = section.Side
                    if not side then
                        side = pair.Weight[1] <= pair.Weight[2] and "left" or "right"
                    end
                    local column = side == "left" and 1 or 2
                    pair.Weight[column] += #section.Items + 2
                    parent, order = pair[column == 1 and "Left" or "Right"], index
                end
                table.insert(view.Views, self:Card(view, section, parent, order))
            end
        end
        for _, card in view.Views do
            card.Fill()
        end
    end

    function Window:Card(view, section, parent, order)
        local hub = self.Hub
        local scope = Scope.new(view.Scope)
        local frame = scope:Make("Frame", {
            AutomaticSize = tall,
            Corner = 8,
            Fade = 0.6,
            LayoutOrder = order,
            Paint = { BackgroundColor3 = "surf" },
            Size = UDim2.fromScale(1, 0),
        })
        scope:Make("UIListLayout", {}, frame)
        local body = scope:Make(
            "Frame",
            { AutomaticSize = tall, BackgroundTransparency = 1, LayoutOrder = 2, Size = UDim2.fromScale(1, 0) },
            frame
        )
        scope:Make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Wraps = true }, body)
        local pad = scope:Make("UIPadding", { PaddingBottom = UDim.new(0, section.Side == "top" and 0 or 7) }, body)
        local head, arrow
        local function make()
            head = scope:Make("TextButton", {
                Active = section.Folds,
                AutomaticSize = tall,
                BackgroundTransparency = 1,
                Bold = true,
                LayoutOrder = 1,
                Pad = { 8, 34, 5, 14 },
                Paint = { TextColor3 = "text" },
                Size = UDim2.new(1, 0, 0, Fit.Row(36)),
                TextSize = 20,
                TextWrapped = true,
                TextXAlignment = Enum.TextXAlignment.Left,
            }, frame)
            if section.Folds then
                arrow = scope:Make("ImageLabel", {
                    AnchorPoint = Vector2.new(1, 0),
                    Image = Icons.Find("chevron-down"),
                    Paint = { ImageColor3 = "dim" },
                    Position = UDim2.new(1, 22, 0, 4),
                    Size = UDim2.fromOffset(15, 15),
                }, head)
                scope:Connect(head.Activated, function()
                    section:Collapse(not section.Closed)
                end)
            end
        end
        local function titles()
            if section.Title and not head then
                make()
            end
            body.Visible = not section.Closed or not section.Title
            Safe.Put(pad, "PaddingTop", UDim.new(0, (section.Title or section.Side == "top") and 0 or 7))
            if head then
                head.Visible = section.Title ~= nil
                head.Text = section.Title or ""
            end
            if arrow then
                Safe.Put(arrow, "Rotation", section.Closed and -90 or 0)
            end
        end
        hub:Listen("titles", scope, titles)
        titles()
        frame.Parent = parent
        local drawn = 0
        local card = {}
        function card.Fill()
            while drawn < #section.Items do
                drawn += 1
                local index = drawn
                local item = section.Items[index]
                Builder.Push(scope, function()
                    view.Rows[item] = Controls.Draw(scope, item, body, index, hub, view.Frame)
                end)
            end
        end
        return card
    end

    function Window:Grow()
        if not self.Frame then
            return
        end
        if self.Tab and (self.Tab.Hidden or self.Guess and self.Tab == self.Hub.SettingsTab) then
            self.Tab = nil
        end
        if not self.Tab then
            for _, tab in self.Hub.Tabs do
                if not tab.Hidden and (tab ~= self.Hub.SettingsTab or self.Hub.Started) then
                    self.Tab, self.Guess = tab, true
                    self:Pick()
                    break
                end
            end
        end
        if self.Query == "" then
            self:Show()
        end
    end

    local function score(item, text)
        local options, place = item.Options, item.Place
        local tab = place.Tab
        local name = item.Text:lower()
        local parts = { name, item.Tip or "", place.Title or "", tab.Name, tab.Parent and tab.Parent.Name or "" }
        local extra = (Util.Body(options.Words) or ""):lower()
        table.insert(parts, extra)
        for index, part in parts do
            part = tostring(part):lower()
            parts[index] = part .. "\n" .. part:gsub("%s", "")
        end
        local rest, squeezed = table.concat(parts, "\n"), name:gsub("%s", "")
        local named, worded = true, true
        for word in text:gmatch("%S+") do
            if not name:find(word, 1, true) and not squeezed:find(word, 1, true) then
                named = false
                worded = worded and extra:find(word, 1, true) ~= nil
                local found = rest:find(word, 1, true) ~= nil
                for index = 1, found and 0 or math.min(#(item.Values or {}), 200) do
                    local value = item.Values[index]:lower()
                    if value:find(word, 1, true) or value:gsub("%s", ""):find(word, 1, true) then
                        found = true
                        break
                    end
                end
                if not found then
                    return nil
                end
            end
        end
        if not named then
            return worded and 4 or 5
        end
        local whole = text:gsub("%s", "")
        return squeezed == whole and 1 or squeezed:sub(1, #whole) == whole and 2 or 3
    end

    function Window:Search(text, again)
        if not self.Frame then
            return
        end
        text = text:lower():gsub("^%s+", ""):gsub("%s+$", "")
        if text == self.Query and not again then
            return
        end
        self.Query = text
        if self.Results then
            self.Results.Scope:Sweep()
            self.Results = nil
        end
        self:Show()
        if text == "" then
            return
        end
        local view = self:Page()
        self.Results = view
        local pair = self:Pair(view)
        local groups, order, hits, names = {}, {}, {}, {}
        for index, item in self.Hub.Order do
            local place = item.Place
            if
                place
                and not hidden(place.Tab)
                and item.Kind ~= "custom"
                and item.Text ~= ""
                and item:Visible()
                and not (item.Kind == "key" and (item.Options.Toggles or item.Own))
            then
                local rank = score(item, text)
                if rank then
                    table.insert(hits, { Item = item, Rank = rank, Index = index })
                else
                    table.insert(names, { Item = item, Index = index })
                end
            end
        end
        local close = #hits == 0
        if close then
            for _, entry in names do
                entry.Rank = Util.Apart(text, entry.Item.Text)
                if entry.Rank then
                    table.insert(hits, entry)
                end
            end
        end
        table.sort(hits, function(a, b)
            if a.Rank ~= b.Rank then
                return a.Rank < b.Rank
            end
            return a.Index < b.Index
        end)
        for at = 1, math.min(#hits, close and 5 or 40) do
            local item = hits[at].Item
            local place = item.Place
            if not groups[place] then
                groups[place] = {
                    Hub = self.Hub,
                    Title = place.Title or item.Text,
                    Items = {},
                    Folds = false,
                    From = place.Tab.Name,
                }
                table.insert(order, groups[place])
            end
            table.insert(groups[place].Items, item)
        end
        for index, group in order do
            group.Title = ("%s, in %s"):format(group.Title, group.From)
            self:Card(view, group, index % 2 == 1 and pair.Left or pair.Right, index).Fill()
        end
        if close then
            local near = #hits > 0
            view.Scope:Make("TextLabel", {
                AutomaticSize = tall,
                LayoutOrder = near and 0 or 2,
                Paint = { TextColor3 = "dim" },
                Size = UDim2.new(1, 0, 0, Fit.Row(near and 36 or 86)),
                Text = near and "Nothing has that name. These are close:"
                    or "No setting matches that. Try a shorter word.",
                TextWrapped = true,
                TextXAlignment = middle,
            }, view.Frame)
        end
    end

    function Window:Jump(item)
        if not item.Place then
            return
        end
        if hidden(item.Place.Tab) then
            return
        end
        local tab = item.Place.Tab
        local owner = tab.Parent or tab
        owner.Current = tab
        self:Select(tab)
        if item.Place.Closed then
            item.Place:Collapse(false)
        end
        local view = self.Pages[item.Place.Tab]
        if not view then
            return
        end
        Builder.Push(view.Scope, function()
            task.defer(function()
                local row = view.Rows[item]
                if not row or row.Dead or not row.Frame then
                    return
                end
                local gap = row.Frame.AbsolutePosition.Y - view.Frame.AbsolutePosition.Y
                Safe.Put(
                    view.Frame,
                    "CanvasPosition",
                    Vector2.new(0, math.max(0, Safe.Read(view.Frame, "CanvasPosition", Vector2.zero).Y + gap - 60))
                )
                Safe.Put(row.Frame, "BackgroundTransparency", 0)
                task.wait(0.35)
                if not row.Dead then
                    row:Tween(row.Frame, 0.5, { BackgroundTransparency = 1 })
                end
            end)
        end)
    end

    function Window:Foot()
        if not self.Frame then
            return
        end
        local hub = self.Hub
        local active, seen = hub:Active(), {}
        for index, item in active do
            seen[item] = true
            local job = self.Jobs[item]
            if not job then
                local scope = Scope.new(self.Scope)
                job = { Scope = scope }
                job.Button = scope:Make("TextButton", {
                    AutomaticSize = Enum.AutomaticSize.X,
                    Corner = 6,
                    Fade = 0.6,
                    Pad = { 0, 10, 0, 20 },
                    Paint = { BackgroundColor3 = "surf", TextColor3 = "text" },
                    RichText = true,
                    Size = UDim2.fromOffset(0, Fit.Row(Controls.Big() and 38 or 30)),
                }, self.Strip)
                job.Lamp = Lamp.new(scope, {
                    AnchorPoint = Vector2.new(0, 0.5),
                    Corner = 2,
                    Position = UDim2.new(0, -11, 0.5, 0),
                    Size = UDim2.fromOffset(4, 14),
                }, job.Button)
                scope:Connect(job.Button.Activated, function()
                    self:Jump(item)
                end)
                hub.Tip.Bind(scope, job.Button, function()
                    return item.Status
                end)
                self.Jobs[item] = job
            end
            Safe.Put(job.Button, "LayoutOrder", item.State == "problem" and index - 1000 or index)
            job.Lamp(item.State)
        end
        for item, job in table.clone(self.Jobs) do
            if not seen[item] then
                job.Scope:Sweep()
                self.Jobs[item] = nil
            end
        end
        if self.Halted ~= hub.Paused then
            self.Halted = hub.Paused
            self:Arrange()
        end
        self:Status()
        self:Clock()
    end

    function Window:Status()
        local active, stuck = self.Hub:Active(), 0
        for _, item in active do
            stuck += item.State == "problem" and 1 or 0
        end
        local text = #active == 0 and "Nothing running" or #active .. " running"
        if self.Hub.Paused then
            text = (#active == 0 or self.Small) and "Paused" or "Paused, " .. text
        end
        if stuck > 0 then
            text ..= (', <b><font color="%s">%d %s you</font></b>'):format(
                use("theme").Hex("bad"),
                stuck,
                stuck == 1 and "needs" or "need"
            )
        end
        self.Lead.Text = text
    end

    function Window:Clock()
        for item, job in self.Jobs or {} do
            local note = item.Since and Util.Clock(os.clock() - item.Since) or ""
            if item.State == "waiting" or item.State == "problem" then
                note = item.Status and #item.Status <= 24 and item.Status or ""
            end
            job.Button.Text = ('%s  <font color="%s">%s</font>'):format(
                Util.Escape(item.Text),
                use("theme").Hex("dim"),
                Util.Escape(note)
            )
        end
    end

    return Window
end

return use("main")
