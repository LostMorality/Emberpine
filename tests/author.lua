local function find(fake, text, class)
    return fake.Find(function(object)
        return object:IsA(class or "TextLabel") and (object.Text or ""):find(text, 1, true) ~= nil
    end)
end

local function begin(Emberpine, options)
    local hub = Emberpine.new(options or "Author")
    local box = hub:Tab("Main"):Section("Box")
    return hub, box
end

local function logged(hub, text)
    local count = 0
    for _, line in hub.Logs do
        if line:find(text, 1, true) then
            count += 1
        end
    end
    return count
end

local function both(name, body)
    test(name, body)
    test(name .. " (deferred)", function(fake, Emberpine)
        fake.Deferred = true
        body(fake, Emberpine)
    end)
end

both("Wait with a function", function(fake, Emberpine)
    local hub, box = begin(Emberpine)
    local got, calls, ready = {}, 0, nil
    local farm = box:Toggle("Farm", {
        Default = true,
        Run = function(job)
            table.insert(got, { job:Wait(function()
                calls += 1
                return ready
            end) })
            table.insert(got, {
                job:Wait(function()
                    return false
                end, 1),
            })
            table.insert(got, {
                job:Wait(function()
                    fake.Env.task.wait(0.5)
                    return "slow"
                end, 5),
            })
            local before = fake.Now
            table.insert(got, {
                job:Wait(function()
                    coroutine.yield()
                end, 2),
            })
            table.insert(got, { math.abs(fake.Now - before - 2) < 0.2 })
            table.insert(got, { job:Wait(function() end) })
        end,
    })
    hub:Ready()
    fake.Step(2)
    check(#got == 0 and calls >= 15 and calls <= 25, "about 10 checks a second, " .. calls)
    ready = "Boss"
    fake.Step(0.2)
    check(#got == 1 and got[1][1] == "Boss", "gives the value")
    fake.Step(1.2)
    check(#got == 2 and got[2][1] == false, "gives up after the limit")
    fake.Step(1)
    check(#got == 3 and got[3][1] == "slow", "a check may wait")
    fake.Step(2.3)
    check(#got == 5 and got[4][1] == false and got[5][1], "the limit also ends a check that hangs")
    farm:Set(false)
    check(#got == 6 and got[6][1] == false, "false when turned off")
    hub:Unload()
    fake.Step(5)
    check(fake.Pending() == 0, "nothing left")
end)

both("Wait with an event", function(fake, Emberpine)
    local hub, box = begin(Emberpine)
    local signal, got = fake.Signal(), {}
    local eager = {
        Connect = function(_, handler)
            handler("now")
            return { Disconnect = function() end }
        end,
    }
    local farm = box:Toggle("Farm", {
        Default = true,
        Run = function(job)
            table.insert(got, table.pack(job:Wait(signal)))
            table.insert(got, table.pack(job:Wait(signal, 1)))
            table.insert(got, table.pack(job:Wait(eager)))
            table.insert(got, table.pack(job:Wait(signal)))
        end,
    })
    hub:Ready()
    fake.Step(1)
    signal:Fire("Wolf", nil, 3)
    fake.Step(0)
    check(#got == 1 and got[1].n == 4 and got[1][1] == true and got[1][2] == "Wolf" and got[1][4] == 3, "true and what it sent")
    fake.Step(1.1)
    check(#got == 3 and got[2][1] == false and got[2].n == 1, "false after the limit")
    check(got[3][1] == true and got[3][2] == "now", "an event that fires at once")
    farm:Set(false)
    signal:Fire("late")
    fake.Step(1)
    check(#got == 4 and got[4][1] == false, "false when turned off")
    check(next(signal.List) == nil, "disconnected")
    farm:Set(true)
    hub:Unload()
    fake.Step(5)
    check(fake.Pending() == 0 and got[5][1] == false and next(signal.List) == nil, "unload wakes it")
end)

test("Wait goes wrong", function(fake, Emberpine)
    local hub, box = begin(Emberpine)
    local farm = box:Toggle("Farm", {
        Default = true,
        Run = function(job)
            job:Wait(function()
                error("no boss here")
            end)
        end,
    })
    local odd = box:Toggle("Odd", {
        Default = true,
        Run = function(job)
            job:Wait({})
        end,
    })
    hub:Ready()
    fake.Step(0.1)
    check(farm.State == "problem" and logged(hub, "no boss here") == 1, "an error in the function is a job error")
    check(logged(hub, "Wait needs seconds, a function or an event") == 1, "clear error")
    fake.Step(10)
    check(farm.Value == false and odd.Value == false, "off after 3")
    local late
    local off = box:Toggle("Self", {
        Run = function(job)
            late = job:Wait(function()
                hub:Set("Self", false)
                return true
            end)
        end,
    })
    off:Set(true)
    fake.Step(1)
    check(late == false, "a check that turns the switch off gives false")
    hub:Unload()
    fake.Step(5)
    check(fake.Pending() == 0, "nothing left")
end)

local function walker(box, name, order, seconds, fake)
    return box:Toggle(name, {
        Run = function(job)
            job:Working("Walking")
            table.insert(order, {
                name,
                job:Turn("Walk", function()
                    table.insert(order, name .. " in")
                    fake.Env.task.wait(seconds)
                    table.insert(order, name .. " out")
                    return 1, nil, 3
                end),
            })
            job:Wait(1000)
        end,
    })
end

both("Turn takes turns", function(fake, Emberpine)
    local hub, box = begin(Emberpine)
    local order = {}
    local a, b, c = walker(box, "A", order, 2, fake), walker(box, "B", order, 2, fake), walker(box, "C", order, 2, fake)
    hub:Ready()
    a:Set(true)
    b:Set(true)
    c:Set(true)
    fake.Step(1)
    check(#order == 1 and b.State == "waiting" and b.Status == "After A" and c.Status == "After A", "both wait for A")
    fake.Step(1.1)
    check(order[4] == nil or order[2] == "A out", "A is out first")
    check(
        b.State == "working" and b.Status == "Walking" and c.Status == "After B",
        "status back, C waits for B now: " .. tostring(c.Status)
    )
    c:Set(false)
    fake.Step(3)
    local words = {}
    for _, entry in order do
        if type(entry) == "string" then
            table.insert(words, entry)
        elseif entry[1] == "A" then
            check(entry[2] == true and entry[3] == 1 and entry[4] == nil and entry[5] == 3, "gives what run gave")
        elseif entry[1] == "C" then
            check(entry[2] == false, "off while waiting is false")
        end
    end
    check(table.concat(words, ",") == "A in,A out,B in,B out", table.concat(words, ","))
    hub:Unload()
    fake.Step(5)
    check(fake.Pending() == 0, "nothing left")
end)

both("Turn waits for a stopped job to really end", function(fake, Emberpine)
    local hub, box = begin(Emberpine)
    local order = {}
    local slow, stuck, next =
        walker(box, "Slow", order, 2, fake), walker(box, "Stuck", order, 1e6, fake), walker(box, "Next", order, 1, fake)
    hub:Ready()
    slow:Set(true)
    next:Set(true)
    fake.Step(1)
    slow:Set(false)
    fake.Step(0.5)
    check(#order == 1 and next.Status == "After Slow", "still in its last step")
    fake.Step(1)
    check(table.find(order, "Next in") ~= nil, "then it is free")
    fake.Step(1)
    next:Set(false)
    stuck:Set(true)
    next:Set(true)
    stuck:Set(false)
    fake.Step(2.5)
    check(next.Status == "After Stuck", "waits for the hanging one")
    fake.Step(1)
    check(next.Status == "Walking", "free once it was ended, " .. tostring(next.Status))
    hub:Unload()
    fake.Step(5)
    check(fake.Pending() == 0, "nothing left " .. fake.Pending())
end)

test("Turn inside Turn", function(fake, Emberpine)
    local hub, box = begin(Emberpine)
    local got = {}
    local farm = box:Toggle("Farm", {
        Run = function(job)
            job:Turn("Walk", function()
                table.insert(got, { job:Turn("Walk", function()
                    return "inner"
                end) })
                table.insert(got, { pcall(job.Turn, job, "Fight", function() end) })
                table.insert(got, {
                    pcall(job.Wait, job, function()
                        return job:Turn("Fight", function() end)
                    end),
                })
            end)
            table.insert(got, { pcall(job.Turn, job, "Walk", function()
                error("fell over")
            end) })
            table.insert(got, { job:Turn("Fight", function() end) })
            table.insert(got, { pcall(job.Turn, job, "Fight") })
            job:Wait(1000)
        end,
    })
    hub:Ready()
    farm:Set(true)
    check(got[1][1] == true and got[1][2] == "inner", "same name just runs")
    check(not got[2][1] and got[2][2]:find("cannot start inside", 1, true), tostring(got[2][2]))
    check(not got[3][1] and got[3][2]:find("cannot start inside", 1, true), "also from a check")
    check(not got[4][1] and got[4][2]:find("fell over", 1, true), "errors come through")
    check(got[5][1] == true, "and it let go")
    check(not got[6][1] and got[6][2]:find("needs a name and a function", 1, true), "clear error")
    hub:Unload()
    fake.Step(5)
    check(fake.Pending() == 0, "nothing left")
end)

test("Turn when a waiting helper is swept away", function(fake, Emberpine)
    local hub, box = begin(Emberpine)
    local order = {}
    local a = walker(box, "A", order, 6, fake)
    local passes = 0
    local b = box:Toggle("B", {
        Every = 1,
        Run = function(job)
            passes += 1
            if passes == 1 then
                job:Add(fake.Env.task.spawn(function()
                    job:Turn("Walk", function()
                        table.insert(order, "never")
                    end)
                end))
            end
        end,
    })
    hub:Ready()
    a:Set(true)
    b:Set(true)
    fake.Step(0.5)
    check(b.Status == "After A", "helper waits")
    fake.Step(3)
    check(b.State == "on" and b.Status == nil, "text is gone, " .. tostring(b.Status))
    fake.Step(5)
    check(not table.find(order, "never"), "and it never ran")
    hub:Unload()
    fake.Step(5)
    check(fake.Pending() == 0, "nothing left")
end)

both("Hub:Run", function(fake, Emberpine)
    local hub = begin(Emberpine)
    local log, tries, signal, heard = {}, 0, fake.Signal(), 0
    hub:Run("Once", function(job)
        table.insert(log, "once")
        job:Working("quiet")
        job:Wait(1)
        table.insert(log, "end")
    end)
    hub:Run("Bad", function()
        tries += 1
        error("oops")
    end)
    hub:Run("Ears", function(job)
        job:Connect(signal, function()
            heard += 1
        end)
    end)
    local loops = 0
    local loop = hub:Run("Loop", function(job)
        while job:Alive() do
            loops += 1
            job:Wait(1)
        end
        table.insert(log, "stopped")
    end)
    local never = hub:Run("Never", function()
        table.insert(log, "never")
    end)
    never:Stop()
    check(#log == 0, "nothing before Ready")
    hub:Ready()
    fake.Step(10)
    check(table.concat(log, ",") == "once,end", table.concat(log, ","))
    check(tries == 3 and logged(hub, "Bad: ") == 3, "three tries, logged by name, " .. tries)
    check(#hub:Active() == 0, "not counted as running")
    signal:Fire()
    check(heard == 1, "events stay after run is over")
    loop:Stop()
    loop:Stop()
    check(log[3] == "stopped", "Stop wakes it")
    local count = loops
    local late = 0
    hub:Run("Late", function(job)
        late += 1
        job:Done("All done")
        check(not job:Alive(), "Done ends it")
    end)
    check(late == 0, "gives the handle first")
    fake.Step(2)
    check(late == 1 and loops == count, "a late one starts by itself")
    throws(function()
        hub:Run(function() end)
    end, "Run needs a name and a function")
    throws(function()
        late = loop.Stopp
    end, 'Did you mean "Stop"')
    hub:Unload()
    signal:Fire()
    check(heard == 1, "gone after unload")
    hub:Run("After", function()
        late = 99
    end)
    fake.Step(5)
    check(late == 1 and fake.Pending() == 0, "nothing left")
end)

both("Hub:Data", function(fake, Emberpine)
    local start = { Coins = 0, Best = { Name = "none", Times = { 1, 2 } } }
    local hub = begin(Emberpine)
    local data = hub:Data(start)
    hub:Ready()
    start.Best.Name = "changed"
    check(data:Get("Best").Name == "none", "defaults are copied")
    data:Get("Best").Name = "x"
    check(data:Get("Best").Name == "none", "copied out")
    check(data:Add("Coins", 5) == 5 and data:Add("Coins") == 6 and data:Add("New", 2) == 2, "add")
    local mine = { Name = "Wolf", Times = {} }
    data:Set("Best", mine)
    mine.Name = "y"
    check(data:Get("Best").Name == "Wolf", "copied in")
    local writes = fake.Writes
    check(fake.Files["Emberpine/Author/data.json"] == nil, "not yet")
    fake.Step(1.1)
    check(fake.Files["Emberpine/Author/data.json"] ~= nil, "saved after a second")
    check(fake.Writes - writes <= 4, "in one go")
    check(not hub.Config:Share():find("Wolf", 1, true), "not in share codes")
    check(#hub.Config:List() == 1, "not a setup")
    data:Set("Coins", 40)
    hub:Unload()
    hub = begin(Emberpine)
    data = hub:Data({ Coins = 0, More = true })
    check(data:Get("Coins") == 40 and data:Get("Best").Name == "Wolf" and data:Get("More") == true, "loads again")
    data:Set("Coins", nil)
    check(data:Get("Coins") == 0, "nil goes back to the default")
    data:Add("Coins", 3)
    fake.Env.game:GetService("Players").LocalPlayer.OnTeleport:Fire()
    check(fake.Files["Emberpine/Author/data.json"]:find('"Coins":3', 1, true) ~= nil, "saved on teleport")
    check(hub:Data({ Extra = 1 }):Get("Extra") == 1 and hub:Data():Get("Coins") == 3, "asking again gives the same data")
    hub:Unload()
    data:Set("Coins", 1000)
    fake.Step(5)
    check(fake.Pending() == 0 and not fake.Files["Emberpine/Author/data.json"]:find("1000", 1, true), "an old copy writes nothing")
end)

test("Hub:Data goes wrong", function(fake, Emberpine)
    local path = "Emberpine/Author/data.json"
    local hub = begin(Emberpine)
    local data = hub:Data({ Coins = 0, Name = "a" })
    local loop = {}
    loop.Self = loop
    for word, value in
        {
            ["Pos is a Vector2"] = fake.Env.Vector2.new(),
            ["Pos is a function"] = print,
            ["Pos is not a real number"] = 0 / 0,
            ["Pos.Self has itself inside"] = loop,
            ["Pos.In is a Color3"] = { In = fake.Env.Color3.new() },
            ["Pos mixes a list"] = { 1, 2, Name = 3 },
            ["Pos mixes a list with names or has gaps"] = { [1] = 1, [5] = 2 },
            ["Pos has text with broken letters"] = "\255",
            ["Pos has 1.5 as a name"] = { [1.5] = 1 },
        }
    do
        throws(function()
            data:Set("Pos", value)
        end, word)
    end
    check(data:Get("Pos") == nil, "nothing was kept")
    throws(function()
        data:Add("Name")
    end, "Add only works with numbers")
    throws(function()
        data:Get()
    end, "needs a name first")
    throws(function()
        hub:Data({ Pos = print })
    end, "Data.Pos is a function")
    throws(function()
        hub:Data("Coins")
    end, "Data needs a table")
    data:Set("Coins", 1)
    fake.Step(2)
    data:Set("Coins", 2)
    hub:Unload()
    fake.Files[path] = '{"Values":{"Coi'
    hub = begin(Emberpine)
    check(hub:Data({ Coins = 0 }):Get("Coins") == 1, "uses the backup")
    hub:Unload()
    fake.Files[path], fake.Files[path .. ".bak"] = "[]", "broken"
    hub = begin(Emberpine)
    data = hub:Data({ Coins = 7 })
    check(data:Get("Coins") == 7 and logged(hub, "saved data is broken") == 1, "then the defaults")
    data:Add("Coins")
    hub:Unload()
    hub = begin(Emberpine)
    check(hub:Data({ Coins = 7 }):Get("Coins") == 8, "and saves again")
    hub:Unload()
    fake.Env.writefile = nil
    local other = load(fake)
    hub = begin(other)
    data = hub:Data({ Coins = 0 })
    data:Add("Coins", 4)
    check(data:Get("Coins") == 4, "works without files")
    hub:Unload()
    fake.Step(5)
    check(fake.Pending() == 0, "nothing left")
end)

both("live text", function(fake, Emberpine)
    local hub, box = begin(Emberpine)
    local calls, words, slow, broken = 0, "one", 0, false
    local label = box:Label(function()
        calls += 1
        return words
    end)
    local para = box:Paragraph("Title", function()
        slow += 1
        fake.Env.task.wait(3)
        return { "line", slow }
    end)
    local plain = box:Paragraph(function()
        return "a < b"
    end)
    local mark = box:Markdown(function()
        return "**bold**"
    end)
    local stats = box:Stats({ "Wins", "Rate" })
    stats:Set("Wins", function()
        if broken then
            error("no wins")
        end
        return 5
    end)
    stats:Set({
        Rate = function()
            return nil
        end,
    })
    check(calls == 0, "not before Ready")
    hub:Ready()
    fake.Step(1.1)
    check(find(fake, "one") ~= nil and calls >= 1, "label shows")
    check(find(fake, "a &lt; b") ~= nil and find(fake, "<b>bold</b>") ~= nil and find(fake, "Title") ~= nil, "paragraphs show")
    check(find(fake, "5") ~= nil, "stats show")
    local before = calls
    words, broken = "two", true
    fake.Step(10)
    check(calls - before >= 8 and calls - before <= 11, "about once a second, " .. calls - before)
    check(find(fake, "two") ~= nil and find(fake, "5") ~= nil, "new text, and an error keeps the last")
    check(logged(hub, "no wins") == 1, "logged once")
    check(slow >= 3 and slow <= 5, "never two at a time, " .. slow)
    hub:Toggle(false)
    fake.Step(1)
    before = calls
    fake.Step(5)
    check(calls == before, "not while the menu is closed")
    hub:Toggle(true)
    fake.Step(0.6)
    check(calls > before, "and right back when it opens")
    label:Show(false)
    before = calls
    fake.Step(3)
    check(calls == before, "not while hidden")
    label:Show()
    hub:Select("Settings")
    fake.Step(1)
    before = calls
    fake.Step(3)
    check(calls == before, "not on another tab")
    hub:Select("Main")
    label:Set("still")
    fake.Step(3)
    check(label.Text == "still" and calls == before, "plain text ends it")
    label:Set(function()
        return "again"
    end)
    stats:Set("Wins", 9)
    fake.Step(1.1)
    check(label.Text == "again" and find(fake, "9") ~= nil, "and back")
    plain:Set("done")
    mark:Set("done")
    check(para ~= nil, "made")
    hub:Unload()
    fake.Step(5)
    check(fake.Pending() == 0, "nothing left")
end)

test("live text scrolled away", function(fake, Emberpine)
    local hub, box = begin(Emberpine)
    local calls = 0
    box:Label(function()
        calls += 1
        return "here"
    end)
    hub:Ready()
    fake.Step(1)
    local row = find(fake, "here")
    row.Position = fake.Env.UDim2.fromOffset(0, 5000)
    fake.Step(1)
    local before = calls
    fake.Step(3)
    check(calls == before and before > 0, "stops below the edge")
    row.Position = fake.Env.UDim2.fromOffset(0, 10)
    fake.Step(1)
    check(calls > before, "comes back")
    hub:Unload()
end)

local function changer(box, name, object, value, more)
    return box:Toggle(name, {
        Run = function(job)
            job:Change(object, "TextSize", value)
            if more then
                more(job)
            end
        end,
    })
end

both("Change puts things back", function(fake, Emberpine)
    local hub, box = begin(Emberpine)
    local thing = fake.Env.Instance.new("TextLabel")
    thing.TextSize = 16
    local a = changer(box, "A", thing, 50, function(job)
        job:Change(thing, "TextSize", 60)
    end)
    local b = changer(box, "B", thing, 100)
    hub:Ready()
    a:Set(true)
    fake.Step(5)
    check(thing.TextSize == 60 and a.Value == true, "changed, and it holds")
    a:Set(false)
    check(thing.TextSize == 16, "the first value is back")
    a:Set(true)
    b:Set(true)
    check(thing.TextSize == 100, "newest wins")
    a:Set(false)
    check(thing.TextSize == 100, "an older one ending changes nothing")
    a:Set(true)
    check(thing.TextSize == 60, "newest again")
    a:Set(false)
    check(thing.TextSize == 100, "back to the one still on")
    b:Set(false)
    check(thing.TextSize == 16, "the true value is back")
    a:Set(true)
    hub:Unload()
    check(thing.TextSize == 16, "also on unload")
    fake.Step(5)
    check(fake.Pending() == 0, "nothing left")
end)

test("Change on errors, passes and gone things", function(fake, Emberpine)
    local hub, box = begin(Emberpine)
    local thing = fake.Env.Instance.new("TextLabel")
    thing.TextSize, thing.Text = 16, "x"
    local bad = changer(box, "Bad", thing, 50, function()
        error("fell")
    end)
    local seen = {}
    local every = box:Toggle("Every", {
        Every = 1,
        Run = function(job)
            table.insert(seen, thing.TextSize)
            job:Connect(thing:GetPropertyChangedSignal("TextSize"), function()
                job:Change(thing, "TextSize", 30)
            end)
            job:Change(thing, "TextSize", 30)
        end,
    })
    hub:Ready()
    bad:Set(true)
    check(bad.State == "problem" and thing.TextSize == 16, "back at once after an error")
    bad:Set(false)
    every:Set(true)
    fake.Step(3.5)
    check(#seen >= 3 and seen[1] == 16 and seen[2] == 16 and seen[3] == 16, "back before each pass")
    thing.TextSize = 20
    check(thing.TextSize == 30, "an event can keep it")
    every:Set(false)
    check(thing.TextSize == 16, "and it still ends")
    local typo = box:Toggle("Typo", {
        Run = function(job)
            job:Change(thing, "TextSiz", 1)
        end,
    })
    local wrong = box:Toggle("Wrong", {
        Run = function(job)
            job:Change(thing, "TextSize", "big")
        end,
    })
    local none = box:Toggle("None", {
        Run = function(job)
            job:Change(nil, "TextSize", 1)
        end,
    })
    typo:Set(true)
    wrong:Set(true)
    none:Set(true)
    check(logged(hub, "TextSiz is not a valid member") == 1, "a typo is an error")
    check(logged(hub, "TextSize wants float") == 1 and thing.TextSize == 16, "a wrong value too")
    check(logged(hub, "Change needs an object") == 1, "and nothing at all")
    check(#fake.Errors == 2, "only the two wrong writes")
    table.clear(fake.Errors)
    typo:Set(false)
    wrong:Set(false)
    none:Set(false)
    local a = changer(box, "A", thing, 50, function(job)
        job:Change(thing, "Parent", fake.Holder)
        thing:Destroy()
        job:Change(thing, "Parent", fake.Holder)
        job:Change(thing, "TextSize", 70)
    end)
    a:Set(true)
    check(a.State == "on", "a destroyed object is ignored, " .. tostring(a.Status))
    a:Set(false)
    hub:Unload()
    fake.Step(5)
    check(#fake.Warnings == 0 and fake.Pending() == 0, "quiet: " .. table.concat(fake.Warnings, " | "))
end)

test("the picked player", function(fake, Emberpine)
    local hub, box = begin(Emberpine)
    local players = fake.Env.game:GetService("Players")
    local me = players.LocalPlayer
    local bob = { Name = "bob", DisplayName = "Bob", UserId = 2 }
    local cat = { Name = "cat", DisplayName = "cat", UserId = 3 }
    local here = { me, bob, cat }
    players.GetPlayers = function()
        return table.clone(here)
    end
    local one = box:Dropdown("Who", { Players = true })
    local many = box:Dropdown("Friends", { Players = true, Many = true })
    local plain = box:Dropdown("Plain", { Values = { "cat" } })
    hub:Ready()
    check(one:Player() == nil and #many:Player() == 0, "nobody yet")
    one:Set("Bob @bob")
    many:Set({ "Bob @bob", "cat" })
    check(one:Player() == bob and #many:Player() == 2, "found")
    here = { me, cat }
    check(one:Player() == nil and #many:Player() == 1 and many:Player()[1] == cat, "only those still here")
    throws(function()
        plain:Player()
    end, "only a Dropdown with Players = true")
    throws(function()
        box:Toggle("T"):Player()
    end, "only a Dropdown with Players = true")
    hub:Unload()
end)

both("Stuck", function(fake, Emberpine)
    local hub, box = begin(Emberpine)
    local go, waits = false, false
    local signal = fake.Signal()
    local farm = box:Toggle("Farm", {
        Stuck = 10,
        Run = function(job)
            job:Working("Wave 1")
            while not go do
                fake.Env.task.wait(1)
            end
            job:Alive()
            waits = true
            job:Wait(60)
            job:Wait(signal)
            job:Connect(signal, function() end)
        end,
    })
    hub:Ready()
    farm:Set(true)
    fake.Step(9)
    check(farm.Status == "Wave 1", "not yet")
    fake.Step(2.5)
    check(farm.State == "problem" and farm.Status == "No sign of life for 10s", tostring(farm.Status))
    go = true
    fake.Step(1.1)
    check(waits and farm.State == "working" and farm.Status == "Wave 1", "cleared by the next job call")
    fake.Step(100)
    check(farm.State == "working", "waiting is fine")
    signal:Fire()
    fake.Step(30)
    check(farm.State == "working", "and so is only listening")
    farm:Set(false)
    go = false
    farm:Set(true)
    fake.Step(12)
    check(farm.State == "problem", "again")
    farm:Set(false)
    check(farm.State == "off", "off is off")
    hub:Unload()
    fake.Step(5)
    check(fake.Pending() == 0, "nothing left")
end)

test("Stuck options", function(fake, Emberpine)
    local hub, box = begin(Emberpine)
    local function hang()
        fake.Env.task.wait(1000)
    end
    local plain = box:Toggle("Plain", { Default = true, Run = hang })
    local off = box:Toggle("Off", { Default = true, Stuck = false, Run = hang })
    check(#fake.Warnings == 0, "no warning")
    local odd = box:Toggle("Odd", { Default = true, Stuck = "soon", Run = hang })
    box:Toggle("Typo", { Stuk = 5 })
    check(fake.Warnings[1]:find("Stuck should be a number", 1, true) and fake.Warnings[2]:find('Did you mean "Stuck"', 1, true), "warnings")
    local ask = box:Toggle("Ask", {
        Default = true,
        Stuck = 5,
        Run = function()
            hub:Ask({ Title = "Sure?", Buttons = { "Yes", "No" } })
            hang()
        end,
    })
    hub:Ready()
    fake.Step(200)
    check(plain.State == "on" and off.State == "on" and odd.State == "on", "off by default")
    check(ask.State == "on", "a question on screen is not stuck")
    hub:Unload()
    fake.Step(5)
end)

test("running the script again", function(fake, Emberpine)
    local thing = fake.Env.Instance.new("TextLabel")
    thing.TextSize = 16
    local alive = 0
    local function script()
        local hub, box = begin(Emberpine)
        local data = hub:Data({ Runs = 0 })
        data:Add("Runs")
        box:Label(function()
            return "Runs " .. data:Get("Runs")
        end)
        hub:Run("Back", function(job)
            alive += 1
            while job:Alive() do
                job:Wait(1)
            end
            alive -= 1
        end)
        box:Toggle("Fast", {
            Default = true,
            Run = function(job)
                job:Turn("Walk", function()
                    check(thing.TextSize == 16, "starts from the true value")
                    job:Change(thing, "TextSize", 50)
                    job:Wait(1000)
                end)
            end,
        })
        hub:Ready()
        fake.Step(2)
        return hub
    end
    script()
    script()
    local hub = script()
    check(alive == 1 and thing.TextSize == 50 and find(fake, "Runs 3") ~= nil, "one of each")
    hub:Unload()
    fake.Step(5)
    check(alive == 0 and thing.TextSize == 16 and fake.Pending() == 0, "all gone")
end)

test("job mistakes point at the line of the script", function(fake, Emberpine)
    local hub = Emberpine.new("Lines")
    local box = hub:Tab("Main"):Section("Box")
    hub:Ready()
    local wrong = {
        Wait = function(job)
            job:Wait({})
        end,
        Turn = function(job)
            job:Turn("Walk")
        end,
        Change = function(job)
            job:Change(nil, "Size", 1)
        end,
        Nested = function(job)
            job:Turn("A", function()
                job:Turn("B", function() end)
            end)
        end,
    }
    for name, run in wrong do
        box:Toggle(name, { Run = run }):Set(true)
        fake.Step(0.1)
        local line
        for _, text in hub.Logs do
            line = text:find(name .. ": ", 1, true) and text or line
        end
        check(
            line and line:find(name .. ': [%d:]*%s*%[string "spec"%]') or line and line:find('%[string "spec"%]:%d+: Emberpine'),
            name .. " says " .. tostring(line):sub(1, 120)
        )
    end
end)

test("hub mistakes point at the line of the script", function(fake, Emberpine)
    local hub = Emberpine.new("Lines")
    hub:Ready()
    local data = hub:Data({ Coins = 1, Name = "x" })
    local wrong = {
        Run = function()
            hub:Run("Only a name")
        end,
        Data = function()
            hub:Data(5)
        end,
        Set = function()
            data:Set("Coins", function() end)
        end,
        Add = function()
            data:Add("Name", 1)
        end,
    }
    for name, run in wrong do
        local ok, problem = pcall(run)
        check(not ok and tostring(problem):find('[string "spec"]', 1, true) == 1, name .. " says " .. tostring(problem))
    end
end)
