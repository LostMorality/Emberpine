local function seen(fake, object)
    while object and object ~= fake.Holder do
        if object:IsA("GuiObject") and object.Visible == false then
            return false
        end
        object = object.Parent
    end
    return object ~= nil
end

local function found(fake, word, class)
    return fake.Find(function(object)
        return object:IsA(class or "TextLabel") and (object.Text or ""):find(word, 1, true) == 1 and seen(fake, object)
    end)
end

local function right(fake, object)
    object.InputBegan:Fire({ UserInputType = fake.Env.Enum.UserInputType.MouseButton2, Position = fake.Env.Vector3.new() })
    fake.Step(0.2)
end

local function pick(fake, name)
    fake.Click(found(fake, name, "TextButton"))
    fake.Step(0.2)
end

local function pad(fake, key, down)
    local Enum = fake.Env.Enum
    fake.Input[down and "InputBegan" or "InputEnded"]:Fire(
        { UserInputType = Enum.UserInputType.Gamepad1, KeyCode = Enum.KeyCode[key], Position = fake.Env.Vector3.new() },
        false
    )
end

local function strip(fake)
    return fake.Find(function(object)
        return object.Name == "List" and seen(fake, object)
    end)
end

local function listed(fake, word)
    for _, object in strip(fake) and strip(fake):GetDescendants() or {} do
        if (object:IsA("TextLabel") or object:IsA("TextButton")) and object.Text:find(word, 1, true) == 1 then
            return object
        end
    end
    return nil
end

local function touch(fake)
    fake.Input.TouchEnabled, fake.Input.MouseEnabled = true, false
end

for _, deferred in { false, true } do
    local kind = deferred and ", deferred" or ""

    test("a player's own key" .. kind, function(fake, Emberpine)
        fake.Deferred = deferred
        local sold = 0
        local function make()
            local hub = Emberpine.new("Mine")
            local box = hub:Tab("Main"):Section("Box")
            local fly = box:Toggle("Fly")
            local farm = box:Toggle("Farm", { Key = "G" })
            box:Button("Sell", function()
                sold += 1
            end)
            hub:Ready()
            fake.Step(1)
            return hub, fly, farm
        end
        local hub, fly, farm = make()
        right(fake, found(fake, "Farm"))
        check(not found(fake, "Set Key", "TextButton") and found(fake, "Pin to Side List", "TextButton"), "its author gave it a key")
        fake.Click(fake.Find(function(object)
            return object:IsA("TextButton") and object.ZIndex == 50
        end))
        fake.Step(0.2)
        right(fake, found(fake, "Fly"))
        check(not found(fake, "Back to Default", "TextButton"), "nothing to go back to")
        pick(fake, "Set Key")
        check(found(fake, "Press a key", "TextButton"), "it listens")
        fake.Press("Escape")
        fake.Step(0.2)
        check(fly.KeyItem == nil and not found(fake, "No key", "TextButton"), "escape leaves nothing behind")
        right(fake, found(fake, "Fly"))
        pick(fake, "Set Key")
        fake.Press("G")
        fake.Step(0.2)
        check(found(fake, "Also used by Farm"), "says who has it")
        check(fly.Value == false, "picking the key does not press it")
        fake.Press("G")
        check(fly.Value and farm.Value, "one key, two switches")
        right(fake, found(fake, "Sell", "TextButton"))
        pick(fake, "Set Key")
        fake.Press("H")
        fake.Step(0.2)
        fake.Press("H")
        check(sold == 1, "the button key works, " .. sold)
        fake.Step(2)
        hub:Unload()
        hub, fly, farm = make()
        check(fly.KeyItem and fly.KeyItem.Value == "G" and found(fake, "H", "TextButton"), "both keys are back")
        fake.Press("H")
        check(sold == 2, "and work, " .. sold)
        right(fake, found(fake, "Fly"))
        pick(fake, "Remove Key")
        fly:Set(false)
        fake.Press("G")
        check(fly.KeyItem == nil and fly.Value == false, "removed")
        fake.Step(2)
        hub:Unload()
        hub, fly = make()
        check(fly.KeyItem == nil, "and stays removed")
        right(fake, found(fake, "Fly"))
        pick(fake, "Set Key")
        hub:Unload()
        fake.Step(1)
        check(#fake.Errors == 0 and fake.Env.getgenv().EmberpineCapture == nil, "unload while it listens")
    end)

    test("the row menu goes back to the default" .. kind, function(fake, Emberpine)
        fake.Deferred = deferred
        local hub = Emberpine.new("Back")
        local box = hub:Tab("Main"):Section("Box")
        local speed = box:Slider("Speed", { Default = 5 })
        local quiet = box:Slider("Quiet", { Menu = false })
        hub:Ready()
        fake.Step(1)
        speed:Set(50)
        quiet:Set(50)
        right(fake, found(fake, "Quiet"))
        check(hub.Popup == nil, "Menu = false has no menu")
        right(fake, found(fake, "Speed"))
        check(not found(fake, "Set Key", "TextButton") and not found(fake, "Pin to", "TextButton"), "only what applies")
        pick(fake, "Back to Default")
        check(speed.Value == 5 and hub.Popup == nil, "back at " .. speed.Value)
        right(fake, found(fake, "Speed"))
        check(hub.Popup == nil, "nothing left to offer")
        speed:Set(9)
        speed:Lock()
        speed:Lock("Wait")
        right(fake, found(fake, "Speed"))
        check(hub.Popup == nil, "not on a locked one")
    end)

    test("holding a name on touch" .. kind, function(fake, Emberpine)
        fake.Deferred = deferred
        touch(fake)
        local hub = Emberpine.new("Hold")
        local box = hub:Tab("Main"):Section("Box")
        local fly = box:Toggle("Fly", { Tip = "Flies around." })
        local bare = box:Toggle("Bare")
        hub:Ready()
        fake.Step(1)
        local finger = fake.Hold(found(fake, "Bare"), 10, 10, true)
        fake.Step(0.2)
        finger.Move(10, 40)
        fake.Step(2)
        finger.Up()
        check(hub.Popup == nil, "scrolling opens nothing")
        finger = fake.Hold(found(fake, "Bare"), 10, 10, true)
        fake.Step(0.2)
        finger.Up()
        fake.Step(2)
        check(hub.Popup == nil, "a tap opens nothing")
        finger = fake.Hold(found(fake, "Bare"), 10, 10, true)
        fake.Step(0.7)
        check(hub.Popup ~= nil and not found(fake, "Set Key", "TextButton"), "no keys without a keyboard")
        local row = found(fake, "Bare")
        fake.Click(row.Parent)
        fake.Click(found(fake, "Pin to Side List", "TextButton"))
        check(hub.Popup ~= nil and not hub:Pinned(bare), "lifting the finger presses nothing")
        finger.Up()
        fake.Step(0.3)
        check(bare.Value == false and hub.Popup ~= nil, "the menu stays")
        pick(fake, "Pin to Side List")
        check(hub:Pinned(bare), "then a tap works")
        fake.Click(found(fake, "Bare").Parent)
        check(bare.Value == true, "and the switch works again")
        finger = fake.Hold(found(fake, "Fly"), 10, 10, true)
        fake.Step(0.7)
        check(hub.Popup == nil, "the tooltip comes first")
        fake.Step(0.6)
        check(hub.Popup ~= nil and found(fake, "Flies around."), "then the menu, with the tip in it")
        finger.Up()
        fake.Step(0.3)
        finger = fake.Hold(found(fake, "Fly"), 10, 10, true)
        hub:Unload()
        fake.Step(2)
        check(#fake.Errors == 0 and fly.Value == false, "unload while holding")
    end)

    test("pins in the side list" .. kind, function(fake, Emberpine)
        fake.Deferred = deferred
        local function make()
            local hub = Emberpine.new("Pins")
            local box = hub:Tab("Main"):Section("Box")
            local fly = box:Toggle("Fly", { Pin = true })
            local farm = box:Toggle("Farm")
            local kill = box:Toggle("Kill", { Risk = true, Pin = true })
            hub:Ready()
            fake.Step(1)
            return hub, fly, farm, kill
        end
        local hub, fly, farm, kill = make()
        check(fake.Warnings[1] and fake.Warnings[1]:find("Risk", 1, true), "a risky pin is refused")
        check(not hub:Pinned(kill), "Risk is never pinned")
        right(fake, found(fake, "Kill"))
        check(not found(fake, "Pin to", "TextButton"), "nor offered")
        right(fake, found(fake, "Farm"))
        pick(fake, "Pin to Side List")
        hub:Toggle(false)
        fake.Step(0.5)
        check(listed(fake, "Fly") and listed(fake, "Farm") and not listed(fake, "Kill"), "listed while off")
        local row = fake.Hold(listed(fake, "Farm"), 5, 5)
        row.Up()
        fake.Step(0.2)
        check(farm.Value == true and hub.Open == false, "a tap flips it")
        row = fake.Hold(listed(fake, "Farm"), 5, 5)
        row.Move(5, 60)
        row.Up()
        fake.Step(0.2)
        check(farm.Value == true and hub.Look.Dock ~= nil, "a drag only moves the list")
        farm:Lock("No")
        fake.Hold(listed(fake, "Farm"), 5, 5).Up()
        check(farm.Value == true, "a locked one stays")
        farm:Lock()
        fly:Show(false)
        fake.Step(0.2)
        check(not listed(fake, "Fly"), "a hidden control is not listed")
        fly:Show(true)
        hub:Toggle(true)
        fake.Step(0.2)
        right(fake, found(fake, "Fly"))
        pick(fake, "Pin to Side List")
        hub:Toggle(false)
        fake.Step(2)
        check(not listed(fake, "Fly"), "the player beats the author")
        hub:Unload()
        hub, fly, farm = make()
        check(hub:Pinned(farm) and not hub:Pinned(fly), "both choices are saved")
        hub:Unload()
        check(#fake.Errors == 0, "clean")
    end)

    test("Pause Everything" .. kind, function(fake, Emberpine)
        fake.Deferred = deferred
        local passes = 0
        local function make()
            local hub = Emberpine.new("Pause")
            local box = hub:Tab("Main"):Section("Box")
            local other = box:Toggle("Other", true)
            local farm = box:Toggle("Farm", {
                Changed = function(on)
                    if not on then
                        other:Set(false)
                    end
                end,
                Run = function(job)
                    passes += 1
                    while job:Wait(1) do
                    end
                end,
            })
            local keep = box:Toggle("Keep", { Default = true, Pause = false })
            local off = box:Toggle("Off")
            hub:Ready()
            fake.Step(1)
            return hub, farm, other, keep, off
        end
        local hub, farm, other, keep, off = make()
        check(hub.Paused == false, "not paused")
        farm:Set(true)
        fake.Step(1)
        hub:Set("Emberpine.Pause", true)
        fake.Step(2)
        check(hub.Paused and not farm.Value and not other.Value and keep.Value, "all but Keep are off")
        check(found(fake, "Paused") ~= nil, "the bar says so")
        local file = fake.Files["Emberpine/Pause/configs/Main.json"]
        check(file:find('"Farm",true', 1, true), "saved as on")
        hub.Config:Save()
        check(fake.Files["Emberpine/Pause/configs/Main.json"]:find('"Farm",true', 1, true), "also by hand")
        off:Set(true)
        hub:Pause(false)
        fake.Step(1)
        check(farm.Value and other.Value and off.Value and passes == 2, "the same ones are back")
        check(hub:Get("Emberpine.Pause") == false, "the switch follows")
        hub:Pause()
        farm:Set(true)
        farm:Set(false)
        hub:Pause(false)
        check(not farm.Value and off.Value, "switched off while paused stays off")
        hub.Config:Save("One")
        hub.Config:Save("Two")
        farm:Set(true)
        off:Set(false)
        hub:Pause(true)
        check(hub.Config:Load("One"), "loads")
        check(not farm.Value and not off.Value, "loading starts nothing while paused")
        hub:Pause(false)
        check(not farm.Value and off.Value, "the loaded setup comes back")
        hub.Config:Load("Two")
        hub:Pause(true)
        local late = hub.Tabs[1].Sections[1]:Toggle("Late", true)
        fake.Step(1)
        check(late.Value == false, "a new control waits too")
        hub:Unload()
        fake.Step(1)
        hub, farm = make()
        check(hub.Config.Current == "Main" and not hub.Paused and #fake.Errors == 0, "a new run is not paused")
        hub.Config:Load("Two")
        check(farm.Value, "and Farm was kept")
        hub:Pause(true)
        hub:Unload()
        fake.Step(1)
        check(#fake.Errors == 0, "unload while paused")
    end)

    test("a key for Pause Everything" .. kind, function(fake, Emberpine)
        fake.Deferred = deferred
        local function make()
            local hub = Emberpine.new("Pause")
            local farm = hub:Tab("Main"):Section("Box"):Toggle("Farm", { Default = true, KeyMode = "Hold", Key = "F" })
            hub:Ready()
            fake.Step(1)
            return hub, farm
        end
        local hub, farm = make()
        hub:Set("Emberpine.PauseKey", "P")
        fake.Step(2)
        fake.Press("P")
        check(hub.Paused and not farm.Value, "on")
        fake.Press("P")
        check(not hub.Paused and farm.Value, "off")
        farm:Set(false)
        fake.KeyMove("F", true)
        check(farm.Value, "held on")
        fake.Press("P")
        check(not farm.Value, "paused")
        fake.KeyMove("F", false)
        fake.Press("P")
        check(not farm.Value, "a held switch does not come back by itself")
        hub.Items["Emberpine.PauseKey"]:SetMode("Hold")
        fake.Step(2)
        hub:Unload()
        hub = make()
        check(hub.Items["Emberpine.PauseKey"]:Saved() == "P:Hold", "the key is saved")
        fake.KeyMove("P", true)
        check(hub.Paused, "held")
        fake.KeyMove("P", false)
        check(not hub.Paused, "let go")
    end)

    test("a share code asks first" .. kind, function(fake, Emberpine)
        fake.Deferred = deferred
        local hub = Emberpine.new("Share")
        local box = hub:Tab("Main"):Section("Box")
        local speed = box:Slider("Speed")
        local all = {}
        for index = 1, 7 do
            all[index] = box:Toggle("Go" .. index, { Risk = index == 7 or nil })
        end
        hub:Ready()
        fake.Step(1)
        local empty = hub.Config:Share()
        hub:Set("Emberpine.Code", empty)
        fake.Step(0.5)
        check(not found(fake, "Use It", "TextButton"), "no question when nothing changes")
        fake.Step(20)
        speed:Set(9)
        for _, item in all do
            item:Set(true)
        end
        local code = hub.Config:Share()
        for _, item in all do
            item:Set(false)
        end
        speed:Set(3)
        fake.Step(2)
        local before = hub.Config.Current
        hub:Set("Emberpine.Code", code)
        fake.Step(0.5)
        check(speed.Value == 3 and not all[1].Value and all[1].Wanted == nil, "looking changes nothing")
        check(found(fake, "8 settings change."), "how many")
        local text = found(fake, "8 settings change.").Text
        check(text:find("Turns on: Go7 (Risky), Go1, Go2, Go3, Go4 and 2 more", 1, true), text)
        fake.Click(found(fake, "Cancel", "TextButton"))
        fake.Step(1)
        check(speed.Value == 3 and hub.Config.Current == before, "cancel does nothing")
        hub:Set("Emberpine.Code", code)
        fake.Step(0.5)
        fake.Click(found(fake, "Use It", "TextButton"))
        fake.Step(1)
        local made = hub.Config.Current
        check(speed.Value == 9 and all[7].Value and made ~= before, "used")
        fake.Click(found(fake, "Undo", "TextButton"))
        fake.Step(2)
        check(speed.Value == 3 and not all[7].Value and hub.Config.Current == before, "undone")
        check(not fake.Files["Emberpine/Share/configs/" .. made .. ".json"], "the pasted setup is gone")
        hub:Set("Emberpine.Code", code)
        fake.Step(0.5)
        hub:Unload()
        fake.Step(1)
        check(#fake.Errors == 0 and speed.Value == 3, "unload during the question")
    end)

    test("undo after picking another setup" .. kind, function(fake, Emberpine)
        fake.Deferred = deferred
        local hub = Emberpine.new("Undo")
        local speed = hub:Tab("Main"):Section("Box"):Slider("Speed")
        hub:Ready()
        speed:Set(1)
        hub.Config:Save("One")
        hub.Config:Save("Two")
        speed:Set(3)
        fake.Step(1)
        hub:Set("Emberpine.Config", "One")
        fake.Step(1)
        check(speed.Value == 1, "loaded")
        fake.Click(found(fake, "Undo", "TextButton"))
        fake.Step(2)
        check(speed.Value == 3 and hub.Config.Current == "Two" and hub:Get("Emberpine.Config") == "Two", "back")
        check(not found(fake, "Undo", "TextButton"), "one undo")
        hub:Set("Emberpine.Auto", false)
        speed:Set(8)
        hub:Set("Emberpine.Config", "One")
        fake.Step(1)
        fake.Click(found(fake, "Undo", "TextButton"))
        fake.Step(2)
        check(speed.Value == 8 and hub.Config.State == "Unsaved", "unsaved changes too, " .. hub.Config.State)
        hub.Config:Load("One")
        check(speed.Value == 1, "the other file is untouched")
        hub:Unload()
    end)
end

test("saved keys follow a renamed control", function(fake, Emberpine)
    local hub = Emberpine.new("Names")
    local farm = hub:Tab("Main"):Section("Box"):Toggle("Farm")
    hub:Ready()
    hub:GiveKey(farm):Set("K")
    hub:Pin(farm, true)
    fake.Step(2)
    hub:Unload()
    hub = Emberpine.new({ Title = "Names", Renamed = { Farm = "Mine" } })
    farm = hub:Tab("Other"):Section("Box"):Toggle("Mine")
    local fresh = hub:Tab("Other"):Section("Box"):Toggle("Second")
    hub:Ready()
    check(farm.KeyItem and farm.KeyItem.Value == "K" and hub:Pinned(farm), "key and pin moved along")
    check(fresh.KeyItem == nil and not hub:Pinned(fresh), "nobody else got them")
    hub:Unload()
end)

test("broken keys and pins in a file do no harm", function(fake, Emberpine)
    local folder = "Emberpine/Bad"
    fake.Folders["Emberpine"], fake.Folders[folder], fake.Folders[folder .. "/configs"] = true, true, true
    for _, text in
        {
            '{"Look":{"Pins":5,"Pause":"P:"}}',
            '{"Look":{"Pins":[1,["a"],["b",3]],"Pause":"Nope:Hold"}}',
            '{"Look":{"Pins":{"x":true},"Pause":[1]}}',
        }
    do
        fake.Files[folder .. "/menu.json"] = text
        fake.Files[folder .. "/configs/Main.json"] = '{"Format":1,"Hub":"Bad","Values":[],"Keys":[3,["x"],["y","Nope"],["z","F",4]]}'
        local hub = Emberpine.new("Bad")
        local farm = hub:Tab("Main"):Section("Box"):Toggle("Farm")
        hub:Ready()
        fake.Step(1)
        check(farm.KeyItem == nil and not hub:Pinned(farm), "nothing taken over")
        hub:Unload()
    end
end)

test("the side list has a limit", function(fake, Emberpine)
    local hub = Emberpine.new("Full")
    local box, all = hub:Tab("Main"):Section("Box"), {}
    for index = 1, 10 do
        all[index] = box:Toggle("Pin" .. index, { Pin = index < 9 })
    end
    hub:Ready()
    fake.Step(1)
    hub:Pin(all[9], true)
    fake.Step(0.2)
    check(not hub:Pinned(all[9]) and found(fake, "The side list is full"), "full")
    hub:Pin(all[1], false)
    hub:Pin(all[9], true)
    check(hub:Pinned(all[9]), "room again")
    fake.Resize(640, 360)
    fake.Step(1)
    check(#(hub:Pins()) == 5, "5 on a phone")
end)

test("a pin on touch is big enough", function(fake, Emberpine)
    touch(fake)
    fake.Resize(640, 360)
    local hub = Emberpine.new("Big")
    hub:Tab("Main"):Section("Box"):Toggle("Fly", { Pin = true })
    hub:Ready()
    fake.Step(1)
    hub:Set("Emberpine.Size", "S")
    hub:Toggle(false)
    fake.Step(1)
    check(listed(fake, "Fly").AbsoluteSize.Y >= 40, "row is " .. listed(fake, "Fly").AbsoluteSize.Y)
end)

test("search finds words in any order", function(fake, Emberpine)
    local calls = 0
    local hub = Emberpine.new("Search")
    local tab = hub:Tab("Combat")
    local box = tab:Section("Aim")
    box:Toggle("Auto Farm")
    box:Toggle("WalkSpeed", { Words = "fast run" })
    box:Slider("Range", { Tip = "How far auto farm looks." })
    box:Pick("Target", { Values = { "Ice Wolf", "Bear" } })
    box:Pick("Live", {
        Values = function()
            calls += 1
            return { "Ghost" }
        end,
    })
    tab:Page("Deep Sea"):Section("Fish"):Toggle("Bait")
    hub:Ready()
    fake.Step(1)
    local before = calls
    local function results(word)
        hub.Window:Search(word)
        fake.Step(0.3)
        local names = {}
        local view = hub.Window.Results
        for item, row in view.Rows do
            table.insert(names, { item.Text, row.Frame.Parent.Parent.LayoutOrder * 100 + row.Frame.LayoutOrder })
        end
        table.sort(names, function(a, b)
            return a[2] < b[2]
        end)
        for index, entry in names do
            names[index] = entry[1]
        end
        return table.concat(names, ",")
    end
    check(results("farm auto") == "Auto Farm,Range", results("farm auto"))
    check(results("autofarm"):find("Auto Farm", 1, true) == 1, "without the space")
    check(results("walk speed") == "WalkSpeed", results("walk speed"))
    check(results("run"):find("WalkSpeed", 1, true) == 1, "Words, " .. results("run"))
    check(results("icewolf") == "Target" and results("ghost") == "Live" and calls == before, "values, without calling the list")
    check(results("deep sea") == "Bait" and results("fish") == "Bait", "pages and sections")
    check(results("ati farm") == "Auto Farm" and found(fake, "Nothing has that name") ~= nil, "close names, " .. results("ati farm"))
    check(results("wakspeed") == "WalkSpeed", "typo")
    results("qqqqqqqqqqqq")
    check(found(fake, "No setting matches") ~= nil and not found(fake, "Nothing has"), "really nothing")
    check(results("%") == "" and #fake.Errors == 0, "odd letters")
end)

test("two menus do not cover each other", function(fake, Emberpine)
    local one, two = Emberpine.new("One"), Emberpine.new("Two")
    one:Tab("Main"):Section("Box"):Toggle("A", { Pin = true })
    two:Tab("Main"):Section("Box"):Toggle("B", { Pin = true })
    one:Ready()
    two:Ready()
    fake.Step(1)
    local a, b = one.Window.Frame.Position, two.Window.Frame.Position
    check(b.X.Offset - a.X.Offset == 32 and b.Y.Offset - a.Y.Offset == 32, "a bit away")
    check(two.Gui.DisplayOrder > one.Gui.DisplayOrder, "the new one is in front")
    local spot = one.Window.Frame.AbsolutePosition
    fake.Hold(one.Window.Frame, spot.X + 5, spot.Y + 100).Up()
    check(one.Gui.DisplayOrder > two.Gui.DisplayOrder, "a click brings it to the front")
    fake.Hold(one.Window.Frame, spot.X + 200, spot.Y + 200).Up()
    check(one.Gui.DisplayOrder > two.Gui.DisplayOrder, "the one behind does not come through")
    two:Toggle(false)
    two:Toggle(true)
    check(two.Gui.DisplayOrder > one.Gui.DisplayOrder, "opening does too")
    one:Toggle(false)
    two:Toggle(false)
    fake.Step(1)
    local UDim2 = fake.Env.UDim2
    one.Dock.Frame.Size, two.Dock.Frame.Size = UDim2.fromOffset(220, 100), UDim2.fromOffset(220, 80)
    one.Dock:Place()
    two.Dock:Place()
    local first, second = one.Dock.Frame.Position.Y.Offset, two.Dock.Frame.Position.Y.Offset
    check(second >= first + 100 or second + 80 <= first, ("lists at %d and %d"):format(first, second))
    one:Unload()
    fake.Step(1)
    check(math.abs(two.Dock.Frame.Position.Y.Offset - (720 - 80) / 2) < 2, "moves up when the first is gone")
    two:Unload()
    check(#fake.Env.getgenv().EmberpineMenus.List == 0, "nothing left behind")
end)

test("menus of an unknown version are left alone", function(fake, Emberpine)
    local strange = { Version = 99, List = "?" }
    fake.Env.getgenv().EmberpineMenus = strange
    local hub = Emberpine.new("Alone")
    hub:Tab("Main"):Section("Box"):Toggle("A", { Pin = true })
    hub:Ready()
    fake.Step(1)
    fake.Hold(hub.Window.Frame, 600, 300).Up()
    hub:Toggle(false)
    fake.Step(1)
    check(listed(fake, "A") ~= nil, "still works")
    hub:Unload()
    check(strange.List == "?" and fake.Env.getgenv().EmberpineMenus == strange and #fake.Errors == 0, "untouched")
end)

test("Center puts it in the middle", function(fake, Emberpine)
    local one, two = Emberpine.new("One"), Emberpine.new("Two")
    one:Ready()
    two:Ready()
    two:Select("Settings")
    fake.Step(1)
    for _, object in two.Gui:GetDescendants() do
        if object:IsA("TextButton") and object.Text == "Center" then
            fake.Click(object)
        end
    end
    fake.Step(0.5)
    check(two.Window.Frame.Position.X.Offset == one.Window.Frame.Position.X.Offset, "in the middle")
end)

test("size XL", function(fake, Emberpine)
    fake.Resize(1920, 1080)
    local hub = Emberpine.new({ Title = "Size", Size = "XL" })
    hub:Ready()
    fake.Step(1)
    local Surface = Emberpine.Test("surface")
    check(#fake.Warnings == 0 and Surface.Factor(hub) == 1.5, "1.5 on a big screen")
    for size, factor in { S = 0.88, M = 1, L = 1.15 } do
        hub:Set("Emberpine.Size", size)
        check(Surface.Factor(hub) == factor, size)
    end
    hub:Set("Emberpine.Size", "XL")
    fake.Step(2)
    fake.Resize(900, 500)
    fake.Step(2)
    local size = hub.Window.Frame.AbsoluteSize
    check(Surface.Factor(hub) < 1.5 and size.X <= 900 and size.Y <= 500, ("fits, %d x %d"):format(size.X, size.Y))
    hub:Unload()
    hub = Emberpine.new("Size")
    check(hub.Look.Size == 150, "saved")
end)

test("controller buttons", function(fake, Emberpine)
    local hub = Emberpine.new({ Title = "Pad", OpenKey = "ButtonSelect" })
    local box = hub:Tab("Main"):Section("Box")
    local fly = box:Toggle("Fly", { Key = "ButtonX" })
    local aim = box:Toggle("Aim", { Key = "ButtonL2", KeyMode = "Hold" })
    local own = box:Key("Dash", "None")
    hub:Ready()
    fake.Step(1)
    check(#fake.Warnings == 0 and found(fake, "Pad X", "TextButton") and found(fake, "Hold Pad L2", "TextButton"), "short names")
    fly.KeyItem:Set("ButtonSelect")
    local room = -found(fake, "Fly").Size.X.Offset - 58
    check(room >= #"Pad Select" * 8, "room for a long name, " .. room)
    fly.KeyItem:Set("ButtonX")
    pad(fake, "ButtonSelect", true)
    pad(fake, "ButtonSelect", false)
    check(hub.Open == false, "open key")
    pad(fake, "ButtonSelect", true)
    fake.Step(0.2)
    pad(fake, "ButtonX", true)
    pad(fake, "ButtonX", false)
    check(fly.Value == true, "toggle")
    pad(fake, "ButtonL2", true)
    check(aim.Value == true, "held")
    pad(fake, "ButtonL2", false)
    check(aim.Value == false, "let go")
    fake.Click(found(fake, "No key", "TextButton"))
    fake.Step(0.1)
    pad(fake, "Thumbstick1", true)
    check(own.Value == "None", "a stick is not a button")
    pad(fake, "DPadUp", true)
    fake.Step(0.1)
    check(own.Value == "DPadUp" and found(fake, "Pad Up", "TextButton"), "picked " .. own.Value)
end)

test("the old layer has none of the new questions", function(fake, Emberpine)
    local Library = Emberpine.Obsidian()
    local box = Library:CreateWindow({ Title = "Old" }):AddTab("Main"):AddLeftGroupbox("Box")
    box:AddToggle("Farm", { Text = "Farm", Default = false })
    fake.Step(1)
    right(fake, found(fake, "Farm"))
    check(Library.Hub.Popup == nil and Library.Hub.Items["Emberpine.Pause"] == nil, "as before")
    Library:Unload()
    check(#fake.Errors == 0, "clean")
end)

test("nothing stays after unload", function(fake, Emberpine)
    local live, links
    for turn = 1, 3 do
        local hub = Emberpine.new("Gone")
        local box = hub:Tab("Main"):Section("Box")
        local fly = box:Toggle("Fly", { Pin = true, Default = true })
        hub:Ready()
        fake.Step(1)
        right(fake, found(fake, "Fly"))
        hub:Pause(true)
        hub:Toggle(false)
        fake.Step(0.5)
        hub:Unload()
        fake.Step(5)
        check(fly.Value == false, "off")
        if turn > 1 then
            check(fake.Live == live and fake.Links == links, ("%d things, %d links"):format(fake.Live - live, fake.Links - links))
        end
        live, links = fake.Live, fake.Links
    end
end)

test("swapped letters count as one mistake", function(fake, Emberpine)
    local Util = Emberpine.Test("util")
    check(Util.Apart("wlak sped", "Walk Speed") ~= nil, "two typos in two words")
    check(Util.Apart("dorpdown", "Dropdown") == 1, "one swap")
    check(Util.Apart("fly", "Walk Speed") == nil, "something else stays out")
    check(Util.Closest("Tgogle", { "Toggle", "Title" }) == "Toggle", "in code too")
    check(Util.Closest("ab", { "ba" }) == "ba" and Util.Closest("", { "abc" }) == nil, "short ones")
end)

test("a code without a script name says what it is", function(fake, Emberpine)
    local hub = Emberpine.new("Codes")
    hub:Tab("Main"):Section("Box"):Toggle("Farm")
    hub:Ready()
    hub:Set("Emberpine.Code", 'EMBERPINE1 {"Values":[["Farm",true]]}')
    fake.Step(0.5)
    local note = fake.Find(function(object)
        return object:IsA("TextLabel") and object.Text:find("That is not an Emberpine config", 1, true) ~= nil
    end)
    check(note ~= nil, "a plain message")
    check(hub:Get("Farm") == false, "nothing changed")
end)

test("the menu can hang off the screen", function(fake, Emberpine)
    local hub = Emberpine.new("Edge")
    hub:Tab("Main"):Section("Box"):Toggle("Farm")
    hub:Ready()
    fake.Step(1)
    local window = hub.Window
    local frame, area = window.Frame, hub.Gui.AbsoluteSize
    local function spot()
        local at, size = frame.Position, frame.AbsoluteSize
        return at.X.Offset, at.Y.Offset, size.X, size.Y
    end
    local function pull(object, x, y)
        local drag = fake.Hold(object, 600, 300)
        drag.Move(600 + x, 300 + y)
        drag.Up()
        return spot()
    end
    local function inside(note)
        local x, y, w, h = spot()
        check(x >= 6 and y >= 6 and x + w <= area.X and y + h <= area.Y, note .. ": " .. x .. ", " .. y)
    end
    check(hub.Items["Emberpine.OffScreen"].Value == false, "off at first")
    pull(window.Head, -5000, 0)
    inside("off, left")
    pull(window.Head, 5000, 5000)
    inside("off, corner")

    hub:Set("Emberpine.OffScreen", true)
    fake.Step(0.3)
    local x, y, w, h = pull(window.Head, 5000, 5000)
    check(x + w > area.X and area.X - x >= 200, "right leaves " .. area.X - x)
    check(y + h > area.Y and area.Y - y >= 50, "bottom leaves " .. area.Y - y)
    local size = frame.Size
    hub:Signal("look")
    fake.Step(0.1)
    check(frame.Size.X.Scale == 0 and frame.Size.Y.Scale == 0, "no scale in the size")
    check(
        frame.Position.X.Offset == math.round(x) and frame.Size.X.Offset == size.X.Offset and frame.Size.Y.Offset == size.Y.Offset,
        "it stays there"
    )
    x, y, w = pull(window.Head, -9000, -9000)
    check(x < 0 and x + w >= 200, "left leaves " .. x + w)
    check(y >= 6, "the title bar never leaves at the top: " .. y)

    local tab = window.Tab
    local before = x
    window.Chip.MouseEnter:Fire()
    fake.Step(0.5)
    check(hub.Tip.Scope ~= nil, "the config text has a tooltip")
    x = pull(window.Chip, 300, 40)
    check(hub.Tip.Scope == nil, "a drag leaves no tooltip behind")
    fake.Click(window.Chip)
    check(math.abs(x - before - 300) <= 1, "the config text drags too: " .. x - before)
    check(window.Tab == tab, "a drag is not a click")
    fake.Step(0.5)
    local drag = fake.Hold(window.Chip, 600, 300)
    drag.Move(640, 300)
    fake.Step(1)
    fake.Click(window.Chip)
    check(window.Tab == tab, "not when the click comes before the drag ends")
    drag.Up()
    fake.Step(0.5)
    fake.Click(window.Chip)
    fake.Step(0.1)
    check(window.Tab == Emberpine.Test("guard").Raw(hub.SettingsTab), "a click still opens Settings")
    pull(window.Head, -9000, 0)
    fake.Step(2)

    hub = Emberpine.new("Edge")
    hub:Tab("Main"):Section("Box"):Toggle("Farm")
    hub:Ready()
    fake.Step(1)
    window, frame = hub.Window, hub.Window.Frame
    check(hub.Look.OffScreen and frame.Position.X.Offset < 0, "kept for next time")
    hub:Set("Emberpine.OffScreen", false)
    fake.Step(0.3)
    inside("switched off")
    hub:Unload()
end)
