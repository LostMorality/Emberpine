local SEEDS = 40
local STEPS = 600
for seed = 1, SEEDS do
    test("random " .. seed, function(fake, Emberpine)
        local rng = Random and Random.new(seed) or nil
        math.randomseed(seed)
        local function r(n)
            return math.random(1, n)
        end
        local function chance(p)
            return math.random() < p
        end
        local function any(list)
            return list[r(#list)]
        end
        local Raw = Emberpine.Test("guard").Raw
        local Theme = Emberpine.Test("theme")
        local fired, dead, notes = {}, false, 0
        local trail = {}
        local function say(ok, text)
            if not ok then
                notes += 1
                if notes <= 6 then
                    check(false, text .. "  <<" .. table.concat(trail, " | ", math.max(1, #trail - 5)) .. ">>")
                end
            end
        end
        local pools = { Pick = { "A", "B", "C", "D" }, Lots = { "A", "B", "C", "D", "E" }, Func = { "Wolf", "Bear" } }
        local hub, items
        local function str(item, v)
            if v == nil then
                v = item.Value
            end
            if type(v) == "table" and not v.R then
                v = table.clone(v)
                table.sort(v)
                return "{" .. table.concat(v, ",") .. "}"
            end
            if type(v) == "table" then
                return v:ToHex()
            end
            return tostring(v)
        end
        local function state(item)
            return str(item) .. (item.Alpha and (":" .. math.round(item.Alpha * 255)) or "") .. (item.Mode or "")
        end
        local function build()
            items, fired = {}, {}
            dead = false
            hub = Emberpine.new("Fuzz")
            local function add(item)
                local raw = Raw(item)
                items[#items + 1] = raw
                fired[raw] = {}
                item:On(function(value)
                    if dead then
                        say(false, "fired after unload: " .. raw.Id)
                    end
                    table.insert(fired[raw], str(raw, value))
                    if str(raw, value) ~= str(raw, raw.Value) then
                        say(false, "wrong value to " .. raw.Id)
                    end
                end)
                return item
            end
            local tab = hub:Tab("Main")
            add(tab:Main("Auto", {
                Key = "F",
                Run = function(job)
                    while job:Alive() do
                        job:Working("w" .. r(3))
                        job:Wait(1)
                        if chance(0.05) then
                            job:Problem("bad")
                        end
                    end
                end,
            }))
            local box = tab:Section("One", "Left")
            local par = add(box:Toggle("Par", { KeyMode = "Hold", Key = "G" }))
            add(par:Slider("Kid", { Min = -5, Max = 5, Step = 0.25 }))
            add(par:Toggle("Kid2", true)):Input("Deep")
            add(box:Slider("Slide", { Min = 3, Max = 47, Step = 7, Default = 10 }))
            add(box:Slider("Fine", { Min = 0, Max = 1, Step = 0.1, Default = 0.3 }))
            add(box:Pick("Pick", { Values = pools.Pick }))
            add(box:Pick("Opt", { Values = pools.Pick, Optional = true }))
            add(box:Pick("Lots", { Values = pools.Lots, Many = true, Max = 3, Default = { "B" } }))
            add(box:Pick("Func", {
                Values = function()
                    return pools.Func
                end,
            }))
            add(box:Choice("Choice", { Values = { "x", "y", "z" }, Default = "y" }))
            add(box:Number("Num", { Default = 5, Min = -100 }))
            add(box:Text("Text", { Max = 12 }))
            add(box:Key("Key", { Default = "Q" }))
            add(box:Key("HoldKey", { Hold = function() end }))
            add(box:Color("Col", { Default = "#ff8800" }))
            add(box:Color("ColA", { Default = "#ff8800", Alpha = 0.5 }))
            local unsaved = add(box:Toggle("Unsaved", { Save = false }))
            local page = tab.Page and hub:Tab("Paged"):Page("P1")
            add(page:Section("X"):Toggle("InPage", {
                Every = 2,
                Run = function(job)
                    job:Waiting("hm")
                end,
            }))
            hub:Tab("More"):Stats({ "A" }):Set("A", 1)
            for _, raw in items do
                fired[raw] = {}
            end
            return hub
        end
        local function saved()
            local map = {}
            for _, item in items do
                if item.Options.Save ~= false then
                    map[item.Id] = Emberpine.Test("env").Encode({ item:Saved() })
                end
            end
            return map
        end
        local function clear()
            for _, item in items do
                fired[item] = {}
            end
        end
        local function snap()
            local map = {}
            for _, item in items do
                map[item] = state(item)
            end
            return map
        end
        local function verify(before, what)
            for _, item in items do
                local now, list = state(item), fired[item]
                local want = now ~= before[item] and 1 or 0
                if item.Id == "ColA" and #list == 1 then
                    want = 1
                end
                say(
                    #list == want,
                    ("%s: %s went %s -> %s but fired %d (%s)"):format(what, item.Id, before[item], now, #list, table.concat(list, ";"))
                )
                say(#list == 0 or list[#list] == str(item), what .. ": last fire is not the value for " .. item.Id)
            end
            clear()
        end
        local function settings()
            local look = hub.Look
            local function eq(id, want)
                local got = hub.Items["Emberpine." .. id].Value
                say(got == want, ("Settings %s shows %s, real %s"):format(id, tostring(got), tostring(want)))
            end
            for _, id in { "Theme", "Visibility", "Size", "Text", "Motion", "Key", "List", "Messages", "Tips" } do
                eq(id, look[id])
            end
            eq("Accent", look.Accent and fake.Env.Color3.fromHex(look.Accent) or Theme.Sets[look.Theme].lamp)
            eq("Config", hub.Config.Current or "")
            eq("Start", hub.Config.Current ~= nil and hub.Config.Meta.Start == hub.Config.Current)
            eq("Auto", hub.Config.Meta.Auto ~= false)
            say(Theme.Name == look.Theme, "theme differs")
            say(math.abs(Theme.Visibility - look.Visibility / 100) < 1e-6, "visibility differs")
            local current, state = hub.Config.Current, hub.Config.State
            if not hub.Config.Timer and current and hub.Config.Meta.Auto ~= false then
                local file = hub.Config:Read(hub.Config:Path(current))
                local ok, map = hub.Config:Unpack(file)
                say(ok, "file broken")
                for _, item in items do
                    if
                        ok
                        and item.Options.Save ~= false
                        and item.Wanted == nil
                        and item.Kind ~= "slider"
                        and item.Id ~= "Func"
                        and item.Id ~= "Lots"
                        and not (item.KeyItem and item.KeyItem.Held)
                    then
                        local a, b = Emberpine.Test("env").Encode({ map[item.Id] }), Emberpine.Test("env").Encode({ item:Saved() })
                        say(a == b, ("file has %s, menu has %s for %s (state %s)"):format(a, b, item.Id, state))
                    end
                end
            end
        end
        local junk = {
            true,
            false,
            0,
            -7,
            3.3,
            1e9,
            0 / 0,
            1 / 0,
            "",
            "A",
            "B",
            "x",
            "z",
            "Wolf",
            "Lion",
            "Q",
            "E:Hold",
            "F:Toggle",
            "None",
            "MouseButton2",
            "#112233",
            "44556677",
            "hé wörld ünï",
            "50",
            {},
            { "A" },
            { "A", "C", "Z" },
            { A = true, D = true, Q = false },
            { "A", "B", "C", "D", "E" },
            { 1, 2 },
            fake.Env.Color3.new(0.2, 0.4, 0.6),
            fake.Env.Enum.KeyCode.X,
        }
        build()
        local before = snap()
        fake.Step(2)
        clear()
        local base
        local codes = {}
        for step = 1, STEPS do
            local act = r(27)
            local item = any(items)
            local was = snap()
            local label = act .. ":" .. item.Id
            table.insert(trail, label)
            if act <= 10 then
                local v = any(junk)
                trail[#trail] ..= "=" .. (type(v) == "table" and not v.R and not v.Name and "{" .. table.concat(v, ",") .. "}" or tostring(
                    v
                ))
                local ok = item:Set(v)
                local now = state(item)
                say(item.Id == "ColA" or ok == (now ~= was[item]), ("Set said %s: %s -> %s"):format(tostring(ok), was[item], now))
                verify(was, "Set " .. trail[#trail])
            elseif act == 11 then
                item:Lock(any({ "no", false, true }))
                verify(was, "Lock")
            elseif act == 12 then
                item:Show(chance(0.6))
                verify(was, "Show")
            elseif act == 13 then
                local list = {}
                for _, name in { "A", "B", "C", "D", "E", "Wolf", "Bear", "Lion" } do
                    if chance(0.5) then
                        table.insert(list, name)
                    end
                end
                local target = hub.Items[any({ "Pick", "Opt", "Lots" })]
                trail[#trail] = "values " .. target.Id .. "=" .. table.concat(list, ",")
                target:SetValues(list)
                verify(was, "SetValues " .. target.Id)
                pools.Func = #list > 0 and list or { "Wolf" }
                was = snap()
                hub.Items.Func:Reload()
                verify(was, "Reload")
            elseif act == 14 then
                fake.Step(any({ 0, 0.1, 0.5, 1.2, 4 }))
                clear()
            elseif act == 15 then
                hub.Config:Save(any({ "Main", "One", "Two", "Th ree" }))
                fake.Step(0.01)
                verify(was, "Save")
            elseif act == 16 then
                local list = hub.Config:List()
                if #list > 0 then
                    local name = any(list)
                    trail[#trail] = "load " .. name
                    hub.Items["Emberpine.Config"]:Set(name)
                    verify(was, "Load " .. name)
                end
            elseif act == 17 then
                table.insert(codes, hub.Config:Share())
                verify(was, "Share")
            elseif act == 18 and #codes > 0 and #hub.Config:List() < 8 then
                hub.Items["Emberpine.Code"]:Set(any(codes))
                verify(was, "Import")
            elseif act == 19 then
                local list = hub.Config:List()
                if #list > 0 and chance(0.4) then
                    hub.Config:Delete(any(list))
                end
                verify(was, "Delete")
            elseif act == 20 then
                hub:Select(any({ "Main", "Paged", "More", "Settings" }))
                if chance(0.3) then
                    fake.Step(0.1)
                    clear()
                end
            elseif act == 21 then
                if chance(0.5) then
                    hub:Theme(any(Emberpine.Themes))
                else
                    hub.Items["Emberpine.Theme"]:Set(any(Emberpine.Themes))
                end
                if chance(0.3) then
                    hub.Items["Emberpine.Accent"]:Set("#" .. any({ "ff0000", "123456", "ffffff" }))
                end
                verify(was, "Theme")
            elseif act == 22 then
                local id = any({ "Visibility", "Size", "Text", "Motion", "Key", "List", "Messages", "Tips", "Auto", "Start" })
                local v = ({ Visibility = r(100), Size = any({ "S", "M", "L", "Q", 60, 133 }), Text = any({ 70, 100, 131, 160, "Q" }), Key = any({ "P", "None", "F4", "junk" }) })[id]
                if v == nil then
                    v = chance(0.6)
                end
                trail[#trail] = "set " .. id .. "=" .. tostring(v)
                hub.Items["Emberpine." .. id]:Set(v)
                verify(was, id)
            elseif act == 23 then
                fake.KeyMove(any({ "Q", "E", "F", "G", "X" }), chance(0.6))
                clear()
            elseif act == 24 then
                if item.Kind == "slider" then
                    item:SetRange(r(5), 5 + r(100))
                    verify(was, "SetRange")
                    item.Hub:Find(item.Id)
                end
                if item.Mode then
                    item:SetMode(any({ "Hold", "Toggle" }))
                end
                clear()
            elseif act == 25 then
                item:Reset()
                verify(was, "Reset")
            elseif act == 26 then
                hub.Window:Search(any({ "", "a", "sli" }))
                hub:Toggle()
            elseif act == 27 and chance(0.25) then
                fake.Step(0.5)
                for _, i in items do
                    i.KeepRange = nil
                end
                local current, auto, start = hub.Config.Current, hub.Config.Meta.Auto ~= false, hub.Config.Meta.Start
                local ranged = false
                for _, name in { "Slide", "Fine", "Kid" } do
                    hub.Items[name]:SetRange(
                        name == "Slide" and 3 or name == "Fine" and 0 or -5,
                        name == "Slide" and 47 or name == "Fine" and 1 or 5
                    )
                end
                hub:Release()
                clear()
                local map = saved()
                for _, i in items do
                    if i.Wanted ~= nil or i.Id == "Func" then
                        map[i.Id] = nil
                    end
                end
                local on = {}
                for _, i in items do
                    on[i] = i.Kind == "toggle" and i.Value
                end
                local look = table.clone(hub.Look)
                hub:Unload()
                for _, i in items do
                    say(#fired[i] == (on[i] and 1 or 0), "unload fired " .. i.Id .. " " .. #fired[i])
                end
                dead = true
                for _, i in items do
                    i:Set(true)
                    i:Set("A")
                    i:Set(1)
                    i:SetValues({ "A" })
                end
                fake.Press("F")
                fake.Step(6)
                if not base then
                    base = { fake.Live, fake.Links }
                end
                say(fake.Live == base[1], ("left objects %d vs %d"):format(fake.Live, base[1]))
                say(fake.Links == base[2], ("left links %d vs %d"):format(fake.Links, base[2]))
                say(fake.Pending() == 0, "left threads " .. fake.Pending())
                pools.Func = { "Wolf", "Bear" }
                build()
                fake.Step(0.4)
                fake.Step(0.2)
                for _, i in items do
                    if i.Kind ~= "toggle" or not i.Options.Run then
                        say(#fired[i] <= 1, "start fired " .. i.Id .. " " .. #fired[i])
                    end
                    if auto and current and current == start and i.Options.Save ~= false then
                        local got = Emberpine.Test("env").Encode({ i:Saved() })
                        say(map[i.Id] == nil or got == map[i.Id], ("after restart %s is %s, was %s"):format(i.Id, got, tostring(map[i.Id])))
                    end
                end
                for name, value in look do
                    if name ~= "Place" and name ~= "Dock" then
                        say(hub.Look[name] == value, "look " .. name)
                    end
                end
                clear()
            end
            if step % 7 == 0 then
                fake.Step(0.01)
                clear()
                settings()
            end
            if #fake.Errors > 0 then
                say(false, "error: " .. fake.Errors[1]:sub(1, 300))
                table.clear(fake.Errors)
            end
            if #fake.Warnings > 0 then
                say(false, "warning: " .. fake.Warnings[1]:sub(1, 300))
                table.clear(fake.Warnings)
            end
            for _, line in hub.Logs do
                say(false, "log " .. line)
            end
            table.clear(hub.Logs)
            if notes > 6 then
                break
            end
        end
        hub:Unload()
        fake.Step(5)
        check(fake.Pending() == 0, "threads")
    end)
end
