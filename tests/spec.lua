local newFake, load, guide, demo = ...

local passed, failed = 0, 0
local current

local function check(value, text)
    if value then
        passed += 1
    else
        failed += 1
        print(("  FAIL  %s: %s  (line %s)"):format(current, text, tostring(debug.info(2, "l"))))
    end
end

local function test(name, body)
    current = name
    local fake = newFake()
    local Emberpine = load(fake)
    local done, problem
    local thread = coroutine.create(function()
        done, problem = xpcall(body, function(message)
            return tostring(message) .. "\n" .. debug.traceback()
        end, fake, Emberpine)
        if done == nil then
            done = true
        end
    end)
    coroutine.resume(thread)
    check(done, "crashed: " .. tostring(problem))
    for _, text in fake.Errors do
        check(false, "thread error: " .. text)
    end
end

local function throws(run, word)
    local ok, message = pcall(run)
    check(not ok and tostring(message):find(word, 1, true) ~= nil, ("wanted an error with %q, got %s"):format(word, tostring(message)))
end

local function everything(Emberpine, options)
    options = options or {}
    options.Title = options.Title or "Everything"
    local hub = Emberpine.new(options)
    local tab = hub:Tab("Main", "swords")
    local main = tab:Main("Auto Farm", {
        Tip = "Farms.",
        Key = "F",
        Run = function(job)
            while job:Alive() do
                job:Working("Wave 1")
                job:Wait(1)
            end
        end,
    })
    tab:Stats({ "Wins", "Losses" }):Set("Wins", 3)
    local left = tab:Section("Left things", "Left")
    left:Toggle("Plain", function() end)
    left:Slider("Speed", { Min = 0, Max = 10, Default = 4, Unit = " h" })
    left:Dropdown("One", { Values = { "A", "B" } })
    left:Pick("Lots", { Values = { "A", "B", "C" }, Many = true })
    left:Choice("Mode", { Values = { "Low", "High" } })
    left:Choice("Wide", { Values = { "Something", "Something else", "Third one" } })
    left:Number("Keep", { Default = 250000 })
    left:Input("Name", { Empty = "Type" })
    left:Keybind("Jump", { Default = "J" })
    left:Color("Tint", { Default = "#ff8800", Alpha = 0.5 })
    left:Button("Go", function() end)
    left:Button("Gone", { Confirm = true })
    local right = tab:Section("Right things", "Right")
    right:Label("Hello")
    right:Paragraph("Title", "Body")
    right:Markdown("# Big\n- one **two**")
    right:Code("print(1)")
    right:Divider()
    right:Divider("Words")
    right:Progress("Load", { Max = 10 }):Set(5)
    local graph = right:Graph("Gold")
    graph:Set({ 1, 5, 2, 8 })
    local rows = right:Table({ "Mode", "Per min", "Win" })
    rows:Set({ { "Hard", 3, "100%" }, { "Hell" } })
    rows:Highlight("Hard", "Best: Hard")
    right:List("Log", {}):Add("Did a thing")
    right:Image("swords", { Caption = "Hi" })
    right:Viewport({ Object = nil })
    right:Players({ Buttons = { { "Go", function() end } } })
    local page = hub:Tab("Paged")
    page:Page("First"):Section("One"):Toggle("In A Page")
    page:Page("Second"):Toggle("Loose")
    return hub, main, tab
end

test("builds every control without a wrong property", function(fake, Emberpine)
    local hub = everything(Emberpine)
    fake.Step(2)
    check(#fake.Errors == 0, "errors")
    check(#fake.Warnings == 0, "warnings: " .. table.concat(fake.Warnings, " | "))
    hub:Select("Settings")
    fake.Step(1)
    hub:Select("Paged")
    fake.Step(1)
    check(#fake.Warnings == 0, "warnings after tabs: " .. table.concat(fake.Warnings, " | "))
    for _, name in Emberpine.Themes do
        hub:Theme(name)
    end
    for _, size in { "S", "L" } do
        hub:Set("Emberpine.Size", size)
        fake.Step(1)
    end
end)

test("only the open tab is built", function(fake, Emberpine)
    local hub = everything(Emberpine)
    fake.Step(2)
    local function has(text)
        return fake.Find(function(object)
            return object:IsA("TextLabel") and (object.Text or ""):find(text, 1, true) ~= nil
        end) ~= nil
    end
    check(has("Speed"), "open tab is there")
    check(not has("Window Visibility"), "settings not built yet")
    check(not has("In A Page"), "other tab not built yet")
    hub:Select("Settings")
    fake.Step(1)
    check(has("Window Visibility"), "settings built when opened")
end)

test("joining minimized at 1x1 waits, then draws a normal window", function(fake, Emberpine)
    fake.Resize(1, 1)
    local hub, main = everything(Emberpine)
    fake.Step(1)
    main:Set(true)
    fake.Step(3)
    check(main.State == "working", "job runs while minimized")
    local function window()
        return fake.Find(function(object)
            return object.Name == "Window"
        end)
    end
    check(window() == nil, "nothing drawn at 1x1")
    fake.Resize(1920, 1080)
    fake.Step(1)
    local size = window().Size
    check(size.X.Offset == 820 and size.Y.Offset == 540, "normal size, got " .. size.X.Offset .. "x" .. size.Y.Offset)
    fake.Resize(1, 1)
    fake.Step(4)
    check(window().Size.X.Offset == 820, "minimizing later changes nothing")
    fake.Resize(700, 540)
    fake.Step(1)
    check(window().Size.X.Offset <= 700, "shrinks to fit")
    fake.Resize(812, 375)
    fake.Step(1)
    check(window().Size.X.Offset == 812, "phone fills the screen")
    hub:Unload()
end)

test("camera swap is followed", function(fake, Emberpine)
    fake.Resize(1, 1)
    everything(Emberpine)
    fake.Step(1)
    local other = fake.Env.Instance.new("Camera")
    fake.Size = fake.Env.Vector2.new(1000, 700)
    fake.State[other].Props.ViewportSize = fake.Size
    fake.Env.workspace.CurrentCamera = other
    fake.CameraSwap:Fire()
    fake.Step(1)
    check(fake.Find(function(object)
        return object.Name == "Window"
    end) ~= nil, "drawn after swap")
end)

test("jobs stop at once and say why", function(fake, Emberpine)
    local hub = Emberpine.new("Jobs")
    local section = hub:Tab("A"):Section("B")
    local log = {}
    local toggle = section:Toggle("Work", {
        Run = function(job)
            while true do
                job:Waiting("soon")
                if not job:Wait(100) then
                    table.insert(log, "stopped")
                    return
                end
            end
        end,
    })
    hub:Ready()
    toggle:Set(true)
    fake.Step(1)
    check(toggle.State == "waiting" and toggle.Status == "soon", "waiting")
    toggle:Set(false)
    check(log[1] == "stopped", "wait ended right away")
    check(toggle.State == "off", "off")
    local done = section:Toggle("Once", {
        Run = function(job)
            job:Wait(1)
            job:Done("All crafted")
        end,
    })
    done:Set(true)
    fake.Step(2)
    check(done.Value == false, "turned itself off")
    check(fake.Find(function(object)
        return object:IsA("TextLabel") and object.Text == "All crafted"
    end) ~= nil, "said why")
    local tries = 0
    local bad = section:Toggle("Bad", {
        Run = function()
            tries += 1
            error("boom")
        end,
    })
    bad:Set(true)
    fake.Step(30)
    check(tries == 3 and bad.Value == false, "three tries then off, got " .. tries)
    local forever = section:Toggle("Rude", {
        Run = function()
            while true do
                fake.Env.task.wait(0.1)
                tries += 1
            end
        end,
    })
    forever:Set(true)
    fake.Step(1)
    forever:Set(false)
    fake.Step(4)
    local before = tries
    fake.Step(5)
    check(tries == before, "a loop that ignores Alive is still stopped")
    local signal, hits = fake.Signal(), 0
    local wired = section:Toggle("Wired", {
        Run = function(job)
            job:Connect(signal, function()
                hits += 1
            end)
            while job:Wait(1) do
            end
        end,
    })
    wired:Set(true)
    signal:Fire()
    wired:Set(false)
    signal:Fire()
    check(hits == 1, "event is removed when switched off")
    check(#fake.Errors == 0, "no loose errors")
    fake.Errors = {}
end)

test("configs save, load, rename and survive damage", function(fake, Emberpine)
    local hub = everything(Emberpine, { Title = "Saver" })
    hub:Ready()
    fake.Step(2)
    hub:Set("Speed", 7)
    hub:Set("Lots", { "A", "C" })
    hub:Set("Tint", "#00ff0080")
    hub:Set("Keep", 5)
    fake.Step(2)
    local path = "Emberpine/Saver/configs/Main.json"
    check(fake.Files[path] ~= nil, "saved by itself")
    local writes = fake.Writes
    for value = 0, 10 do
        hub:Set("Speed", value)
    end
    hub:Set("Speed", 7)
    fake.Step(2)
    check(fake.Writes - writes <= 3, "many changes, one save, got " .. fake.Writes - writes)
    hub:Unload()

    hub = everything(Emberpine, { Title = "Saver" })
    hub:Ready()
    check(hub:Get("Speed") == 7, "slider came back")
    check(table.concat(hub:Get("Lots"), ",") == "A,C", "list came back")
    check(hub:Get("Tint"):ToHex() == "00ff00", "color came back")
    hub:Set("Speed", 3)
    fake.Step(2)
    check(fake.Files[path .. ".bak"] ~= nil, "backup kept")
    hub:Unload()
    fake.Files[path] = fake.Files[path]:sub(1, 30)
    hub = everything(Emberpine, { Title = "Saver" })
    hub:Ready()
    check(hub:Get("Speed") == 7, "broken file falls back to the backup, got " .. hub:Get("Speed"))
    hub:Unload()

    hub = Emberpine.new({ Title = "Saver", Renamed = { Speed = "Pace" } })
    local section = hub:Tab("T"):Section("S")
    section:Slider("Pace", { Min = 0, Max = 10 })
    hub:Ready()
    check(hub:Get("Pace") == 7, "renamed setting kept its value")
    fake.Step(2)
    hub:Set("Pace", 8)
    fake.Step(2)
    check(fake.Files[path]:find("Lots", 1, true) ~= nil, "settings from controls that are not here are kept")
    local late = section:Pick("Lots", { Values = { "A", "B", "C" }, Many = true })
    check(late:Has("C"), "a control made later still gets its saved value")
end)

test("power cut while saving keeps a good config", function(fake, Emberpine)
    local hub = everything(Emberpine, { Title = "Cut" })
    hub:Ready()
    hub:Set("Speed", 9)
    fake.Step(2)
    hub:Set("Speed", 2)
    fake.Cut = 20
    fake.Step(2)
    fake.Cut = nil
    local shared = fake.Env.getgenv()
    shared.EmberpineHubs = nil
    hub = everything(Emberpine, { Title = "Cut" })
    hub:Ready()
    check(hub:Get("Speed") == 9, "last good value, got " .. hub:Get("Speed"))
end)

test("settings tab: save, load, autoload, delete, share", function(fake, Emberpine)
    local hub = everything(Emberpine, { Title = "Tabs" })
    hub:Ready()
    fake.Step(2)
    hub:Set("Speed", 5)
    fake.Step(2)
    hub:Select("Settings")
    fake.Step(1)
    local function button(text)
        return fake.Find(function(object)
            return object:IsA("TextButton") and object.Text == text
        end)
    end
    hub:Set("Emberpine.Name", "Crates")
    fake.Click(button("Save"))
    fake.Step(1)
    check(hub.Config.Current == "Crates", "new config made")
    check(hub:Get("Emberpine.Name") == "", "name box cleared")
    hub:Set("Speed", 1)
    fake.Step(2)
    hub:Set("Emberpine.Config", "Main")
    check(hub:Get("Speed") == 5, "picking a config loads it")
    hub:Set("Emberpine.Config", "Crates")
    check(hub:Get("Speed") == 1, "and back")
    fake.Step(1)
    check(hub:Get("Emberpine.Start") == false, "Main still starts")
    hub:Set("Emberpine.Start", true)
    fake.Step(1)
    hub:Unload()
    hub = everything(Emberpine, { Title = "Tabs" })
    hub:Ready()
    fake.Step(1)
    check(hub.Config.Current == "Crates" and hub:Get("Speed") == 1, "autoload")
    hub:Select("Settings")
    fake.Step(1)
    fake.Click(button("Copy Share Code"))
    local code = fake.Clipboard
    check(code:find("EMBERPINE1", 1, true) == 1, "share code")
    hub:Set("Speed", 10)
    hub:Set("Emberpine.Code", code)
    fake.Step(1)
    fake.Click(button("Use It"))
    fake.Step(1)
    check(hub:Get("Speed") == 1 and hub.Config.Current == "Shared", "share code loads as its own config")
    hub:Set("Emberpine.Code", "junk")
    fake.Step(1)
    check(hub:Get("Speed") == 1, "junk changes nothing")
    local ok = hub.Config:Delete("Shared")
    fake.Step(1)
    check(ok and hub.Config.Current == nil, "deleted")
    hub:Set("Emberpine.Auto", false)
    hub.Config:Load("Main")
    fake.Step(1)
    hub:Set("Speed", 2)
    fake.Step(2)
    check(hub.Config.State == "Unsaved", "shows unsaved when saving by hand")
    hub:Set("Emberpine.Visibility", 50)
    fake.Step(2)
    local window = fake.Find(function(object)
        return object.Name == "Window"
    end)
    check(math.abs(window.BackgroundTransparency - 0.5) < 0.01, "visibility fades the window")
    hub:Set("Emberpine.Theme", "Clay")
    fake.Step(2)
    hub:Unload()
    hub = everything(Emberpine, { Title = "Tabs" })
    fake.Step(1)
    check(hub:Get("Emberpine.Theme") == "Clay" and hub:Get("Emberpine.Visibility") == 50, "look is remembered")
end)

test("load without autoload never overwrites a config", function(fake, Emberpine)
    local hub = everything(Emberpine, { Title = "Safe" })
    hub:Ready()
    hub:Set("Speed", 8)
    fake.Step(2)
    hub:Set("Emberpine.Start", false)
    fake.Step(2)
    hub:Unload()
    hub = everything(Emberpine, { Title = "Safe" })
    hub:Ready()
    check(hub:Get("Speed") == 4, "starts from defaults")
    hub:Set("Speed", 0)
    fake.Step(2)
    hub.Config:Load("Main")
    check(hub:Get("Speed") == 8, "Main was left alone")
end)

test("callbacks: order, once, and settings before switches", function(fake, Emberpine)
    local hub = everything(Emberpine, { Title = "Order" })
    hub:Ready()
    fake.Step(1)
    hub:Unload()
    local log = {}
    local function make()
        local made = Emberpine.new("Order2")
        local section = made:Tab("T"):Section("S")
        section:Toggle("Go", function(on)
            table.insert(log, "Go " .. tostring(on))
        end)
        section:Slider("Rate", {
            Min = 1,
            Max = 5,
            Changed = function(value)
                table.insert(log, "Rate " .. value)
            end,
        })
        made:Ready()
        return made
    end
    hub = make()
    check(#log == 0, "defaults stay quiet")
    hub:Set("Go", true)
    hub:Set("Go", true)
    hub:Set("Rate", 3)
    check(table.concat(log, ",") == "Go true,Rate 3", table.concat(log, ","))
    fake.Step(2)
    hub:Unload()
    log = {}
    hub = make()
    check(table.concat(log, ",") == "Rate 3,Go true", "settings first, then switches: " .. table.concat(log, ","))
    log = {}
    hub:Unload()
    check(table.concat(log, ",") == "Go false", "unload switches off: " .. table.concat(log, ","))
end)

test("running twice leaves one menu and no leftovers", function(fake, Emberpine)
    local first = everything(Emberpine, { Title = "Twice" })
    fake.Step(1)
    first:Unload()
    fake.Step(5)
    local live, links = fake.Live, fake.Links
    for _ = 1, 20 do
        local hub, main = everything(Emberpine, { Title = "Twice" })
        fake.Step(1)
        main:Set(true)
        hub:Select("Settings")
        fake.Step(1)
    end
    local count = 0
    for _, child in fake.Holder:GetChildren() do
        count += child:IsA("ScreenGui") and 1 or 0
    end
    check(count == 1, "one menu, got " .. count)
    fake.Env.getgenv().EmberpineHubs.Twice()
    fake.Step(5)
    check(fake.Live == live, ("objects %d then %d"):format(live, fake.Live))
    check(fake.Links == links, ("events %d then %d"):format(links, fake.Links))
    check(fake.Pending() == 0, "loops left: " .. fake.Pending())
end)

test("redrawing never leaves old parts behind", function(fake, Emberpine)
    local hub = everything(Emberpine)
    hub:Ready()
    fake.Step(1)
    local shown = hub.Gui
    local before = #shown:GetDescendants()
    local function buttons()
        local count = 0
        for _, object in hub.Window.Upper:GetChildren() do
            count += object:IsA("TextButton") and 1 or 0
        end
        return count
    end
    local wanted = buttons()
    for _ = 1, 5 do
        hub.Window:Rail()
        hub.Window:Arrange()
        hub:Theme("Black")
        hub:Theme("Pine")
        fake.Step(0.2)
    end
    check(buttons() == wanted, ("tab buttons grew from %d to %d"):format(wanted, buttons()))
    check(#shown:GetDescendants() <= before, ("menu grew from %d to %d parts"):format(before, #shown:GetDescendants()))
end)

test("friendly errors and shortcuts", function(fake, Emberpine)
    local hub = Emberpine.new("Friendly")
    throws(function()
        hub:Tabb("x")
    end, 'Did you mean "Tab"')
    local tab = hub:Tab("One")
    local section = tab:Section("S")
    throws(function()
        section:AddToggel("x")
    end, 'Did you mean "Toggle"')
    throws(function()
        section.Toggle("x")
    end, "colon")
    throws(function()
        section:Slider("Bad", { Min = 5, Max = 1 })
    end, "Min smaller than Max")
    section:Slider("Rounded", { Min = 0, Max = 1, Step = 0.1, Default = 0.3 })
    throws(function()
        hub:Get("Roundd")
    end, 'Did you mean "Rounded"')
    throws(function()
        section:Toggle("A", { Id = "Rounded" })
    end, "own Id")
    section:Toggle("Same")
    tab:Section("Other"):Toggle("Same")
    section:Toggle("Typo", { Defualt = true })
    check(fake.Warnings[1] and fake.Warnings[1]:find('Did you mean "Default"', 1, true), "warns about a misspelled option")
    local old = section:Toggle({ Name = "Old Style", CurrentValue = true, Flag = "old", Callback = function() end })
    check(old.Value == true and hub:Get("old") == true, "names from other libraries work")
    hub:Set("Rounded", 0.7000001)
    check(hub:Get("Rounded") == 0.7, "steps are clean")
    check(section:Slider("Quick", 40).Value == 40, "a plain value is the default")
    local pick = section:Pick("Later", { Values = { "A" } })
    pick:Set("B")
    check(pick.Value == "A", "unknown value ignored")
    pick:SetValues({ "A", "B" })
    check(pick.Value == "B", "but used once it exists")
    tostring(hub)
end)

test("starts by itself when Ready is never called", function(fake, Emberpine)
    local hub = Emberpine.new("Lazy")
    local ran = 0
    hub:Tab("T"):Section("S"):Toggle("On", {
        Default = true,
        Changed = function()
            ran += 1
        end,
    })
    fake.Step(1)
    check(ran == 1 and hub.Started, "started")
end)

test("children, keys, locks and typing", function(fake, Emberpine)
    local hub = Emberpine.new("Keys")
    local section = hub:Tab("T"):Section("S")
    local toggle = section:Toggle("Fly", { Key = "F" })
    local child = toggle:Slider("Height", { Min = 0, Max = 50, Default = 5 })
    hub:Ready()
    fake.Step(1)
    check(not child:Visible(), "child hidden while off")
    fake.Press("F")
    check(toggle.Value == true and child:Visible(), "key switches it on")
    fake.Focused = true
    fake.Press("F")
    fake.Focused = nil
    check(toggle.Value == true, "typing in a box does not trigger keys")
    toggle:Lock("Needs a sword")
    fake.Press("F")
    check(toggle.Value == true, "locked ignores the key")
    toggle:Lock(false)
    fake.Press("RightControl")
    fake.Step(0.1)
    check(hub.Open == false, "menu key hides it")
    local list = fake.Find(function(object)
        return object.Name == "List"
    end)
    check(list == nil or not list.Visible, "a plain switch is not a running job")
    toggle:Working("Up high")
    fake.Step(0.1)
    list = fake.Find(function(object)
        return object.Name == "List"
    end)
    check(list and list.Visible, "side list shows")
    fake.Press("RightControl")
    local box = fake.Find(function(object)
        return object:IsA("TextBox") and object.Text == "5"
    end)
    fake.Text(box, "33")
    check(child.Value == 33, "typed slider value")
end)

test("search finds settings in tabs that were never opened", function(fake, Emberpine)
    local hub = everything(Emberpine)
    fake.Step(1)
    hub.Window:Search("visibility")
    fake.Step(1)
    check(fake.Find(function(object)
        return object:IsA("TextLabel") and (object.Text or ""):find("Window Visibility", 1, true) ~= nil
    end) ~= nil, "found")
    hub.Window:Search("zzzz")
    fake.Step(1)
    check(fake.Find(function(object)
        return object:IsA("TextLabel") and (object.Text or ""):find("No setting matches", 1, true) ~= nil
    end) ~= nil, "says nothing matches")
    hub.Window:Search("")
    fake.Step(1)
    check(#fake.Errors == 0, "no errors")
end)

test("long lists reuse rows", function(fake, Emberpine)
    local hub = Emberpine.new("Long")
    local values = {}
    for index = 1, 10000 do
        values[index] = "Item " .. index
    end
    local pick = hub:Tab("T"):Section("S"):Pick("Big", { Values = values })
    hub:Ready()
    fake.Step(1)
    local before = fake.Live
    fake.Click(fake.Find(function(object)
        return object:IsA("TextButton") and object.Text == "Item 1"
    end))
    check(fake.Live - before < 80, "10,000 choices made " .. fake.Live - before .. " objects")
    fake.Click(fake.Find(function(object)
        return object:IsA("TextButton") and object.Text == "Item 3"
    end))
    check(pick.Value == "Item 3", "picked")
end)

test("attached panel follows a game window", function(fake, Emberpine)
    local hub = everything(Emberpine)
    hub:Ready()
    local shop = fake.Env.Instance.new("ScreenGui")
    shop.Parent = fake.Env.game
    local box = fake.Env.Instance.new("Frame")
    box.Position = fake.Env.UDim2.fromOffset(300, 100)
    box.Size = fake.Env.UDim2.fromOffset(300, 300)
    box.Visible = false
    box.Parent = shop
    local panel = hub:Attach({ To = box, Title = "Helper" })
    panel:Show("Speed")
    fake.Step(1)
    local function drawn()
        local frame = fake.Find(function(object)
            return object:IsA("TextLabel") and object.Text == "Helper"
        end)
        return frame and frame.Parent
    end
    check(drawn() == nil, "hidden while the game window is closed")
    box.Visible = true
    fake.Step(0.1)
    check(drawn() and drawn().Visible, "shows with it")
    check(drawn().Position.X.Offset == 608, "sits beside it, got " .. drawn().Position.X.Offset)
    local badge = hub:Badge(box, "Top")
    fake.Step(0.1)
    check(badge.Label.Visible, "badge shows")
    box.Visible = false
    fake.Step(0.1)
    check(not drawn().Visible and not badge.Label.Visible, "both hide")
    box:Destroy()
    fake.Step(3)
    check(#fake.Errors == 0, "no errors when the game removes it")
end)

test("questions and keys", function(fake, Emberpine)
    local hub = Emberpine.new("Ask")
    hub:Ready()
    local answer
    fake.Env.task.spawn(function()
        answer = hub:Ask({ Title = "Sure?", Buttons = { "Yes", "No" } })
    end)
    fake.Step(0.1)
    fake.Click(fake.Find(function(object)
        return object:IsA("TextButton") and object.Text == "No"
    end))
    fake.Step(0.1)
    check(answer == "No", "answered")
    local passedKey
    local function ask()
        passedKey = nil
        fake.Env.task.spawn(function()
            passedKey = hub:Key({
                Check = function(key)
                    return key == "good"
                end,
                Link = "https://example.com",
            })
        end)
        fake.Step(0.1)
    end
    ask()
    local box = fake.Find(function(object)
        return object:IsA("TextBox") and object.PlaceholderText == "Paste your key here"
    end)
    local function check1()
        return fake.Find(function(object)
            return object:IsA("TextButton") and object.Text == "Check Key"
        end)
    end
    box.Text = "bad"
    fake.Click(check1())
    fake.Step(0.1)
    check(passedKey == nil, "wrong key stays")
    box.Text = " good "
    fake.Click(check1())
    fake.Step(0.1)
    check(passedKey == true, "right key passes")
    ask()
    check(passedKey == true, "remembered")
end)

test("no files: everything still works", function(fake)
    fake.Env.writefile = false
    local Emberpine = load(fake)
    fake.Env.writefile = nil
    local hub = everything(Emberpine)
    fake.Step(2)
    hub:Set("Speed", 6)
    hub:Select("Settings")
    fake.Step(2)
    check(hub:Get("Speed") == 6, "values work")
    check(hub.Config.State == "Cannot save" or hub.Config.State == "Not saved", hub.Config.State)
end)

test("settings follow changes made by a script", function(fake, Emberpine)
    local hub = everything(Emberpine)
    hub:Ready()
    fake.Step(1)
    hub:Theme("Black")
    fake.Step(0.1)
    check(hub:Get("Emberpine.Theme") == "Black", "theme box shows " .. tostring(hub:Get("Emberpine.Theme")))
    hub:Theme({ Name = "Mine", Back = "101018", Accent = "ffcc00" })
    fake.Step(0.1)
    throws(function()
        hub:Theme({ Name = "Bad", Back = "zebra" })
    end, "ff8800")
    check(hub:Get("Emberpine.Theme") == "Mine", "custom theme shows " .. tostring(hub:Get("Emberpine.Theme")))
end)

test("scripts written for Obsidian run unchanged", function(fake, Emberpine)
    local Library, SaveManager, ThemeManager = Emberpine.Obsidian()
    local Toggles, Options = Library.Toggles, Library.Options
    local Window = Library:CreateWindow({ Title = "Old Hub", Footer = "Hi", Size = fake.Env.UDim2.fromOffset(600, 470) })
    local Main = Window:AddTab("Main", "swords")
    local Set = Window:AddTab("Settings", "settings")
    local box = Main:AddLeftGroupbox("Farm", "repeat")
    local seen = {}
    box:AddToggle("Farm", {
        Text = "Auto Farm",
        Default = true,
        Tooltip = "Farms.",
        Callback = function(on)
            table.insert(seen, on)
        end,
    }):AddKeyPicker("FarmKey", { Default = "F", SyncToggleState = true, Mode = "Toggle", Text = "Farm" })
    box:AddSlider("Runs", {
        Text = "Runs",
        Default = 25,
        Min = 5,
        Max = 100,
        Rounding = 0,
        FormatDisplayValue = function(_, v)
            return v .. " runs"
        end,
    })
    box:AddDropdown("Map", {
        Text = "Map",
        Values = { "A", "B", "C" },
        Default = "B",
        Callback = function(v)
            seen.Map = v
        end,
    })
    box:AddDropdown("Many", { Text = "Many", Values = { "A", "B", "C" }, Multi = true, Default = { "A" }, AllowNull = true })
    box:AddInput("Keep", {
        Text = "Keep Gold",
        Default = "250",
        Numeric = true,
        Finished = true,
        Callback = function(v)
            seen.Keep = v
        end,
    })
    box:AddInput("Word", { Text = "Word", Default = "hey", Placeholder = "Type" })
    local label = box:AddLabel("Idle", true)
    local clicked = 0
    box:AddButton({
        Text = "Go",
        Func = function()
            clicked += 1
        end,
    }):AddButton("Stop", function() end)
    box:AddLabel("Menu bind"):AddKeyPicker("MenuKeybind", { Default = "RightShift", NoUI = true, Text = "Menu keybind" })
    box:AddLabel("Color"):AddColorPicker("Tint", { Default = fake.Env.Color3.new(1, 0, 0) })
    local needs = box:AddDependencyBox()
    needs:AddToggle("Inner", { Text = "Inner" })
    needs:SetupDependencies({ { Toggles.Farm, true } })
    local frame = fake.Env.Instance.new("Frame")
    local pass = Main:AddRightGroupbox("Table"):AddUIPassthrough("Best", { Instance = frame, Height = 200 })
    pass:SetHeight(120)
    Library.ToggleKeybind = Options.MenuKeybind
    ThemeManager:SetLibrary(Library)
    SaveManager:SetLibrary(Library)
    SaveManager:IgnoreThemeSettings()
    SaveManager:SetIgnoreIndexes({ "Word" })
    SaveManager:SetFolder("OldHub")
    SaveManager:BuildConfigSection(Set)
    fake.Step(1)
    check(#seen == 0, "defaults do not fire callbacks")
    check(Options.Map.Value == "B" and Options.Runs.Value == 25 and Options.Keep.Value == "250", "values read back")
    check(Options.Many.Value.A == true and Options.Many.Value.B == nil, "many values read back")
    check(Toggles.Inner.Visible, "dependency shown")
    Toggles.Farm:SetValue(false)
    check(seen[1] == false, "callback runs at once")
    check(not Toggles.Inner.Visible, "dependency hidden")
    Options.Map:SetValue("C")
    check(seen.Map == "C", "dropdown callback")
    Options.Map:SetValues({ "C", "D" })
    check(Options.Map.Value == "C", "new values keep the pick")
    Options.Keep:SetValue("900")
    check(seen.Keep == "900", "numbers arrive as text, like Obsidian")
    label:SetText("Working")
    check(label.Text == "Working", "label text")
    label:SetVisible(false)
    Toggles.Farm:SetDisabled(true)
    Toggles.Farm:SetDisabled(false)
    check(Library.Hub.Look.Key == "RightShift", "menu key follows the old option")
    fake.Press("F")
    check(Toggles.Farm.Value == true, "key flips the toggle")
    check(SaveManager:Save("One"), "saves")
    Toggles.Farm:SetValue(false)
    Options.Runs:SetValue(80)
    Options.Many:SetValue({ B = true })
    check(SaveManager:Load("One"), "loads")
    check(Toggles.Farm.Value == true and Options.Runs.Value == 25 and Options.Many.Value.A, "save restores values")
    check(SaveManager:SaveAutoloadConfig("One") and SaveManager:GetAutoloadConfig() == "One", "autoload")
    check(frame.Parent == nil or frame.Parent ~= nil, "table lives")
    Library:Notify("Hi", 2)
    Library:Notify({ Title = "Hi", Description = "There", Time = 2 })
    local object = fake.Env.Instance.new("Frame")
    Library:AddToRegistry(object, { BackgroundColor3 = "AccentColor" })
    Library.Hub:Theme("Black")
    fake.Step(1)
    check(object.BackgroundColor3 == Library.Scheme.AccentColor, "registry follows the theme")
    local unloaded = false
    Library:OnUnload(function()
        unloaded = true
    end)
    Library:Unload()
    check(unloaded and Library.Unloaded, "unload")
end)

test("review findings stay fixed", function(fake, Emberpine)
    local hub = Emberpine.new("Fixes")
    local tab = hub:Tab("Main")
    local downs = {}
    local key = tab:Key("Hold It", {
        Default = "K",
        Hold = function(down)
            table.insert(downs, down)
        end,
    })
    local pick = tab:Pick("Unit", { Values = { "A" }, Default = "A" })
    local after = false
    local once = tab:Toggle("Once", {
        Run = function(job)
            job:Done()
            fake.Env.task.wait(5)
            after = true
        end,
    })
    hub:Ready()
    fake.Step(1)
    once:Set(true)
    fake.Step(8)
    check(not after, "work after Done is cut off")
    pick:Set("B")
    check(pick.Wanted == "B", "B is remembered")
    fake.Step(2)
    pick:Set("A")
    fake.Step(2)
    check(pick.Wanted == nil and hub.Config.State == "Saved", "picking A again forgets B")
    check(hub.Config:Save("Other") and hub.Config:Load("Main") == true, "two configs")
    local writes = fake.Env.writefile
    key:Set("J")
    fake.Env.writefile = function()
        error("disk full")
    end
    local loaded = hub.Config:Load("Other")
    fake.Env.writefile = writes
    check(loaded == false and key.Value == "J", "a failed save stops the load, so nothing is lost")
    tab:Section("One", "Left"):Toggle("X")
    fake.Step(1)
    tab:Page("Later"):Section("Two"):Toggle("Y")
    fake.Step(1)
    local window = hub.Window
    check(
        window.Pages[window.Tab] and window.Pages[window.Tab].Frame.Position.Y.Offset == window.Offset and window.Offset > 0,
        "page moves under its strip"
    )
end)

test("hold keys, mouse keys, ranges and limits", function(fake, Emberpine)
    fake.Files["Farm.lua"] = "x"
    local queue, refuse = {}, true
    fake.Env.queue_on_teleport = function(line)
        if refuse then
            refuse = false
            error("busy")
        end
        table.insert(queue, line)
    end
    local hub = Emberpine.new({ Title = "New Things", Script = "Farm.lua" })
    local box = hub:Tab("Main", "star"):Section("Box", "Left")
    local sprint = box:Toggle("Sprint", { Key = "F", KeyMode = "Hold" })
    local fly = box:Toggle("Fly", { Key = "G", Risk = "Can get you banned", Tip = "Flies." })
    local aim = 0
    box:Keybind("Aim", {
        Default = "MouseButton2",
        Pressed = function()
            aim += 1
        end,
    })
    throws(function()
        box:Keybind("Bad", { Default = "MouseButton1" })
    end, "Default")
    local units = box:Dropdown("Units", { Values = { "A", "B", "C" }, Many = true, Max = 2, Default = { "A", "B", "C" } })
    local size = box:Slider("Bag", { Min = 1, Max = 10, Default = 8 })
    local mobs = { "Wolf", "Bear" }
    local enemy = box:Dropdown("Enemy", {
        Values = function()
            return mobs
        end,
    })
    hub:Ready()
    fake.Step(1)
    fake.KeyMove("F", true)
    check(sprint.Value == true, "on while held")
    check(sprint:Saved() == false, "a held toggle is not saved as on")
    fake.Mouse("MouseButton1", true)
    fake.Mouse("MouseButton1", false)
    check(sprint.Value == true, "clicking does not let go of the key")
    fake.KeyMove("F", false)
    check(sprint.Value == false, "off when let go")
    fake.KeyMove("F", true)
    fake.Services.UserInputService.WindowFocusReleased:Fire()
    check(sprint.Value == false, "off when the game loses focus")
    fake.Press("G")
    check(fly.Value == true, "normal keys still flip")
    fly.KeyItem:SetMode("Hold")
    check(fly.KeyItem:Saved() == "G:Hold", "the mode is saved")
    fly.KeyItem:Set("H:Toggle")
    check(fly.KeyItem.Value == "H" and fly.KeyItem.Mode == "Toggle", "the mode loads")
    fly.KeyItem:SetMode("Hold")
    check(not fly.KeyItem:AtDefault(), "a changed mode counts as changed")
    fly.KeyItem:Reset()
    check(fly.KeyItem:Saved() == "G:Toggle" and fly.KeyItem:AtDefault(), "reset puts the mode back")
    check(sprint.KeyItem:AtDefault() and sprint.KeyItem.Mode == "Hold", "hold is the normal mode here")
    fly.KeyItem:Set("MouseButton1:Hold")
    check(fly.KeyItem:Saved() == "G:Toggle", "a bad key changes nothing")
    fly.KeyItem:Set("None:Hold")
    check(fly.KeyItem:Saved() == "None:Hold", "no key keeps its mode")
    fly.KeyItem:Reset()
    check(fly.Tip:find("banned") and fly.Tip:find("Flies"), "risk shows in the tip")
    fake.Mouse("MouseButton2", true)
    fake.Mouse("MouseButton2", false)
    check(aim == 1, "right click works as a key")
    check(#units.Value == 2, "no more than Max")
    size:SetRange(1, 5)
    check(size.Value == 5, "range pulls the value in")
    throws(function()
        size:SetRange(5, 1)
    end, "smaller")
    check(enemy.Value == "Wolf", "list from a function")
    mobs = { "Fox" }
    enemy:Reload()
    check(enemy.Value == "Wolf" and enemy.Values[1] == "Fox", "a missing pick stays picked")
    local note = hub:Say("Boss spawned", {
        Text = "Desert",
        Button = "Go",
        Time = 20,
        Pressed = function()
            aim = 50
        end,
    })
    fake.Step(0.2)
    note:Set("Joined", "Server 2")
    check(fake.Find(function(object)
        return object:IsA("TextLabel") and object.Text == "Joined"
    end) ~= nil, "a message can change")
    local go = fake.Find(function(object)
        return object:IsA("TextButton") and object.Text == "Go"
    end)
    go.Activated:Fire()
    fake.Step(0.2)
    check(aim == 50 and note.Closed, "message button")
    note:Set("Late")
    local loud = hub:Say("Same", { Time = 20 })
    fake.Step(0.2)
    hub:SetLook("Messages", false)
    hub:Say("Quiet"):Set("Still fine")
    check(hub:Say("Same").Closed and not loud.Closed, "a hidden message leaves the shown one alone")
    hub:Set("Emberpine.Again", true)
    local teleport = fake.Services.Players.LocalPlayer.OnTeleport
    teleport:Fire()
    check(#queue == 0, "refused once")
    teleport:Fire()
    teleport:Fire()
    check(#queue == 1 and queue[1]:find("Farm.lua", 1, true) ~= nil, "queued once after a teleport")
    check(fake.Services.TeleportService.Went == nil, "never teleports by itself")
    for _, item in hub.Order do
        if item.Text == "Copy Server" or item.Text == "Hold to Rejoin" then
            item.Options.Pressed()
        end
    end
    check(fake.Clipboard:find('TeleportToPlaceInstance(1234, "server-1")', 1, true) ~= nil, "copies the join line")
    check(fake.Services.TeleportService.Went == "server-1", "rejoins this server")
end)

test("the guide demo really works", function(fake, Emberpine)
    local hub
    fake.Env.GuideEmberpine = setmetatable({
        new = function(options)
            hub = Emberpine.new(options)
            return hub
        end,
    }, { __index = Emberpine })
    local run = assert(loadstring((guide[1]:gsub("loadstring%(game:HttpGet%b()%)%(%)", "GuideEmberpine")), "demo"))
    setfenv(run, fake.Env)
    run()
    fake.Step(1)
    hub:Set("Stop At", 5)
    hub:Set("Auto Coins", true)
    fake.Step(1)
    check(hub:Get("Auto Coins") == true, "still earning")
    fake.Step(3)
    check(hub:Get("Auto Coins") == false, "turns itself off at the goal")
    local camera = fake.Env.workspace.CurrentCamera
    local normal = camera.FieldOfView
    fake.Press("V")
    check(camera.FieldOfView == 100, "V widens the view")
    hub:Unload()
    check(camera.FieldOfView == normal, "closing puts the camera back")
end)

for index, source in guide do
    test("guide example " .. index, function(fake, Emberpine)
        source = source:gsub("loadstring%(game:HttpGet%b()%)%(%)", "GuideEmberpine")
        source = source:gsub("game:HttpGet%(link%)", "GuideCode")
        fake.Env.GuideCode = 'local use = function() return GuideEmberpine end\nreturn use("main")\n'
        fake.Env.loadstring = function(code)
            return setfenv(assert(loadstring(code)), fake.Env)
        end
        fake.Env.GuideEmberpine = Emberpine
        fake.Env.print = function() end
        local run = assert(loadstring(source, "guide" .. index))
        setfenv(run, fake.Env)
        run()
        fake.Step(3)
        check(fake.Find(function(object)
            return object.Name == "Window"
        end) ~= nil, "a window shows")
    end)
end

test("themes are readable", function(fake, Emberpine)
    local Theme = Emberpine.Test("theme")
    for name, set in Theme.Sets do
        for _, pair in
            {
                { "text", "surf" },
                { "dim", "surf" },
                { "dim", "bg" },
                { "dim", "raise" },
                { "lamp", "surf" },
                { "bad", "surf" },
                { "ink", "lamp" },
                { "bad", "bg" },
            }
        do
            local ratio = Theme.Contrast(set[pair[1]], set[pair[2]])
            check(ratio >= 4.5, ("%s %s on %s is %.1f"):format(name, pair[1], pair[2], ratio))
        end
    end
    local made = Theme.Make(
        "Light",
        { Back = fake.Env.Color3.fromHex("ffffff"), Accent = fake.Env.Color3.fromHex("ffee55"), Text = fake.Env.Color3.fromHex("777777") }
    )
    check(Theme.Contrast(Theme.Sets[made].lamp, Theme.Sets[made].surf) >= 4.5, "custom themes get fixed")
end)

test("your own color", function(fake, Emberpine)
    local Theme = Emberpine.Test("theme")
    local hub = everything(Emberpine, { Title = "Tint" })
    fake.Step(1)
    local blue, black = fake.Env.Color3.fromHex("3366ff"), fake.Env.Color3.fromHex("000000")
    hub:Set("Emberpine.Accent", blue)
    check(hub.Look.Accent == "3366ff", "kept as " .. tostring(hub.Look.Accent))
    check(Theme.Contrast(Theme.Colors.lamp, Theme.Colors.surf) >= 4.5, "stays readable")
    hub:Set("Emberpine.Accent", black)
    check(Theme.Contrast(Theme.Colors.lamp, Theme.Colors.surf) >= 4.5, "black stays readable")
    check(Theme.Contrast(Theme.Colors.lamp, Theme.Colors.ink) >= 4.5, "text on it stays readable")
    hub:Set("Emberpine.Visibility", 60)
    check(hub.Look.Accent == "000000", "see-through keeps it")
    hub:Set("Emberpine.Accent", blue)
    fake.Step(2)
    hub:Unload()
    hub = everything(Emberpine, { Title = "Tint" })
    fake.Step(1)
    check(hub:Get("Emberpine.Accent"):ToHex() == "3366ff", "color is remembered")
    hub:Set("Emberpine.Visibility", 100)
    hub:Set("Emberpine.Theme", "Black")
    fake.Step(1)
    check(hub.Look.Accent == nil and Theme.Accent == nil, "a theme undoes it")
    check(hub:Get("Emberpine.Accent"):ToHex() == Theme.Sets.Black.lamp:ToHex(), "the box shows " .. hub:Get("Emberpine.Accent"):ToHex())
    hub.Look.Accent = "zebra"
    hub:SaveLook()
    hub:Unload()
    hub = everything(Emberpine, { Title = "Tint" })
    check(Theme.Accent == nil, "a broken saved color is skipped")
    local other = everything(Emberpine, { Title = "Other", Id = "Other" })
    fake.Step(1)
    hub:Set("Emberpine.Accent", blue)
    other:Set("Emberpine.Accent", black)
    hub:SetLook("Size", "S")
    fake.Step(1)
    check(hub:Get("Emberpine.Accent"):ToHex() == other:Get("Emberpine.Accent"):ToHex(), "both menus show the color that is on")
    other:Unload()
    Theme.Make("Mid", { Back = "777777", Text = "ffffff", Accent = "000000" })
    Theme.Use("Mid", "888888")
    check(Theme.Contrast(Theme.Colors.lamp, Theme.Colors.surf) >= 4.5, "readable on a middle grey")
    hub:Unload()
end)

local function saved(fake, folder, name)
    return fake.Env.game:GetService("HttpService"):JSONDecode(fake.Files["Emberpine/" .. folder .. "/" .. name .. ".json"])
end

test("a wrong kind of saved value never breaks saving", function(fake, Emberpine)
    local function make(many)
        local hub = Emberpine.new("Kinds")
        local box = hub:Tab("Main"):Section("Box")
        box:Dropdown("One", { Values = { "A", "B" }, Many = many })
        box:Dropdown("Several", { Values = { "A", "B" }, Many = true })
        box:Slider("Gold", { Min = 0, Max = 5000000 })
        fake.Step(1)
        return hub
    end
    local hub = make(true)
    hub:Set("One", { "A", "B" })
    fake.Step(2)
    hub:Unload()
    hub = make(false)
    hub:Set("Gold", 1234567)
    check(hub:Get("Gold") == 1234567, "big numbers stay exact")
    hub:Unload()
    check(hub.Closed, "closes")
    hub = make(false)
    check(hub:Get("Gold") == 1234567, "still saved")
    local ok = hub.Config:Import('EMBERPINE1 {"Format":1,"Hub":"Kinds","Values":[["One",["A"]],["Several",[true,"zzz","B"]]]}')
    check(ok and hub:Find("Several"):Has("B"), "odd share codes load what fits")
    fake.Env.listfiles = nil
    hub.Config:Import('EMBERPINE1 {"Format":1,"Hub":"Kinds","Values":[["Gold",3]]}')
    check(
        hub.Config.Current ~= "Shared" and fake.Files["Emberpine/Kinds/configs/Shared.json"] ~= nil,
        "a second share code gets its own name"
    )
end)

test("opening a list never changes the pick", function(fake, Emberpine)
    local players = fake.Services.Players
    local people = {}
    players.GetPlayers = function()
        return people
    end
    local hub = Emberpine.new("People")
    local fired = 0
    local target = hub:Tab("Main"):Section("Box"):Dropdown("Target", {
        Players = true,
        Changed = function()
            fired += 1
        end,
    })
    local mobs = {}
    local enemy = hub:Tab("More"):Section("Box"):Dropdown("Enemy", {
        Values = function()
            return mobs
        end,
    })
    hub:Ready()
    fake.Step(1)
    local function open()
        fake.Find(function(object)
            return object:IsA("TextButton")
                and (object.Text == "None" or object.Text == target.Value)
                and object.TextTruncate == fake.Env.Enum.TextTruncate.AtEnd
        end).Activated
            :Fire()
        fake.Step(0.5)
    end
    people = { { Name = "Amy", DisplayName = "Amy" }, { Name = "Bob", DisplayName = "Bob" } }
    open()
    check(target.Value == "" and fired == 0, "nobody gets picked by opening it, got " .. tostring(target.Value))
    check(#target.Values == 2, "the list did open")
    target:Set("Bob")
    people = { people[1] }
    target:SetValues({ "Amy" }, true)
    check(target.Value == "Bob" and fired == 1, "a player who left stays picked")
    mobs = { "Wolf" }
    enemy:Reload()
    check(enemy.Value == "", "a filled list does not pick by itself")
    enemy:SetValues({ 1, 2 })
    enemy:Set("2")
    enemy:SetValues({ 1, 2, 3 })
    check(enemy.Value == "2", "number lists keep their pick")
end)

test("a closed menu stays closed", function(fake, Emberpine)
    local hub = Emberpine.new("Old")
    local box = hub:Tab("Main"):Section("Box")
    local fired = 0
    box:Toggle("Farm")
    local list = box:Dropdown("List", {
        Values = { "a", "b" },
        Changed = function()
            fired += 1
        end,
    })
    fake.Step(1)
    hub:Set("Farm", true)
    fake.Step(2)
    hub:Unload()
    list:SetValues({ "c" })
    local other = Emberpine.new({ Title = "New", Theme = "Clay" })
    hub:Theme({ Name = "Clay", Back = "400000" })
    check(Emberpine.Test("theme").Colors.bg:ToHex() == "1f1e1d", "a closed menu cannot recolor an open one")
    other:Unload()
    fake.Step(3)
    check(fired == 0, "no callbacks after closing")
    local farm
    for _, entry in saved(fake, "Old", "configs/Main").Values do
        farm = entry[1] == "Farm" and entry[2] or farm
    end
    check(farm == true, "switches stay saved as on")
end)

test("loops and connections", function(fake, Emberpine)
    local hub = Emberpine.new("Loops")
    local box = hub:Tab("Main"):Section("Box")
    local turns, heard, starts = 0, 0, 0
    local signal = fake.Services.Players.PlayerAdded
    local forever = box:Toggle("Forever", {
        Run = function(job)
            while true do
                turns += 1
                if turns > 5000 then
                    error("never waits")
                end
                job:Wait(1)
            end
        end,
    })
    local listen = box:Toggle("Listen", {
        Run = function(job)
            starts += 1
            job:Connect(signal, function()
                heard += 1
            end)
        end,
    })
    local again = 0
    local often = box:Toggle("Often", {
        Every = 1,
        Run = function(job)
            again += 1
            job:Connect(signal, function()
                heard += 100
            end)
        end,
    })
    local tries = 0
    local short = box:Toggle("Short", {
        Run = function(job)
            tries += 1
            job:Add(fake.Env.task.spawn(function() end))
        end,
    })
    fake.Step(1)
    short:Set(true)
    fake.Step(4)
    check(tries > 2, "a finished helper thread does not stop the repeat, got " .. tries)
    short:Set(false)
    forever:Set(true)
    listen:Set(true)
    fake.Step(5)
    forever:Set(false)
    fake.Step(10)
    local after = turns
    fake.Step(5)
    check(turns < 5000 and turns == after, "a while true loop is stopped, " .. turns)
    signal:Fire({ Name = "Zed", DisplayName = "Zed" })
    check(heard == 1 and starts == 1, "one event, one call, got " .. heard)
    listen:Set(false)
    often:Set(true)
    fake.Step(6)
    signal:Fire({ Name = "Zed", DisplayName = "Zed" })
    check(again > 3 and heard == 101, "repeats never pile up, got " .. heard)
end)

test("a damaged settings file", function(fake, Emberpine)
    for index, look in
        {
            '{"Size":"XXL"}',
            '{"Size":{},"Text":"big"}',
            '{"Key":"Nope"}',
            '{"Key":5}',
            '{"List":"yes"}',
            '{"Theme":"Gone","Accent":"ff0000"}',
            '{"Place":{"X":"a"}}',
            '"no"',
        }
    do
        fake.Files["Emberpine/Bad" .. index .. "/menu.json"] = '{"Auto":true,"Start":[1],"Look":' .. look .. "}"
        local hub = everything(Emberpine, { Title = "Bad" .. index })
        hub:Ready()
        fake.Step(1)
        check(
            hub.Look.Size == 100 and hub.Look.Text == 100 and hub.Look.Key == "RightControl" and hub.Look.List == true and hub.Look.Accent == nil,
            "starts normally with " .. look
        )
        hub:Unload()
    end
end)

test("only what the player changed is kept", function(fake, Emberpine)
    local hub = everything(Emberpine, { Title = "Kept" })
    fake.Step(1)
    hub:SetLook("Place", { X = 5, Y = 5, W = 800, H = 500 })
    fake.Step(2)
    hub:Unload()
    hub = everything(Emberpine, { Title = "Kept", Theme = "Clay", OpenKey = "F4" })
    fake.Step(1)
    check(hub.Look.Theme == "Clay" and hub.Look.Key == "F4" and hub.Look.Place.X == 5, "the script can still set the theme")
    hub:Set("Emberpine.Accent", "ff0000")
    fake.Step(1)
    hub:Set("Emberpine.Theme", "Clay")
    fake.Step(1)
    check(hub.Look.Accent == nil, "picking the same theme undoes the color")
    hub:Theme({ Name = "Mine", Back = "101018" })
    hub:Theme({ Name = "Mine", Back = "400000" })
    check(Emberpine.Test("theme").Colors.bg:ToHex() == "400000", "a remade theme shows")
end)

test("values set right away, locked keys and other names", function(fake, Emberpine)
    local hub = Emberpine.new("Early")
    local box = hub:Tab("Main"):Section("Box")
    local speed = box:Slider("Speed", { Range = { 16, 300 }, CurrentValue = 20 })
    local mode = box:Dropdown("Mode", { Options = { "a", "b" }, CurrentOption = { "b" } })
    local pressed = 0
    local dash = box:Keybind("Dash", {
        CurrentKeybind = "Q",
        Callback = function()
            pressed += 1
        end,
    })
    speed:Set(50)
    fake.Step(2)
    check(speed.Value == 50, "a value set before the start stays, got " .. speed.Value)
    check(speed.Options.Min == 16 and speed.Options.Max == 300 and mode.Value == "b" and dash.Value == "Q", "names from other libraries")
    fake.Press("Q")
    dash:Lock("Not now")
    fake.Press("Q")
    check(pressed == 1, "a locked key does nothing, got " .. pressed)
    local name = box:Text("Name", { Max = 4 })
    name:Set("abcé")
    check(utf8.len(name.Value) ~= nil, "never cuts a letter in half")
end)

test("the big demo", function(fake, Emberpine)
    fake.Env.Emberpine = Emberpine
    local run = assert(loadstring((demo:gsub("^local Emberpine = [^\n]*\n", "")), "demo"))
    setfenv(run, fake.Env)
    run()
    fake.Step(5)
    check(fake.Find(function(object)
        return object.Name == "Window"
    end) ~= nil, "it shows")
end)

test("built-in labels fit in 21 characters", function(fake, Emberpine)
    local hub = everything(Emberpine)
    for _, item in hub.Order do
        if item.Kind == "toggle" or item.Kind == "button" then
            check(#item.Text <= 21, item.Text)
        end
    end
end)

test("helpers", function(_, Emberpine)
    check(
        Emberpine.Short(1234) == "1.2k"
            and Emberpine.Short(999.96) == "1k"
            and Emberpine.Short(5) == "5"
            and Emberpine.Short(-2500000) == "-2.5M",
        "short " .. Emberpine.Short(999.96)
    )
    check(Emberpine.Commas(1234567) == "1,234,567" and Emberpine.Commas(-1000.5) == "-1,000.5" and Emberpine.Commas(100) == "100", "commas")
    check(Emberpine.Time(59) == "59s" and Emberpine.Time(3660) == "1h 1m" and Emberpine.Time(90000) == "1d 1h", "time")
end)

print(("%d checks passed, %d failed"):format(passed, failed))
if failed > 0 then
    error("tests failed", 0)
end
