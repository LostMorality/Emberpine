local FROM, TO, STEPS, SCRIPT = 1, 12, 400, true
for seed = FROM, TO do
    test("play " .. seed, function(fake, Emberpine)
        math.randomseed(seed * 7919)
        local function r(n)
            return math.random(1, n)
        end
        local function chance(p)
            return math.random() < p
        end
        local function any(list)
            return list[r(#list)]
        end
        local Raw, Env = Emberpine.Test("guard").Raw, Emberpine.Test("env")
        local Util, Scope, Screen = Emberpine.Test("util"), Emberpine.Test("scope"), Emberpine.Test("screen")
        local Builder = Emberpine.Test("builder")
        local trail, notes = {}, 0
        local function say(ok, text)
            if not ok then
                notes += 1
                if notes <= 3 then
                    check(false, text .. "  <<" .. table.concat(trail, " | ", math.max(1, #trail - 7)) .. ">>")
                end
            end
        end
        local mobs = { "Wolf", "Bear", "Lion" }
        local hub, items, dead, tab1
        local list9 = {}
        for i = 1, 20 do
            table.insert(list9, "Item " .. i)
        end
        local function build()
            items, dead = {}, false
            hub = Emberpine.new("Play")
            local function add(item)
                local raw = Raw(item)
                table.insert(items, raw)
                item:On(function(value)
                    say(not dead, "fired after unload " .. raw.Id)
                    say(
                        value == raw.Value or type(raw.Value) == "table" and table.concat(value, "|") == table.concat(raw.Value, "|"),
                        "wrong value given to " .. raw.Id
                    )
                end)
                return item
            end
            local tab = hub:Tab("Main", "star")
            tab1 = tab
            add(tab:Main("Auto", {
                Key = "F",
                Run = function(job)
                    while job:Alive() do
                        job:Working("w" .. r(3))
                        job:Wait(1)
                        if chance(0.1) then
                            job:Problem("bad")
                        end
                        if chance(0.05) then
                            job:Done("fin")
                        end
                    end
                end,
            }))
            local a = tab:Section("One", "Left")
            local par = add(a:Toggle("Par", { KeyMode = "Hold", Key = "G", Tip = "tip" }))
            add(par:Slider("Kid", { Min = -5, Max = 5, Step = 0.25 }))
            add(par:Toggle("Kid2", true)):Input("Deep")
            add(a:Slider("Slide", { Min = 3, Max = 47, Step = 7, Default = 10, Unit = " eggs" }))
            add(a:Pick("Pick", { Values = { "A", "B", "C", "D" } }))
            add(a:Pick("Opt", { Values = { "A", "B" }, Optional = true }))
            add(a:Pick("Lots", { Values = { "A", "B", "C", "D", "E" }, Many = true, Max = 3, Default = { "B" } }))
            add(a:Pick("Long", { Values = list9, Many = seed % 2 == 0 }))
            add(a:Pick("Func", {
                Values = function()
                    return mobs
                end,
            }))
            add(a:Pick("FuncMany", {
                Many = true,
                Values = function()
                    return mobs
                end,
            }))
            add(a:Pick("Who", { Players = true }))
            local b = tab:Section("Two", "Right")
            add(b:Choice("Choice", { Values = { "x", "y", "z" }, Default = "y" }))
            add(b:Number("Num", { Default = 5, Min = -100 }))
            add(b:Text("Text", { Max = 12 }))
            add(b:Text("Live", { Live = true }))
            add(b:Key("Key", { Default = "Q" }))
            add(b:Key("HoldKey", { Default = "X", Hold = function() end }))
            add(b:Color("Col", { Default = "#ff8800" }))
            add(b:Color("ColA", { Default = "#ff8800", Alpha = 0.5 }))
            b:Button("Go", function()
                if chance(0.3) then
                    hub:Say("went " .. r(5), nil, any({ "bad", "good" }))
                end
            end)
            b:Button("Wipe", {
                Confirm = true,
                Pressed = function()
                    hub:Say("wiped")
                end,
            })
            b:Button("Question", function()
                hub:Ask({ Title = "Sure?", Input = chance(0.5) })
            end)
            b:Button("Note", function()
                hub:Say("note", { Button = "Go", Pressed = function() end })
            end)
            local paged = hub:Tab("Paged")
            add(paged:Page("P1"):Section("X"):Toggle("InPage", {
                Every = 2,
                Run = function(job)
                    job:Waiting("hm")
                end,
            }))
            add(paged:Page("P2"):Section("Y"):Slider("InPage2"))
            hub:Tab("More", "map"):Stats({ "A" }):Set("A", 1)
        end
        build()
        fake.Step(0.6)
        fake.Step(0.5)
        local state, typed, task, focus, drag, dragObject, lastPick, kept
        local function seenIn(object, top)
            while object and object ~= hub.Gui do
                if fake.State[object].Gone then
                    return false
                end
                if object:IsA("GuiObject") and object.Visible == false then
                    return false
                end
                if object == top then
                    top = nil
                end
                object = object.Parent
            end
            return object ~= nil and top == nil
        end
        local function layer()
            local top, z = nil, 0
            for _, child in hub.Gui:GetChildren() do
                if child:IsA("TextButton") and child.Visible and (child.ZIndex or 1) >= z then
                    top, z = child, child.ZIndex or 1
                end
            end
            return top
        end
        local function reachable(class)
            local out, top = {}, layer()
            for _, object in hub.Gui:GetDescendants() do
                if object:IsA(class) and (not top or object:IsDescendantOf(hub.Toast.Holder)) and seenIn(object) then
                    table.insert(out, object)
                elseif top and object:IsA(class) and seenIn(object, top) then
                    table.insert(out, object)
                end
            end
            return out
        end
        local function name(object)
            local text = object.Text ~= "" and object.Text or nil
            if not text then
                for _, near in (object.Parent and object.Parent:GetDescendants() or {}) do
                    if near:IsA("TextLabel") and near.Text ~= "" then
                        text = "~" .. near.Text
                        break
                    end
                end
            end
            return (tostring(text):gsub("<.->", ""):gsub("\n", "/"):sub(1, 26))
        end
        local function blur(enter)
            if focus then
                local was = focus
                local olds = {}
                for _, item in items do
                    olds[item] = state(item)
                end
                task = not typed and olds
                focus = nil
                fake.Focused = nil
                if not fake.State[was].Gone then
                    fake.State[was].Focused = false
                    was.FocusLost:Fire(enter == true)
                    for item, old in task or {} do
                        say(state(item) == old, "a click in a box changed " .. item.Id .. " " .. old .. ">" .. state(item))
                    end
                end
            end
        end
        local function press(object, touch)
            local at, size = object.AbsolutePosition, object.AbsoluteSize
            local x, y = at.X + size.X * math.random(), at.Y + size.Y * math.random()
            local held = fake.Hold(object, x, y, touch)
            return held, x, y
        end
        local function tap(object, touch)
            blur()
            local held = press(object, touch)
            if fake.State[object].Gone then
                held.Up()
                return
            end
            held.Up()
            if not fake.State[object].Gone and seenIn(object) and object:IsA("TextButton") then
                object.Activated:Fire()
            end
        end
        local function rowScope(item)
            for _, view in { hub.Window.Results or false, hub.Window.Pages[hub.Window.Now or 0] or false } do
                if view and view.Rows[item] and not view.Rows[item].Dead then
                    return view.Rows[item]
                end
            end
            return nil
        end
        local function kids(object, class, out)
            out = out or {}
            for _, child in object:GetDescendants() do
                if child:IsA(class) then
                    table.insert(out, child)
                end
            end
            return out
        end
        local short = { MouseButton2 = "RMB", MouseButton3 = "MMB", RightControl = "RCtrl", None = "No key" }
        local function drawn(item)
            if not ({ toggle = 1, slider = 1, pick = 1, choice = 1, number = 1, text = 1, key = 1, color = 1 })[item.Kind] then
                return
            end
            local scope = rowScope(item)
            if not scope or not scope.Frame then
                return
            end
            local frame = scope.Frame
            say(frame.Visible == item:Visible(), "shown state wrong " .. item.Id)
            local labels = kids(frame, "TextLabel")
            if item.Kind ~= "button" then
                local label = labels[1]
                say(label.Text:find(Util.Escape(item.Text), 1, true) == 1, "name wrong " .. item.Id .. " " .. label.Text)
                if item.Locked then
                    say(label.Text:find(item.Locked == "true" and "Locked" or item.Locked, 1, true) ~= nil, "no lock text " .. item.Id)
                end
                say(label.TextTransparency == (item.Locked and 0.5 or 0), "lock look " .. item.Id)
            end
            local want, got
            if item.Kind == "toggle" then
                for _, object in kids(frame, "Frame") do
                    if
                        object.Position
                        and object.Position.Y.Scale == 0.5
                        and object.Position.X.Offset ~= -14
                        and object.Size.Y.Scale == 0
                    then
                        got = object.Position.X.Scale == 1
                    end
                end
                want = item.Value
            elseif item.Kind == "slider" or item.Kind == "number" or item.Kind == "text" then
                local box = kids(frame, "TextBox")[1]
                if box ~= focus then
                    got = box.Text
                    want = item.Kind == "text" and item.Value or Util.Commas(item.Value) .. (item.Options.Unit or "")
                end
                say(box.TextEditable == not item.Locked, "editable " .. item.Id)
            elseif item.Kind == "pick" then
                got = kids(frame, "TextButton")[1].Text
                want = item.Value
                if type(want) == "table" then
                    want = #want == 0 and "None" or #want <= 2 and table.concat(want, ", ") or #want .. " picked"
                elseif want == "" then
                    want = item.Options.Empty or "None"
                end
            elseif item.Kind == "choice" then
                local on = {}
                for _, button in kids(frame, "TextButton") do
                    if button.FontFace == Scope.Bold then
                        table.insert(on, button.Text)
                    end
                end
                got, want = table.concat(on, ","), item.Value
            elseif item.Kind == "key" then
                got = kids(frame, "TextButton")[1].Text
                want = short[item.Value] or item.Value
                if got == "Press a key" then
                    say(Env.Shared.EmberpineCapture ~= nil, "stuck on Press a key " .. item.Id)
                    want = got
                end
            elseif item.Kind == "color" then
                local button = kids(frame, "TextButton")[1]
                got, want = button.BackgroundColor3:ToHex(), item.Value:ToHex()
                say(math.abs(button.BackgroundTransparency - (1 - (item.Alpha or 1))) < 1e-6, "alpha drawn " .. item.Id)
            end
            say(got == want, ("%s draws %s, is %s"):format(item.Id, tostring(got), tostring(want)))
        end
        function state(item)
            local v = item:Saved()
            if type(v) == "table" then
                v = table.clone(v)
                table.sort(v)
            end
            return Env.Encode({ v })
        end
        local function checks()
            for _, item in hub.Order do
                if Builder.Idle() then
                    drawn(item)
                end
            end
            local pops = 0
            for _, child in hub.Gui:GetChildren() do
                if child:IsA("TextButton") and child.ZIndex == 50 then
                    pops += 1
                end
            end
            if hub.Popup and lastPick and lastPick.Kind == "color" then
                for _, child in hub.Gui:GetChildren() do
                    if child:IsA("TextButton") and child.ZIndex == 50 then
                        local hex = kids(child, "TextBox")[1]
                        say(hex == focus or hex.Text == lastPick:Saved(), "palette shows " .. hex.Text .. " real " .. lastPick:Saved())
                    end
                end
            end
            if hub.Popup then
                for _, child in hub.Gui:GetChildren() do
                    if child:IsA("TextButton") and child.ZIndex == 50 then
                        for _, pop in child:GetChildren() do
                            if pop:IsA("Frame") then
                                local p, z = pop.AbsolutePosition - hub.Gui.AbsolutePosition, pop.AbsoluteSize
                                say(
                                    p.X >= 5 and p.Y >= 5 and p.X + z.X <= fake.Size.X - 5 and p.Y + z.Y <= fake.Size.Y - 5,
                                    ("popup off screen %s,%s %sx%s on %s size %s"):format(
                                        p.X,
                                        p.Y,
                                        z.X,
                                        z.Y,
                                        tostring(fake.Size.X),
                                        hub.Look.Size
                                    )
                                )
                            end
                        end
                    end
                end
            end
            say(pops <= 1, "popups " .. pops)
            if hub.Popup and lastPick and lastPick.Kind == "pick" then
                for _, child in hub.Gui:GetChildren() do
                    if child:IsA("TextButton") and child.ZIndex == 50 then
                        for _, button in kids(child, "TextButton") do
                            local mark = kids(button, "Frame")[1]
                            if mark and button.Visible then
                                local on = lastPick.Options.Many and lastPick:Has(button.Text) or lastPick.Value == button.Text
                                say(mark.Visible == on, "mark wrong in list of " .. lastPick.Id .. " for " .. button.Text)
                                say(table.find(lastPick.Values, button.Text) ~= nil, "old entry in list")
                            end
                        end
                    end
                end
            end
            local window = hub.Window
            if window.Frame then
                say(window.Frame.Visible == hub.Open, "window shown " .. tostring(window.Frame.Visible))
                local views = 0
                for _, view in window.Pages do
                    views += view.Frame.Visible and 1 or 0
                end
                if window.Query ~= "" then
                    say(views == 0 and window.Results ~= nil, "page under search")
                else
                    say(views == 1 and window.Results == nil, "pages shown " .. views)
                end
                if window.Tab then
                    say(not window.Tab.Hidden, "on a hidden tab")
                end
                local n = 0
                for _ in window.Jobs do
                    n += 1
                end
                say(n == #hub:Active(), ("bar shows %d of %d"):format(n, #hub:Active()))
                if not drag then
                    local p, s, f = window.Frame.Position, window.Frame.AbsoluteSize, fake.Size
                    if hub.Look.OffScreen and not Screen.Phone then
                        say(
                            p.X.Offset + s.X >= 90 and f.X - p.X.Offset >= 90 and p.Y.Offset >= 5 and f.Y - p.Y.Offset >= 20,
                            ("window out of reach %s,%s %sx%s"):format(p.X.Offset, p.Y.Offset, s.X, s.Y)
                        )
                    elseif not Screen.Phone then
                        say(
                            p.X.Offset >= 5
                                and p.Y.Offset >= 5
                                and (p.X.Offset + s.X <= f.X or s.X > f.X - 12)
                                and (p.Y.Offset + s.Y <= f.Y or s.Y > f.Y - 12),
                            ("window off screen %s,%s %sx%s"):format(p.X.Offset, p.Y.Offset, s.X, s.Y)
                        )
                    end
                end
            end
            local dock = hub.Dock.Frame
            local wantDock = not hub.Open and ((hub.Look.List and #hub:Active() > 0) or fake.Input.TouchEnabled)
            say((dock ~= nil and dock.Visible) == wantDock, "side list shown " .. tostring(dock and dock.Visible))
            if dock and dock.Visible and hub.Look.List then
                local n = 0
                for _ in hub.Dock.Rows do
                    n += 1
                end
                say(dock.Position ~= nil, "side list never placed")
                say(n == math.min(#hub:Active(), Screen.Phone and 5 or 9), "side list rows " .. n)
            end
            say(#hub.Toast.Shown <= 3, "toasts")
            local look = hub.Look
            for _, id in { "Theme", "Visibility", "Size", "Text", "Motion", "Key", "List", "Messages", "Tips" } do
                local got = hub.Items["Emberpine." .. id].Value
                say(
                    got == look[id] or hub.Items["Emberpine." .. id].Held or id == "Key" and Env.Shared.EmberpineCapture ~= nil,
                    ("Settings %s shows %s, real %s"):format(id, tostring(got), tostring(look[id]))
                )
            end
            say(hub.Items["Emberpine.Config"].Value == (hub.Config.Current or ""), "config shown")
            say(
                hub.Items["Emberpine.Start"].Value == (hub.Config.Current ~= nil and hub.Config.Meta.Start == hub.Config.Current),
                "start shown"
            )
            say(hub.Items["Emberpine.Auto"].Value == (hub.Config.Meta.Auto ~= false), "auto shown")
            for _, text in fake.Errors do
                say(false, "error " .. text:sub(1, 400))
            end
            for _, text in fake.Warnings do
                say(false, "warning " .. text:sub(1, 400))
            end
            for _, text in hub.Logs do
                say(false, "log " .. text:sub(1, 300))
            end
            table.clear(fake.Errors)
            table.clear(fake.Warnings)
            table.clear(hub.Logs)
        end
        local function filed()
            fake.Step(1.2)
            local config = hub.Config
            if config.Current and config.Meta.Auto ~= false and not config.Timer then
                local ok, map = config:Unpack(config:Read(config:Path(config.Current)))
                say(ok and config.State == "Saved", "file or state: " .. config.State)
                for _, item in hub.Order do
                    if ok and item.Value ~= nil and item.Options.Save ~= false then
                        local v = map[item.Id]
                        if type(v) == "table" then
                            table.sort(v)
                        end
                        local a, b = Env.Encode({ v }), state(item)
                        say(a == b, ("file has %s, menu has %s for %s"):format(a, b, item.Id))
                    end
                end
            end
        end
        local function release()
            if drag then
                drag.Up()
                drag = nil
                local object = dragObject
                if not fake.State[object].Gone and seenIn(object) and chance(0.7) and object:IsA("TextButton") then
                    for _, item in hub.Order do
                        local row = rowScope(item)
                        if row and row.Frame and object:IsDescendantOf(row.Frame) then
                            lastPick = item
                        end
                    end
                    object.Activated:Fire()
                end
            end
        end
        local codes, base, down = {}, nil, {}
        local sizes = { { 1280, 720 }, { 1920, 1080 }, { 700, 520 }, { 640, 360 }, { 360, 640 }, { 844, 390 } }
        local words = {
            "",
            "12",
            "-3",
            "1e3",
            "5k",
            "#00ff00",
            "#11223344",
            "hello",
            "E",
            "Main",
            "Two",
            "a",
            "sl",
            "auto",
            "99999999999999999999",
            "héé",
            "é",
            "  x  ",
            "<b>",
            "1,5",
            "nan",
            "inf",
            ".",
        }
        for step = 1, STEPS do
            local act = r(100)
            if not hub.Open and not focus and chance(0.5) then
                table.insert(trail, "open key")
                fake.Press(hub.Look.Key)
                fake.Step(0.1)
            elseif focus and chance(0.6) then
                act = 65
            elseif drag and chance(0.5) then
                act = 55
            elseif Env.Shared.EmberpineCapture and chance(0.6) then
                act = 75
            end
            local before, wasOpen, shownBefore = {}, hub.Open, {}
            for _, item in items do
                shownBefore[item] = item:Visible()
            end
            for _, item in items do
                before[item] = state(item)
            end
            local config = hub.Config.Current
            local touch = Screen.Touch
            if drag and act <= 72 and not (act > 48 and act <= 60) and chance(0.5) then
                table.insert(trail, "up")
                release()
            elseif act <= 48 and not drag then
                local list = reachable("TextButton")
                if #list > 0 then
                    local object = any(list)
                    table.insert(trail, "tap " .. name(object))
                    release()
                    if not fake.State[object].Gone and seenIn(object) then
                        local target
                        for _, item in hub.Order do
                            local row = rowScope(item)
                            if row and row.Frame == object and item.Kind == "toggle" then
                                target = item
                            end
                            if row and object:IsDescendantOf(row.Frame) and item.Kind ~= "toggle" then
                                lastPick = item
                            end
                        end
                        local was = target and target.Value
                        blur()
                        tap(object, touch)
                        if target and not hub.Closed and not target.Options.Run and target.Id:sub(1, 9) ~= "Emberpine" then
                            say(target.Value == (if target.Locked then was else not was), "tap did not flip " .. target.Id)
                        end
                    end
                end
            elseif act <= 60 then
                local list = reachable("TextButton")
                if #list > 0 and not drag then
                    local object = any(list)
                    if object.InputBegan and next(object.InputBegan.List) then
                        blur()
                        table.insert(trail, "hold " .. name(object))
                        dragObject = object
                        drag = press(object, touch)
                    end
                elseif drag then
                    table.insert(trail, "move")
                    for _ = 1, r(3) do
                        drag.Move(math.random(0, fake.Size.X), math.random(0, fake.Size.Y))
                    end
                    if chance(0.4) then
                        table.insert(trail, "up")
                        release()
                    end
                end
            elseif act <= 72 then
                local list = reachable("TextBox")
                if focus and not fake.State[focus].Gone then
                    if chance(0.8) and focus.TextEditable ~= false then
                        local text = any(words)
                        if chance(0.15) and #codes > 0 then
                            text = any(codes)
                        end
                        table.insert(trail, "type " .. text:sub(1, 12))
                        focus.Text = text
                        typed = true
                    end
                    if chance(0.7) then
                        table.insert(trail, "enter")
                        blur(true)
                    end
                elseif #list > 0 then
                    release()
                    focus = any(list)
                    typed = false
                    if focus.TextEditable == false or fake.State[focus].Gone or not seenIn(focus) then
                        focus = nil
                    else
                        table.insert(trail, "focus " .. name(focus))
                        fake.State[focus].Focused = true
                        fake.Focused = focus
                        focus.Focused:Fire()
                    end
                end
            elseif act <= 78 then
                local key = any({ "F", "G", "Q", "X", "RightControl", "Backspace", "Escape", "E", hub.Look.Key })
                if fake.Env.Enum.KeyCode[key] then
                    down[key] = not down[key]
                    table.insert(trail, "key " .. key .. (down[key] and " down" or " up"))
                    fake.KeyMove(key, down[key] == true)
                end
            elseif act == 79 then
                local s = any(sizes)
                while s[1] == fake.Size.X do
                    s = any(sizes)
                end
                fake.Input.TouchEnabled = chance(0.5)
                fake.Input.MouseEnabled = not fake.Input.TouchEnabled or chance(0.3)
                table.insert(trail, "resize " .. s[1] .. (fake.Input.TouchEnabled and "t" or ""))
                if fake.Size.X ~= s[1] then
                    fake.Resize(s[1], s[2])
                end
                release()
                blur()
                fake.Step(4)
            elseif act <= 88 then
                fake.Step(any({ 0.05, 0.15, 0.4, 1, 3 }))
                table.insert(trail, "wait")
            elseif act <= 95 and SCRIPT then
                local item = any(items)
                local what = r(6)
                table.insert(trail, "script " .. what .. " " .. item.Id)
                if what == 1 then
                    item:Lock(any({ "no", false, true }))
                elseif what == 2 then
                    item:Show(chance(0.7))
                elseif what == 3 then
                    item:SetText(any({ item.Id, "New <b> " .. item.Id }))
                elseif what == 4 then
                    item:Reset()
                elseif what == 5 then
                    local v = any({ true, false, 4, 11, "A", "B", "x", "z", "Wolf", "E", "#0000ff", { "A", "D" }, { "Bear" } })
                    if item.Kind ~= "pick" or type(v) == "string" and table.find(item.Values, v) then
                        item:Set(v)
                    end
                else
                    mobs = any({ { "Wolf" }, { "Bear", "Lion" }, {}, { "Wolf", "Bear", "Lion", "Ant" } })
                    local v = any({ "Pick", "Opt", "Lots", "Long" })
                    hub.Items[v]:SetValues(
                        v == "Long" and list9 or any({ { "A", "B" }, { "C", "A" }, { "A", "B", "C", "D", "E", "F", "G", "H", "I", "J" } })
                    )
                end
            elseif act == 96 then
                table.insert(codes, hub.Config:Share())
            elseif act == 97 and SCRIPT then
                table.insert(trail, "tab show")
                tab1:Show(chance(0.7))
            elseif act == 98 and chance(0.3) then
                table.insert(trail, "unload")
                release()
                blur()
                for key in down do
                    fake.KeyMove(key, false)
                end
                down = {}
                local keep
                if hub.Config.Current and hub.Config.Meta.Auto ~= false and hub.Config.Meta.Start == hub.Config.Current then
                    keep = {}
                    for _, item in hub.Order do
                        if
                            item.Options.Save ~= false
                            and item.Value ~= nil
                            and item.Id ~= "Auto"
                            and item.Id ~= "Pick"
                            and item.Id ~= "Opt"
                            and item.Id ~= "Lots"
                            and not item.Options.Source
                        then
                            keep[item.Id] = state(item)
                        end
                    end
                end
                kept = { keep, table.clone(hub.Look) }
                hub:Unload()
            end
            if hub.Closed then
                dead = true
                table.insert(trail, "gone")
                release()
                blur()
                for key in down do
                    fake.KeyMove(key, false)
                end
                down = {}
                fake.Press("F")
                fake.Step(6)
                base = base or { fake.Live, fake.Links }
                say(fake.Live == base[1], ("left objects %d vs %d"):format(fake.Live, base[1]))
                say(fake.Links == base[2], ("left links %d vs %d"):format(fake.Links, base[2]))
                say(fake.Pending() == 0, "left threads " .. fake.Pending())
                say(Env.Shared.EmberpineCapture == nil, "left capture")
                say(Emberpine.Test("pointer").Owner == nil, "left pointer")
                say(#fake.Holder:GetChildren() == 0, "left gui")
                build()
                fake.Step(0.6)
                fake.Step(0.5)
                if kept then
                    for id, value in kept[1] or {} do
                        say(state(hub.Items[id]) == value, "after restart " .. id .. " is " .. state(hub.Items[id]) .. " was " .. value)
                    end
                    for id, value in kept[2] do
                        say(type(value) == "table" or hub.Look[id] == value, "look " .. id)
                    end
                    kept = nil
                end
            end
            if act <= 72 and not hub.Closed and hub.Config.Current == config and #hub.Config.Hub.Order > 0 then
                local n, list = 0, {}
                for _, item in items do
                    if before[item] and state(item) ~= before[item] and not item.Options.Run then
                        n += 1
                        local tab = item.Place.Tab
                        say(
                            act < 49 or act > 60 or wasOpen and shownBefore[item] or trail[#trail] == "up",
                            "changed while hidden " .. item.Id
                        )
                        table.insert(list, item.Id .. " " .. before[item] .. ">" .. state(item))
                        say(
                            not item.Locked or trail[#trail]:find("Load Again") ~= nil or trail[#trail] == "up" or trail[#trail] == "enter",
                            "locked changed " .. item.Id
                        )
                    end
                end
            end
            fake.Step(0.15)
            local tries = 0
            while not Builder.Idle() and tries < 50 do
                fake.Step(0.02)
                tries += 1
            end
            if not hub.Closed then
                checks()
            end
            if step % 25 == 0 and not hub.Closed then
                release()
                blur()
                for key in down do
                    fake.KeyMove(key, false)
                end
                down = {}
                fake.Step(0.2)
                filed()
            end
            if notes > 2 then
                break
            end
        end
        release()
        blur()
        hub:Unload()
        fake.Step(5)
        check(fake.Pending() == 0, "threads")
    end)
end
