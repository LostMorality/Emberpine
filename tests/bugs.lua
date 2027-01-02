local function rowOf(fake, word, class)
    return fake.Find(function(object)
        return object:IsA(class or "TextLabel") and (object.Text or ""):find(word, 1, true) == 1
    end)
end

local function seen(fake, object)
    while object and object ~= fake.Holder do
        if object:IsA("GuiObject") and object.Visible == false then
            return false
        end
        object = object.Parent
    end
    return object ~= nil
end

local function ready(fake, Emberpine, options)
    local hub = Emberpine.new(options or "Bugs")
    local box = hub:Tab("Main"):Section("Box")
    return hub, box, function()
        hub:Ready()
        fake.Step(1)
    end
end

test("switches inside switches hide together", function(fake, Emberpine)
    local _, box, go = ready(fake, Emberpine)
    local outer = box:Toggle("Alpha", true)
    local inner = outer:Toggle("Bravo", true)
    inner:Slider("Charlie")
    go()
    check(seen(fake, rowOf(fake, "Charlie")), "shown at first")
    outer:Set(false)
    check(not seen(fake, rowOf(fake, "Bravo")) and not seen(fake, rowOf(fake, "Charlie")), "both hide")
    outer:Set(true)
    outer:Show(false)
    check(not seen(fake, rowOf(fake, "Bravo")) and not seen(fake, rowOf(fake, "Charlie")), "both hide with Show(false)")
end)

test("a late control fires once", function(fake, Emberpine)
    local _, box, go = ready(fake, Emberpine)
    go()
    local log = {}
    local late = box:Toggle("Go", function(on)
        table.insert(log, tostring(on))
    end)
    late:Set(true)
    fake.Step(1)
    check(table.concat(log, ",") == "true", table.concat(log, ","))
    local other = 0
    box:Toggle("On", {
        Default = true,
        Changed = function()
            other += 1
        end,
    })
    fake.Step(1)
    check(other == 1, "a late default still fires, " .. other)
end)

test("odd config names keep saving", function(fake, Emberpine)
    local function make()
        local hub, box, go = ready(fake, Emberpine)
        local speed = box:Slider("Speed")
        go()
        return hub, speed
    end
    local hub, speed = make()
    speed:Set(5)
    fake.Step(2)
    fake.Files["Emberpine/Bugs/configs/Main (2).json"] = fake.Files["Emberpine/Bugs/configs/Main.json"]
    hub.Config:Load("Main (2)")
    fake.Step(1)
    hub:Set("Emberpine.Start", true)
    speed:Set(77)
    fake.Step(3)
    hub:Unload()
    hub, speed = make()
    check(speed.Value == 77, "kept, got " .. speed.Value)
    hub.Config:Save("MAIN")
    check(hub.Config.Current == "Main", "same name in capitals is the same file")
end)

test("a pick that went away comes back", function(fake, Emberpine)
    local hub, box, go = ready(fake, Emberpine)
    local names = { "Bear", "Fox", "Wolf" }
    local many = box:Pick("Pets", {
        Many = true,
        Values = function()
            return names
        end,
    })
    go()
    many:Set({ "Bear", "Wolf" })
    names = { "Bear", "Fox" }
    fake.Click(rowOf(fake, "Bear, Wolf", "TextButton"))
    fake.Step(0.2)
    fake.Click(rowOf(fake, "Fox", "TextButton"))
    check(table.concat(many.Value, ",") == "Bear,Fox", table.concat(many.Value, ","))
    names = { "Bear", "Fox", "Wolf" }
    many:Reload()
    check(table.concat(many.Value, ",") == "Bear,Fox,Wolf", "all back, got " .. table.concat(many.Value, ","))
    hub:Unload()
end)

test("a saved pick survives opening the list", function(fake, Emberpine)
    local names = { "Wolf", "Boss" }
    local function make()
        local hub, box, go = ready(fake, Emberpine)
        local pick = box:Pick("Target", {
            Values = function()
                return names
            end,
        })
        go()
        return hub, pick
    end
    local hub, pick = make()
    pick:Set("Boss")
    fake.Step(2)
    hub:Unload()
    names = { "Wolf" }
    hub, pick = make()
    fake.Click(rowOf(fake, pick.Value, "TextButton"))
    fake.Step(0.2)
    hub.Config:Save()
    check(fake.Files["Emberpine/Bugs/configs/Main.json"]:find("Boss", 1, true) ~= nil, "Boss is still saved")
    names = { "Wolf", "Boss" }
    pick:Reload()
    check(pick.Value == "Boss", "Boss is back")
end)

test("an unknown name does not replace the real pick", function(fake, Emberpine)
    local function make()
        local hub, box, go = ready(fake, Emberpine)
        local pick = box:Pick("Target", { Values = { "A", "B", "C" } })
        go()
        return hub, pick
    end
    local hub, pick = make()
    pick:Set("C")
    check(pick:Set("Nope") == false and pick.Value == "C", "refused")
    hub.Config:Save()
    hub:Unload()
    hub, pick = make()
    check(pick.Value == "C", "kept, got " .. pick.Value)
end)

test("a player list knows who is here", function(fake, Emberpine)
    local function make()
        local hub, box, go = ready(fake, Emberpine)
        local pick = box:Pick("Friend", { Players = true })
        go()
        return hub, pick
    end
    local hub, pick = make()
    check(pick.Value == "", "nobody is picked by itself, got " .. tostring(pick.Value))
    local name = pick.Values[1]
    check(name ~= nil and pick:Set(name), "set by code")
    fake.Step(2)
    hub:Unload()
    hub, pick = make()
    check(pick.Value == name, "still picked after a restart, got " .. pick.Value)
    pick:Reset()
    check(pick.Value == "", "reset empties it")
end)

test("a text box inside a switch", function(fake, Emberpine)
    local _, box, go = ready(fake, Emberpine)
    local farm = box:Toggle("Farm", true)
    local name = farm:Text("Name", { Default = "x" })
    check(name.Value == "x" and name.Kind == "text", "made")
    check(tostring(farm.Text) == "Farm" and "Say " .. farm.Text == "Say Farm", "the label still reads as text")
    go()
    check(rowOf(fake, "Name") ~= nil, "drawn")
end)

test("the same name many times", function(fake, Emberpine)
    local hub, box, go = ready(fake, Emberpine)
    local made = {}
    for _, name in { "One", "Two", "Three", "Four" } do
        table.insert(made, box:Toggle(name, true):Slider("Range"))
    end
    box:Slider("Range")
    box:Slider("Range")
    box:Keybind("Dash Key", { Default = "Q" })
    box:Toggle("Dash", { Key = "F" })
    go()
    check(hub.Items.Range ~= nil and hub.Items["Main.Box.Range"] ~= nil, "the first two keep their names")
    made[1]:Set(5)
    made[3]:Set(7)
    check(made[1].Value == 5 and made[3].Value == 7 and made[4].Value == 0, "each keeps its own value")
    throws(function()
        box:Slider("Range", { Id = "Range" })
    end, "two controls")
end)

test("every callback error is in the log", function(fake, Emberpine)
    local hub, box, go = ready(fake, Emberpine)
    box:Keybind("Dash", {
        Default = "Q",
        Pressed = function()
            error("dashboom")
        end,
    })
    box:Keybind("Aim", {
        Default = "E",
        Hold = function()
            error("holdboom")
        end,
    })
    box:Players({
        Buttons = { {
            "Greet",
            function()
                error("playerboom")
            end,
        } },
    })
    go()
    fake.Press("Q")
    fake.Press("E")
    fake.Click(rowOf(fake, "Greet", "TextButton"))
    fake.Step(1)
    local all = table.concat(hub.Logs, "\n")
    for _, word in { "dashboom", "holdboom", "playerboom" } do
        check(all:find(word, 1, true) ~= nil, word)
    end
end)

test("a failed import changes nothing", function(fake, Emberpine)
    local hub, box, go = ready(fake, Emberpine)
    local speed = box:Slider("Speed")
    go()
    speed:Set(90)
    local code = hub.Config:Share()
    speed:Set(10)
    fake.Step(3)
    local write = fake.Env.writefile
    fake.Env.writefile = function(path, text)
        if path:find("Shared", 1, true) then
            error("disk full")
        end
        return write(path, text)
    end
    local ok = hub.Config:Import(code)
    check(not ok and speed.Value == 10 and hub.Config.Current == "Main", "left alone")
    fake.Env.writefile = write
    ok = hub.Config:Import(code)
    check(ok and speed.Value == 90 and hub.Config.Current == "Shared", "then it works")
end)

test("auto save off in the middle", function(fake, Emberpine)
    local hub, box, go = ready(fake, Emberpine)
    local speed = box:Slider("Speed")
    go()
    speed:Set(5)
    hub:Set("Emberpine.Auto", false)
    fake.Step(5)
    check(hub.Config.State == "Unsaved", hub.Config.State)
end)

test("callbacks do not fire twice", function(fake, Emberpine)
    local hub, box, go = ready(fake, Emberpine)
    local log, heard = {}, {}
    local speed
    local preset = box:Number("Preset", {
        Changed = function(value)
            if speed and value > 0 then
                speed:Set(33)
            end
        end,
    })
    speed = box:Slider("Speed", function(value)
        table.insert(log, value)
    end)
    local even = box:Number("Even")
    even:On(function(value)
        if value % 2 == 1 then
            even:Set(value + 1)
        end
    end)
    even:On(function(value)
        table.insert(heard, value)
    end)
    go()
    even:Set(5)
    check(table.concat(heard, ",") == "6", "one correction, one call: " .. table.concat(heard, ","))
    table.clear(log)
    hub:Apply({ Preset = 9, Speed = 50 })
    check(preset.Value == 9 and table.concat(log, ",") == "33", table.concat(log, ","))
end)

test("unload in the middle of a load", function(fake, Emberpine)
    local hub, box, go = ready(fake, Emberpine)
    local log = {}
    box:Number("One", {
        Changed = function()
            hub:Unload()
        end,
    })
    box:Number("Two", {
        Changed = function()
            table.insert(log, "two")
        end,
    })
    hub:OnClose(function()
        table.insert(log, "gone")
    end)
    go()
    hub:Apply({ One = 5, Two = 5 })
    check(table.concat(log, ",") == "gone", table.concat(log, ","))
    hub:OnClose(function()
        table.insert(log, "late")
    end)
    check(log[2] == "late", "a late cleanup still runs")
end)

test("a cleanup that waits", function(fake, Emberpine)
    local hub, _, go = ready(fake, Emberpine)
    go()
    hub:OnClose(function()
        fake.Env.task.wait(5)
    end)
    local gui = hub.Gui
    hub:Unload()
    check(gui.Parent == nil, "the menu is gone at once")
    fake.Step(6)
end)

test("a broken Format", function(fake, Emberpine)
    local hub, box, go = ready(fake, Emberpine)
    local function broken()
        error("fmt")
    end
    local slider = box:Slider("Bad", { Format = broken })
    box:Progress("Load", { Format = broken }):Set(5)
    box:Graph("Gold", { Format = broken }):Set({ 1, 2 })
    go()
    check(slider:Set(9) and rowOf(fake, "9", "TextBox") ~= nil, "the plain number shows")
    hub:Theme("Clay")
    fake.Step(1)
    local count = 0
    for _, line in hub.Logs do
        count += line:find("fmt", 1, true) and 1 or 0
    end
    check(count == 3, "logged once each, " .. count)
end)

test("a helper thread that waits in a job", function(fake, Emberpine)
    local _, box, go = ready(fake, Emberpine)
    local log = {}
    local farm = box:Toggle("Farm", {
        Changed = function(on)
            table.insert(log, tostring(on))
        end,
        Run = function(job)
            job:Add(fake.Env.task.spawn(function()
                while job:Wait(1) do
                end
            end))
            while job:Alive() do
                job:Wait(1)
            end
        end,
    })
    go()
    farm:Set(true)
    fake.Step(2)
    farm:Set(false)
    fake.Step(5)
    check(table.concat(log, ",") == "true,false" and farm.State == "off", table.concat(log, ",") .. " " .. farm.State)
end)

test("themes with two menus", function(fake, Emberpine)
    local first = Emberpine.new({ Title = "A", Theme = "Pine" })
    first:Tab("T")
    first:Ready()
    local second = Emberpine.new({ Title = "B", Theme = "Clay" })
    second:Tab("T")
    second:Ready()
    fake.Step(1)
    local Theme = Emberpine.Test("theme")
    check(first:Get("Emberpine.Theme") == "Clay", "the first menu shows what is on")
    first:Set("Emberpine.Theme", "Pine")
    fake.Step(1)
    check(Theme.Name == "Pine" and second:Get("Emberpine.Theme") == "Pine", "and can change it")
end)

test("typos in Emberpine.new", function(fake, Emberpine)
    local function said(options, word)
        table.clear(fake.Warnings)
        Emberpine.new(options)
        check(table.concat(fake.Warnings, "\n"):find(word, 1, true) ~= nil, word .. " / " .. table.concat(fake.Warnings, "\n"))
    end
    said({ Titel = "A" }, '"Title"')
    said({ Title = "B", Theme = "Cly" }, '"Clay"')
    said({ Title = "C", OpenKey = "Rightctrl" }, "RightControl")
    said({ Title = "D", Size = "XXL" }, '"S", "M", "L" or "XL"')
    table.clear(fake.Warnings)
    local hub = Emberpine.new({ Title = "E", OpenKey = "MouseButton3" })
    hub:Tab("T")
    hub:Ready()
    fake.Step(1)
    check(#fake.Warnings == 0 and hub.Look.Key == "MouseButton3", "a mouse button can open the menu")
end)

test("small text things", function(fake, Emberpine)
    local Util = Emberpine.Test("util")
    check(Util.Markdown("`x * y * z`"):find("x * y * z", 1, true) ~= nil, "code keeps its stars")
    local _, box, go = ready(fake, Emberpine)
    local text = box:Text("Name", { Max = math.huge })
    go()
    text:Set(("a"):rep(500))
    check(#text.Value == 500, "no limit")
    text:Set(12)
    check(text.Value == "12", "numbers become text")
    local fires = 0
    local color = box:Color("Tint", {
        Alpha = 0.5,
        Changed = function()
            fires += 1
        end,
    })
    fake.Step(1)
    fires = 0
    color:Set(color:Saved())
    check(fires == 0, "the saved color is the same color")
end)

test("questions close with their job", function(fake, Emberpine)
    local hub, box, go = ready(fake, Emberpine)
    local farm = box:Toggle("Farm", {
        Run = function(job)
            hub:Ask("Sell everything?")
            while job:Alive() do
                job:Wait(1)
            end
        end,
    })
    go()
    farm:Set(true)
    fake.Step(1)
    check(rowOf(fake, "Yes", "TextButton") ~= nil, "asked")
    farm:Set(false)
    fake.Step(5)
    check(rowOf(fake, "Yes", "TextButton") == nil, "gone")
    farm:Set(true)
    fake.Step(1)
    fake.Click(rowOf(fake, "Yes", "TextButton"))
    fake.Step(1)
    check(rowOf(fake, "Yes", "TextButton") == nil and farm.Job ~= nil and farm.Job.Live, "answered and still running")
    hub:Unload()
    local back = 0
    fake.Env.task.spawn(function()
        hub:Ask("x")
        back += 1
        hub:Key({
            Check = function()
                return true
            end,
        })
        back += 1
    end)
    check(back == 2, "a closed menu answers at once")
end)

test("long lists in every size", function(fake, Emberpine)
    local use = Emberpine.Test("fit")
    for size, factor in { S = 0.88, M = 1, L = 1.15 } do
        local hub, box, go = ready(fake, Emberpine, { Title = "Long" .. size, Size = size })
        local values = {}
        for index = 1, 200 do
            values[index] = "Row " .. index
        end
        box:Pick("Things", { Values = values })
        go()
        local button = rowOf(fake, "Row 1", "TextButton")
        fake.Click(button)
        fake.Step(0.1)
        local list = rowOf(fake, "Row 2", "TextButton").Parent
        list.CanvasPosition = fake.Env.Vector2.new(0, 100 * use.Row(32) * factor)
        fake.Step(0.1)
        for index = 101, 108 do
            check(seen(fake, rowOf(fake, "Row " .. index, "TextButton")), size .. " row " .. index)
        end
        check(math.abs(list.Parent.AbsoluteSize.X - math.max(button.AbsoluteSize.X, 190 * factor)) < 1, size .. " width")
        hub:Unload()
    end
end)

test("a script's own frame survives a redraw", function(fake, Emberpine)
    local lost = 0
    for index = 1, 20 do
        fake.Resize(1280, 720)
        local hub, box, go = ready(fake, Emberpine, "Own" .. index)
        local mine = fake.Env.Instance.new("Frame")
        box:Custom(mine)
        go()
        fake.Resize(500, 720)
        fake.Step(1)
        lost += fake.State[mine].Gone and 1 or 0
        hub:Unload()
    end
    check(lost == 0, lost .. " lost")
end)

test("lock stops what is going on", function(fake, Emberpine)
    local hub, box, go = ready(fake, Emberpine)
    local slider = box:Slider("Speed", { Default = 100 })
    local color = box:Color("Tint", { Default = "#ff8800" })
    local key = box:Keybind("Dash", { Default = "Q" })
    go()
    local grip
    for _, object in rowOf(fake, "Speed").Parent.Parent:GetChildren() do
        grip = object:IsA("TextButton") and object or grip
    end
    local at, size = grip.AbsolutePosition, grip.AbsoluteSize
    local drag = fake.Hold(grip, at.X + size.X - 14, at.Y + 5)
    slider:Lock("Busy")
    drag.Move(at.X, at.Y)
    drag.Up()
    check(slider.Value == 100, "slider " .. slider.Value)
    slider:Lock(false)
    for _, object in rowOf(fake, "Tint").Parent:GetChildren() do
        if object:IsA("TextButton") then
            fake.Click(object)
        end
    end
    fake.Step(0.1)
    local hex = rowOf(fake, "#ff8800", "TextBox")
    color:Lock("Busy")
    fake.Text(hex, "#00ff00")
    check(color:Saved() == "#ff8800", "color " .. color:Saved())
    fake.Click(rowOf(fake, "Q", "TextButton"))
    fake.Step(0.1)
    key:Lock("Busy")
    fake.Press("E")
    fake.Step(0.1)
    check(key.Value == "Q", "key " .. key.Value)
    key:Lock(false)
    fake.Press("RightControl")
    fake.Step(0.1)
    check(hub.Open == false, "keys work again")
end)

test("a moving finger does not hold", function(fake, Emberpine)
    local _, box, go = ready(fake, Emberpine)
    local runs = 0
    box:Button("Wipe", {
        Confirm = true,
        Pressed = function()
            runs += 1
        end,
    })
    go()
    local button = rowOf(fake, "Wipe", "TextButton")
    local at = button.AbsolutePosition
    local drag = fake.Hold(button, at.X + 10, at.Y + 10)
    fake.Step(0.2)
    drag.Move(at.X + 10, at.Y + 60)
    fake.Step(1.5)
    drag.Up()
    check(runs == 0, "scrolling is not holding")
    drag = fake.Hold(button, at.X + 10, at.Y + 10)
    drag.Move(at.X + 13, at.Y + 12)
    fake.Step(1.5)
    drag.Up()
    check(runs == 1, "holding still works")
end)

test("an open list stays open and closes when it should", function(fake, Emberpine)
    local hub, box, go = ready(fake, Emberpine)
    local farm = box:Toggle("Farm", true)
    local map = farm:Pick("Map", { Values = { "Easy", "Hard" } })
    go()
    fake.Click(rowOf(fake, "Easy", "TextButton"))
    hub.Tabs[1]:SetBadge("3")
    box:Label("New")
    fake.Step(0.5)
    check(hub.Popup ~= nil, "badges and new controls leave it open")
    map:SetValues({ "Easy", "Night" })
    check(seen(fake, rowOf(fake, "Night", "TextButton")), "new entries show")
    farm:Set(false)
    fake.Step(0.5)
    check(hub.Popup == nil and rowOf(fake, "Night", "TextButton") == nil, "it goes with its control")
    farm:Set(true)
    fake.Step(0.5)
    fake.Click(rowOf(fake, "Easy", "TextButton"))
    fake.Resize(900, 600)
    fake.Step(0.5)
    check(hub.Popup == nil, "it goes when the screen changes")
end)

test("status can be a number", function(fake, Emberpine)
    local _, box, go = ready(fake, Emberpine)
    local farm = box:Toggle("Farm", { Listed = true })
    go()
    farm:Set(true)
    farm:Waiting(5)
    fake.Step(3)
    check(farm.Status == "5", "text")
end)

test("screen kind changes during a search", function(fake, Emberpine)
    local hub, box, go = ready(fake, Emberpine)
    box:Slider("Speed")
    go()
    fake.Text(hub.Window.Find, "speed")
    fake.Step(1)
    fake.Resize(600, 720)
    fake.Step(1)
    check(hub.Window.Find.Text == "" and seen(fake, rowOf(fake, "Speed")), "the page is back")
    fake.Text(hub.Window.Find, "speed")
    fake.Step(1)
    check(rowOf(fake, "Box, in Main", "TextButton") ~= nil, "the same word works again")
end)

test("choices can change", function(fake, Emberpine)
    local _, box, go = ready(fake, Emberpine)
    local mode = box:Choice("Mode", { Values = { "Easy", "Hard" } })
    go()
    mode:SetValues({ "Day", "Night", "Dusk", "Dawn" })
    fake.Step(0.1)
    check(rowOf(fake, "Easy", "TextButton") == nil, "old ones go")
    fake.Click(rowOf(fake, "Night", "TextButton"))
    check(mode.Value == "Night", mode.Value)
end)

test("progress shows the right percent", function(fake, Emberpine)
    local _, box, go = ready(fake, Emberpine)
    local load = box:Progress("Load", { Max = 100 })
    go()
    local wrong = {}
    for index = 0, 100 do
        load:Set(index)
        if not rowOf(fake, index .. "%") then
            table.insert(wrong, index)
        end
    end
    check(#wrong == 0, table.concat(wrong, " "))
end)

test("a locked button says why", function(fake, Emberpine)
    local _, box, go = ready(fake, Emberpine)
    local button = box:Button("Go", { Tip = "Goes." })
    go()
    button:Lock("Not in the lobby")
    rowOf(fake, "Go", "TextButton").MouseEnter:Fire()
    fake.Step(1)
    check(rowOf(fake, "Not in the lobby") ~= nil, "the reason shows")
end)

test("messages", function(fake, Emberpine)
    local hub, _, go = ready(fake, Emberpine)
    go()
    for index = 1, 3 do
        hub:Say("Busy " .. index)
    end
    for _ = 1, 6 do
        hub:Say("Same")
    end
    fake.Step(4.5)
    local count = 0
    for _, entry in hub.Toast.Shown do
        count += entry.Title == "Same" and 1 or 0
    end
    check(count == 1, "one card, " .. count)
    local stay = hub:Say({ Title = "Stay", Time = math.huge })
    fake.Step(60)
    check(not stay.Closed, "it stays")
    stay:Close()
    fake.Step(2)
    check(rowOf(fake, "Stay") == nil, "until it is closed")
end)

test("tabs can hide", function(fake, Emberpine)
    local hub, _, go = ready(fake, Emberpine)
    local other = hub:Tab("Other")
    other:Label("Second page")
    other:Slider("Secret Speed")
    go()
    hub:Select("Other")
    fake.Step(0.5)
    other:Show(false)
    fake.Step(0.5)
    check(hub.Window.Tab.Name == "Main", "it moves to another tab")
    check(rowOf(fake, "Other") == nil, "no button")
    fake.Text(hub.Window.Find, "secret")
    fake.Step(1)
    check(rowOf(fake, "No setting matches") ~= nil, "not in the search")
    fake.Text(hub.Window.Find, "")
    other:Show(true)
    fake.Step(1)
    check(rowOf(fake, "Other") ~= nil, "back again")
end)

test("the top bar", function(fake, Emberpine)
    local hub, _, go = ready(fake, Emberpine)
    go()
    local head = hub.Window.Head
    local drag = fake.Hold(head, 500, 110)
    drag.Up()
    fake.Step(0.1)
    check(hub.Look.Place == nil, "a click saves no place")
    drag = fake.Hold(head, 500, 110)
    drag.Move(520, 120)
    drag.Up()
    check(hub.Look.Place ~= nil, "a move does")
end)

test("two menus and one key", function(fake, Emberpine)
    local first, box, go = ready(fake, Emberpine, "First")
    box:Keybind("Dash", { Default = "Q" })
    go()
    local _, other, start = ready(fake, Emberpine, "Second")
    local fly = other:Toggle("Fly", { Key = "F" })
    start()
    local button = fake.Find(function(object)
        return object:IsA("TextButton") and object.Text == "Q" and object:IsDescendantOf(first.Gui)
    end)
    fake.Click(button)
    fake.Step(0.1)
    fake.Press("F")
    fake.Step(0.1)
    check(first:Get("Dash") == "F" and fly.Value == false, "only the menu that asked hears it")
    fake.Press("F")
    check(fly.Value == true, "then keys work again")
end)

test("a text box that reports while typing", function(fake, Emberpine)
    local _, box, go = ready(fake, Emberpine)
    local log = {}
    box:Text("Name", {
        Live = true,
        Changed = function(value)
            table.insert(log, value)
        end,
    })
    go()
    local input
    for _, object in rowOf(fake, "Name").Parent:GetChildren() do
        input = object:IsA("TextBox") and object or input
    end
    fake.State[input].Focused = true
    input.Text = "a"
    input.Text = "ab"
    check(table.concat(log, ",") == "a,ab", table.concat(log, ","))
    fake.State[input].Focused = false
end)

test("a title added later", function(fake, Emberpine)
    local hub = Emberpine.new("Late")
    local plain = hub:Tab("Main"):Section()
    plain:Label("Hi")
    hub:Ready()
    fake.Step(1)
    plain:SetTitle("Now Named")
    fake.Step(0.5)
    check(seen(fake, rowOf(fake, "Now Named", "TextButton")), "it shows")
    local list = plain:List("Log", { Rows = 100 })
    for index = 1, 120 do
        list:Add(index)
    end
    check(#list.Lines == 100, "keeps as many as it shows")
end)

test("reset the side list spot", function(fake, Emberpine)
    local hub, _, go = ready(fake, Emberpine)
    go()
    hub:SetLook("Dock", { X = 20, Y = 300 })
    fake.Step(2)
    hub:Select("Settings")
    fake.Step(1)
    fake.Click(rowOf(fake, "Center", "TextButton"))
    fake.Step(2)
    check(hub.Look.Dock == nil and not fake.Files["Emberpine/Bugs/menu.json"]:find("Dock", 1, true), "saved")
end)

do
    test("loading a setup whose pick is not here", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        local names = { "Wolf", "Bear" }
        local pick = box:Pick("Target", {
            Values = function()
                return names
            end,
        })
        local mode = box:Choice("Mode", { Values = { "Easy", "Hard" } })
        go()
        pick:Set("Bear")
        hub.Config:Save("Boss")
        hub.Config:Save("Alpha")
        names = { "Wolf", "Fox" }
        pick:SetValues(names)
        pick:Set("Fox")
        mode:Set("Hard")
        fake.Step(2)
        hub.Config:Load("Boss")
        check(pick.Value ~= "Fox", "Fox belongs to the other setup, got " .. pick.Value)
        check(mode.Value == "Easy", "mode " .. mode.Value)
    end)

    test("choice", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        local mode = box:Choice("Mode", { Values = { "Easy", "Hard", "Old" } })
        go()
        mode:Set("Old")
        hub.Config:Save("Boss")
        hub.Config:Save("Alpha")
        mode:SetValues({ "Easy", "Hard" })
        mode:Set("Hard")
        fake.Step(2)
        hub.Config:Load("Boss")
        check(mode.Value == "Easy", "mode " .. mode.Value)
    end)

    test("late list", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        local pick = box:Pick("Target", { Values = {} })
        go()
        fake.Step(2)
        hub.Config:Save("Blank")
        pick:SetValues({ "Wolf", "Bear" })
        hub.Config:Save("Pack")
        pick:Set("Bear")
        fake.Step(2)
        fake.Files["Emberpine/Bugs/configs/Blank.json"] = fake.Files["Emberpine/Bugs/configs/Blank.json"]
        hub.Config:Load("Blank")
        check(pick.Value ~= "Bear", "got " .. pick.Value .. " " .. fake.Files["Emberpine/Bugs/configs/Blank.json"])
    end)

    test("a change made while loading is saved", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        local speed = box:Slider("Speed")
        local mode = box:Choice("Mode", {
            Values = { "Easy", "Hard" },
            Changed = function(v)
                speed:Set(v == "Hard" and 50 or 5)
            end,
        })
        go()
        mode:Set("Hard")
        speed:Set(70)
        fake.Step(2)
        hub.Config:Save("Two")
        hub.Config:Save("Three")
        mode:Set("Easy")
        fake.Step(2)
        hub.Config:Load("Two")
        fake.Step(3)
        check(speed.Value == 50, "sp " .. speed.Value)
        check(
            fake.Files["Emberpine/Bugs/configs/Two.json"]:find('"Speed",50', 1, true),
            "" .. hub.Config.State .. fake.Files["Emberpine/Bugs/configs/Two.json"]
        )
    end)

    test("the only tab hides", function(fake, Emberpine)
        local hub = Emberpine.new({ Title = "Bugs", Settings = false })
        local tab = hub:Tab("Main")
        tab:Section("Box"):Label("Secret")
        hub:Ready()
        fake.Step(1)
        check(seen(fake, rowOf(fake, "Secret")), "shown first")
        tab:Show(false)
        fake.Step(1)
        check(not seen(fake, rowOf(fake, "Secret")), "still shown")
    end)

    test("no tabs", function(fake, Emberpine)
        local hub = Emberpine.new("Bugs")
        fake.Step(3)
        local row = rowOf(fake, "Tooltips")
        check(row and seen(fake, row), "settings show")
    end)

    test("hidden first tab", function(fake, Emberpine)
        local hub = Emberpine.new("Bugs")
        hub:Tab("Main"):Show(false)
        fake.Step(3)
        local row = rowOf(fake, "Tooltips")
        check(row and seen(fake, row), "settings show")
    end)

    test("a module's own signal", function(fake, Emberpine)
        local _, box, go = ready(fake, Emberpine)
        local gone, off = false, nil
        local signal = {
            Connect = function()
                return {
                    Disconnect = function()
                        gone = true
                    end,
                }
            end,
        }
        local farm = box:Toggle("Farm", {
            Run = function(job)
                job:Connect(signal, function() end)
            end,
            Changed = function(on)
                off = not on
            end,
        })
        go()
        farm:Set(true)
        fake.Step(1)
        local ok, why = pcall(farm.Set, farm, false)
        check(ok, "" .. tostring(why))
        check(gone and off and farm.State == "off", "cleaned")
    end)

    test("number default", function(fake, Emberpine)
        local _, box, go = ready(fake, Emberpine)
        local pick = box:Dropdown("Amount", { Values = { 5, 10, 25 }, Default = 10 })
        local ch = box:Choice("Size", { Values = { 5, 10, 25 }, Default = 10 })
        go()
        check(pick.Value == "10" and ch.Value == "10", "" .. pick.Value .. ch.Value)
    end)

    test("turns itself back on", function(fake, Emberpine)
        local _, box, go = ready(fake, Emberpine)
        local again, farm = true, nil
        farm = box:Toggle("Farm", {
            Run = function(job)
                while job:Alive() do
                    job:Wait(1)
                end
                if again then
                    again = false
                    farm:Set(true)
                end
            end,
        })
        go()
        farm:Set(true)
        fake.Step(1)
        farm:Set(false)
        fake.Step(1)
        check(farm.Value == true and farm.State == "on", "" .. tostring(farm.Value) .. farm.State)
    end)

    test("save false late", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        box:Slider("Speed")
        go()
        hub:Set("Speed", 40)
        fake.Step(2)
        hub:Unload()
        hub, box, go = ready(fake, Emberpine)
        go()
        local s = box:Slider("Speed", { Save = false })
        fake.Step(1)
        check(s.Value == 0, "" .. s.Value)
    end)

    test("a full list keeps the newer pick", function(fake, Emberpine)
        local _, box, go = ready(fake, Emberpine)
        local u = box:Dropdown("Units", { Values = { "Archer", "Mage", "Tank" }, Many = true, Max = 2 })
        go()
        u:Set({ "Archer", "Mage" })
        u:SetValues({ "Archer", "Tank" })
        fake.Click(rowOf(fake, "Archer", "TextButton"))
        fake.Step(0.2)
        fake.Click(rowOf(fake, "Tank", "TextButton"))
        check(table.concat(u.Value, ",") == "Archer,Tank", "picked")
        u:SetValues({ "Archer", "Mage", "Tank" })
        check(u:Has("Tank"), "" .. table.concat(u.Value, ","))
    end)

    test("a name with no plain letters", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        local s = box:Slider("Speed")
        go()
        s:Set(5)
        fake.Step(2)
        hub:Set("Emberpine.Auto", false)
        s:Set(90)
        hub:Set("Emberpine.Name", "ферма")
        hub:Select("Settings")
        fake.Step(1)
        local before = fake.Files["Emberpine/Bugs/configs/Main.json"]
        fake.Click(rowOf(fake, "Save", "TextButton"))
        fake.Step(1)
        check(fake.Files["Emberpine/Bugs/configs/Main.json"] == before, "Main was overwritten")
    end)

    test("many with a missing name is saved", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        local u = box:Dropdown("Units", { Values = { "Archer", "Mage" }, Many = true })
        go()
        u:Set({ "Archer" })
        fake.Step(2)
        u:Set({ "Archer", "Healer" })
        fake.Step(2)
        hub:Unload()
        check(fake.Files["Emberpine/Bugs/configs/Main.json"]:find("Healer", 1, true), "lost")
    end)

    test("the theme that is already showing", function(fake, Emberpine)
        local a = Emberpine.new("One")
        a:Tab("Main")
        a:Ready()
        local b = Emberpine.new("Two")
        b:Tab("Main")
        b:Ready()
        fake.Step(1)
        b:Set("Emberpine.Theme", "Clay")
        fake.Step(2)
        check(a:Get("Emberpine.Theme") == "Clay", "one theme")
        a:Set("Emberpine.Theme", "Clay")
        fake.Step(2)
        check((fake.Files["Emberpine/One/menu.json"] or ""):find("Clay", 1, true), "" .. tostring(fake.Files["Emberpine/One/menu.json"]))
    end)

    test("a tab hides during a search", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        local other = hub:Tab("Other")
        other:Section("S"):Toggle("Secret")
        go()
        local find = fake.Find(function(o)
            return o:IsA("TextBox") and o.PlaceholderText == "Find a setting"
        end)
        fake.Text(find, "secret")
        fake.Step(1)
        check(seen(fake, rowOf(fake, "Secret")), "found")
        other:Show(false)
        fake.Step(1)
        local r = rowOf(fake, "Secret")
        check(not (r and seen(fake, r)), "still in the results")
    end)

    test("same words, now bad", function(fake, Emberpine)
        local hub, _, go = ready(fake, Emberpine)
        go()
        for i = 1, 4 do
            hub:Say("Fill " .. i, nil, nil, 5)
        end
        hub:Say("Gold", "low")
        hub:Say("Gold", "low", "bad")
        fake.Step(5.5)
        local t = hub.Toast
        local first
        for _, e in t.Shown do
            if e.Title == "Gold" then
                first = e
            end
        end
        check(first and first.Kind == "bad", "" .. tostring(first and first.Kind))
    end)

    test("a wrong value keeps the waiting pick", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        local names = { "Wolf", "Boss" }
        local pick = box:Pick("Target", {
            Values = function()
                return names
            end,
        })
        go()
        pick:Set("Boss")
        fake.Step(2)
        hub:Unload()
        names = { "Wolf" }
        hub, box, go = ready(fake, Emberpine)
        pick = box:Pick("Target", {
            Values = function()
                return names
            end,
        })
        go()
        check(pick:Set("Nope") == false, "refused")
        names = { "Wolf", "Boss" }
        pick:Reload()
        check(pick.Value == "Boss", "" .. pick.Value)
    end)

    test("a question asked as the switch goes off", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        local answer = "none"
        local farm = box:Toggle("Farm", {
            Run = function(job)
                while job:Alive() do
                    job:Wait(1)
                end
                answer = hub:Ask({ Title = "Sell now?" })
            end,
        })
        go()
        farm:Set(true)
        fake.Step(1)
        farm:Set(false)
        fake.Step(5)
        local yes = rowOf(fake, "Yes", "TextButton")
        if yes then
            fake.Click(yes)
            fake.Step(1)
        end
        check(answer ~= "none", "" .. tostring(answer))
    end)
end

do
    local function gripOf(fake, word)
        local grip
        for _, object in rowOf(fake, word).Parent.Parent:GetChildren() do
            grip = object:IsA("TextButton") and object or grip
        end
        return grip
    end

    local function swatchOf(fake, word)
        for _, object in rowOf(fake, word).Parent:GetChildren() do
            if object:IsA("TextButton") then
                return object
            end
        end
        return nil
    end

    test("an open palette follows the script", function(fake, Emberpine)
        local _, box, go = ready(fake, Emberpine)
        local color = box:Color("Tint", { Default = "#ff8800" })
        go()
        fake.Click(swatchOf(fake, "Tint"))
        fake.Step(0.1)
        color:Set("#0000ff")
        fake.Step(0.1)
        local hex = rowOf(fake, "#", "TextBox")
        check(hex.Text == "#0000ff", "the box shows " .. hex.Text)
        fake.Text(hex, hex.Text)
        check(color:Saved() == "#0000ff", "only clicking the box put back " .. color:Saved())
    end)

    test("a value set while its box is open is kept", function(fake, Emberpine)
        local _, box, go = ready(fake, Emberpine)
        local items = { box:Number("Gold", { Default = 5 }), box:Slider("Speed", { Default = 5 }), box:Text("Word", { Default = "5" }) }
        go()
        for _, item in items do
            local row = rowOf(fake, item.Text)
            local input
            for _, object in row.Parent:GetChildren() do
                input = object:IsA("TextBox") and object or input
            end
            fake.State[input].Focused = true
            input.Focused:Fire()
            item:Set(40)
            fake.State[input].Focused = false
            input.FocusLost:Fire(false)
            check(tostring(item.Value) == "40", item.Text .. " went back to " .. tostring(item.Value))
        end
    end)

    test("a hold button that goes away does not run", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        local runs = 0
        local wipe = box:Button("Wipe", {
            Confirm = true,
            Pressed = function()
                runs += 1
            end,
        })
        go()
        local button = rowOf(fake, "Wipe", "TextButton")
        local at = button.AbsolutePosition
        local drag = fake.Hold(button, at.X + 10, at.Y + 10)
        fake.Step(0.2)
        wipe:Show(false)
        fake.Step(1.5)
        drag.Up()
        check(runs == 0, "ran while hidden by the script")
        runs = 0
        wipe:Show(true)
        drag = fake.Hold(button, at.X + 10, at.Y + 10)
        fake.Step(0.2)
        fake.Press("RightControl")
        fake.Step(1.5)
        drag.Up()
        check(hub.Open == false and runs == 0, "ran while the menu was closed")
    end)

    test("a slider let go by closing the menu", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        local slider = box:Slider("Speed", { Default = 100 })
        go()
        local grip = gripOf(fake, "Speed")
        local at, size = grip.AbsolutePosition, grip.AbsoluteSize
        local drag = fake.Hold(grip, at.X + size.X - 14, at.Y + 5)
        fake.Press("RightControl")
        fake.Step(0.2)
        drag.Move(at.X, at.Y)
        check(not hub.Open and slider.Value == 100, "a hidden slider moved to " .. slider.Value)
        drag.Up()
    end)

    test("the side list is not in the corner after a hold", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        box:Toggle("Farm", { Default = true, Listed = true })
        box:Button("Close It", {
            Confirm = true,
            Pressed = function()
                hub:Toggle(false)
            end,
        })
        go()
        local button = rowOf(fake, "Close It", "TextButton")
        local at = button.AbsolutePosition
        local drag = fake.Hold(button, at.X + 10, at.Y + 10)
        fake.Step(1)
        drag.Up()
        fake.Step(3)
        local spot = hub.Dock.Frame.Position
        check(spot ~= nil and spot.X.Offset > 6, "side list was never placed, so it sits at 0, 0")
    end)

    test("a drag survives a color change", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        go()
        local head, frame = hub.Window.Head, hub.Window.Frame
        local drag = fake.Hold(head, 400, 100)
        drag.Move(450, 130)
        local x = frame.Position.X.Offset
        hub:Theme("Clay")
        fake.Step(0.1)
        drag.Up()
        fake.Step(2)
        check(frame.Position.X.Offset == x, ("dropped at %d, went back to %d"):format(x, frame.Position.X.Offset))
    end)

    test("a change made while a config loads is saved", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        local count = 0
        local total = box:Number("Total")
        local mode = box:Choice("Mode", { Values = { "A", "B" } })
        mode:On(function()
            count += 1
            total:Set(count)
        end)
        go()
        mode:Set("B")
        fake.Step(2)
        hub.Config:Save("Two")
        mode:Set("A")
        fake.Step(2)
        hub.Items["Emberpine.Config"]:Set("Main")
        fake.Step(3)
        local _, map = hub.Config:Unpack(hub.Config:Read(hub.Config:Path("Main")))
        check(map.Total == total.Value, ("menu %s, file %s, says %s"):format(total.Value, tostring(map.Total), hub.Config.State))
    end)

    test("nothing runs after a key unloads the menu", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        local late = {}
        box:Keybind("Panic", {
            Default = "P",
            Pressed = function()
                hub:Unload()
            end,
        })
        box:Keybind("Dash", {
            Default = "P",
            Pressed = function()
                table.insert(late, "pressed")
            end,
        })
        box:Keybind("Aim", {
            Default = "P",
            Hold = function(down)
                table.insert(late, "hold " .. tostring(down))
            end,
        })
        go()
        fake.Press("P")
        check(#late == 0, table.concat(late, ", "))
    end)

    test("a name with no usable letters", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        local speed = box:Slider("Speed", { Default = 1 })
        go()
        hub:Set("Emberpine.Auto", false)
        speed:Set(50)
        hub:Set("Emberpine.Name", "日本")
        hub:Find("Emberpine.Name")
        for _, item in hub.Order do
            if item.Text == "Save" then
                item.Options.Pressed()
            end
        end
        fake.Step(0.2)
        local _, map = hub.Config:Unpack(hub.Config:Read(hub.Config:Path("Main")))
        check(map.Speed == 1, "Main was written over with " .. tostring(map.Speed))
    end)

    test("copy log works", function(fake, Emberpine)
        local hub, _, go = ready(fake, Emberpine)
        go()
        hub:Select("Settings")
        fake.Step(1)
        hub:Log("something broke")
        fake.Click(rowOf(fake, "Copy Log", "TextButton"))
        fake.Step(0.1)
        check((fake.Clipboard or ""):find("something broke", 1, true) ~= nil, "copied")
        check(#hub.Logs == 1, "Copy Log itself failed: " .. tostring(hub.Logs[2]):sub(1, 90))
        check(rowOf(fake, "Copied") ~= nil, "it says so")
    end)

    test("a key row that hides stops listening", function(fake, Emberpine)
        local _, box, go = ready(fake, Emberpine)
        local key = box:Keybind("Dash", { Default = "Q" })
        go()
        fake.Click(rowOf(fake, "Q", "TextButton"))
        fake.Step(0.1)
        key:Show(false)
        fake.Step(1)
        fake.Press("W")
        check(key.Value == "Q", "hidden key became " .. key.Value)
    end)

    test("a waiting pick is saved", function(fake, Emberpine)
        local function make(values)
            local hub, box, go = ready(fake, Emberpine)
            local boss = box:Pick("Boss", { Values = values })
            go()
            return hub, boss
        end
        local hub, boss = make({ "Wolf", "Bear" })
        fake.Step(2)
        boss:Set("Dragon")
        fake.Step(3)
        check(boss:Saved() == "Dragon", "it waits for Dragon")
        hub:Unload()
        hub, boss = make({ "Wolf", "Bear", "Dragon" })
        check(boss.Value == "Dragon", "after a restart it is " .. boss.Value)
    end)

    test("search results of a tab that hides", function(fake, Emberpine)
        local hub, _, go = ready(fake, Emberpine)
        local vip = hub:Tab("Vip")
        vip:Section("Extra"):Toggle("Secret")
        go()
        hub.Window.Find.Text = "secret"
        fake.Step(0.5)
        check(seen(fake, rowOf(fake, "Secret")), "found")
        vip:Show(false)
        fake.Step(0.5)
        check(not seen(fake, rowOf(fake, "Secret")), "still there and clickable")
    end)

    test("touch mode follows the device", function(fake, Emberpine)
        local _, box, go = ready(fake, Emberpine)
        box:Toggle("Farm", { Key = "F" })
        go()
        fake.Input.TouchEnabled, fake.Input.MouseEnabled = true, false
        fake.Step(8)
        check(Emberpine.Test("screen").Touch == true, "the menu still thinks there is a mouse")
    end)
end

do
    test("Copy Log says it worked", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        box:Button("Boom", function()
            error("kaboom")
        end)
        go()
        fake.Click(rowOf(fake, "Boom", "TextButton"))
        hub:Select("Settings")
        fake.Step(10)
        local before = #hub.Logs
        fake.Click(rowOf(fake, "Copy Log", "TextButton"))
        fake.Step(1)
        check((fake.Clipboard or ""):find("kaboom", 1, true) ~= nil, "copied the log")
        check(rowOf(fake, "Copied") ~= nil, "says Copied")
        check(#hub.Logs == before, "no new error in the log: " .. tostring(hub.Logs[#hub.Logs]):match("^[^\n]*"))
    end)

    for name, make in
        {
            ["flat table row"] = function(box)
                box:Table({ "Mode", "Per min" }):Set({ "Hard", 17.9 })
            end,
            ["progress Max as text"] = function(box)
                box:Progress("Quest", { Max = "20" })
            end,
            ["SetMax as text"] = function(box)
                box:Progress("Quest"):SetMax("20")
            end,
            ["paragraph body list"] = function(box)
                box:Paragraph({ Title = "Notes", Body = { "a", "b" } })
            end,
            ["code body list"] = function(box)
                box:Code({ Body = { "a" } })
            end,
            ["image true"] = function(box)
                box:Image(true)
            end,
            ["slider unit true"] = function(box)
                box:Slider("Speed", { Unit = true })
            end,
            ["graph height text"] = function(box)
                box:Graph("Gold", { Height = "tall" })
            end,
            ["list rows text"] = function(box)
                box:List("Log", { Rows = "many" })
            end,
        }
    do
        test("one wrong value does not stop the menu: " .. name, function(fake, Emberpine)
            local hub = Emberpine.new("Bad")
            local box = hub:Tab("Main"):Section("Box")
            local ran = 0
            box:Toggle("Farm", {
                Default = true,
                Run = function(job)
                    ran += 1
                    while job:Alive() do
                        job:Wait(1)
                    end
                end,
            })
            local ok, problem = pcall(make, box)
            check(ok or tostring(problem):find("Emberpine:", 1, true) ~= nil, "clear error: " .. tostring(problem))
            fake.Step(3)
            check(hub.Started, "the menu started")
            check(ran == 1, "the switch that is on runs")
            check(pcall(hub.Theme, hub, "Clay"), "the theme can change")
            check(#fake.Errors == 0, "loose error: " .. tostring(fake.Errors[1]))
            table.clear(fake.Errors)
        end)
    end

    test("wrong kinds of limits get a clear error", function(fake, Emberpine)
        local _, box, go = ready(fake, Emberpine)
        go()
        for name, run in
            {
                ["number Min over Max"] = function()
                    box:Number("Keep", { Min = 10, Max = 5 }):Set(7)
                end,
                ["number Max text"] = function()
                    box:Number("Keep 2", { Max = "lots" }):Set(7)
                end,
                ["text Max text"] = function()
                    box:Text("Name", { Max = "20" }):Set("Bob")
                end,
                ["SetValues nil"] = function()
                    box:Dropdown("Map", { Values = { "A" } }):SetValues(nil)
                end,
                ["graph Set number"] = function()
                    box:Graph("Gold"):Set(5)
                end,
                ["Markdown nil"] = function()
                    box:Markdown(nil)
                end,
                ["tab icon true"] = function()
                    Emberpine.new("Icons"):Tab("Main", true)
                end,
            }
        do
            local ok, problem = pcall(run)
            check(ok or tostring(problem):find("Emberpine:", 1, true) ~= nil, name .. ": " .. tostring(problem))
        end
    end)

    test("SetValues with a function does not freeze", function(fake, Emberpine)
        local _, box = ready(fake, Emberpine)
        local calls = 0
        local function source()
            calls += 1
            assert(calls < 500, "asked 500 times, the game would freeze")
            return { "Wolf", "Bear" }
        end
        local enemy = box:Dropdown("Enemy", { Values = { "Wolf" } })
        local ok, problem = pcall(enemy.SetValues, enemy, source)
        check(ok or not tostring(problem):find("freeze", 1, true), "dropdown: " .. tostring(problem))
        calls = 0
        local log = box:List("Log")
        ok, problem = pcall(log.Set, log, source)
        check(ok or not tostring(problem):find("freeze", 1, true), "list: " .. tostring(problem))
    end)

    test("a list with number values keeps its Default", function(fake, Emberpine)
        local _, box = ready(fake, Emberpine)
        check(box:Dropdown("Amount", { Values = { 10, 20, 30 }, Default = 20 }).Value == "20", "dropdown starts at 20")
        check(box:Choice("Times", { Values = { 5, 10, 15 }, Default = 10 }).Value == "10", "choice starts at 10")
        check(box:Dropdown("Order", { Values = { 3, 2, 1 }, Default = 1 }).Value == "1", "1 is not the first entry")
        local many = box:Dropdown("Sizes", { Values = { 5, 10 }, Many = true, Default = { 10 } })
        check(many:Has(10), "Has works with the number it was given")
    end)

    test("errors in Values, Find, Check and job:Connect are in the log", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        local signal = fake.Signal()
        box:Dropdown("Mobs", {
            Values = function()
                error("valueboom")
            end,
        })
        box:Toggle("Farm", {
            Default = true,
            Run = function(job)
                job:Connect(signal, function()
                    error("connectboom")
                end)
            end,
        })
        hub:Attach({
            Find = function()
                error("findboom")
            end,
        })
        go()
        signal:Fire()
        fake.Env.task.spawn(function()
            hub:Key({
                Check = function()
                    error("checkboom")
                end,
            })
        end)
        fake.Text(
            fake.Find(function(object)
                return object:IsA("TextBox") and object.PlaceholderText == "Paste your key here"
            end),
            "abc"
        )
        fake.Click(rowOf(fake, "Check Key", "TextButton"))
        fake.Step(1)
        local all = table.concat(hub.Logs, "\n")
        for _, word in { "valueboom", "connectboom", "findboom", "checkboom" } do
            check(all:find(word, 1, true) ~= nil, word)
        end
        check(#fake.Errors == 0, "loose error: " .. tostring(fake.Errors[1]))
        table.clear(fake.Errors)
    end)

    test("two scripts with different names stay apart", function(fake, Emberpine)
        local first, second = Emberpine.new("Фарм Hub"), Emberpine.new("Магазин Hub")
        check(first.Id ~= second.Id and not first.Closed, "titles in other alphabets: both are " .. second.Id)
        local long = "UltimateAutoFarmHubForEveryGame1"
        first = Emberpine.new({ Title = "Long", Id = long .. 1234 })
        second = Emberpine.new({ Title = "Long", Id = long .. 5678 })
        check(first.Id ~= second.Id and not first.Closed, "long Id with a PlaceId: both are " .. second.Id)
    end)

    test("Tip shows on display controls", function(fake, Emberpine)
        local _, box, go = ready(fake, Emberpine)
        local makes = {
            Label = { Text = "Kind Label", Tip = "Hint Label" },
            Paragraph = { Title = "Kind Paragraph", Body = "b", Tip = "Hint Paragraph" },
            Stats = { Names = { "Kind Stats" }, Tip = "Hint Stats" },
            Table = { Columns = { "Kind Table" }, Tip = "Hint Table" },
            List = { Empty = "Kind List", Tip = "Hint List" },
            Progress = { Text = "Kind Progress", Tip = "Hint Progress" },
        }
        for kind, options in makes do
            box[kind](box, options)
        end
        go()
        for kind in makes do
            local object = rowOf(fake, "Kind " .. kind)
            while object and object ~= fake.Holder do
                if object:IsA("GuiObject") then
                    object.MouseEnter:Fire()
                    fake.Step(0.5)
                    if rowOf(fake, "Hint " .. kind) then
                        break
                    end
                end
                object = object.Parent
            end
            check(rowOf(fake, "Hint " .. kind) ~= nil, kind .. " has no tooltip and no warning")
        end
    end)

    test("Players takes a function", function(fake, Emberpine)
        local _, box, go = ready(fake, Emberpine)
        local who
        box:Players("People", function(player)
            who = player.Name
        end)
        go()
        local button = rowOf(fake, "Pick", "TextButton")
        if button then
            fake.Click(button)
        end
        check(who == "bob", "no button, " .. tostring(fake.Warnings[1]))
    end)

    test("Empty on a dropdown with Many", function(fake, Emberpine)
        local _, box, go = ready(fake, Emberpine)
        box:Dropdown("Crates", { Values = { "Gold" }, Many = true, Empty = "Pick some" })
        go()
        check(rowOf(fake, "Pick some", "TextButton") ~= nil, "shows None instead")
    end)

    test("display controls inside a switch", function(fake, Emberpine)
        local _, box = ready(fake, Emberpine)
        local farm = box:Toggle("Farm")
        for _, kind in { "Progress", "Paragraph", "List", "Divider", "Stats" } do
            local ok, problem = pcall(function()
                return farm[kind](farm, kind == "Stats" and { "Wins" } or "Name")
            end)
            check(ok or tostring(problem):find("Emberpine:", 1, true) ~= nil, kind .. ": " .. tostring(problem))
        end
    end)

    test("rows given to a table are shown", function(fake, Emberpine)
        local _, box, go = ready(fake, Emberpine)
        box:Table({ Columns = { "Mode", "Rate" }, Rows = { { "Nightmare", 3 } } })
        go()
        check(rowOf(fake, "Nightmare") ~= nil or #fake.Warnings > 0, "Rows is dropped without a word")
    end)

    test("a wrong icon name in Image is suggested", function(fake, Emberpine)
        local _, box, go = ready(fake, Emberpine)
        box:Image("swordz")
        go()
        check((fake.Warnings[1] or ""):find("sword", 1, true) ~= nil, fake.Warnings[1] or "no warning")
    end)
end

do
    test("copy log", function(fake, Emberpine)
        local hub, _, go = ready(fake, Emberpine)
        go()
        hub:Log("something broke")
        hub:Select("Settings")
        fake.Step(1)
        fake.Click(rowOf(fake, "Copy Log", "TextButton"))
        fake.Step(0.2)
        check((fake.Clipboard or ""):find("something broke", 1, true) ~= nil, "the log is copied")
        check(rowOf(fake, "That did not work") == nil, "it does not say it failed")
    end)

    test("rich text closes in order", function(_, Emberpine)
        local Util = Emberpine.Test("util")
        for _, text in { "***Wow***", "**bold and *both***", "*slant **both***", "**Bold**, *slanted* and `code`" } do
            local open, fine, made = {}, true, Util.Markdown(text)
            for slash, name in made:gmatch("<(/?)(%a+)[^>]*>") do
                if slash == "" then
                    table.insert(open, name)
                elseif table.remove(open) ~= name then
                    fine = false
                end
            end
            check(fine and #open == 0, text .. " -> " .. made)
        end
    end)

    test("one bad byte does not stop saving", function(fake, Emberpine)
        local _, box, go = ready(fake, Emberpine)
        local speed = box:Slider("Speed", { Min = 1, Max = 50 })
        local mob = box:Dropdown("Mob", { Values = { "Wolf", ("Drag\u{f3}n"):sub(1, 5) } })
        go()
        mob:Set(("Drag\u{f3}n"):sub(1, 5))
        speed:Set(20)
        fake.Step(3)
        check((fake.Files["Emberpine/Bugs/configs/Main.json"] or ""):find("20", 1, true) ~= nil, "Speed is saved")
    end)

    test("a finger that slides onto a control", function(fake, Emberpine)
        local _, box, go = ready(fake, Emberpine)
        local speed = box:Slider("Speed", { Min = 0, Max = 100 })
        local ran = 0
        box:Button("Reset", {
            Confirm = true,
            Pressed = function()
                ran += 1
            end,
        })
        go()
        local grip
        for _, object in rowOf(fake, "Speed").Parent.Parent:GetChildren() do
            grip = object:IsA("TextButton") and object or grip
        end
        local spot, size = grip.AbsolutePosition, grip.AbsoluteSize
        local finger = {
            KeyCode = { Name = "Unknown" },
            Position = fake.Env.Vector3.new(spot.X + size.X / 2, spot.Y),
            UserInputState = fake.Env.Enum.UserInputState.Change,
            UserInputType = fake.Env.Enum.UserInputType.Touch,
        }
        grip.InputBegan:Fire(finger)
        fake.Input.InputEnded:Fire(finger, true)
        check(speed.Value == 0, "the slider stays, " .. speed.Value)
        rowOf(fake, "Reset", "TextButton").InputBegan:Fire(finger)
        fake.Step(1)
        fake.Input.InputEnded:Fire(finger, true)
        check(ran == 0, "the hold button does not run")
    end)

    test("typing in the game chat", function(fake, Emberpine)
        local hub, _, go = ready(fake, Emberpine, { Title = "Bugs", OpenKey = "M" })
        go()
        fake.Services.TextChatService.ChatInputBarConfiguration.IsFocused = true
        fake.Input.InputBegan:Fire({
            KeyCode = fake.Env.Enum.KeyCode.M,
            Position = fake.Env.Vector3.new(),
            UserInputType = fake.Env.Enum.UserInputType.Keyboard,
        }, true)
        fake.Step(0.1)
        check(hub.Open == true, "the menu does not flip while chatting")
    end)

    test("the game chat says typing after typing ended", function(fake, Emberpine)
        local hub, _, go = ready(fake, Emberpine, { Title = "Bugs", OpenKey = "M" })
        go()
        local chat, box = fake.Env.Instance.new("ScreenGui"), fake.Env.Instance.new("TextBox")
        chat.Name = "ExperienceChat"
        box.Parent = chat
        chat.Parent = fake.Services.CoreGui
        fake.Services.TextChatService.ChatInputBarConfiguration.IsFocused = true
        fake.Press("M")
        check(hub.Open == false, "the key still closes the menu")
        fake.Press("M")
        check(hub.Open == true, "the key still opens the menu")
        fake.State[box].Focused = true
        fake.Press("M")
        check(hub.Open == true, "the menu does not flip while really typing")
    end)

    test("the gui size comes a frame later", function(fake, Emberpine)
        local hub, _, go = ready(fake, Emberpine)
        go()
        fake.Lag = true
        fake.Resize(700, 400)
        fake.Step(10)
        local frame = fake.Find(function(object)
            return object.Name == "Window"
        end)
        check(
            frame.Size.X.Offset <= 700 and frame.Size.Y.Offset <= 400,
            ("fits the new screen, %d x %d"):format(frame.Size.X.Offset, frame.Size.Y.Offset)
        )
        check(hub.Open, "open")
    end)

    test("a mouse is plugged in", function(fake, Emberpine)
        fake.Input.TouchEnabled, fake.Input.MouseEnabled = true, false
        local _, box, go = ready(fake, Emberpine)
        box:Toggle("Fly", { Key = "F" })
        go()
        check(rowOf(fake, "F", "TextButton") == nil, "touch")
        local before = fake.Find(function(object)
            return object.Name == "Window"
        end)
        fake.Input.MouseEnabled = true
        fake.Step(5)
        local key = fake.Find(function(object)
            return object:IsA("TextButton") and object.Text == "F"
        end)
        check(before and key ~= nil, "the key button shows")
    end)

    test("a tip does not outlive its row", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        local fly = box:Toggle("Fly", { Tip = "Goes up." })
        go()
        rowOf(fake, "Fly").Parent.MouseEnter:Fire(0, 0)
        fake.Step(0.1)
        fly:Show(false)
        fake.Step(1)
        check(rowOf(fake, "Goes up.") == nil, "no tip for a hidden control")
        check(hub.Open, "open")
    end)
end

do
    test("the first tab opens after a key screen", function(fake, Emberpine)
        local hub = Emberpine.new("Keyed")
        local good
        fake.Env.task.spawn(function()
            good = hub:Key({
                Check = function(key)
                    return key == "1234"
                end,
            })
            if good then
                hub:Tab("Farm"):Section("Box"):Toggle("Fly")
            end
        end)
        fake.Step(5)
        local input = fake.Find(function(object)
            return object:IsA("TextBox") and object.PlaceholderText == "Paste your key here"
        end)
        input.Text = "1234"
        fake.Click(rowOf(fake, "Check Key", "TextButton"))
        fake.Step(1)
        check(good == true, "key taken")
        local row = rowOf(fake, "Fly")
        check(row and seen(fake, row), "Farm is the open tab, not Settings")
    end)

    test("the first tab opens when it comes after a wait", function(fake, Emberpine)
        local hub = Emberpine.new("Slow")
        fake.Step(2)
        hub:Tab("Farm"):Section("Box"):Toggle("Fly")
        fake.Step(1)
        local row = rowOf(fake, "Fly")
        check(row and seen(fake, row), "Farm is the open tab, not Settings")
    end)

    test("Set takes lines like Body does", function(fake, Emberpine)
        local _, box, go = ready(fake, Emberpine)
        local note = box:Paragraph({ Title = "Notes", Body = { "a", "b" } })
        local code = box:Code({ Body = { "x" } })
        go()
        note:Set({ "c", "d" })
        code:Set({ "y", "z" })
        fake.Step(0.1)
        check(rowOf(fake, "c\nd") ~= nil, "paragraph")
        check(rowOf(fake, "y\nz", "TextButton") ~= nil, "code")
    end)

    test("a question from a job:Connect handler closes with the switch", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        local signal = fake.Input.WindowFocusReleased
        local answer = "none"
        local trade = box:Toggle("Trade", {
            Run = function(job)
                job:Connect(signal, function()
                    answer = hub:Ask("Take the trade?")
                end)
            end,
        })
        go()
        trade:Set(true)
        fake.Step(0.1)
        signal:Fire()
        fake.Step(0.1)
        check(rowOf(fake, "Take the trade?") ~= nil, "asked")
        trade:Set(false)
        fake.Step(5)
        check(rowOf(fake, "Take the trade?") == nil, "question is gone")
        check(answer == nil, "no answer, " .. tostring(answer))
    end)
end

do
    local function sample(fake, x, y)
        local screen = fake.Env.Instance.new("ScreenGui")
        screen.Parent = fake.Env.game
        local box = fake.Env.Instance.new("Frame")
        box.Position = fake.Env.UDim2.fromOffset(x or 300, y or 100)
        box.Size = fake.Env.UDim2.fromOffset(300, 300)
        box.Parent = screen
        return box, screen
    end

    local function panelOf(fake, title)
        local label = fake.Find(function(object)
            return object:IsA("TextLabel") and object.Text == title
        end)
        return label and label.Parent
    end

    local function pageShown(fake, word)
        local row = rowOf(fake, word)
        return row ~= nil and seen(fake, row)
    end

    test("a key screen first, then the tabs", function(fake, Emberpine)
        local hub = Emberpine.new({ Title = "Keyed", Id = "Keyed" })
        fake.Env.task.spawn(function()
            hub:Key({
                Check = function(key)
                    return key == "good"
                end,
            })
            hub:Tab("Farm"):Section("Box"):Toggle("Auto Farm")
        end)
        fake.Step(5)
        fake.Text(
            fake.Find(function(object)
                return object:IsA("TextBox") and object.PlaceholderText == "Paste your key here"
            end),
            "good"
        )
        fake.Click(rowOf(fake, "Check Key", "TextButton"))
        fake.Step(2)
        check(pageShown(fake, "Auto Farm"), "the menu opens on the script's own tab, but it is on " .. hub.Window.Tab.Name)
    end)

    test("a game window that slides off the screen", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        box:Toggle("Buy")
        go()
        local shop = sample(fake)
        hub:Attach({ To = shop, Title = "Helper" }):Show("Buy")
        fake.Step(1)
        check(panelOf(fake, "Helper").Visible, "shown")
        shop.Position = fake.Env.UDim2.fromOffset(300, 1500)
        local changed = fake.State[shop].Changed.AbsolutePosition
        changed:Fire()
        fake.Step(1)
        check(not panelOf(fake, "Helper").Visible, "hidden once the window is off the screen")
    end)

    test("live parts in a panel while the menu is hidden", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        local bob = { Name = "bob", DisplayName = "Bob", UserId = 2 }
        fake.Services.Players.GetPlayers = function(self)
            return { self.LocalPlayer, bob }
        end
        local function body(x)
            return {
                PrimaryPart = true,
                GetPivot = function()
                    return { Position = fake.Env.Vector3.new(x(), 0, 0) }
                end,
            }
        end
        local far = 10
        fake.Services.Players.LocalPlayer.Character = body(function()
            return 0
        end)
        bob.Character = body(function()
            return far
        end)
        local list = box:Players("People", function() end)
        local model = fake.Env.Instance.new("Model")
        local view = box:Viewport(model, { Spin = true })
        go()
        local panel = hub:Attach({ To = sample(fake), Title = "Helper" })
        panel:Show(list)
        panel:Show(view)
        fake.Step(1)
        hub:Toggle(false)
        fake.Step(1)
        local frame = panelOf(fake, "Helper")
        local name, camera
        for _, object in frame:GetDescendants() do
            if object:IsA("TextLabel") and object.Text:find("^Bob") then
                name = object
            elseif object.ClassName == "Camera" then
                camera = object
            end
        end
        check(name.Text:find("10 studs") ~= nil, "first " .. name.Text)
        far = 90
        fake.Step(3)
        check(name.Text:find("90 studs") ~= nil, "distance keeps moving in the panel, got " .. name.Text)
        local before = camera.CFrame
        fake.Services.RunService.Heartbeat:Fire(0.1)
        check(camera.CFrame ~= before, "the model turns in the panel, menu hidden")
        hub:Toggle(true)
        fake.Step(1)
        before = camera.CFrame
        fake.Services.RunService.Heartbeat:Fire(0.1)
        check(camera.CFrame ~= before, "the model turns in the panel, menu open")
    end)

    test("a page badge", function(fake, Emberpine)
        local hub, _, go = ready(fake, Emberpine)
        local page = hub.Tabs[1]:Page("Extra")
        page:Section("More"):Toggle("Rare")
        page:SetBadge("new")
        go()
        check(fake.Find(function(object)
            return (object:IsA("TextLabel") or object:IsA("TextButton")) and (object.Text or ""):find("new", 1, true) ~= nil
        end) ~= nil, "the badge is drawn somewhere")
    end)

    test("a range that arrives after the save is loaded", function(fake, Emberpine)
        local function make()
            local hub, box, go = ready(fake, Emberpine)
            local bag = box:Slider("Bag Size", { Min = 1, Max = 50 })
            go()
            bag:SetRange(1, 250)
            return hub, bag
        end
        local hub, bag = make()
        bag:Set(200)
        fake.Step(3)
        hub:Unload()
        hub, bag = make()
        check(bag.Value == 200, "kept, got " .. bag.Value)
    end)

    test("choices that arrive after the save is loaded", function(fake, Emberpine)
        local function make()
            local hub, box, go = ready(fake, Emberpine)
            local mode = box:Choice("Mode", { Values = { "Loading" } })
            go()
            mode:SetValues({ "Easy", "Hard" })
            return hub, mode
        end
        local hub, mode = make()
        mode:Set("Hard")
        fake.Step(3)
        hub:Unload()
        hub, mode = make()
        check(mode.Value == "Hard", "kept, got " .. mode.Value)
    end)

    test("loading an old config with a changed control", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        local speed = box:Dropdown("Speed", { Values = { "Slow", "Fast" } })
        go()
        speed:Set("Fast")
        hub.Config:Save("Old")
        hub:Unload()
        hub, box, go = ready(fake, Emberpine)
        speed = box:Slider("Speed", { Min = 1, Max = 100, Default = 10 })
        go()
        speed:Set(77)
        fake.Step(2)
        check(hub.Config:Load("Old"), "loads")
        check(speed.Value == 10, "a value that does not fit gives the default, got " .. speed.Value)
    end)

    test("a window made again", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        box:Dropdown("Item", { Values = { "Egg", "Hat" } })
        go()
        local shop = sample(fake)
        hub:Attach({
            Title = "Helper",
            Find = function()
                return shop
            end,
        }):Show("Item")
        fake.Step(1)
        hub:Toggle(false)
        fake.Step(1)
        for _ = 1, 5 do
            local old = shop
            shop = nil
            old:Destroy()
            fake.Step(0.2)
            check(not panelOf(fake, "Helper").Visible, "hides")
            shop = sample(fake)
            fake.Step(2.1)
            check(panelOf(fake, "Helper").Visible, "comes back")
        end
        for _, object in panelOf(fake, "Helper"):GetDescendants() do
            if object:IsA("TextButton") and object.Text == "Egg" then
                fake.Click(object)
                break
            end
        end
        fake.Step(0.3)
        local hat = rowOf(fake, "Hat", "TextButton")
        check(hat ~= nil, "opens with the menu hidden")
        fake.Click(hat)
        check(hub:Get("Item") == "Hat", "picked")
    end)

    test("two questions at once", function(fake, Emberpine)
        local hub, _, go = ready(fake, Emberpine, { Title = "Two", StartHidden = true })
        local got = {}
        for index, word in { "A", "B" } do
            fake.Env.task.spawn(function()
                got[index] = { hub:Ask({ Title = word, Yes = word .. "yes", No = word .. "no", Input = "x" }) }
            end)
        end
        go()
        fake.Click(rowOf(fake, "Byes", "TextButton"))
        fake.Step(0.1)
        check(got[1] == nil and got[2][1] == "Byes" and got[2][2] == "", "second only")
        fake.Click(rowOf(fake, "Ano", "TextButton"))
        fake.Step(0.1)
        check(got[1][1] == "Ano", "first")
    end)

    test("many runs leave nothing", function(fake, Emberpine)
        local count
        for run = 1, 6 do
            local hub, box, go = ready(fake, Emberpine)
            for index = 1, 30 do
                box:Toggle("<b>T</b> &amp; " .. index, { Key = "F" })
            end
            hub:Attach({ To = sample(fake), Title = "H" }):Show(hub.Order[#hub.Order - 1])
            fake.Env.task.spawn(function()
                hub:Ask("Sure?")
            end)
            go()
            if run == 3 then
                count = #fake.Holder:GetChildren()
            end
        end
        check(#fake.Holder:GetChildren() == count, "one menu left")
    end)

    test("joins and leaves", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        box:Players("People", function() end)
        go()
        local amy = { Name = "amy", DisplayName = "<Amy>", UserId = 5 }
        fake.Services.Players.PlayerAdded:Fire(amy)
        check(rowOf(fake, "&lt;Amy&gt;") ~= nil, "joined")
        fake.Services.Players.PlayerRemoving:Fire(amy)
        check(rowOf(fake, "&lt;Amy&gt;") == nil, "left")
        check(hub.Open, "open")
    end)

    test("a tall panel on a phone", function(fake, Emberpine)
        fake.Input.TouchEnabled, fake.Input.MouseEnabled = true, false
        fake.Resize(740, 360)
        local hub, box, go = ready(fake, Emberpine)
        local panel = hub:Attach({ To = sample(fake, 20, 20), Title = "Helper" })
        for index = 1, 10 do
            panel:Show(box:Toggle("Buy " .. index))
        end
        go()
        fake.Step(1)
        local frame = panelOf(fake, "Helper")
        local last
        for _, object in frame:GetDescendants() do
            if object:IsA("TextLabel") and object.Text == "Buy 10" then
                last = object
            end
        end
        check(frame.Visible and last ~= nil, "drawn")
        local high = 40 + 10 * last.Parent.Size.Y.Offset
        check(
            high <= 360 or last:FindFirstAncestorWhichIsA("ScrollingFrame") ~= nil,
            "rows need " .. high .. " of 360 pixels and cannot be scrolled"
        )
    end)

    test("two copies of the library", function(fake, Emberpine)
        local other = load(fake)
        local a = ready(fake, Emberpine, "One")
        local b, box, go = ready(fake, other, "Two")
        local fly = box:Toggle("Fly", { Key = "F" })
        go()
        fake.Press("F")
        check(fly.Value == true and not a.Closed and not b.Closed, "both live")
        local again = ready(fake, Emberpine, "Two")
        check(b.Closed and not again.Closed and not a.Closed, "the same name is replaced across copies")
        check(fly.Value == false, "off")
    end)

    test("slow, big, searched and on a phone", function(fake, Emberpine)
        for pass = 1, 2 do
            if pass == 2 then
                fake.Input.TouchEnabled, fake.Input.MouseEnabled = true, false
                fake.Resize(375, 667)
            end
            local hub = Emberpine.new("Big")
            local wrong = 0
            for tab = 1, 20 do
                local page = hub:Tab("Tab " .. tab, "star")
                local box = page:Section("Box <b>" .. tab)
                for index = 1, 15 do
                    local item = box:Slider(("S%d_%d"):format(tab, index))
                    if pass == 1 then
                        item:Set(tab + index)
                    elseif tab > 1 and item.Value ~= tab + index then
                        wrong += 1
                    end
                end
                fake.Step(0.7)
            end
            check(wrong == 0, wrong .. " lost")
            hub.Tabs[20]:Section("Fold", "Left", { Closed = true }):Toggle("Rocket \u{1F680} &amp;", { Tip = "Goes <up>" })
            fake.Step(2)
            for _, word in { "goes <up>", "ROCKET", "\u{1F680}", "fold", "%d", "s7_3" } do
                hub.Window:Search(word)
                fake.Step(0.5)
                local hit = word == "s7_3" and "S7_3" or "Rocket"
                local found = fake.Find(function(object)
                    return object:IsA("TextLabel") and object.Text:find(hit, 1, true) == 1 and seen(fake, object)
                end)
                check((found ~= nil) == (word ~= "%d"), "search " .. word)
            end
            hub.Window:Search("")
            local page = hub.Tabs[2]:Page("Deep")
            page:Section("Low"):Toggle("Hidden One")
            hub:Select(page)
            fake.Step(1)
            check(pageShown(fake, "Hidden One"), "page opens")
            page:Show(false)
            fake.Step(1)
            check(not pageShown(fake, "Hidden One") and pageShown(fake, "S2_1"), "page hides")
            hub.Tabs[2]:Show(false)
            fake.Step(1)
            check(pageShown(fake, "S1_1"), "falls back")
            fake.Step(2)
            hub:Unload()
        end
    end)
end

do
    test("Run starts again after its own events are disconnected", function(fake, Emberpine)
        local _, box, go = ready(fake, Emberpine)
        local signal, rounds = fake.Signal(), 0
        box:Toggle("Farm", {
            Default = true,
            Run = function(job)
                rounds += 1
                local link = job:Connect(signal, function() end)
                job:Wait(1)
                link:Disconnect()
            end,
        })
        go()
        fake.Step(10)
        check(rounds > 2, "ran " .. rounds .. " times")
    end)

    test("progress of 0 out of 0", function(fake, Emberpine)
        local _, box, go = ready(fake, Emberpine)
        local load = box:Progress("Load")
        go()
        load:Set(0 / 0 * 100)
        check(rowOf(fake, "0%") ~= nil and rowOf(fake, "nan") == nil and rowOf(fake, "-nan") == nil, "shows 0%")
    end)

    test("a second menu changed the theme", function(fake, Emberpine)
        local first = Emberpine.new("A")
        first:Tab("T")
        first:Ready()
        local second = Emberpine.new("B")
        second:Tab("T")
        second:Ready()
        fake.Step(1)
        second:Theme("Black")
        fake.Step(1)
        first:Set("Emberpine.Tips", false)
        fake.Step(1)
        check(first:Get("Emberpine.Theme") == "Black", "the picker still shows it, " .. first:Get("Emberpine.Theme"))
        first:Set("Emberpine.Accent", "#00ff00")
        fake.Step(1)
        check(Emberpine.Test("theme").Name == "Black", "a color keeps the theme, " .. Emberpine.Test("theme").Name)
    end)

    test("Attach and Badge after the menu is gone", function(fake, Emberpine)
        local hub, _, go = ready(fake, Emberpine)
        go()
        hub:Unload()
        fake.Step(5)
        local gui = fake.Env.Instance.new("ScreenGui")
        local button = fake.Env.Instance.new("TextButton")
        button.Parent = gui
        local looks, links = 0, fake.Links
        hub:Attach({
            Find = function()
                looks += 1
            end,
        })
        hub:Badge(button, "3"):Set("4")
        fake.Step(60)
        check(looks <= 1, "Find ran " .. looks .. " times")
        check(fake.Pending() == 0 and fake.Links == links, fake.Pending() .. " threads, " .. fake.Links - links .. " events")
    end)

    test("using up a copy of the picks", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        local given
        local crates = box:Dropdown("Crates", {
            Values = { "Gold", "Steel", "Void" },
            Many = true,
            Default = { "Gold" },
            Changed = function(list)
                given = list
            end,
        })
        go()
        local todo = crates.Value
        table.remove(todo, 1)
        check(crates:Has("Gold"), "the pick is still there")
        crates:Set({ "Gold", "Steel" })
        table.clear(given)
        table.clear(hub:Get("Crates"))
        check(#crates.Value == 2, "both picks are still there, " .. #crates.Value)
    end)
end

test("a slider's box takes the text it shows", function(fake, Emberpine)
    local _, box, go = ready(fake, Emberpine)
    local delay = box:Slider("Delay", { Min = 0, Max = 100000, Default = 10, Unit = " seconds" })
    go()
    local input = rowOf(fake, "10 seconds", "TextBox")
    fake.Text(input, "25 seconds")
    check(delay.Value == 25, "25 seconds gave " .. delay.Value)
    fake.Text(input, "5k")
    check(delay.Value == 5000, "5k gave " .. delay.Value)
    fake.Text(input, "1,500")
    check(delay.Value == 1500, "1,500 gave " .. delay.Value)
end)

do
    local function oldScript(Emberpine, title)
        local library, saves = Emberpine.Obsidian()
        local window = library:CreateWindow({ Title = title or "Old Hub" })
        local tab = window:AddTab("Main")
        return library, tab:AddLeftGroupbox("Box"), saves
    end

    test("obsidian keybinds while typing in the game chat", function(fake, Emberpine)
        local library, box = oldScript(Emberpine)
        box:AddToggle("Fly", { Text = "Fly" }):AddKeyPicker("FlyKey", { Default = "F", SyncToggleState = true })
        fake.Step(1)
        fake.Services.TextChatService.ChatInputBarConfiguration.IsFocused = true
        fake.Press("F")
        check(library.Toggles.Fly.Value == false, "typing f in chat turns Fly on")
    end)

    test("obsidian titles without latin letters", function(_, Emberpine)
        local first = oldScript(Emberpine, "最强脚本")
        oldScript(Emberpine, "自动农场")
        check(not first.Unloaded, "another script closed the first one")
    end)

    test("obsidian switching a key to Hold", function(fake, Emberpine)
        local library, box, saves = oldScript(Emberpine)
        box:AddToggle("Aim", { Text = "Aim" }):AddKeyPicker("AimKey", { Default = "E", SyncToggleState = true })
        fake.Step(1)
        fake.Press("E")
        library.Options.AimKey.Item:SetMode("Hold")
        fake.Step(1)
        check(library.Options.AimKey:GetState() == false and library.Toggles.Aim.Value == false, "Aim stays on with the key up (menu)")
        saves:SetLibrary(library)
        saves:LoadJSON(
            '{"objects":[{"type":"Toggle","idx":"Aim","value":true},{"type":"KeyPicker","idx":"AimKey","key":"E","mode":"Hold","modifiers":[],"toggled":true}]}'
        )
        fake.Step(1)
        check(library.Toggles.Aim.Value == false, "Aim stays on with the key up (config)")
    end)

    test("obsidian KeybindFrame follows Side List", function(fake, Emberpine)
        local library = oldScript(Emberpine)
        fake.Step(1)
        library.KeybindFrame.Visible = true
        library.Hub.Items["Emberpine.List"]:Set(false)
        fake.Step(0.1)
        check(library.KeybindFrame.Visible == false, "Visible still says true")
        library.KeybindFrame.Visible = true
        check(library.Hub.Look.List == true, "the script cannot turn the list back on")
    end)

    test("obsidian messages next to lasting ones", function(fake, Emberpine)
        local library = oldScript(Emberpine)
        for index = 1, 4 do
            library:Notify({ Title = "Boss " .. index, Description = "alive", Persist = true })
        end
        library:Notify("Key saved", 5)
        fake.Step(3)
        check(rowOf(fake, "Key saved") ~= nil, "a normal message never shows")
    end)
end

do
    local function old(Emberpine, title)
        local library = Emberpine.Obsidian()
        local window = library:CreateWindow({ Title = title or "Hunt4" })
        return library, window:AddTab("Main"):AddLeftGroupbox("Box")
    end

    for _, sync in { true, false } do
        test("hold key with Ctrl, sync " .. tostring(sync), function(fake, Emberpine)
            local library, box = old(Emberpine)
            box:AddToggle("Aim", { Text = "Aim" }):AddKeyPicker("AimKey", { Default = "E", Mode = "Hold", SyncToggleState = sync })
            fake.Step(1)
            local button = rowOf(fake, "Hold E", "TextButton")
            check(button ~= nil, "no key button")
            fake.Click(button)
            fake.Step(0.1)
            fake.KeyMove("LeftControl", true)
            fake.Step(0.2)
            fake.KeyMove("F", true)
            fake.Step(0.2)
            fake.KeyMove("F", false)
            fake.KeyMove("LeftControl", false)
            fake.Step(1)
            local key = library.Options.AimKey
            check(key.Value == "F" and key.Modifiers[1] == "LCtrl", "bound " .. tostring(key.Value))
            check(key:GetState() == false, "state")
            check(library.Toggles.Aim.Value == false, "Aim stays on after letting go of Ctrl + F")
        end)
    end

    test("hold key set while it is down", function(fake, Emberpine)
        local library, box = old(Emberpine)
        box:AddToggle("Aim", { Text = "Aim" }):AddKeyPicker("AimKey", { Default = "E", Mode = "Hold", SyncToggleState = true })
        fake.Step(1)
        fake.KeyMove("Q", true)
        library.Options.AimKey:SetValue({ "Q", "Hold" })
        fake.Step(0.2)
        fake.KeyMove("Q", false)
        fake.Step(1)
        check(library.Toggles.Aim.Value == false, "Aim stays on with the key up")
    end)

    test("KeybindFrame with deferred events", function(fake, Emberpine)
        fake.Deferred = true
        local library = old(Emberpine)
        fake.Step(1)
        library:SetDPIScale(100)
        library.KeybindFrame.Visible = false
        fake.Step(1)
        check(library.KeybindFrame.Visible == false and library.Hub.Look.List == false, "hiding the list was undone")
    end)

    test("slider unit k", function(fake, Emberpine)
        local _, box, go = ready(fake, Emberpine)
        local cash = box:Slider("Minimum Cash", { Min = 1, Max = 100, Default = 50, Unit = "k" })
        go()
        local input = rowOf(fake, "50k", "TextBox")
        fake.Text(input, "60k")
        check(cash.Value == 60, "typed 60k, got " .. cash.Value)
    end)

    test("page badge theme", function(fake, Emberpine)
        local hub = Emberpine.new("Bugs")
        local tab = hub:Tab("Main")
        tab:Page("One"):Section("A"):Toggle("X")
        local two = tab:Page("Two")
        two:SetBadge("new")
        hub:Ready()
        fake.Step(1)
        hub:Theme("Violet")
        fake.Step(1)
        local button = rowOf(fake, "Two", "TextButton")
        check(button.Text:find(Emberpine.Test("theme").Hex("lamp"), 1, true) ~= nil, "old color " .. button.Text)
    end)

    test("badge other menu theme", function(fake, Emberpine)
        local hub = Emberpine.new("Bugs")
        local tab = hub:Tab("Main")
        tab:Page("One"):Section("A"):Toggle("X")
        tab:Page("Two"):SetBadge("new")
        hub:Ready()
        fake.Step(1)
        local other = Emberpine.new({ Title = "Other", Theme = "Harbor" })
        other:Tab("Main")
        other:Ready()
        fake.Step(1)
        local button = fake.Find(function(o)
            return o:IsA("TextButton") and o.Text:find("Two", 1, true) == 1
        end)
        check(button.Text:find(Emberpine.Test("theme").Hex("lamp"), 1, true) ~= nil, "old color " .. button.Text)
    end)

    test("range by mode with config", function(fake, Emberpine)
        local function script()
            local hub, box, go = ready(fake, Emberpine)
            local speed
            local mode = box:Choice("Mode", { Values = { "Walk", "Car" } })
            speed = box:Slider("Speed", { Min = 1, Max = 100, Default = 20 })
            mode:On(function(v)
                speed:SetRange(1, v == "Car" and 500 or 100)
            end)
            go()
            fake.Step(2)
            return hub, mode, speed
        end
        local hub, mode, speed = script()
        mode:Set("Car")
        speed:Set(400)
        fake.Step(3)
        local code = hub.Config:Share()
        hub:Unload()
        hub, mode, speed = script()
        check(speed.Value == 400, "rejoin " .. speed.Value)
        mode:Set("Walk")
        check(speed.Value == 100, "walk")
        speed:Reset()
        check(speed.Value == 20, "reset")
        mode:Set("Car")
        check(speed.Value == 20, "reset came back " .. speed.Value)
        mode:Set("Walk")
        speed:Set(100)
        fake.Step(3)
        hub:Unload()
        hub, mode, speed = script()
        mode:Set("Car")
        check(speed.Value == 100, "picked 100, got " .. speed.Value)
    end)

    test("share code with a wide range", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        local mode = box:Choice("Mode", { Values = { "Walk", "Car" } })
        local speed = box:Slider("Speed", { Min = 1, Max = 100, Default = 20 })
        mode:On(function(v)
            speed:SetRange(1, v == "Car" and 500 or 100)
        end)
        go()
        mode:Set("Car")
        speed:Set(400)
        local code = hub.Config:Share()
        mode:Set("Walk")
        speed:Set(30)
        check(hub.Config:Import(code), "import")
        fake.Step(2)
        check(speed.Value == 400, "import " .. speed.Value)
    end)

    test("tab guess", function(fake, Emberpine)
        local hub = Emberpine.new("Bugs")
        hub:Ready()
        fake.Step(1)
        check(hub.Window.Tab.Name == "Settings", "settings first")
        local one = hub:Tab("One")
        local two = hub:Tab("Two")
        one:Section("A"):Toggle("Alpha")
        two:Section("B"):Toggle("Bravo")
        fake.Step(1)
        check(hub.Window.Tab.Name == "One", "one")
        fake.Click(hub.Window.Buttons[Emberpine.Test("guard").Raw(hub.SettingsTab)].Button)
        two:Section("C"):Toggle("Charlie")
        one:Show(false)
        fake.Step(1)
        check(hub.Window.Tab.Name == "Settings", "stays on settings")
        one:Show(true)
        fake.Step(1)
        check(hub.Window.Tab.Name == "Settings", "stays on settings 2")
    end)
end

do
    test("a farm that got over an error", function(fake, Emberpine)
        local _, box, go = ready(fake, Emberpine)
        local count, bad = 0, true
        local farm = box:Toggle("Farm", {
            Run = function(job)
                while job:Alive() do
                    count += 1
                    if bad then
                        bad = false
                        error("mob is gone")
                    end
                    job:Wait(1)
                end
            end,
        })
        go()
        farm:Set(true)
        fake.Step(0.5)
        check(farm.State == "problem", "trouble shows at first")
        fake.Step(600)
        check(count > 500, "it works again, " .. count)
        check(farm.State ~= "problem", "ten good minutes later it still says: " .. tostring(farm.Status))
    end)

    test("alt-tab in the middle of a drag", function(fake, Emberpine)
        local _, box, go = ready(fake, Emberpine)
        local speed = box:Slider("Speed", { Min = 0, Max = 100 })
        local gone = 0
        box:Button("Wipe", {
            Confirm = true,
            Pressed = function()
                gone += 1
            end,
        })
        go()
        local grip
        for _, child in rowOf(fake, "Speed").Parent.Parent:GetChildren() do
            grip = child:IsA("TextButton") and child or grip
        end
        local x = grip.AbsolutePosition.X
        local drag = fake.Hold(grip, x + 50, 5)
        fake.Input.WindowFocusReleased:Fire()
        local before = speed.Value
        drag.Move(x + 150, 5)
        check(speed.Value == before, "slider follows the mouse with no button down, " .. before .. " to " .. speed.Value)
        drag.Up()
        fake.Hold(rowOf(fake, "Wipe", "TextButton"), 5, 5)
        fake.Step(0.2)
        fake.Input.WindowFocusReleased:Fire()
        fake.Step(2)
        check(gone == 0, "the hold button went off after leaving the game")
        fake.Hold(grip, x + 20, 5, true)
        fake.Input.WindowFocusReleased:Fire()
        fake.Hold(grip, x + 90, 5, true).Up()
        local first = speed.Value
        fake.Hold(grip, x + 20, 5, true).Up()
        check(speed.Value ~= first, "touch sliders are dead after switching apps")
    end)

    test("renamed switch keeps its key", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        local fly = box:Toggle("Fly", { Key = "F" })
        go()
        fly.KeyItem:Set("G")
        fly:Set(true)
        fake.Step(2)
        hub:Unload()
        hub, box, go = ready(fake, Emberpine, { Title = "Bugs", Renamed = { Fly = "Flight" } })
        local flight = box:Toggle("Flight", { Key = "F" })
        go()
        check(flight.Value == true, "value kept")
        check(flight.KeyItem.Value == "G", "key went back to " .. flight.KeyItem.Value)
    end)

    test("right click to Hold while on", function(fake, Emberpine)
        local _, box, go = ready(fake, Emberpine)
        local fly = box:Toggle("Fly", { Key = "F" })
        go()
        fake.Press("F")
        fly.KeyItem:SetMode("Hold")
        fake.KeyMove("F", true)
        fake.KeyMove("F", false)
        check(fly.Value == false, "still on with the key up")
    end)

    test("an update adds a tab with the same names", function(fake, Emberpine)
        local function make(new)
            local hub = Emberpine.new("Bugs")
            local war = new and hub:Tab("War"):Section("Box"):Toggle("Enabled")
            local farm = hub:Tab("Farm"):Section("Box"):Toggle("Enabled")
            hub:Ready()
            fake.Step(1)
            return hub, farm, war
        end
        local hub, farm = make()
        farm:Set(true)
        fake.Step(2)
        hub:Unload()
        local _, again, war = make(true)
        check(again.Value == true, "Farm lost its setting")
        check(war.Value == false, "War turned on by itself")
    end)

    test("save under a new name right after a change", function(fake, Emberpine)
        local hub, box, go = ready(fake, Emberpine)
        local speed = box:Slider("Speed")
        go()
        hub:Select("Settings")
        fake.Step(1)
        fake.Text(
            fake.Find(function(object)
                return object:IsA("TextBox") and object.PlaceholderText == "New name"
            end),
            "Boss"
        )
        speed:Set(70)
        fake.Step(0.5)
        fake.Click(fake.Find(function(object)
            return object:IsA("TextButton") and object.Text == "Save"
        end))
        fake.Step(5)
        hub:Unload()
        hub, box, go = ready(fake, Emberpine)
        speed = box:Slider("Speed")
        go()
        check(hub.Config.Current == "Main" and speed.Value == 70, "Main lost the change, " .. speed.Value)
    end)
end

do
    local function oldScript(Emberpine)
        local library, saves = Emberpine.Obsidian()
        local tab = library:CreateWindow({ Title = "Old Hub" }):AddTab("Main")
        return library, tab, saves
    end

    test("deferred signals: KeybindFrame set right after a look change", function(fake, Emberpine)
        fake.Deferred = true
        local library = oldScript(Emberpine)
        fake.Step(1)
        library:SetDPIScale(125)
        library.KeybindFrame.Visible = false
        fake.Step(1)
        check(library.KeybindFrame.Visible == false and library.Hub.Look.List == false, "the frame came back by itself")
    end)

    test("deferred signals: KeybindFrame shown again from a saved setup", function(fake, Emberpine)
        fake.Deferred = true
        local library, tab, saves = oldScript(Emberpine)
        local box = tab:AddLeftGroupbox("Menu")
        box:AddDropdown("DPI", {
            Values = { "100%", "125%" },
            Default = "100%",
            Callback = function(value)
                library:SetDPIScale(tonumber((value:gsub("%%", ""))))
            end,
        })
        box:AddToggle("KeybindMenuOpen", {
            Default = library.KeybindFrame.Visible,
            Callback = function(value)
                library.KeybindFrame.Visible = value
            end,
        })
        saves:SetLibrary(library)
        fake.Step(1)
        library.Options.DPI:SetValue("125%")
        library.Toggles.KeybindMenuOpen:SetValue(false)
        fake.Step(1)
        check(library.Toggles.KeybindMenuOpen.Value == false and library.KeybindFrame.Visible == false, "toggle off, frame still on")
    end)

    test("no gethui and a closed CoreGui", function(fake, Emberpine)
        fake.Env.gethui = false
        local core, own = fake.Env.Instance.new("Folder"), fake.Env.Instance.new("Folder")
        fake.State[core].Shut = true
        core.Name, own.Name = "CoreGui", "PlayerGui"
        own.Parent = fake.Env.game
        fake.Services.CoreGui, fake.Services.Players.LocalPlayer.PlayerGui = core, own
        fake.Services.Players.LocalPlayer.WaitForChild = function(self, name)
            return self[name]
        end
        fake.Services.Players.LocalPlayer.FindFirstChildOfClass = fake.Services.Players.LocalPlayer.WaitForChild
        local ok, problem = pcall(Emberpine.new, "Closed")
        check(ok and #own:GetChildren() == 1, "no menu: " .. tostring(problem))
    end)

    test("obsidian saves without delfile", function(fake, Emberpine)
        fake.Env.delfile = false
        local library, tab, saves = oldScript(Emberpine)
        saves:SetLibrary(library)
        saves:SetFolder("Old")
        saves:Save("One")
        saves:SaveAutoloadConfig("One")
        local box = saves:BuildConfigSection(tab)
        fake.Step(1)
        local start
        for _, element in box.Elements do
            start = element.Text == "Load On Start" and element or start
        end
        check(start.Value == true, "starts on")
        start:SetValue(false)
        fake.Step(1)
        check(saves:GetAutoloadConfig() == "none" or start.Value == true, "the switch says off, the config still loads on start")
        local _, problem = saves:Delete("One")
        check(not tostring(problem):find("attempt to call", 1, true), tostring(problem))
    end)

    test("obsidian saves without listfiles", function(fake, Emberpine)
        fake.Env.listfiles = false
        local library, tab, saves = oldScript(Emberpine)
        saves:SetLibrary(library)
        saves:SetFolder("Old")
        local box = saves:BuildConfigSection(tab)
        fake.Step(1)
        library.Options.SaveManager_ConfigName:SetValue("One")
        for _, element in box.Elements do
            if element.Text == "Save" then
                element.Func()
            end
        end
        fake.Step(1)
        check(saves:Save("One") == true, "file made")
        check(library.Options.SaveManager_ConfigList.Value == "One", "the saved config cannot be picked")
    end)
end

test("saved values follow their own tab", function(fake, Emberpine)
    local function script(names, late)
        local hub = Emberpine.new("Bugs")
        local made = {}
        for _, name in names do
            made[name] = hub:Tab(name):Section("Box"):Toggle("Enabled", { Key = true })
        end
        hub:Ready()
        for _, name in late or {} do
            made[name] = hub:Tab(name):Section("Box"):Toggle("Enabled", { Key = true })
        end
        fake.Step(1)
        return hub, made
    end
    local hub, made = script({ "Farm", "War", "Shop" })
    made.Farm:Set(true)
    made.Farm.KeyItem:Set("G")
    made.Shop.KeyItem:Set("H")
    fake.Step(2)
    hub:Unload()
    hub, made = script({ "Shop", "War", "Farm" })
    check(made.Farm.Value and not made.War.Value and not made.Shop.Value, "order changed")
    check(made.Farm.KeyItem.Value == "G" and made.Shop.KeyItem.Value == "H" and made.War.KeyItem.Value == "None", "keys")
    fake.Step(2)
    hub:Unload()
    hub, made = script({ "Shop" }, { "New", "Farm" })
    check(made.Farm.Value and not made.Shop.Value and not made.New.Value, "made late")
    check(made.Farm.KeyItem.Value == "G" and made.Shop.KeyItem.Value == "H", "late key")
    made.Shop:Set(true)
    fake.Step(2)
    hub:Unload()
    hub, made = script({ "Shop" })
    made.Shop:Set(false)
    fake.Step(2)
    hub:Unload()
    hub, made = script({ "War", "Farm", "Shop" })
    check(made.Shop.KeyItem.Value == "H" and made.Farm.Value and not made.War.Value, "a missing tab keeps its values")
    hub:Unload()
end)

test("a renamed tab and an old save keep values", function(fake, Emberpine)
    local function script(name)
        local hub = Emberpine.new("Bugs")
        local farm = hub:Tab(name):Section("Box"):Toggle("Enabled")
        hub:Ready()
        fake.Step(1)
        return hub, farm
    end
    local hub, farm = script("Farm")
    farm:Set(true)
    fake.Step(2)
    hub:Unload()
    hub, farm = script("Farming")
    check(farm.Value == true, "renamed tab")
    local code = hub.Config:Share()
    local old = code:gsub(',"%x%x%x%x%x%x%x%x"%]', "]")
    check(old ~= code, "the place is in the code")
    farm:Set(false)
    check(hub.Config:Import(old) and farm.Value == true, "old code")
end)

test("two late controls with one name keep their own values", function(fake, Emberpine)
    local function script()
        local hub = Emberpine.new("Bugs")
        hub:Ready()
        local box = hub:Tab("Main"):Section("Box")
        local made = {}
        for index = 1, 5 do
            made[index] = box:Slider("Speed")
        end
        fake.Step(1)
        return hub, made
    end
    local hub, made = script()
    for index, item in made do
        item:Set(index * 10)
    end
    fake.Step(2)
    hub:Unload()
    hub, made = script()
    for index, item in made do
        check(item.Value == index * 10, index .. " is " .. item.Value)
    end
end)

test("a broken isfile never wipes a save", function(fake, Emberpine)
    local hub, box, go = ready(fake, Emberpine)
    box:Slider("Speed"):Set(70)
    go()
    hub.Items.Speed:Set(70)
    fake.Step(2)
    hub:Unload()
    fake.Env.isfile = function()
        error("nope")
    end
    hub, box, go = ready(fake, Emberpine)
    local speed = box:Slider("Speed")
    go()
    check(speed.Value == 70, "value is " .. speed.Value)
end)

test("a failed import leaves the places alone", function(fake, Emberpine)
    local hub, box, go = ready(fake, Emberpine)
    box:Slider("Speed")
    go()
    hub.Config.Unknown.Gone, hub.Config.Homes.Gone = 5, "0000000a"
    hub.Config:Touch()
    local code = hub.Config:Share():gsub('"0000000a"', '"0000000b"')
    local seen
    local plain = hub.Config.Write
    hub.Config.Write = function(self, path, value)
        if path:find("Main.json", 1, true) then
            for _, entry in value.Values do
                seen = entry[1] == "Gone" and entry[3] or seen
            end
        end
        return plain(self, path, value)
    end
    check(hub.Config:Import(code), "imports")
    check(seen == "0000000a", "the old config got the new place: " .. tostring(seen))
    check(hub.Config.Homes.Gone == "0000000b", "the new place is used after")
end)

test("search opens a tab's own section when a page was open", function(fake, Emberpine)
    local hub = Emberpine.new("Bugs")
    local tab = hub:Tab("Main")
    local own = tab:Section("Own"):Toggle("Alpha")
    local page = tab:Page("Deep")
    page:Section("Far"):Toggle("Bravo")
    hub:Ready()
    fake.Step(1)
    hub:Select(page)
    fake.Step(1)
    hub.Window:Jump(Emberpine.Test("guard").Raw(own))
    fake.Step(1)
    check(seen(fake, rowOf(fake, "Alpha")), "still on the other page")
end)

test("stopped jobs are let go", function(fake, Emberpine)
    local Job = Emberpine.Test("jobs")
    local weak = setmetatable({}, { __mode = "v" })
    do
        local thread = coroutine.create(function() end)
        local job = Job.new({ Text = "x" })
        job:Add(thread)
        weak[1] = job
        check(Job.Of(thread) == job, "known while it lives")
    end
    check(getmetatable(weak).__mode == "v", "weak")
end)

test("messages that stay have a limit", function(fake, Emberpine)
    local hub, _, go = ready(fake, Emberpine)
    go()
    for index = 1, 6 do
        hub:Say("stay " .. index, nil, nil, math.huge)
    end
    for _ = 1, 3 do
        for index = 1, 3 do
            hub:Say("short " .. index, nil, nil, 5)
        end
        for index = 1, 3 do
            hub:Say("short " .. index, nil, nil, math.huge)
        end
    end
    local lasting = 0
    for _, entry in hub.Toast.Shown do
        lasting += entry.Time == math.huge and 1 or 0
    end
    check(lasting == 6, lasting .. " stay")
end)

do
    local function oldScript(Emberpine)
        local library, saves = Emberpine.Obsidian()
        local tab = library:CreateWindow({ Title = "Old Hub" }):AddTab("Main")
        return library, tab, saves
    end

    local function twins(fake, Emberpine, late)
        local hub = Emberpine.new("Bugs")
        local names, made = { "Speed", "Range", "Delay", "Height", "Power", "Reach" }, {}
        if not late then
            hub:Tab("Main")
        end
        local function build()
            local box = hub:Tab("Late"):Section("Box")
            for _, name in names do
                made[name] = { box:Slider(name, { Min = 0, Max = 100 }), box:Slider(name, { Min = 0, Max = 100 }) }
            end
        end
        if not late then
            build()
        end
        hub:Ready()
        if late then
            build()
        end
        fake.Step(1)
        return hub, made
    end

    test("late twins in one section keep their own values", function(fake, Emberpine)
        local hub, made = twins(fake, Emberpine, true)
        for _, pair in made do
            pair[1]:Set(10)
            pair[2]:Set(90)
        end
        fake.Step(2)
        hub:Unload()
        hub, made = twins(fake, Emberpine, true)
        local wrong = {}
        for name, pair in made do
            if pair[1].Value ~= 10 or pair[2].Value ~= 90 then
                table.insert(wrong, name .. " " .. pair[1].Value .. "/" .. pair[2].Value)
            end
        end
        check(#wrong == 0, table.concat(wrong, ", "))
    end)

    test("twins in one section keep their order when a tab is added before", function(fake, Emberpine)
        local function script(more)
            local hub = Emberpine.new("Bugs")
            if more then
                hub:Tab("Shop"):Section("Box"):Slider("Speed", { Min = 0, Max = 100 })
            end
            local box = hub:Tab("Farm"):Section("Box")
            local one, two = box:Slider("Speed", { Min = 0, Max = 100 }), box:Slider("Speed", { Min = 0, Max = 100 })
            hub:Ready()
            fake.Step(1)
            return hub, one, two
        end
        local hub, one, two = script()
        one:Set(10)
        two:Set(90)
        fake.Step(2)
        hub:Unload()
        hub, one, two = script(true)
        check(one.Value == 10 and two.Value == 90, one.Value .. "/" .. two.Value)
    end)

    test("nested controls follow their outer switch", function(fake, Emberpine)
        local function script(names)
            local hub = Emberpine.new("Bugs")
            local box, made = hub:Tab("Farm"):Section("Box"), {}
            for _, name in names do
                made[name] = box:Toggle(name):Toggle("Extra"):Slider("Speed", { Min = 0, Max = 100 })
            end
            hub:Ready()
            fake.Step(1)
            return hub, made
        end
        local hub, made = script({ "Alpha", "Bravo" })
        made.Alpha:Set(10)
        made.Bravo:Set(90)
        fake.Step(2)
        hub:Unload()
        hub, made = script({ "Bravo", "Alpha" })
        check(made.Alpha.Value == 10 and made.Bravo.Value == 90, made.Alpha.Value .. "/" .. made.Bravo.Value)
    end)

    test("importing a code leaves the open config alone", function(fake, Emberpine)
        local function script(names)
            local hub = Emberpine.new("Bugs")
            local made = {}
            for _, name in names do
                made[name] = hub:Tab(name):Section("Box"):Slider("Speed", { Min = 0, Max = 100 })
            end
            local other = hub:Tab("Misc"):Section("Box"):Toggle("Other")
            hub:Ready()
            fake.Step(1)
            return hub, made, other
        end
        local hub, made = script({ "Farm", "War" })
        made.Farm:Set(10)
        made.War:Set(90)
        fake.Step(2)
        local old = hub.Config:Share():gsub(',"%x%x%x%x%x%x%x%x"%]', "]")
        hub:Unload()
        local other
        hub, made, other = script({})
        other:Set(true)
        check(hub.Config:Import(old), "imported")
        check(hub.Config:Load("Main"), "main loads")
        fake.Step(2)
        hub:Unload()
        hub, made = script({ "War", "Farm" })
        check(hub.Config.Current == "Main", "main is open")
        check(made.Farm.Value == 10 and made.War.Value == 90, made.Farm.Value .. "/" .. made.War.Value)
    end)

    test("a renamed id does not take another control's value", function(fake, Emberpine)
        local function script(new)
            local hub = Emberpine.new({ Title = "Bugs", Renamed = new and { Speed = "FarmSpeed" } or nil })
            local farm = hub:Tab("Farm"):Section("Box"):Slider("Speed", { Min = 0, Max = 100, Id = new and "FarmSpeed" or nil })
            local war = hub:Tab("War"):Section("Box"):Slider("Speed", { Min = 0, Max = 100 })
            hub:Ready()
            fake.Step(1)
            return hub, farm, war
        end
        local hub, farm, war = script()
        farm:Set(10)
        war:Set(90)
        fake.Step(2)
        hub:Unload()
        hub, farm, war = script(true)
        check(farm.Value == 10 and war.Value == 90, "first start " .. farm.Value .. "/" .. war.Value)
        war:Set(80)
        fake.Step(2)
        hub:Unload()
        hub, farm, war = script(true)
        check(farm.Value == 10 and war.Value == 80, "second start " .. farm.Value .. "/" .. war.Value)
    end)

    test("a k unit with a space reads back the same", function(fake, Emberpine)
        local _, box, go = ready(fake, Emberpine)
        local cash = box:Slider("Cash", { Min = 1, Max = 100, Default = 50, Unit = " k" })
        go()
        local field = rowOf(fake, "50 k", "TextBox")
        fake.Text(field, "20 k")
        check(cash.Value == 20, "typed 20 k, got " .. cash.Value)
    end)

    test("a hold key does not switch off a locked switch", function(fake, Emberpine)
        local _, box, go = ready(fake, Emberpine)
        local fly = box:Toggle("Fly", { Default = true, Key = "G" })
        go()
        fly:Lock("Wait")
        fly.KeyItem:SetMode("Hold")
        fake.Step(1)
        check(fly.Value == true, "the locked switch went off")
    end)

    test("obsidian lists a config once when the case differs", function(fake, Emberpine)
        local library, _, saves = oldScript(Emberpine)
        local write, has, list = fake.Env.writefile, fake.Env.isfile, fake.Env.listfiles
        local names = {}
        local function real(path)
            local low = path:lower()
            names[low] = names[low] or path
            return names[low]
        end
        fake.Env.writefile = function(path, text)
            return write(real(path), text)
        end
        fake.Env.isfile = function(path)
            return has(names[path:lower()] or path)
        end
        saves:SetLibrary(library)
        saves:SetFolder("Old")
        check(saves:Save("Legit") and saves:Save("legit"), "saved")
        local found = saves:RefreshConfigList()
        check(#found == 1, table.concat(found, ", "))
    end)
end

do
    local function pair(fake, Emberpine)
        local farm = Emberpine.new("Farm")
        farm:Tab("Main")
        local stats = Emberpine.new("Stats")
        stats:Tab("Main")
        fake.Step(2)
        return farm, stats
    end

    test("a new list replaces a list made by a function", function(fake, Emberpine)
        local hub = Emberpine.new("Mobs")
        local enemy = hub:Tab("Main"):Section("Box"):Dropdown("Enemy", {
            Values = function()
                return { "Wolf", "Bear" }
            end,
        })
        hub:Ready()
        fake.Step(1)
        enemy:SetValues({ "Dragon", "Boss" })
        enemy:Set("Boss")
        fake.Click(rowOf(fake, "Boss", "TextButton"))
        fake.Step(0.2)
        check(rowOf(fake, "Dragon", "TextButton") ~= nil, "the open list shows Dragon")
        check(rowOf(fake, "Wolf", "TextButton") == nil, "the open list has no Wolf")
    end)

    test("a slider with a k after a space", function(fake, Emberpine)
        local hub = Emberpine.new("Unit")
        local keep = hub:Tab("Main"):Section("Box"):Slider("Keep Gold", { Min = 0, Max = 100, Default = 20, Unit = " k" })
        hub:Ready()
        fake.Step(1)
        fake.Text(rowOf(fake, "20 k", "TextBox"), "30 k")
        check(keep.Value == 30, "typed 30 k, got " .. keep.Value)
    end)

    test("Save = false covers the switch's key", function(fake, Emberpine)
        local hub = Emberpine.new("Unsaved")
        hub:Tab("Main"):Section("Box"):Toggle("Fly", { Key = "F", Save = false })
        fake.Step(3)
        check(not fake.Files["Emberpine/Unsaved/configs/Main.json"]:find("Fly", 1, true), "nothing about Fly is saved")
    end)

    test("a picked theme is kept with two menus", function(fake, Emberpine)
        local farm, stats = pair(fake, Emberpine)
        farm:Set("Emberpine.Theme", "Clay")
        fake.Step(3)
        farm, stats = pair(fake, Emberpine)
        check(farm:Get("Emberpine.Theme") == "Clay", "Clay is kept, got " .. farm:Get("Emberpine.Theme"))
        stats:Set("Emberpine.Theme", "Violet")
        fake.Step(3)
        farm, stats = pair(fake, Emberpine)
        farm:Set("Emberpine.Theme", "Plum")
        fake.Step(3)
        farm, stats = pair(fake, Emberpine)
        check(farm:Get("Emberpine.Theme") == "Plum", "the last pick is kept, got " .. farm:Get("Emberpine.Theme"))
    end)

    test("two menus show the look that is on", function(fake, Emberpine)
        local Theme = Emberpine.Test("theme")
        local farm, stats = pair(fake, Emberpine)
        farm:Set("Emberpine.Visibility", 50)
        farm:Set("Emberpine.Motion", false)
        fake.Step(3)
        check(stats:Get("Emberpine.Visibility") == 50, "Stats is 50% too, its slider says " .. stats:Get("Emberpine.Visibility"))
        check(stats:Get("Emberpine.Motion") == false, "Stats says animations are off")
        farm = pair(fake, Emberpine)
        check(
            farm:Get("Emberpine.Visibility") == math.round(Theme.Visibility * 100),
            "after a restart Farm says 50 but is " .. Theme.Visibility * 100
        )
        check(farm:Get("Emberpine.Motion") == Theme.Motion, "after a restart Farm says animations are off but they are on")
    end)
end

do
    for _, deferred in { false, true } do
        local kind = deferred and ", deferred" or ""

        test("a config that restarts the script stops every farm" .. kind, function(fake, Emberpine)
            fake.Deferred = deferred
            local loops, stopped, restart = 0, 0, false
            local function make()
                local hub = Emberpine.new("Bugs")
                local box = hub:Tab("Main"):Section("Box")
                local language = box:Pick("Language", {
                    Values = { "English", "Spanish" },
                    Changed = function()
                        if restart then
                            restart = false
                            make()
                        end
                    end,
                })
                local farm = box:Toggle("Farm", {
                    Run = function(job)
                        while job:Alive() do
                            loops += 1
                            job:Wait(1)
                        end
                    end,
                    Changed = function(on)
                        if not on then
                            stopped += 1
                        end
                    end,
                })
                hub:Ready()
                return hub, language, farm
            end
            local hub, language, farm = make()
            hub.Config:Save("Calm")
            hub.Config:Load("Main")
            language:Set("Spanish")
            farm:Set(true)
            fake.Step(2)
            check(loops > 0, "the farm runs at first")
            hub:Set("Emberpine.Start", false)
            restart = true
            hub:Set("Emberpine.Config", "Calm")
            fake.Step(1)
            local before = loops
            fake.Step(20)
            check(loops == before, "the old farm kept running, " .. loops - before .. " more loops")
            check(stopped == 1, "the old farm heard about the stop, " .. stopped)
        end)

        test("a panic key closes once" .. kind, function(fake, Emberpine)
            fake.Deferred = deferred
            local hub = Emberpine.new("Bugs")
            local closed = 0
            hub:Tab("Main"):Section("Box"):Key("Panic", {
                Default = "P",
                Hold = function()
                    hub:Unload()
                end,
            })
            hub:OnClose(function()
                closed += 1
            end)
            hub:Ready()
            fake.Step(1)
            fake.Press("P")
            fake.Step(1)
            check(closed == 1, "OnClose ran " .. closed .. " times")
        end)

        test("a share code that restarts the script keeps its switches" .. kind, function(fake, Emberpine)
            fake.Deferred = deferred
            local restart = false
            local function make()
                local hub = Emberpine.new("Bugs")
                local box = hub:Tab("Main"):Section("Box")
                local language = box:Pick("Language", {
                    Values = { "English", "Spanish" },
                    Changed = function()
                        if restart then
                            restart = false
                            make()
                        end
                    end,
                })
                local farm = box:Toggle("Farm")
                hub:Ready()
                return hub, language, farm
            end
            local hub, language, farm = make()
            language:Set("Spanish")
            farm:Set(true)
            local code = hub.Config:Share()
            language:Set("English")
            farm:Set(false)
            fake.Step(2)
            restart = true
            hub:Set("Emberpine.Code", code)
            fake.Step(0.1)
            fake.Click(rowOf(fake, "Use It", "TextButton"))
            fake.Step(2)
            local file = fake.Files["Emberpine/Bugs/configs/Shared.json"]
            check(file:find('"Farm",true', 1, true) ~= nil, "Farm is on in the shared config: " .. file)
        end)

        test("obsidian the open key waits for the loading screen" .. kind, function(fake, Emberpine)
            fake.Deferred = deferred
            local Library = Emberpine.Obsidian()
            local loading = Library:CreateLoading({ Title = "Load" })
            Library:CreateWindow({ Title = "Bugs" }):AddTab("Main"):AddLeftGroupbox("Box"):AddToggle("Farm", {})
            fake.Step(1)
            Library:Toggle(true)
            check(not Library.Toggled, "Library:Toggle waits")
            fake.Press("RightControl")
            fake.Step(1)
            check(not Library.Toggled, "the open key opened the menu while it was loading")
            loading:Destroy()
            fake.Step(1)
            check(Library.Toggled, "open after loading")
        end)

        test("obsidian keys on the same key stop at unload" .. kind, function(fake, Emberpine)
            fake.Deferred = deferred
            local Library = Emberpine.Obsidian()
            local box = Library:CreateWindow({ Title = "Bugs" }):AddTab("Main"):AddLeftGroupbox("Box")
            local late = 0
            box:AddLabel("Close"):AddKeyPicker("Close", {
                Default = "End",
                Callback = function()
                    Library:Unload()
                end,
            })
            box:AddToggle("Aim", {
                Callback = function()
                    if Library.Unloaded then
                        late += 1
                    end
                end,
            }):AddKeyPicker("AimKey", { Default = "End", SyncToggleState = true })
            fake.Step(1)
            fake.Press("End")
            fake.Step(1)
            check(late == 0, "Aim switched " .. late .. " times after the unload")
        end)
    end
end

test("late tabs made in another order keep a missing tab's values", function(fake, Emberpine)
    local function script(names)
        local hub = Emberpine.new("Bugs")
        hub:Ready()
        local made = {}
        for _, name in names do
            made[name] = hub:Tab(name):Section("Box"):Slider("Speed")
        end
        fake.Step(1)
        return hub, made
    end
    local hub, made = script({ "Farm", "War" })
    made.Farm:Set(30)
    made.War:Set(60)
    fake.Step(2)
    hub:Unload()
    hub, made = script({ "War" })
    check(made.War.Value == 60, "War is " .. made.War.Value)
    made.War:Set(70)
    fake.Step(2)
    hub:Unload()
    hub, made = script({ "Farm", "War" })
    check(made.War.Value == 70, "War is now " .. made.War.Value)
    check(made.Farm.Value == 30, "Farm is " .. made.Farm.Value)
end)

test("a new tab in front does not take a late tab's value away", function(fake, Emberpine)
    local function script(names)
        local hub = Emberpine.new("Bugs")
        hub:Ready()
        local made = {}
        for _, name in names do
            made[name] = hub:Tab(name):Section("Box"):Slider("Speed")
        end
        fake.Step(1)
        return hub, made
    end
    local hub, made = script({ "Farm" })
    made.Farm:Set(30)
    fake.Step(2)
    hub:Unload()
    hub, made = script({ "New", "Farm" })
    check(made.Farm.Value == 30, "Farm is " .. made.Farm.Value)
end)

do
    local function play(fake, Emberpine, renamed, build, edit)
        local hub, box, go = ready(fake, Emberpine, { Title = "Bugs", Renamed = renamed })
        local made = build(box)
        go()
        if edit then
            edit(made)
            fake.Step(2)
        end
        local values = {}
        for index, item in made do
            values[index] = item.Value
        end
        hub:Unload()
        return values
    end

    test("giving a switch an Id keeps the values inside it", function(fake, Emberpine)
        play(fake, Emberpine, nil, function(box)
            return { box:Toggle("Fly"):Slider("Speed") }
        end, function(made)
            made[1]:Set(70)
        end)
        local values = play(fake, Emberpine, nil, function(box)
            local walk = box:Toggle("Walk"):Slider("Speed")
            return { box:Toggle("Fly", { Id = "Fly" }):Slider("Speed"), walk }
        end)
        check(values[1] == 70 and values[2] == 0, ("Fly speed %d, Walk speed %d"):format(values[1], values[2]))
    end)

    test("a renamed switch keeps the values inside it", function(fake, Emberpine)
        local function build(last)
            return function(box)
                local made = {}
                for index, name in { "Players", "Mobs", last } do
                    made[index] = box:Toggle(name):Slider("Size")
                end
                return made
            end
        end
        play(fake, Emberpine, nil, build("Chests"), function(made)
            for index, item in made do
                item:Set(index * 10)
            end
        end)
        local values = play(fake, Emberpine, { Chests = "Loot" }, build("Loot"))
        check(table.concat(values, " ") == "10 20 30", "sizes are " .. table.concat(values, " "))
    end)

    test("a control renamed twice keeps its value", function(fake, Emberpine)
        play(fake, Emberpine, nil, function(box)
            return { box:Slider("Speed") }
        end, function(made)
            made[1]:Set(70)
        end)
        local values = play(fake, Emberpine, { Speed = "Pace", Pace = "Rate" }, function(box)
            return { box:Slider("Rate") }
        end)
        check(values[1] == 70, "value is " .. values[1])
    end)

    test("a control renamed back still saves", function(fake, Emberpine)
        local renamed = { Speed = "Pace", Pace = "Speed" }
        local function build(box)
            return { box:Slider("Speed") }
        end
        play(fake, Emberpine, renamed, build, function(made)
            made[1]:Set(70)
        end)
        local values = play(fake, Emberpine, renamed, build)
        check(values[1] == 70, "value is " .. values[1])
    end)

    test("new text on a switch with an Id keeps the values inside it", function(fake, Emberpine)
        play(fake, Emberpine, nil, function(box)
            return { box:Toggle("Fly", { Id = "Fly" }):Slider("Speed") }
        end, function(made)
            made[1]:Set(70)
        end)
        local values = play(fake, Emberpine, nil, function(box)
            local walk = box:Toggle("Walk"):Slider("Speed")
            return { box:Toggle("Flight", { Id = "Fly" }):Slider("Speed"), walk }
        end)
        check(values[1] == 70 and values[2] == 0, ("Fly speed %d, Walk speed %d"):format(values[1], values[2]))
    end)
end

test("a late tab does not wipe the saved value of a tab that is missing", function(fake, Emberpine)
    local function script(names, edit)
        local hub = Emberpine.new("Bugs")
        hub:Ready()
        local made = {}
        for _, name in names do
            made[name] = hub:Tab(name):Section("Box"):Slider("Speed")
        end
        fake.Step(1)
        for name, value in edit or {} do
            made[name]:Set(value)
        end
        fake.Step(2)
        local values = {}
        for name, item in made do
            values[name] = item.Value
        end
        hub:Unload()
        return values
    end
    script({ "Farm", "War" }, { Farm = 70, War = 30 })
    script({ "War" }, { War = 40 })
    local values = script({ "Farm", "War" })
    check(values.War == 40, "War is " .. values.War)
    check(values.Farm == 70, "Farm went from 70 to " .. values.Farm)
end)

test("words that come with options", function(fake, Emberpine)
    local _, box, go = ready(fake, Emberpine)
    box:Paragraph("Rules", { Body = "Be nice" })
    box:Paragraph("Notes", { "first line", "second line" })
    box:Code("Loader", { Body = "print(1)" })
    box:Image("Logo", { Image = "star", Caption = "Hi" })
    go()
    check(rowOf(fake, "Rules") ~= nil and rowOf(fake, "Be nice") ~= nil, "a paragraph keeps its Body")
    check(rowOf(fake, "first line") ~= nil, "a paragraph keeps its lines")
    check(rowOf(fake, "print(1)", "TextButton") ~= nil, "code keeps its Body")
    check(fake.Find(function(object)
        return object:IsA("ImageLabel") and object.ScaleType == fake.Env.Enum.ScaleType.Fit and object.Image:find("%d") ~= nil
    end) ~= nil, "a picture keeps its Image")
end)

test("a badge in a list that grows", function(fake, Emberpine)
    local hub, _, go = ready(fake, Emberpine)
    go()
    local new, dim = fake.Env.Instance.new, fake.Env.UDim2
    local gui = new("ScreenGui")
    gui.Parent = fake.Env.game
    local list = new("ScrollingFrame")
    list.Position, list.Size = dim.fromOffset(100, 100), dim.fromOffset(300, 0)
    list.Parent = gui
    local button = new("TextButton")
    button.Position, button.Size = dim.fromOffset(10, 100), dim.fromOffset(80, 40)
    button.Parent = list
    local badge = hub:Badge(button, "3")
    fake.Step(0.2)
    check(not badge.Label.Visible, "hidden while the list is closed")
    list.Size = dim.fromOffset(300, 400)
    local changed = fake.State[list].Changed.AbsoluteSize
    if changed then
        changed:Fire()
    end
    fake.Step(3)
    check(badge.Label.Visible, "shown once the list has opened")
end)

test("a locked player list", function(fake, Emberpine)
    local _, box, go = ready(fake, Emberpine)
    local count = 0
    local list = box:Players("People", {
        Buttons = {
            {
                "Bring",
                function()
                    count += 1
                end,
            },
        },
    })
    go()
    list:Lock("Not in the lobby")
    fake.Click(rowOf(fake, "Bring", "TextButton"))
    check(count == 0, "its buttons do nothing while locked, ran " .. count)
end)

test("four buttons on a player", function(fake, Emberpine)
    local hub = Emberpine.new("Bugs")
    local tab = hub:Tab("Main")
    local function none() end
    tab:Section("Box", "Left"):Players("People", { Buttons = { { "Go", none }, { "Watch", none }, { "Fling", none }, { "Bring", none } } })
    tab:Section("Other", "Right"):Toggle("X")
    hub:Ready()
    fake.Step(1)
    local name, first = rowOf(fake, "Bob"), rowOf(fake, "Go", "TextButton")
    check(name.AbsoluteSize.X > 20, "room for the name, got " .. name.AbsoluteSize.X)
    check(first.AbsolutePosition.X >= name.AbsolutePosition.X, "buttons stay off the picture")
end)

test("top stats after turning the phone", function(fake, Emberpine)
    fake.Input.TouchEnabled, fake.Input.MouseEnabled = true, false
    fake.Resize(844, 390)
    local hub = Emberpine.new("Bugs")
    local tab = hub:Tab("Main")
    tab:Main("Farm")
    tab:Stats({ "Wins", "Losses", "Gold earned", "Gems" })
    hub:Ready()
    fake.Step(1)
    local function grid()
        return fake.Find(function(object)
            return object.ClassName == "UIGridLayout"
        end).CellSize.X.Scale
    end
    check(grid() == 0.25, "four across when wide")
    fake.Resize(390, 844)
    fake.Step(4)
    check(grid() == 0.5, "two across when narrow, got " .. grid())
end)

test("a divider's words can change", function(fake, Emberpine)
    local _, box, go = ready(fake, Emberpine)
    local line = box:Divider("Before")
    go()
    line:SetText("After")
    fake.Step(0.2)
    check(rowOf(fake, "After") ~= nil, "the new words show")
end)

test("a slider takes 2m", function(fake, Emberpine)
    local _, box, go = ready(fake, Emberpine)
    local goal = box:Slider("Stop At", { Min = 0, Max = 10000000 })
    go()
    local input = fake.Find(function(object)
        return object:IsA("TextBox") and object.Text == "0"
    end)
    fake.Text(input, "2m")
    check(goal.Value == 2000000, "got " .. goal.Value)
end)

test("a question fits after the game window shrinks", function(fake, Emberpine)
    local hub, _, go = ready(fake, Emberpine, { Title = "Bugs", Size = "L" })
    go()
    fake.Env.task.spawn(function()
        hub:Ask("Sell everything?")
    end)
    fake.Step(0.2)
    fake.Resize(360, 700)
    fake.Step(4)
    local card = rowOf(fake, "Sell everything?").Parent
    check(card.AbsoluteSize.X <= 360, "it is " .. card.AbsoluteSize.X .. " wide on a 360 screen")
end)

test("a long question can be scrolled", function(fake, Emberpine)
    fake.Resize(800, 360)
    local hub, _, go = ready(fake, Emberpine)
    go()
    fake.Env.task.spawn(function()
        hub:Ask({ Title = "What is new", Text = ("a line\n"):rep(40) })
    end)
    fake.Step(0.2)
    local step = rowOf(fake, "a line")
    while step and not step:IsA("ScrollingFrame") do
        step = step.Parent
    end
    check(step ~= nil, "40 lines on a phone push Yes and No off the screen")
end)

test("a save right before a teleport", function(fake, Emberpine)
    local function make()
        local hub, box, go = ready(fake, Emberpine, { Title = "Bugs", Server = false })
        local speed = box:Slider("Speed")
        go()
        return hub, speed
    end
    local _, speed = make()
    speed:Set(5)
    fake.Step(3)
    speed:Set(77)
    fake.Services.Players.LocalPlayer.OnTeleport:Fire()
    local saved = false
    for _, text in fake.Files do
        saved = saved or text:find("77", 1, true) ~= nil
    end
    check(saved, "saved before the game moves the player")
end)

test("the tip of an empty list", function(fake, Emberpine)
    local _, box, go = ready(fake, Emberpine)
    box:Dropdown("Pets", { Many = true, Values = { "Bear" }, Empty = "Pick the pets you want to sell here", Tip = "Sells these." })
    go()
    local button = rowOf(fake, "Pick the pets", "TextButton")
    local meta = getmetatable(button)
    local plain = meta.__index
    meta.__index = function(self, key)
        if key == "TextFits" then
            return false
        end
        return plain(self, key)
    end
    button.MouseEnter:Fire()
    fake.Step(0.6)
    check(rowOf(fake, "table:") == nil, "no table address")
    check(rowOf(fake, "Sells these.") ~= nil, "shows the tip")
end)

test("a text limit counts letters", function(fake, Emberpine)
    local _, box, go = ready(fake, Emberpine)
    local name = box:Text("Name", { Max = 8 })
    go()
    name:Set("приветик")
    check(name.Value == "приветик", "8 letters fit in a limit of 8, got " .. name.Value)
end)

test("words with signs in them show as typed", function(fake, Emberpine)
    local hub, box, go = ready(fake, Emberpine)
    box:Paragraph("A < B", "<b>1 & 2</b>")
    box:Code("if a < b then print('&') end")
    box:List("Log"):Add("x <i>y</i>", "now")
    go()
    fake.Env.task.spawn(function()
        hub:Ask({ Title = "Buy <3?", Text = "a & b" })
    end)
    fake.Step(0.2)
    for _, object in fake.Holder:GetDescendants() do
        if
            (object:IsA("TextLabel") or object:IsA("TextButton"))
            and object.TextWrapped
            and object.AutomaticSize.Name == "Y"
            and object.RichText
        then
            check(not object.Text:gsub("&%a+;", ""):find("[<>&]") or object.Text:find("<font", 1, true) ~= nil, object.Text)
        end
    end
    check(rowOf(fake, "Buy &lt;3?") ~= nil, "a question")
    check(rowOf(fake, "&lt;b&gt;1 &amp; 2") ~= nil, "a paragraph")
end)

test("a table row with only its middle value missing keeps the rest", function(fake, Emberpine)
    local _, box, go = ready(fake, Emberpine)
    local best = box:Table({ "Mode", "Per min", "Wins" })
    go()
    best:Set({ { "Hard", nil, 512 } })
    fake.Step(1)
    check(rowOf(fake, "512") ~= nil, "the wins are shown")
end)

test("the empty text of a wide table has the whole row", function(fake, Emberpine)
    local _, box, go = ready(fake, Emberpine)
    local best = box:Table({ Columns = { "Mode", "Per min", "Wins" }, Empty = "Turn on Auto Farm to fill this in" })
    go()
    check(rowOf(fake, "Turn on").Size.X.Scale == 1, "width " .. rowOf(fake, "Turn on").Size.X.Scale)
    best:Set({ { "Hard", 17, 5 } })
    fake.Step(1)
    check(rowOf(fake, "Hard").Size.X.Scale < 1, "a real row keeps its columns")
end)

test("a save that failed does not say Saving forever", function(fake, Emberpine)
    local hub, box, go = ready(fake, Emberpine)
    local speed = box:Slider("Speed", { Min = 0, Max = 100 })
    go()
    fake.Step(2)
    local write = fake.Env.writefile
    fake.Env.writefile = function()
        error("no such folder")
    end
    speed:Set(40)
    fake.Step(5)
    check(hub.Config.State ~= "Saving" and hub.Config.State ~= "Saved", "says " .. hub.Config.State)
    fake.Env.writefile = write
    speed:Set(41)
    fake.Step(2)
    check(hub.Config.State == "Saved", "then " .. hub.Config.State)
end)

test("renaming a switch leaves a tab with the same name alone", function(fake, Emberpine)
    local function script(name, renamed, edit)
        local hub = Emberpine.new({ Title = "Bugs", Renamed = renamed })
        hub:Ready()
        local main = hub:Tab("Main"):Section("Box")
        main:Toggle(name)
        local near = main:Slider("Speed")
        local far = hub:Tab("Farm"):Section("Box"):Slider("Speed")
        fake.Step(1)
        if edit then
            near:Set(20)
            far:Set(70)
        end
        fake.Step(2)
        local values = near.Value .. " " .. far.Value
        hub:Unload()
        return values
    end
    script("Farm", nil, true)
    local values = script("Harvest", { Farm = "Harvest" })
    check(values == "20 70", "speeds went from 20 70 to " .. values)
end)

test("a paragraph with a number and code with a name", function(fake, Emberpine)
    local _, box, go = ready(fake, Emberpine)
    box:Paragraph("Wins", 57)
    box:Code("Loader", "print(1)")
    go()
    check(rowOf(fake, "Wins") ~= nil and rowOf(fake, "57") ~= nil, "the number shows under its title")
    check(rowOf(fake, "print(1)", "TextButton") ~= nil, "the code shows, not its name")
end)

test("a paragraph's words can change with SetText", function(fake, Emberpine)
    local _, box, go = ready(fake, Emberpine)
    local note = box:Paragraph("Status", "Idle")
    go()
    note:SetText("Busy")
    fake.Step(0.2)
    check(rowOf(fake, "Busy") ~= nil, "the new words show")
end)

test("renaming a switch that two tabs have keeps both values", function(fake, Emberpine)
    local function script(name, renamed)
        local hub = Emberpine.new({ Title = "Bugs", Renamed = renamed })
        local aim = hub:Tab("Aim"):Section("Main"):Toggle(name, { Key = "F" })
        local esp = hub:Tab("ESP"):Section("Main"):Toggle(name, { Key = "G" })
        hub:Ready()
        fake.Step(1)
        return hub, aim, esp
    end
    local hub, aim, esp = script("Enabled")
    aim:Set(true)
    esp:Set(true)
    esp.KeyItem:Set("H")
    fake.Step(2)
    hub:Unload()
    hub, aim, esp = script("Active", { Enabled = "Active" })
    check(aim.Value == true, "the first tab's switch")
    check(esp.Value == true, "the second tab's switch went off")
    check(esp.KeyItem.Value == "H", "the second tab's key went back to " .. esp.KeyItem.Value)
    hub:Unload()
end)

test("code given as Text shows it", function(fake, Emberpine)
    local _, box, go = ready(fake, Emberpine)
    box:Paragraph({ Text = "How to run it" })
    box:Code({ Text = "print(1)" })
    go()
    check(rowOf(fake, "How to run it") ~= nil, "a paragraph takes Text")
    check(rowOf(fake, "print(1)", "TextButton") ~= nil, "the code box is empty")
end)

test("obsidian changes hooked after the start config loads", function(fake, Emberpine)
    local log = {}
    local function run()
        local Library, SaveManager = Emberpine.Obsidian()
        local Window = Library:CreateWindow({ Title = "Late Hooks" })
        local Box = Window:AddTab("Main", "user"):AddLeftGroupbox("Box")
        Box:AddToggle("Fly", { Text = "Fly" })
        Box:AddSlider("Speed", { Text = "Speed", Min = 0, Max = 100, Default = 16 })
        SaveManager:SetLibrary(Library)
        SaveManager:SetFolder("LateHooks")
        SaveManager:LoadAutoloadConfig()
        Library.Toggles.Fly:OnChanged(function()
            table.insert(log, "fly " .. tostring(Library.Toggles.Fly.Value))
        end)
        Library.Options.Speed:OnChanged(function()
            table.insert(log, "speed " .. tostring(Library.Options.Speed.Value))
        end)
        fake.Step(1)
        return Library, SaveManager
    end
    local Library, SaveManager = run()
    Library.Toggles.Fly:SetValue(true)
    Library.Options.Speed:SetValue(50)
    SaveManager:Save("Main")
    SaveManager:SaveAutoloadConfig("Main")
    Library:Unload()
    table.clear(log)
    Library = run()
    check(Library.Toggles.Fly.Value == true and Library.Options.Speed.Value == 50, "the config loads")
    table.sort(log)
    local got = table.concat(log, ", ")
    check(got == "fly true, speed 50", "OnChanged set after LoadAutoloadConfig hears the loaded values, got '" .. got .. "'")
end)

test("obsidian FormatListValue stays in the open list", function(fake, Emberpine)
    local Library = Emberpine.Obsidian()
    local Window = Library:CreateWindow({ Title = "Shop" })
    local Box = Window:AddTab("Main", "user"):AddLeftGroupbox("Box")
    local prices = { Sword = 500, Bow = 200 }
    local function price(name)
        return name .. " costs " .. prices[name]
    end
    Box:AddDropdown("Buy", { Text = "Buy", Values = { "Sword", "Bow" }, Default = "Sword", FormatListValue = price })
    Box:AddDropdown("Many", { Text = "Many", Multi = true, Values = { "Bow", "Sword" }, Default = { "Bow" }, FormatListValue = price })
    fake.Step(1)
    local one, many = rowOf(fake, "Sword", "TextButton"), rowOf(fake, "Bow", "TextButton")
    check(one and one.Text == "Sword", "the closed box shows the plain value, got " .. tostring(one and one.Text))
    check(many and many.Text == "Bow", "the same with many picks, got " .. tostring(many and many.Text))
end)

test("names renamed in a circle do not break loading", function(fake, Emberpine)
    local function script()
        local hub = Emberpine.new({ Title = "Bugs", Renamed = { A = "B", B = "A" } })
        local first = hub:Tab("One"):Section("Box"):Toggle("A", { Key = "F" })
        local second = hub:Tab("Two"):Section("Box"):Toggle("A", { Key = "G" })
        hub:Ready()
        fake.Step(1)
        return hub, first, second
    end
    local hub, first, second = script()
    second:Set(true)
    fake.Step(2)
    hub:Unload()
    hub, first, second = script()
    check(second.Value == true and first.Value == false, "values stay")
end)

test("renaming controls two tabs have keeps both values behind a key screen", function(fake, Emberpine)
    local function script(renamed)
        local hub = Emberpine.new({ Title = "Farm Hub", Renamed = renamed and { Speed = "WalkSpeed", Farm = "AutoFarm" } or nil })
        fake.Env.task.spawn(function()
            hub:Key({
                Check = function(key)
                    return key == "1234"
                end,
            })
        end)
        fake.Step(3)
        local box = fake.Find(function(object)
            return object:IsA("TextBox") and object.PlaceholderText == "Paste your key here"
        end)
        if box then
            fake.Text(box, "1234")
            fake.Click(rowOf(fake, "Check Key", "TextButton"))
            fake.Step(0.2)
        end
        local made = {}
        for index, name in { "Desert", "Snow" } do
            local section = hub:Tab(name):Section("Setup")
            made[index] = {
                Speed = section:Slider(renamed and "Walk Speed" or "Speed", { Max = 100 }),
                Farm = section:Toggle(renamed and "Auto Farm" or "Farm"),
            }
        end
        fake.Step(2)
        return hub, made[1], made[2]
    end
    local hub, first, second = script(false)
    first.Speed:Set(11)
    second.Speed:Set(22)
    second.Farm:Set(true)
    fake.Step(2)
    hub:Unload()
    hub, first, second = script(true)
    check(first.Speed.Value == 11 and first.Farm.Value == false, "the first tab keeps its values")
    check(second.Speed.Value == 22, "the second tab's slider went to " .. second.Speed.Value)
    check(second.Farm.Value == true, "the second tab's switch went off")
end)

test("an old message that changes its words still leaves on time", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    library:CreateWindow({ Title = "Old" }):AddTab("Main")
    local note = library:Notify({ Title = "Countdown", Description = "3 left", Time = 3 })
    for left = 2, 0, -1 do
        fake.Step(1)
        note:ChangeDescription(left .. " left")
    end
    fake.Step(1)
    check(note.Destroyed == true, "a 3 second message is still up after 4 seconds")
end)

test("an old viewport turns the same way up and down", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    local box = library:CreateWindow({ Title = "Old" }):AddTab("Main"):AddLeftGroupbox("Box")
    local block = fake.Env.Instance.new("Part")
    block.Size = fake.Env.Vector3.new(4, 4, 4)
    fake.Env.CFrame.lookAt = function(from)
        return { Position = from }
    end
    local view = box:AddViewport("View", { Object = block, Clone = false })
    view:SetCameraCFrame(fake.Env.CFrame.lookAt(fake.Env.Vector3.new(0, 0, 10), fake.Env.Vector3.new(0, 0, 0)))
    view:Rotate(0, 30)
    local height = view:GetCameraCFrame().Position.Y
    check(height < -4.9 and height > -5.1, "the camera went to height " .. height)
end)

test("an old floating button made again does not cover another one", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    library:CreateWindow({ Title = "Old" }):AddTab("Main")
    local fly = library:AddDraggableButton("Fly", function() end)
    local speed = library:AddDraggableButton("Speed", function() end)
    fly:Destroy()
    local again = library:AddDraggableButton("Fly", function() end)
    local a, b = again.Button.Position, speed.Button.Position
    check(math.abs(a.Y.Offset - b.Y.Offset) >= 44 or math.abs(a.X.Offset - b.X.Offset) >= 44, "both at " .. a.Y.Offset)
end)

test("an old floating button made before the window shows", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    library:AddDraggableButton("Open", function() end)
    library:CreateWindow({ Title = "Old" }):AddTab("Main")
    fake.Step(1)
    check(rowOf(fake, "Open", "TextButton") ~= nil, "never on the screen")
end)

test("a click on the old loading card does not take it away", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    library:CreateWindow({ Title = "Old" }):AddTab("Main")
    local loading = library:CreateLoading({ Title = "Getting ready", TotalSteps = 3 })
    fake.Step(0.5)
    local card = rowOf(fake, "Getting ready")
    while card and not card:IsA("TextButton") do
        card = card.Parent
    end
    fake.Click(card)
    fake.Step(0.5)
    loading:SetMessage("Maps")
    fake.Step(0.5)
    check(
        rowOf(fake, "Getting ready") ~= nil and not loading.Destroyed,
        "nothing shown while it still loads, menu open: " .. tostring(library.Toggled)
    )
end)

test("the wheel zooms an old viewport", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    local box = library:CreateWindow({ Title = "Old" }):AddTab("Main"):AddLeftGroupbox("Box")
    local block = fake.Env.Instance.new("Part")
    block.Size = fake.Env.Vector3.new(4, 4, 4)
    fake.Env.CFrame.lookAt = function(from)
        return { Position = from }
    end
    local view = box:AddViewport("View", { Object = block, Clone = false, Interactive = true })
    fake.Step(1)
    view:SetCameraCFrame(fake.Env.CFrame.lookAt(fake.Env.Vector3.new(0, 0, 10)))
    view.Frame.InputChanged:Fire({
        Position = fake.Env.Vector3.new(0, 0, 1),
        UserInputState = fake.Env.Enum.UserInputState.Change,
        UserInputType = fake.Env.Enum.UserInputType.MouseWheel,
    })
    check(view:GetDistance() < 10, "still " .. view:GetDistance() .. " away")
end)

test("picking two old keys together reports once", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    local box = library:CreateWindow({ Title = "Old" }):AddTab("Main"):AddLeftGroupbox("Box")
    local log = {}
    box:AddLabel("Dash"):AddKeyPicker("Dash", {
        Default = "F",
        ChangedCallback = function(key)
            table.insert(log, key.Name)
        end,
    })
    fake.Step(1)
    fake.Click(rowOf(fake, "F", "TextButton"))
    fake.Step(0.2)
    fake.KeyMove("LeftControl", true)
    fake.Step(0.1)
    fake.KeyMove("G", true)
    fake.Step(0.1)
    fake.KeyMove("G", false)
    fake.KeyMove("LeftControl", false)
    fake.Step(0.1)
    check(library.Options.Dash.DisplayValue == "LCtrl + G", "picked " .. library.Options.Dash.DisplayValue)
    check(table.concat(log, ",") == "G", "reported " .. table.concat(log, ","))
end)

test("adding a key to one that is only Shift", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    local box = library:CreateWindow({ Title = "Old" }):AddTab("Main"):AddLeftGroupbox("Box")
    box:AddLabel("Dash"):AddKeyPicker("Dash", { Default = "LeftShift" })
    fake.Step(1)
    fake.Click(rowOf(fake, "LShift", "TextButton"))
    fake.Step(0.2)
    fake.KeyMove("LeftShift", true)
    fake.Step(0.1)
    fake.KeyMove("G", true)
    fake.KeyMove("G", false)
    fake.KeyMove("LeftShift", false)
    fake.Step(0.1)
    check(library.Options.Dash.DisplayValue == "LShift + G", "picked " .. library.Options.Dash.DisplayValue)
end)

test("an old message that changed its words does not swallow a new one", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    library:CreateWindow({ Title = "Old" }):AddTab("Main")
    local note = library:Notify({ Title = "Farm", Description = "Starting", Time = 5 })
    fake.Step(0.5)
    note:ChangeDescription("Finished")
    fake.Step(0.5)
    library:Notify({ Title = "Farm", Description = "Starting", Time = 5 })
    fake.Step(0.5)
    check(rowOf(fake, "Starting") ~= nil, "the second message never shows")
end)

test("adding Ctrl to the old menu key does not hide the menu", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    local box = library:CreateWindow({ Title = "Old" }):AddTab("Main"):AddLeftGroupbox("Box")
    box:AddLabel("Menu bind"):AddKeyPicker("MenuKeybind", { Default = "K", NoUI = true })
    library.ToggleKeybind = library.Options.MenuKeybind
    fake.Step(1)
    fake.Click(rowOf(fake, "K", "TextButton"))
    fake.Step(0.2)
    fake.KeyMove("LeftControl", true)
    fake.Step(0.1)
    fake.KeyMove("K", true)
    fake.Step(0.1)
    fake.KeyMove("K", false)
    fake.KeyMove("LeftControl", false)
    fake.Step(0.2)
    check(library.Options.MenuKeybind.DisplayValue == "LCtrl + K", "picked " .. library.Options.MenuKeybind.DisplayValue)
    check(library.Toggled == true, "the menu went away while picking")
end)

test("old size and message side set before the window count", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    library:SetNotifySide("Left")
    library:SetDPIScale(75)
    library:Notify("Checking key")
    fake.Step(0.2)
    local holder = rowOf(fake, "Checking key")
    while holder.Name ~= "Messages" do
        holder = holder.Parent
    end
    check(holder.AnchorPoint.X == 0, "the message shows on the right")
    library:CreateWindow({ Title = "Old" }):AddTab("Main")
    fake.Step(0.5)
    check(library.Hub.Look.Size == 75, "the menu is size " .. library.Hub.Look.Size)
end)

test("an old size set early is kept", function(fake, Emberpine)
    for percent, size in { [90] = 90, [110] = 110, [175] = 150, [50] = 60 } do
        local library = Emberpine.Obsidian()
        library:SetDPIScale(percent)
        library:CreateWindow({ Title = "Old" .. percent }):AddTab("Main")
        fake.Step(0.5)
        check(library.Hub.Look.Size == size, percent .. " gives " .. library.Hub.Look.Size)
        library:Unload()
        fake.Step(0.5)
    end
end)

test("a loading card over a short message goes away", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    library:CreateWindow({ Title = "Old" }):AddTab("Main")
    library:Notify("Loading", 3)
    fake.Step(0.5)
    local loading = library:CreateLoading({ Title = "Loading", TotalSteps = 2 })
    fake.Step(0.5)
    loading:Destroy()
    fake.Step(20)
    check(rowOf(fake, "Loading") == nil, "the loading card never goes away")
end)
test("a lasting message over a short one goes away", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    library:CreateWindow({ Title = "Old" }):AddTab("Main")
    library:Notify({ Title = "Farm", Description = "Waiting", Time = 3 })
    fake.Step(0.5)
    local note = library:Notify({ Title = "Farm", Description = "Waiting", Persist = true })
    fake.Step(0.5)
    note:Destroy()
    fake.Step(20)
    check(rowOf(fake, "Farm") == nil, "the message never goes away")
end)
test("a short message after a lasting one leaves", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    library:CreateWindow({ Title = "Old" }):AddTab("Main")
    local note = library:Notify({ Title = "Farm", Description = "Waiting", Persist = true })
    library:Notify({ Title = "Farm", Description = "Waiting", Time = 3 })
    fake.Step(20)
    check(rowOf(fake, "Farm") ~= nil, "lasting stays")
    note:Destroy()
    fake.Step(1)
    check(rowOf(fake, "Farm") == nil, "gone")
end)
test("an old library unloads both windows", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    local one = library:CreateWindow({ Title = "Key" })
    one:AddTab("Key"):AddLeftGroupbox("A"):AddLabel("First window")
    fake.Step(1)
    library:CreateWindow({ Title = "Main" }):AddTab("Main"):AddLeftGroupbox("B"):AddLabel("Second window")
    fake.Step(1)
    library:Unload()
    fake.Step(2)
    check(rowOf(fake, "Second window") == nil, "the second window is still there")
    check(rowOf(fake, "First window") == nil, "the first window is still there")
end)
test("an old window made twice still works", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    library:CreateWindow({ Title = "Old" }):AddTab("Key")
    fake.Step(1)
    local clicks = 0
    library:CreateWindow({ Title = "Old" }):AddTab("Main"):AddLeftGroupbox("B"):AddLabel("Fly"):AddKeyPicker("Fly", {
        Default = "F",
        Callback = function()
            clicks += 1
        end,
    })
    fake.Step(1)
    fake.Press("F")
    fake.Step(0.2)
    check(clicks == 1, "the key does nothing")
    library:Unload()
    fake.Step(1)
    check(rowOf(fake, "Fly") == nil, "Unload does nothing")
end)
test("a key runs once with two old windows", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    library:CreateWindow({ Title = "Key" }):AddTab("Key")
    fake.Step(1)
    local clicks = 0
    library:CreateWindow({ Title = "Main" }):AddTab("Main"):AddLeftGroupbox("B"):AddLabel("Fly"):AddKeyPicker("Fly", {
        Default = "F",
        Callback = function()
            clicks += 1
        end,
    })
    fake.Step(1)
    fake.Press("F")
    fake.Step(0.2)
    check(clicks == 1, "clicks " .. clicks)
end)
test("two messages with the same words change apart", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    library:CreateWindow({ Title = "Old" }):AddTab("Main")
    local first = library:Notify({ Title = "Download", Description = "Starting", Time = 10 })
    local second = library:Notify({ Title = "Download", Description = "Starting", Time = 10 })
    fake.Step(0.5)
    first:ChangeDescription("Map failed")
    second:ChangeDescription("Sounds done")
    fake.Step(0.5)
    check(rowOf(fake, "Map failed") ~= nil, "the first message was overwritten")
    check(rowOf(fake, "Sounds done") ~= nil, "the second message is missing")
    check(rowOf(fake, "Starting") == nil, "old left")
end)
test("picking two keys does not reach other scripts", function(fake, Emberpine)
    local other = Emberpine.Obsidian()
    local fly = 0
    other:CreateWindow({ Title = "Other" }):AddTab("Main"):AddLeftGroupbox("B"):AddLabel("Fly"):AddKeyPicker("Fly", {
        Default = "F",
        Callback = function()
            fly += 1
        end,
    })
    other:Toggle(false)
    local library = Emberpine.Obsidian()
    library:CreateWindow({ Title = "Old" }):AddTab("Main"):AddLeftGroupbox("Box"):AddLabel("Farm"):AddKeyPicker("Farm", { Default = "K" })
    fake.Step(1)
    fake.Click(rowOf(fake, "K", "TextButton"))
    fake.Step(0.2)
    fake.KeyMove("LeftControl", true)
    fake.Step(0.1)
    fake.KeyMove("F", true)
    fake.KeyMove("F", false)
    fake.KeyMove("LeftControl", false)
    fake.Step(0.2)
    check(library.Options.Farm.DisplayValue == "LCtrl + F", library.Options.Farm.DisplayValue)
    check(fly == 0, "the other script's key ran")
    fake.Press("F")
    fake.Step(0.2)
    check(fly == 1, "works after, " .. fly)
end)
test("messages before the window keep their order", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    for index = 1, 8 do
        library:Notify("Early " .. index, 60)
    end
    fake.Step(0.5)
    check(rowOf(fake, "Early 1") and rowOf(fake, "Early 2") and rowOf(fake, "Early 3"), "first three show before")
    library:CreateWindow({ Title = "Old" }):AddTab("Main")
    fake.Step(0.5)
    check(rowOf(fake, "Early 1") and rowOf(fake, "Early 2") and rowOf(fake, "Early 3"), "other messages took their place")
end)
test("a second menu's theme is not saved as a pick", function(fake, Emberpine)
    local function run(theme)
        local first = Emberpine.new({ Title = "First" })
        first:Tab("Main"):Toggle("One")
        local second = Emberpine.new({ Title = "Second", Theme = theme })
        second:Tab("Main"):Toggle("Two")
        fake.Step(4)
        local shown = second.Look.Theme

        first:Unload()
        second:Unload()
        fake.Step(1)
        return shown
    end
    check(run("Clay") == "Clay", "starts with the script's theme")
    local shown = run("Violet")
    check(shown == "Violet", "the script now asks for Violet, the menu shows " .. shown)
end)
test("Hub:Theme right after new pins no color", function(fake, Emberpine)
    local hub, _, go = ready(fake, Emberpine)
    hub:Theme("Black")
    fake.Step(0.1)
    go()
    check(hub.Look.Accent == nil, "accent " .. tostring(hub.Look.Accent))
end)
test("Hub:Theme before the first frame pins no color", function(fake, Emberpine)
    local hub = Emberpine.new("Bugs")
    hub:Theme("Black")
    hub:Tab("Main"):Toggle("a")
    fake.Step(4)
    check(hub.Look.Accent == nil, "accent " .. tostring(hub.Look.Accent))
end)
test("a late list keeps the real default", function(fake, Emberpine)
    local hub, box, go = ready(fake, Emberpine)
    go()
    hub:Unload()
    fake.Files["Emberpine/Bugs/configs/Old.json"] = fake.Files["Emberpine/Bugs/configs/Main.json"]
    hub, box, go = ready(fake, Emberpine)
    local map = box:Dropdown("Map", { Values = {}, Default = "Snow" })
    go()
    map:SetValues({ "Desert", "Snow" })
    check(map.Value == "Snow", "the default is used once the list is there, got " .. map.Value)
    hub.Config:Load("Old")
    check(map.Value == "Snow", "a setup without it goes back to the default, got " .. map.Value)
end)
test("a one letter tab name stays whole", function(fake, Emberpine)
    fake.Resize(800, 380)
    local hub = Emberpine.new("One Letter")
    hub:Tab("🐟"):Toggle("Auto Fish")
    fake.Step(2)
    local broken, shown
    fake.Find(function(object)
        if object:IsA("TextLabel") then
            broken = broken or utf8.len(object.Text) == nil
            shown = shown or object.Text == "🐟"
        end
        return false
    end)
    check(not broken, "the tab's letter is not cut in half")
    check(shown == true, "the tab shows its emoji")
end)
test("a number starts inside its limits", function(fake, Emberpine)
    local depth = Emberpine.new("Depth"):Tab("Main"):Number("Lowest Depth", { Max = -5 })
    fake.Step(2)
    check(depth.Value <= -5, "starts inside its limit, got " .. tostring(depth.Value))
end)
test("an empty badge shows the count", function(fake, Emberpine)
    local hub = Emberpine.new("Badges")
    local tab = hub:Tab("Main", "star")
    tab:Toggle("Farm", {
        Default = true,
        Run = function(job)
            while job:Alive() do
                job:Wait(1)
            end
        end,
    })
    fake.Step(2)
    local function count()
        return fake.Find(function(object)
            return object:IsA("TextLabel") and object.Text == "1"
        end) ~= nil
    end
    check(count(), "the count shows first")
    tab:SetBadge("new")
    fake.Step(1)
    tab:SetBadge("")
    fake.Step(1)
    check(count(), "the count is back after the badge is cleared")
end)
test("old windows keep their own tabs", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    local gone = 0
    library:OnUnload(function()
        gone += 1
    end)
    local one = library:CreateWindow({ Title = "Same" })
    local first = library.Hub
    local two = library:CreateWindow({ Title = "Same" })
    one:AddTab("Late")
    check(#first.Tabs == 2, "the first window gets its own tab, " .. #first.Tabs)
    fake.Step(1)
    first:Unload()
    fake.Step(1)
    check(library.Unloaded and library.Window ~= nil and gone == 1, "closed " .. gone)
    local again = Emberpine.Obsidian()
    again:CreateWindow({ Title = "Same" }):AddTab("A")
    check(not again.Unloaded, "again")
end)
test("late lists keep defaults for many and optional", function(fake, Emberpine)
    local hub, box, go = ready(fake, Emberpine)
    go()
    hub:Unload()
    fake.Files["Emberpine/Bugs/configs/Old.json"] = fake.Files["Emberpine/Bugs/configs/Main.json"]
    hub, box, go = ready(fake, Emberpine)
    local map = box:Dropdown("Map", { Values = {}, Default = "Snow", Optional = true })
    local many = box:Dropdown("Many", { Values = {}, Default = { "Snow" }, Many = true })
    go()
    map:SetValues({ "Desert", "Snow" })
    many:SetValues({ "Desert", "Snow" })
    check(map.Value == "Snow" and many:Has("Snow"), "first")
    hub.Config:Load("Old")
    check(map.Value == "Snow" and many:Has("Snow"), "later")
end)
test("number starts are unchanged otherwise", function(fake, Emberpine)
    local tab = Emberpine.new("Depth"):Tab("Main")
    check(
        tab:Number("A", { Min = 5 }).Value == 5
            and tab:Number("B", { Min = -5 }).Value == -5
            and tab:Number("C").Value == 0
            and tab:Number("D", { Max = 9 }).Value == 0,
        "starts"
    )
end)
test("unloading while picking frees the other script", function(fake, Emberpine)
    local other = Emberpine.Obsidian()
    local fly = 0
    other:CreateWindow({ Title = "Other" }):AddTab("Main"):AddLeftGroupbox("B"):AddLabel("Fly"):AddKeyPicker("Fly", {
        Default = "F",
        Callback = function()
            fly += 1
        end,
    })
    other:Toggle(false)
    local library = Emberpine.Obsidian()
    library:CreateWindow({ Title = "Old" }):AddTab("Main"):AddLeftGroupbox("Box"):AddLabel("Farm"):AddKeyPicker("Farm", { Default = "K" })
    fake.Step(1)
    fake.Click(rowOf(fake, "K", "TextButton"))
    fake.Step(0.2)
    fake.KeyMove("LeftControl", true)
    fake.Step(0.1)
    library:Unload()
    fake.KeyMove("LeftControl", false)
    fake.Step(0.2)
    fake.Press("F")
    fake.Step(0.2)
    check(fly == 1, "keys still work, " .. fly)
end)

test("each old window toggles itself", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    local one = library:CreateWindow({ Title = "Key" })
    local first = library.Hub
    one:AddTab("Key")
    local two = library:CreateWindow({ Title = "Main" })
    local second = library.Hub
    two:AddTab("Main")
    fake.Step(1)
    one:Toggle(false)
    fake.Step(1)
    check(not first.Open and second.Open, "only the first hides")
    one:Toggle()
    two:Toggle()
    fake.Step(1)
    check(first.Open and not second.Open, "both flip on their own")
    library:Toggle(true)
    check(second.Open, "the library still moves the newest")
    library:Unload()
    one:Toggle(false)
    check(first.Open, "nothing after unloading")
end)

test("an early message still ends with messages off", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    library:CreateWindow({ Title = "Old" }):AddTab("Main")
    library.Hub:SetLook("Messages", false)
    fake.Step(2)
    library:Unload()
    fake.Step(1)
    library = Emberpine.Obsidian()
    local ended, why = 0, nil
    local note = library:Notify({
        Title = "Hi",
        Time = 3,
        Callback = function(reason)
            ended += 1
            why = reason
        end,
    })
    fake.Step(0.2)
    library:CreateWindow({ Title = "Old" }):AddTab("Main")
    check(library.Hub.Look.Messages == false, "messages stay off")
    fake.Step(1)
    check(ended == 0, "not before its time")
    fake.Step(10)
    check(ended == 1 and why == "timer", "ends once, " .. ended)
    check(note.Destroyed and library.Notifications[note] == nil, "forgotten")
end)

test("the side list follows a new name", function(fake, Emberpine)
    local hub = Emberpine.new("Rename")
    local farm = hub:Tab("Main"):Section("Box"):Toggle("Farm", {
        Run = function(job)
            job:Working("Going")
            while job:Alive() do
                job:Wait(1)
            end
        end,
    })
    hub:Ready()
    farm:Set(true)
    hub:Toggle(false)
    fake.Step(1)
    local function listed(word)
        local list = fake.Find(function(object)
            return object.Name == "List"
        end)
        for _, object in list:GetDescendants() do
            if object:IsA("TextLabel") and object.Text:find(word, 1, true) == 1 then
                return true
            end
        end
        return false
    end
    check(listed("Farm"), "listed at first")
    farm:SetText("Ice farm")
    fake.Step(3)
    check(listed("Ice farm") and not listed("Farm"), "renamed")
end)

test("a message ignores an unknown Key option", function(fake, Emberpine)
    local hub = Emberpine.new("Keys")
    hub:Ready()
    hub:Say("First", { Key = "same" })
    hub:Say("Second", { Key = "same" })
    fake.Step(0.5)
    check(rowOf(fake, "First") and rowOf(fake, "Second"), "both show")
end)

test("old windows never share a name by accident", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    local hubs = {}
    for _, id in { "Panel2", "Panel", "Panel", "pan el", "\u{1F41F}", "\u{1F41F}", ("Long"):rep(12), ("Long"):rep(12) } do
        library:CreateWindow({ Title = "Old", Id = id }):AddTab("Main")
        table.insert(hubs, library.Hub)
        fake.Step(0.5)
    end
    check(library.Unloaded ~= true, "still loaded")
    for index, hub in hubs do
        check(not hub.Closed, "window " .. index .. " closed")
    end
    library:Unload()
    for index, hub in hubs do
        check(hub.Closed, "window " .. index .. " stays")
    end
end)

for _, how in { "Pause Everything", "unload", "a setup that has them off" } do
    test("no waiting job gets a turn during " .. how, function(fake, Emberpine)
        local hub = Emberpine.new("Turns")
        local box = hub:Tab("Main"):Section("Box")
        local order, answers, made = {}, {}, {}
        for _, name in { "A", "B", "C" } do
            made[name] = box:Toggle(name, {
                Run = function(job)
                    answers[name] = job:Turn("Body", function()
                        table.insert(order, name)
                        job:Wait(50)
                    end)
                    job:Wait(1000)
                end,
            })
        end
        hub:Ready()
        for _, name in { "A", "B", "C" } do
            made[name]:Set(true)
        end
        fake.Step(1)
        check(table.concat(order, ",") == "A" and made.B.Status == "After A", "B and C wait")
        if how == "unload" then
            hub:Unload()
        elseif how == "Pause Everything" then
            hub:Pause(true)
        else
            hub:Apply({ A = false, B = false, C = false })
        end
        fake.Step(5)
        check(table.concat(order, ",") == "A", "ran " .. table.concat(order, ","))
        check(answers.B == false and answers.C == false, "waiting turns return false")
        if how == "Pause Everything" then
            hub:Pause(false)
            fake.Step(1)
            check(table.concat(order, ",") == "A,A" and made.C.Status == "After A", "the line starts again")
        end
        hub:Unload()
    end)
end

for _, new in { "F", "G" } do
    test("an author key replaces the player's key on a late switch, " .. new, function(fake, Emberpine)
        local function make(key)
            local hub = Emberpine.new("Late")
            local box = hub:Tab("Main"):Section("Box")
            hub:Ready()
            fake.Step(1)
            local fly = box:Toggle("Fly", { Key = key })
            fake.Step(1)
            return hub, fly
        end
        local hub, fly = make()
        hub:GiveKey(fly):Set("F")
        fake.Step(2)
        hub:Unload()
        hub, fly = make(new)
        fake.Press("F")
        check(fly.Value == (new == "F"), "F")
        fly:Set(false)
        fake.Press(new)
        check(fly.Value == true, "one press flips once")
        hub:Unload()
    end)
end

test("hidden pins take no room on the side list", function(fake, Emberpine)
    fake.Resize(640, 360)
    local hub = Emberpine.new("Pins")
    local box = hub:Tab("Main"):Section("Box")
    local boss = box:Toggle("Boss")
    for index = 1, 5 do
        boss:Toggle("Sub " .. index, { Pin = true })
    end
    local fly = box:Toggle("Fly")
    hub:Ready()
    fake.Step(1)
    hub:Pin(fly, true)
    fake.Step(1)
    check(hub:Pinned(fly), "there is room")
end)

test("Back to Default works after SetValues", function(fake, Emberpine)
    local hub = Emberpine.new("Vals")
    local map = hub:Tab("Main"):Section("Box"):Dropdown("Map", { Values = { "Forest", "Snow" } })
    hub:Ready()
    fake.Step(1)
    map:SetValues({ "Desert", "Lava" })
    local function back()
        for _, entry in Emberpine.Test("rowmenu").Items(hub.Items.Map) do
            if entry.Name == "Back to Default" then
                return entry.Run
            end
        end
        return nil
    end
    check(not back(), "nothing to go back to")
    map:Set("Lava")
    local run = back()
    check(run, "offered")
    if run then
        run()
    end
    check(map.Value == "Desert", "still " .. map.Value)
end)

test("a pin and key follow a renamed switch above", function(fake, Emberpine)
    local function make(name, renamed)
        local hub = Emberpine.new({ Title = "Dup", Renamed = renamed })
        local box, last = hub:Tab("Main"):Section("Box"), nil
        for _, over in { "Fish", "Mine", name } do
            last = box:Toggle(over, true):Toggle("Auto")
        end
        hub:Ready()
        fake.Step(1)
        return hub, last
    end
    local hub, auto = make("Boss")
    auto:Set(true)
    hub:GiveKey(auto):Set("K")
    hub:Pin(auto, true)
    fake.Step(2)
    hub:Unload()
    hub, auto = make("Bosses", { Boss = "Bosses" })
    check(auto.Value, "the value moved")
    check(auto.KeyItem and auto.KeyItem.Value == "K", "the key moved")
    check(hub:Pinned(auto), "the pin moved")
end)

test("a player's key follows a renamed button", function(fake, Emberpine)
    local sold = 0
    local function make(name, renamed)
        local hub = Emberpine.new({ Title = "Shop", Renamed = renamed })
        local sell = hub:Tab("Main"):Section("Box"):Button(name, function()
            sold += 1
        end)
        hub:Ready()
        fake.Step(1)
        return hub, sell
    end
    local hub, sell = make("Sell")
    hub:GiveKey(sell):Set("H")
    fake.Step(2)
    hub:Unload()
    make("Sell All", { Sell = "SellAll" })
    fake.Press("H")
    check(sold == 1, "the key still sells")
end)

test("Back to Default starts nothing while paused", function(fake, Emberpine)
    local hub = Emberpine.new("Rest")
    local farm = hub:Tab("Main"):Section("Box"):Toggle("Farm", true)
    hub:Ready()
    fake.Step(1)
    hub:Pause(true)
    fake.Step(1)
    for _, entry in Emberpine.Test("rowmenu").Items(hub.Items.Farm) do
        if entry.Name == "Back to Default" then
            entry.Run()
        end
    end
    check(hub.Paused and farm.Value == false, "still paused")
end)

test("nobody gets a turn when unloading lets go of a held key", function(fake, Emberpine)
    local hub = Emberpine.new("Held")
    local box = hub:Tab("Main"):Section("Box")
    local order, made = {}, {}
    for _, name in { "A", "B" } do
        made[name] = box:Toggle(name, {
            Key = name == "A" and "F" or nil,
            KeyMode = "Hold",
            Run = function(job)
                job:Turn("Body", function()
                    table.insert(order, name)
                    job:Wait(50)
                end)
                job:Wait(1000)
            end,
        })
    end
    hub:Ready()
    fake.Step(1)
    fake.KeyMove("F", true)
    made.B:Set(true)
    fake.Step(1)
    check(table.concat(order, ",") == "A" and made.B.Status == "After A", "B waits")
    hub:Unload()
    fake.Step(5)
    check(table.concat(order, ",") == "A", "ran " .. table.concat(order, ","))
end)

test("a setup that swaps jobs hands the turn to one it turns on", function(fake, Emberpine)
    local hub = Emberpine.new("Swap")
    local box = hub:Tab("Main"):Section("Box")
    local order, made = {}, {}
    for _, name in { "A", "New", "B", "C" } do
        made[name] = box:Toggle(name, {
            Run = function(job)
                job:Turn("Body", function()
                    table.insert(order, name)
                    job:Wait(50)
                end)
                job:Wait(1000)
            end,
        })
    end
    hub:Ready()
    for _, name in { "A", "B", "C" } do
        made[name]:Set(true)
    end
    fake.Step(1)
    hub:Apply({ A = false, B = false, C = true, New = true })
    fake.Step(1)
    check(table.concat(order, ",") == "A,C" and made.New.Status == "After C", table.concat(order, ",") .. " " .. tostring(made.New.Status))
    check(made.New.State == "waiting", "New is " .. made.New.State)
    hub:Unload()
end)

test("a player's button key stays with its own button", function(fake, Emberpine)
    local pressed = {}
    local function make(sections, renamed)
        local hub, made = Emberpine.new({ Title = "Shops", Renamed = renamed }), {}
        for _, name in sections do
            made[name] = hub:Tab("Main"):Section(name):Button(renamed and "Sell All" or "Sell", function()
                table.insert(pressed, name)
            end)
        end
        hub:Tab("Main"):Section("Other"):Toggle(renamed and "Sell All" or "Sell")
        hub:Ready()
        fake.Step(1)
        return hub, made
    end
    local hub, made = make({ "Farm", "Shop", "Bank" })
    hub:GiveKey(made.Shop):Set("H")
    fake.Step(2)
    hub:Unload()
    hub = make({ "Farm", "Shop", "Bank" }, { Sell = "SellAll" })
    fake.Press("H")
    check(table.concat(pressed, ",") == "Shop", "pressed " .. table.concat(pressed, ","))
    check(hub.Items.SellAll.KeyItem == nil, "the switch with that name has no key")
end)

test("a new job can join the line right after the holder was cancelled", function(fake, Emberpine)
    local hub = Emberpine.new("Line")
    local box = hub:Tab("Main"):Section("Box")
    local made, helper = {}, nil
    for _, name in { "A", "B", "C" } do
        made[name] = box:Toggle(name, {
            Run = function(job)
                if name == "A" then
                    helper = fake.Env.task.spawn(function()
                        job:Turn("Body", function()
                            fake.Env.task.wait(100)
                        end)
                    end)
                    job:Wait(1000)
                end
                job:Turn("Body", function()
                    job:Wait(50)
                end)
                job:Wait(1000)
            end,
        })
    end
    hub:Ready()
    made.A:Set(true)
    made.B:Set(true)
    fake.Step(1)
    fake.Env.task.cancel(helper)
    made.C:Set(true)
    fake.Step(1)
    check(made.B.State == "on" and made.C.State == "waiting" and made.C.Status == "After B", made.C.State .. " " .. tostring(made.C.Status))
    hub:Unload()
end)

test("one key per control in a share code", function(fake, Emberpine)
    local hub = Emberpine.new("Twice")
    local farm = hub:Tab("Main"):Section("Box"):Toggle("Farm")
    hub:Ready()
    local Guard = Emberpine.Test("guard")
    local item, real = Guard.Raw(farm), Guard.Raw(hub)
    real:GiveKey(item)
    item.KeyItem:Set("F")
    fake.Step(2)
    local text = fake.Files["Emberpine/Twice/configs/Main.json"]
    local saved = fake.Env.game:GetService("HttpService"):JSONDecode(text)
    table.insert(saved.Keys, { saved.Keys[1][1], "G" })
    check(#Emberpine.Test("config").Entries(saved.Keys, "string") == 1, "only the first counts")
end)

test("a locked control stays when its open menu is used", function(fake, Emberpine)
    local hub = Emberpine.new("Locks")
    local speed = hub:Tab("Main"):Section("Box"):Slider("Speed", { Min = 1, Max = 9 })
    hub:Ready()
    speed:Set(5)
    local list = Emberpine.Test("rowmenu").Items(Emberpine.Test("guard").Raw(speed))
    speed:Lock("Not now")
    for _, entry in list do
        if entry.Name == "Back to Default" then
            entry.Run()
        end
    end
    check(speed.Value == 5, "it keeps its value")
end)

test("Undo shows with messages off", function(fake, Emberpine)
    local hub = Emberpine.new("Quiet")
    hub:Tab("Main"):Section("Box"):Toggle("Farm")
    hub:Ready()
    hub:Set("Emberpine.Messages", false)
    fake.Step(0.5)
    hub:Say("Hello")
    fake.Step(0.5)
    check(rowOf(fake, "Hello") == nil, "others stay hidden")
    hub:Set("Emberpine.Code", 'EMBERPINE1 {"Format":1,"Hub":"Quiet","Values":[["Farm",true]]}')
    fake.Step(0.5)
    fake.Click(rowOf(fake, "Use It", "TextButton"))
    fake.Step(0.5)
    check(hub:Get("Farm") == true, "loaded")
    local undo = rowOf(fake, "Undo", "TextButton")
    check(undo ~= nil, "Undo is there")
    fake.Click(undo)
    fake.Step(0.5)
    check(hub:Get("Farm") == false, "and works")
end)

test("live text that never answers is let go", function(fake, Emberpine)
    local hub = Emberpine.new("Hang")
    local label = hub:Tab("Main"):Section("Box"):Label(function()
        coroutine.yield()
    end)
    hub:Ready()
    fake.Step(2)
    local held = Emberpine.Test("guard").Raw(hub).Scope.Held
    local function threads()
        local count = 0
        for thing in held do
            count += type(thing) == "thread" and 1 or 0
        end
        return count
    end
    label:Set("Plain")
    fake.Step(2)
    local least = threads()
    for _ = 1, 5 do
        label:Set(function()
            coroutine.yield()
        end)
        fake.Step(2)
        label:Set("Plain")
        fake.Step(1)
    end
    check(threads() <= least, "threads left " .. threads() .. " of " .. least)
end)

test("a helper cut off while it waits leaves nothing", function(fake, Emberpine)
    local hub = Emberpine.new("Pass")
    local box = hub:Tab("Main"):Section("Box")
    local signal = fake.Env.workspace.ChildAdded
    local job
    box:Toggle("Farm", {
        Every = 1,
        Run = function(given)
            job = given
            given:Add(fake.Env.task.spawn(function()
                given:Wait(signal)
            end))
        end,
    }):Set(true)
    hub:Ready()
    fake.Step(1)
    fake.Step(12)
    local count = 0
    for _ in job.Waits do
        count += 1
    end
    check(count <= 2, count .. " waits left")
end)

test("Add names the wrong part", function(fake, Emberpine)
    local hub = Emberpine.new("Sum")
    local ok, problem = pcall(function()
        hub:Data({ Coins = false }):Add("Coins")
    end)
    check(not ok and problem:find("Coins is a boolean", 1, true) ~= nil, tostring(problem))
end)

test("the third control with one name follows Renamed", function(fake, Emberpine)
    local function make(name, renamed)
        local hub, made = Emberpine.new({ Title = "Shop", Renamed = renamed }), {}
        local box = hub:Tab("Main"):Section("Box")
        for index = 1, 3 do
            made[index] = box:Toggle(name)
        end
        hub:Ready()
        fake.Step(1)
        return hub, made
    end
    local hub, made = make("Buy")
    for index = 1, 3 do
        made[index]:Set(true)
    end
    hub:GiveKey(made[3]):Set("K")
    fake.Step(2)
    hub:Unload()
    hub, made = make("Purchase", { Buy = "Purchase" })
    check(made[1].Value and made[2].Value, "the first two kept their value")
    check(made[3].Value, "the third lost its value")
    check(made[3].KeyItem and made[3].KeyItem.Value == "K", "the third lost its key")
    hub:Unload()
end)

test("a late button does not take another button's key", function(fake, Emberpine)
    local pressed = {}
    local function make(order)
        local hub = Emberpine.new("Late")
        local tab, made = hub:Tab("Main"), {}
        hub:Ready()
        for _, name in order do
            made[name] = tab:Section(name):Button("Sell", function()
                table.insert(pressed, name)
            end)
            fake.Step(1)
        end
        return hub, made
    end
    local hub, made = make({ "Farm", "Shop" })
    hub:GiveKey(made.Farm):Set("H")
    fake.Step(2)
    hub:Unload()
    make({ "Shop", "Farm" })
    fake.Press("H")
    fake.Step(1)
    check(table.concat(pressed, ",") == "Farm", "pressed " .. table.concat(pressed, ","))
end)

test("a player's key follows Renamed like the value does", function(fake, Emberpine)
    local function make(new)
        local hub = Emberpine.new({ Title = "R", Renamed = new and { Farm = "OldFarm" } or nil })
        local box = hub:Tab("Main"):Section("Box")
        local farm = box:Toggle("Farm")
        local old = new and box:Toggle("Old Farm")
        hub:Ready()
        fake.Step(1)
        return hub, farm, old
    end
    local hub, farm, old = make()
    farm:Set(true)
    hub:GiveKey(hub.Items.Farm):Set("K")
    fake.Step(3)
    hub:Unload()
    hub, farm, old = make(true)
    check(old.Value and not farm.Value, "the value moved")
    check(hub.Items.OldFarm.KeyItem ~= nil, "the key did not move")
    check(hub.Items.Farm.KeyItem == nil, "the new switch has the key")
    hub:GiveKey(hub.Items.Farm):Set("J")
    hub.Items.OldFarm.KeyItem:Set("None")
    fake.Step(3)
    hub:Unload()
    hub = make(true)
    check(hub.Items.Farm.KeyItem and hub.Items.Farm.KeyItem.Value == "J", "a key set after the update stays")
    check(hub.Items.OldFarm.KeyItem == nil, "the old switch took it")
end)

test("a saved friend who joins later is the picked player", function(fake, Emberpine)
    local players = fake.Env.game:GetService("Players")
    local me, bob = players.LocalPlayer, { Name = "bob", DisplayName = "Bob", UserId = 2 }
    local here = { me, bob }
    players.GetPlayers = function()
        return table.clone(here)
    end
    local function make()
        local hub = Emberpine.new("Follow")
        local friend = hub:Tab("Main"):Section("Box"):Dropdown("Friend", { Players = true })
        hub:Ready()
        fake.Step(1)
        return hub, friend
    end
    local hub, friend = make()
    friend:Set("Bob @bob")
    fake.Step(2)
    hub:Unload()
    here = { me }
    hub, friend = make()
    check(friend:Player() == nil, "not here yet")
    here = { me, bob }
    fake.Step(10)
    check(friend:Player() == bob, "Bob is here and saved, but Player() is " .. tostring(friend:Player()))
    hub:Unload()
end)

test("Reset leaves a pick that is already the default", function(fake, Emberpine)
    local hub = Emberpine.new("K")
    local names = { "Wolf", "Bear" }
    local enemy = hub:Tab("Main"):Section("Box"):Dropdown("Enemy", {
        Default = "Wolf",
        Values = function()
            return names
        end,
    })
    hub:Ready()
    fake.Step(1)
    names = { "Bear" }
    hub.Items.Enemy:Reload()
    check(enemy.Value == "Wolf", "stays " .. enemy.Value)
    enemy:Reset()
    check(enemy.Value == "Wolf", "reset gave " .. enemy.Value)
end)

test("Back to Default is not offered when it changes nothing", function(fake, Emberpine)
    local hub = Emberpine.new("K")
    local box = hub:Tab("Main"):Section("Box")
    local bag = box:Slider("Bag", { Min = 1, Max = 200, Default = 100 })
    local many = box:Dropdown("Many", { Values = { "A", "B" }, Default = { "A", "B" }, Many = true })
    hub:Ready()
    fake.Step(1)
    bag:SetRange(1, 50)
    many:SetValues({ "A", "C" })
    local function offered(item)
        for _, entry in Emberpine.Test("rowmenu").Items(item) do
            if entry.Name == "Back to Default" then
                return true
            end
        end
        return false
    end
    bag:Reset()
    many:Reset()
    check(not offered(hub.Items.Bag), "slider still offers it at " .. bag.Value)
    check(not offered(hub.Items.Many), "dropdown still offers it")
    bag:Set(20)
    many:Set({ "C" })
    check(offered(hub.Items.Bag) and offered(hub.Items.Many), "offered again after a change")
end)

test("numbered twins follow Renamed with their own keys, inner controls and buttons", function(fake, Emberpine)
    local pressed = {}
    local function make(name, button, renamed)
        local hub, made = Emberpine.new({ Title = "Zones", Renamed = renamed }), {}
        local box = hub:Tab("Main"):Section("Box")
        for index = 1, 4 do
            local farm = box:Toggle(name, { Key = true })
            local sell = box:Button(button, function()
                table.insert(pressed, index)
            end)
            made[index] = { Farm = farm, Size = farm:Slider("Size"), Sell = sell }
        end
        hub:Ready()
        fake.Step(1)
        return hub, made
    end
    local hub, made = make("Zone1", "Sell")
    for index, key in { "F", "G", "H", "J" } do
        made[index].Farm.KeyItem:Set(key)
        made[index].Size:Set(index * 10)
    end
    hub:GiveKey(made[4].Sell):Set("K")
    fake.Step(2)
    hub:Unload()
    hub, made = make("Area", "Sell All", { Zone1 = "Area", Sell = "SellAll" })
    for index, key in { "F", "G", "H", "J" } do
        check(made[index].Farm.KeyItem.Value == key, index .. " has key " .. made[index].Farm.KeyItem.Value)
        check(made[index].Size.Value == index * 10, index .. " has size " .. made[index].Size.Value)
    end
    fake.Press("K")
    check(table.concat(pressed, ",") == "4", "pressed " .. table.concat(pressed, ","))
    hub:Unload()
end)

test("saved friends who join later are found by a list with many picks", function(fake, Emberpine)
    local players = fake.Env.game:GetService("Players")
    local bob, cat = { Name = "bob", DisplayName = "bob", UserId = 2 }, { Name = "cat", DisplayName = "cat", UserId = 3 }
    local here = { players.LocalPlayer, bob, cat }
    players.GetPlayers = function()
        return table.clone(here)
    end
    local fired = 0
    local function make()
        local hub = Emberpine.new("Friends")
        local friends = hub:Tab("Main"):Section("Box"):Dropdown("Friends", { Players = true, Many = true })
        hub:Ready()
        fake.Step(1)
        return hub, friends
    end
    local hub, friends = make()
    friends:Set({ "bob", "cat" })
    fake.Step(2)
    hub:Unload()
    here = { players.LocalPlayer, bob }
    hub, friends = make()
    friends:On(function()
        fired += 1
        friends:Player()
    end)
    check(#friends:Player() == 1, "only bob is here")
    here = { players.LocalPlayer, bob, cat }
    check(#friends:Player() == 2 and friends:Has("cat"), "cat joined")
    friends:Player()
    fake.Step(1)
    check(fired == 1, "Changed ran " .. fired .. " times")
    hub:Unload()
end)

test("controls without a value can be reset", function(fake, Emberpine)
    local hub = Emberpine.new("Plain")
    local box = hub:Tab("Main"):Section("Box")
    local button = box:Button("Go", { Id = "Go", Run = function() end })
    local all = {
        button,
        box:Label("Hello"),
        box:Paragraph("Title", "Text"),
        box:Stats({ "Wins" }),
        box:Progress("Done"),
    }
    hub:Ready()
    fake.Step(1)
    for index, item in all do
        check(item:Reset() == false, "control " .. index .. " was reset")
    end
    local ok, problem = pcall(hub.Set, hub, "Go", 5)
    check(not ok and problem:find('"Go" has no value to set', 1, true), tostring(problem))
    hub:Unload()
end)

local function grip(fake, name)
    for _, object in rowOf(fake, name).Parent.Parent:GetChildren() do
        if object:IsA("TextButton") then
            return object
        end
    end
end

test("the size sliders change the menu when you let go", function(fake, Emberpine)
    fake.Resize(1920, 1080)
    local hub, _, go = ready(fake, Emberpine, "Sliders")
    local Surface, Fit = Emberpine.Test("surface"), Emberpine.Test("fit")
    go()
    hub:Select("Settings")
    fake.Step(1)
    local bar = grip(fake, "Menu Size")
    local at, size = bar.AbsolutePosition, bar.AbsoluteSize
    local drag = fake.Hold(bar, at.X + size.X, at.Y + 5)
    fake.Step(0.2)
    check(hub:Get("Emberpine.Size") == 150 and hub.Look.Size == 100 and Surface.Factor(hub) == 1, "nothing moves while you drag")
    hub:SetLook("Tips", false)
    fake.Step(0.2)
    check(hub:Get("Emberpine.Size") == 150, "another setting does not pull it back")
    drag.Up()
    fake.Step(0.5)
    check(hub.Look.Size == 150 and Surface.Factor(hub) == 1.5 and hub.Look.Text == 100, "bigger after letting go")
    hub:Set("Emberpine.Size", "L")
    check(hub.Look.Size == 115 and hub:Get("Emberpine.Size") == 115, "the old names still work")
    hub:Set("Emberpine.Size", 100)
    fake.Step(0.5)

    local before, wide = rowOf(fake, "Menu Size").TextSize, hub.Window.Frame.AbsoluteSize
    local frame, high = hub.Window.Frame, rowOf(fake, "Theme").Parent.Size.Y.Offset
    bar = grip(fake, "Text Size")
    at, size = bar.AbsolutePosition, bar.AbsoluteSize
    drag = fake.Hold(bar, at.X + size.X, at.Y + 5)
    fake.Step(0.2)
    check(hub.Window.Frame == frame, "the row under the mouse stays")
    drag.Up()
    fake.Step(1)
    check(hub.Look.Text == 160 and Fit.Text == 160, "text " .. hub.Look.Text)
    local after = rowOf(fake, "Menu Size").TextSize
    check(math.abs(after / before - 1.6) < 0.05, before .. " became " .. after)
    check(rowOf(fake, "Theme").Parent.Size.Y.Offset > high, "rows grow with it")
    check(hub.Window.Frame.AbsoluteSize.X == wide.X and hub.Window.Frame.AbsoluteSize.Y == wide.Y, "the window does not")
    check(hub.Window.Tab.Name == "Settings" and hub:Get("Emberpine.Text") == 160, "still in the settings")
    hub:Set("Emberpine.Text", 70)
    fake.Step(1)
    check(rowOf(fake, "Menu Size").TextSize < before, "smaller too")
    hub:Unload()
    hub = Emberpine.new("Sliders")
    check(hub.Look.Text == 70 and hub.Look.Size == 100, "both are saved")
    check(#fake.Errors == 0, table.concat(fake.Errors, " | "))
end)

test("text size is the same in every menu and keeps the search", function(fake, Emberpine)
    local one, box, go = ready(fake, Emberpine, { Title = "One", TextSize = 120 })
    box:Toggle("Alpha")
    go()
    local two, _, start = ready(fake, Emberpine, "Two")
    start()
    check(one.Look.Text == 120 and rowOf(fake, "Alpha").TextSize == math.round(19 * 1.2 * 1.15), "set by the script")
    one.Window.Find.Text = "alpha"
    fake.Step(1)
    two:Set("Emberpine.Text", 100)
    fake.Step(1)
    check(one.Look.Text == 100 and rowOf(fake, "Alpha").TextSize == math.round(19 * 1.15), "both follow")
    check(one.Window.Query == "alpha" and one.Window.Find.Text == "alpha", "the search is still there")
    table.clear(fake.Warnings)
    Emberpine.new({ Title = "Three", TextSize = 500 })
    check(table.concat(fake.Warnings):find("70 to 160", 1, true) ~= nil, "a wrong text size says so")
end)

test("the side list and messages follow the text size", function(fake, Emberpine)
    local hub, box, go = ready(fake, Emberpine, "Follow")
    box:Toggle("Alpha", { Default = true, Listed = true })
    go()
    hub:Toggle(false)
    fake.Step(0.5)
    local small = rowOf(fake, "Alpha").TextSize
    hub:SetLook("Text", 150)
    fake.Step(0.5)
    check(rowOf(fake, "Alpha").TextSize > small, "side list")
    hub:Say("Bravo")
    fake.Step(0.2)
    check(rowOf(fake, "Bravo").TextSize == math.round(19 * 1.5 * 1.15), "message")
    hub:Toggle(true)
    fake.Step(1)
    check(#fake.Errors == 0, table.concat(fake.Errors, " | "))
end)

test("a search while the menu is hidden after a text change leaves nothing behind", function(fake, Emberpine)
    local hub, box, go = ready(fake, Emberpine, "Hidden")
    box:Toggle("Alpha")
    go()
    hub.Window.Find.Text = "alp"
    fake.Step(0.5)
    hub:Toggle(false)
    hub:SetLook("Text", 140)
    fake.Step(0.5)
    hub.Window:Search("sli")
    hub:Toggle(true)
    fake.Step(1)
    check(hub.Window.Find.Text == "alp" and hub.Window.Query == "alp", "the search is back")
    hub:Unload()
    fake.Step(5)
    check(fake.Links == 0, "left " .. fake.Links)
    check(#fake.Errors == 0, table.concat(fake.Errors, " | "))
end)

test("a tab picked while hidden wins over the search from before a text change", function(fake, Emberpine)
    local hub, box, go = ready(fake, Emberpine, "Pick")
    box:Toggle("Alpha")
    go()
    hub.Window.Find.Text = "alp"
    fake.Step(0.5)
    hub:Toggle(false)
    hub:SetLook("Text", 140)
    fake.Step(0.5)
    hub:Select("Settings")
    hub:Toggle(true)
    fake.Step(1)
    check(hub.Window.Query == "" and hub.Window.Tab.Name == "Settings", "search " .. hub.Window.Query)
    check(#fake.Errors == 0, table.concat(fake.Errors, " | "))
end)

test("messages stay on a narrow screen with big text", function(fake, Emberpine)
    fake.Resize(390, 800)
    local hub, _, go = ready(fake, Emberpine, "Narrow")
    go()
    hub:SetLook("Text", 160)
    fake.Step(0.5)
    check(hub.Toast.Holder.Size.X.Offset <= 390 - 28, "wide " .. hub.Toast.Holder.Size.X.Offset)
    check(#fake.Errors == 0, table.concat(fake.Errors, " | "))
end)

test("two quick text changes keep the search", function(fake, Emberpine)
    local hub, box, go = ready(fake, Emberpine, "Quick")
    box:Toggle("Alpha")
    go()
    hub.Window.Find.Text = "alp"
    fake.Step(0.5)
    hub:SetLook("Text", 120)
    fake.Step(0.03)
    hub:SetLook("Text", 140)
    fake.Step(1)
    check(hub.Window.Query == "alp" and hub.Window.Results ~= nil, "search " .. hub.Window.Query)
    check(#fake.Errors == 0, table.concat(fake.Errors, " | "))
end)
