local function rowOf(fake, word, class)
    return fake.Find(function(object)
        return object:IsA(class or "TextLabel") and (object.Text or ""):find(word, 1, true) == 1
    end)
end

local function own(name, body, prepare)
    for _, deferred in { false, true } do
        current = name .. (deferred and " (deferred)" or "")
        local fake = newFake()
        fake.Deferred = deferred
        if prepare then
            prepare(fake)
        end
        local done, problem
        coroutine.resume(coroutine.create(function()
            done, problem = xpcall(function()
                body(fake, load(fake))
            end, function(message)
                return tostring(message) .. "\n" .. debug.traceback()
            end)
        end))
        check(done, "crashed: " .. tostring(problem))
        for _, text in fake.Errors do
            check(false, "thread error: " .. text)
        end
    end
end

local function simple(Emberpine, options)
    local hub = Emberpine.new(options or "Alive")
    return hub, hub:Tab("Main"):Section("Box")
end

local function count(fake, class)
    local total = 0
    for _, object in fake.Holder:GetDescendants() do
        if object:IsA(class) then
            total += 1
        end
    end
    return total
end

own("a lowered script can still build and change the menu", function(fake, Emberpine)
    local env = fake.Env
    env.setthreadidentity(2)
    local seen = {}
    local hub, box = simple(Emberpine)
    check(env.getthreadidentity() == 2, "new put the level back")
    local toggle = box:Toggle("Farm", function()
        table.insert(seen, env.getthreadidentity())
    end)
    box:Button("Press", function()
        table.insert(seen, env.getthreadidentity())
    end)
    hub:Ready()
    toggle:Set(true)
    hub:Say("Hi")
    fake.Step(1)
    check(env.getthreadidentity() == 2, "the calls put the level back")
    env.setthreadidentity(8)
    fake.Click(rowOf(fake, "Press", "TextButton"))
    fake.Click(rowOf(fake, "Farm").Parent)
    fake.Step(1)
    check(table.concat(seen, ",") == "2,2,2", "callbacks run at the script's level, got " .. table.concat(seen, ","))
    env.setthreadidentity(2)
    hub:Unload()
    fake.Step(5)
    check(env.getthreadidentity() == 2, "Unload too")
end, function(fake)
    fake.Identity()
end)

own("a callback may lower itself", function(fake, Emberpine)
    local env = fake.Env
    local hub, box = simple(Emberpine)
    local after = {}
    local label = box:Label("Status")
    box:Toggle("Farm", {
        Default = true,
        Run = function(job)
            env.setthreadidentity(2)
            job:Working("One")
            table.insert(after, env.getthreadidentity())
            job:Wait(1)
            table.insert(after, env.getthreadidentity())
            label:Set("Two")
            table.insert(after, env.getthreadidentity())
            job:Connect(fake.Services.RunService.Heartbeat, function()
                table.insert(after, env.getthreadidentity())
                label:Set("Three")
            end)
            job:Wait(2)
            error("oh no")
        end,
    })
    box:Slider("Speed", {
        Format = function(value)
            env.setthreadidentity(2)
            return value .. "!"
        end,
    })
    hub:Ready()
    fake.Step(1.5)
    fake.Services.RunService.Heartbeat:Fire(0.1)
    fake.Step(0.1)
    check(table.concat(after, ",") == "2,2,2,2", "it stays at its own level, got " .. table.concat(after, ","))
    check(rowOf(fake, "Three") ~= nil, "the label changed")
    fake.Step(3)
    check(#hub.Logs > 0 and hub.Logs[1]:find("oh no", 1, true) ~= nil, "the error is logged")
    check(#hub.Logs == 1, "and nothing else: " .. tostring(hub.Logs[2]))
    hub:Unload()
    fake.Step(5)
end, function(fake)
    fake.Identity()
end)

own("the level comes back after an error", function(fake, Emberpine)
    local env = fake.Env
    local hub, box = simple(Emberpine)
    hub:Ready()
    env.setthreadidentity(3)
    env.setthreadidentity(2)
    throws(function()
        hub:Theme("Nope")
    end, "there is no theme")
    check(env.getthreadidentity() == 2, "still 2")
    throws(function()
        box:Slider("Bad", { Min = 5, Max = 1 })
    end, "Min smaller than Max")
    check(env.getthreadidentity() == 2, "still 2 again")
    local answer, level
    env.task.spawn(function()
        env.setthreadidentity(2)
        answer = hub:Ask("Sure?")
        level = env.getthreadidentity()
    end)
    fake.Step(1)
    env.setthreadidentity(8)
    fake.Click(rowOf(fake, "Yes", "TextButton"))
    fake.Step(1)
    check(answer == "Yes" and level == 2, "a call that waits puts it back too, " .. tostring(level))
    hub:Unload()
end, function(fake)
    fake.Identity()
end)

own("a level that drops later does not hurt the menu's own events", function(fake, Emberpine)
    local env = fake.Env
    local hub, box = simple(Emberpine)
    local toggle = box:Toggle("Farm")
    hub:Ready()
    fake.Step(1)
    env.setthreadidentity(2)
    fake.Input.InputBegan:Fire(
        { UserInputType = env.Enum.UserInputType.Keyboard, KeyCode = env.Enum.KeyCode.RightControl, Position = env.Vector3.new() },
        false
    )
    fake.Step(1)
    check(hub.Open == false, "the open key works")
    toggle:Set(true)
    fake.Step(1)
    hub:Unload()
    fake.Step(1)
end, function(fake)
    fake.Identity()
end)

own("the old library style works at a low level", function(fake, Emberpine)
    local env = fake.Env
    env.setthreadidentity(2)
    local Library = Emberpine.Obsidian()
    local window = Library:CreateWindow({ Title = "Old", AutoShow = true })
    local box = window:AddTab("Main"):AddLeftGroupbox("Box")
    local seen = {}
    local toggle = box:AddToggle("Farm", {
        Text = "Farm",
        Callback = function()
            table.insert(seen, env.getthreadidentity())
        end,
    })
    fake.Step(2)
    table.clear(seen)
    toggle:SetValue(true)
    Library:Notify("Hello")
    fake.Step(1)
    check(env.getthreadidentity() == 2, "put back")
    check(seen[1] == 2, "callback level " .. tostring(seen[1]))
    Library:Unload()
    fake.Step(3)
end, function(fake)
    fake.Identity()
end)

for _, broken in { "get", "set", "number" } do
    own("broken permission functions (" .. broken .. ")", function(fake, Emberpine)
        local hub, box = simple(Emberpine)
        local toggle = box:Toggle("Farm")
        hub:Ready()
        toggle:Set(true)
        fake.Step(1)
        check(toggle.Value and rowOf(fake, "Farm") ~= nil, "works")
        hub:Unload()
    end, function(fake)
        fake.Env.getthreadidentity = broken == "get" and function()
            error("no")
        end or function()
            return broken == "number" and "8" or 8
        end
        fake.Env.setthreadidentity = function()
            error("no")
        end
    end)
end

own("a property that went away costs only itself", function(fake, Emberpine)
    local hub, box = simple(Emberpine)
    box:Toggle("One")
    box:Toggle("Two")
    hub:Ready()
    fake.Step(1)
    local corner = fake.Find(function(object)
        return object:IsA("Frame") and fake.State[object].Props.BackgroundColor3 ~= nil
    end)
    check(corner ~= nil, "the other properties are set")
    local lines = 0
    for _, line in hub.Logs do
        lines += line:find("TextLabel.TextWrapped", 1, true) and 1 or 0
    end
    check(lines == 1, "logged once, got " .. lines)
    hub:Unload()
    hub = simple(Emberpine, "Second")
    check(table.concat(hub.Logs, "\n"):find("TextLabel.TextWrapped", 1, true) ~= nil, "a second menu knows it too")
    hub:Unload()
    fake.Step(5)
    check(fake.Live == fake.Start, "nothing left behind, " .. fake.Live - fake.Start)
end, function(fake)
    fake.Gone.TextWrapped = true
    fake.Start = fake.Live
end)

own("a decoration that went away has a stand-in", function(fake, Emberpine)
    local hub, _, tab = everything(Emberpine)
    hub:Ready()
    fake.Step(1)
    check(count(fake, "UIStroke") == 0 and count(fake, "UICorner") == 0, "none are made")
    check(count(fake, "TextLabel") > 10, "the menu is there")
    tab:Section("More"):Color("Extra")
    hub:Theme("Clay")
    hub:Say("Hi", "there")
    fake.Step(8)
    hub:Unload()
    fake.Step(5)
    check(#fake.Warnings == 0, "no warnings: " .. tostring(fake.Warnings[1]))
    check(fake.Live == fake.Start, "nothing left behind, " .. fake.Live - fake.Start)
end, function(fake)
    for _, name in { "UICorner", "UIStroke", "UIGradient", "UIPadding", "UISizeConstraint", "UIScale", "UIListLayout" } do
        fake.Gone[name] = true
    end
    fake.Start = fake.Live
end)

own("our own typos still fail", function(fake, Emberpine)
    Emberpine.Test("safe").Put(fake.Env.Instance.new("Frame"), "Colour", 1)
    Emberpine.Test("scope").new():Make("Frame", { BackgroundTransparency = "half" })
    check(#fake.Errors >= 2, "the fake engine reports them, " .. #fake.Errors)
    table.clear(fake.Errors)
end)

own("a tween that cannot run jumps to the end", function(fake, Emberpine)
    local hub, box = simple(Emberpine)
    box:Toggle("Farm")
    local bar = box:Progress("Load", { Max = 10 })
    hub:Ready()
    bar:Set(5)
    fake.Step(1)
    local half = fake.Find(function(object)
        return object:IsA("Frame") and object.Size and object.Size.X.Scale == 0.5
    end)
    check(half ~= nil, "the bar moved")
    hub:Unload()
end, function(fake)
    fake.Services.TweenService.Create = function()
        error("no tweens today")
    end
end)

own("services are taken when they are needed", function(fake, Emberpine)
    check(fake.Asked.TeleportService == nil and fake.Asked.RunService == nil, "not at load")
    local hub = simple(Emberpine)
    hub:Ready()
    fake.Step(1)
    check(fake.Asked.TeleportService == 1, "once, when Settings is built")
    check(fake.Asked.RunService == nil, "never without a turning model")
    hub:Unload()
end)

own("the folder check may be broken and saving still works", function(fake, Emberpine)
    for round = 1, 2 do
        local hub, box = simple(Emberpine)
        local speed = box:Slider("Speed")
        hub:Ready()
        check(speed.Value == (round == 1 and 0 or 42), "round " .. round .. " has " .. speed.Value)
        speed:Set(42)
        fake.Step(3)
        hub:Unload()
    end
end, function(fake)
    fake.Env.isfolder = nil
    local make = fake.Env.makefolder
    fake.Env.makefolder = function(path)
        assert(not fake.Folders[path], "it is there already")
        make(path)
    end
end)

local function copied(fake, hub)
    hub:Select("Settings")
    fake.Step(1)
    fake.Click(rowOf(fake, "Copy Log", "TextButton"))
    fake.Step(1)
    return fake.Clipboard or ""
end

own("Copy Log says what it runs on", function(fake, Emberpine)
    local hub = simple(Emberpine, { Title = "My Script" })
    hub:Ready()
    fake.Step(1)
    local text = copied(fake, hub)
    local lines = text:split("\n")
    check(lines[1] == "Emberpine " .. Emberpine.Version, lines[1])
    check(lines[2] == "Script: My Script", lines[2])
    check(lines[3] == "Executor: Pine 2.1", lines[3])
    check(lines[4] == "Roblox: 0.700.0.1", lines[4])
    check(lines[5] == "Device: PC", lines[5])
    check(lines[6]:find("queue_on_teleport", 1, true) ~= nil and not lines[6]:find("writefile", 1, true), lines[6])
    check(lines[7] == "Skipped: nothing", lines[7])
    check(text:find("The log is empty", 1, true) ~= nil, "works with an empty log")
    check(rowOf(fake, "Copied") ~= nil, "says so")
    hub:Log("C:\\Users\\Sam Smith\\AppData\\Local\\game.lua:12: me broke server-1 near bob, some time later, id 1")
    hub:Log("/Users/sam/scripts/x.lua:3: https://example.com/a")
    fake.Clipboard = nil
    text = copied(fake, hub)
    check(text:find("game.lua:12: player broke server near someone, some time later", 1, true) ~= nil, text)
    check(text:find("https://example.com/a", 1, true) ~= nil, "links stay")
    for _, word in { "Smith", "sam", "AppData", "server-1", "bob" } do
        check(text:find(word, 1, true) == nil, "still has " .. word)
    end
    hub:Unload()
end, function(fake)
    fake.Env.identifyexecutor = function()
        return "Pine", "2.1"
    end
    fake.Env.version = function()
        return "0.700.0.1"
    end
end)

own("Copy Log on a bare phone", function(fake, Emberpine)
    local hub = simple(Emberpine)
    hub:Ready()
    fake.Step(1)
    local text = copied(fake, hub)
    check(text:find("Executor: unknown\nRoblox: unknown\nDevice: phone", 1, true) ~= nil, text)
    check(text:find("Missing: .*Font.*gethui.*writefile") ~= nil, text)
    check(text:find("Skipped: [^\n]*TextLabel.TextWrapped") ~= nil, text)
    hub:Unload()
end, function(fake)
    fake.Input.TouchEnabled, fake.Input.MouseEnabled = true, false
    fake.Env.identifyexecutor = function()
        error("no")
    end
    fake.Env.gethui, fake.Env.writefile, fake.Env.Font = nil, nil, false
    fake.Gone.TextWrapped = true
end)

own("less motion in Roblox means less motion here", function(fake, Emberpine)
    local Theme = Emberpine.Test("theme")
    local hub = simple(Emberpine)
    hub:Ready()
    fake.Step(1)
    check(hub.Look.Motion == false and Theme.Motion == false, "animations start off")
    check(hub:Get("Emberpine.Motion") == false, "the switch agrees")
    check(hub.Picked.Motion == nil, "that is not the player's own choice")
    hub:Set("Emberpine.Motion", true)
    fake.Step(2)
    hub:Unload()
    hub = simple(Emberpine)
    hub:Ready()
    check(hub.Look.Motion == true, "their own choice wins the next time")
    hub:Unload()
end, function(fake)
    fake.Services.GuiService.ReducedMotionEnabled = true
end)

local function capOf(object)
    for _, child in object:GetChildren() do
        if child:IsA("UITextSizeConstraint") then
            return child.MaxTextSize
        end
    end
    return nil
end

own("bigger Roblox text never gets cut", function(fake, Emberpine)
    local hub, _, tab = everything(Emberpine, { Title = "Alive" })
    tab:Section("Box"):Paragraph("Title", "Long text that may grow")
    hub:Ready()
    fake.Step(1)
    check(count(fake, "UITextSizeConstraint") == 0, "nothing extra by default")
    fake.Prefer("PreferredTextSize", fake.Env.Enum.PreferredTextSize.Largest)
    fake.Step(1)
    check(
        capOf(rowOf(fake, "Main")) == rowOf(fake, "Main").TextSize,
        "a fixed row keeps its size, " .. tostring(capOf(rowOf(fake, "Main")))
    )
    for _, object in fake.Holder:GetDescendants() do
        if object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
            local way = object.Parent.AutomaticSize
            check(capOf(object) ~= nil or way ~= nil and way.Name == "Y", (object.Text or "") .. " grows inside a row that does not")
        end
    end
    check(capOf(rowOf(fake, "Long text")) == nil, "text that can grow is left alone")
    hub:Tab("Later")
    fake.Step(1)
    check(capOf(rowOf(fake, "Later")) ~= nil, "new rows too")
    hub:Set("Emberpine.Size", "L")
    fake.Step(1)
    check(capOf(rowOf(fake, "Main")) == math.round(rowOf(fake, "Main").TextSize * 1.15), "size L, " .. tostring(capOf(rowOf(fake, "Main"))))
    fake.Prefer("PreferredTextSize", fake.Env.Enum.PreferredTextSize.Medium)
    fake.Step(1)
    check(count(fake, "UITextSizeConstraint") == 0, "all gone again")
    hub:Unload()
    fake.Step(5)
    fake.Prefer("PreferredTextSize", fake.Env.Enum.PreferredTextSize.Large)
    fake.Step(1)
    check(fake.Live == fake.Start, "nothing left behind, " .. fake.Live - fake.Start)
end, function(fake)
    fake.Start = fake.Live
end)

own("unload while text is being fitted, then run again", function(fake, Emberpine)
    for _ = 1, 3 do
        local hub, box = simple(Emberpine)
        box:Button("Press")
        hub:Ready()
        fake.Step(1)
        box:Button("Later")
        fake.Services.GuiService.PreferredTextSize = fake.Env.Enum.PreferredTextSize.Larger
        Emberpine.Test("fit").All()
        hub:Unload()
        fake.Step(1)
    end
    check(fake.Live == fake.Start, "nothing left behind, " .. fake.Live - fake.Start)
end, function(fake)
    fake.Start = fake.Live
    fake.Services.GuiService.PreferredTextSize = fake.Env.Enum.PreferredTextSize.Large
end)

own("the control a callback gets is safe to use at any level", function(fake, Emberpine)
    local env = fake.Env
    local hub, box = simple(Emberpine)
    local seen
    local toggle = box:Toggle("Farm", function(_, item)
        env.setthreadidentity(2)
        item:SetText("Farming")
        seen = item
    end)
    box:Button("Press", function(item)
        env.setthreadidentity(2)
        item:SetText("Pressed")
    end)
    hub:Ready()
    fake.Step(1)
    toggle:Set(true)
    fake.Click(rowOf(fake, "Press", "TextButton"))
    fake.Step(1)
    check(seen == toggle, "it is the same control")
    check(rowOf(fake, "Farming") ~= nil and rowOf(fake, "Pressed", "TextButton") ~= nil, "both changed")
    local again = Emberpine.new("Alive")
    env.setthreadidentity(2)
    env.getgenv().EmberpineHubs.Alive()
    fake.Step(1)
    check(env.getthreadidentity() == 2 and again.Closed, "another copy can close it from a low level")
end, function(fake)
    fake.Identity()
end)

test("the fixed version loader keeps a good copy only", function(fake, Emberpine)
    local source
    for _, text in guide do
        source = source or text:find("Emberpine-", 1, true) and text
    end
    source = source:gsub("game:HttpGet%(link%)", "Download()")
    local good, downloads = 'local use = function() return GuideEmberpine end\nreturn use("main")\n', 0
    local answer = "429: Too Many Requests"
    fake.Env.GuideEmberpine = Emberpine
    fake.Env.Download = function()
        downloads += 1
        return answer
    end
    fake.Env.loadstring = function(code)
        return setfenv(assert(loadstring(code)), fake.Env)
    end
    local function start()
        return pcall(setfenv(assert(loadstring(source, "loader")), fake.Env))
    end
    local ok, problem = start()
    check(not ok and tostring(problem):find("did not download", 1, true), "a bad answer says so")
    answer = good:sub(1, 30)
    check(not start(), "a cut off file is refused")
    answer = good
    check(start(), "a good one runs")
    check(downloads == 3, "three downloads")
    answer = "offline"
    local fine, why = start()
    check(fine and downloads == 3, "the saved copy runs without a download, " .. downloads .. " " .. tostring(why):sub(1, 200))
end)

for _, lowered in { false, true } do
    own("an old library error points at the script " .. (lowered and "when lowered" or "at the normal level"), function(fake, Emberpine)
        if lowered then
            fake.Env.setthreadidentity(2)
        end
        local Library, Save = Emberpine.Obsidian()
        local window = Library:CreateWindow({ Title = "Old" })
        local box = window:AddTab("Main"):AddLeftGroupbox("Box")
        local farm = box:AddToggle("Farm", { Text = "Farm" })
        local key = window:AddKeyTab("Key")
        local depend = box:AddDependencyBox()
        for name, run in
            {
                AddKeyBox = function()
                    key:AddKeyBox("not a function")
                end,
                SetupDependencies = function()
                    depend:SetupDependencies({ farm })
                end,
                BuildConfigSection = function()
                    Save:BuildConfigSection(window:AddTab("S"))
                end,
            }
        do
            local ok, text = pcall(run)
            check(not ok and tostring(text):find('[string "spec"]', 1, true) == 1, name .. ": " .. tostring(text))
        end
        Library:Unload()
        fake.Step(3)
    end, function(fake)
        if lowered then
            fake.Identity()
        end
    end)
end

test("old drawing helpers work for a script with a lowered level", function(fake)
    fake.Identity()
    local Emberpine = load(fake)
    local library = Emberpine.Obsidian()
    library:CreateWindow({ Title = "Old" }):AddTab("Main")
    fake.Step(1)
    local env, seen = fake.Env, nil
    local frame = fake.Find(function(object)
        return object.Name == "Window"
    end)
    env.setthreadidentity(2)
    local ok, cover = pcall(library.MakeCover, library, library.ScreenGui)
    check(ok, "MakeCover: " .. tostring(cover))
    check(pcall(library.IsInsideFrame, library, frame, cover), "reading sizes")
    library:AddToRegistry(cover, {
        BackgroundColor3 = function()
            seen = env.getthreadidentity()
            return Color3.new()
        end,
    })
    check(seen == 2, "the script's own function keeps its level, " .. tostring(seen))
    check(env.getthreadidentity() == 2, "and so does the script")
end)
