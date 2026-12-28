local function old(Emberpine, info)
    local L, S, T = Emberpine.Obsidian()
    local W = L:CreateWindow(info or { Title = "Probe" })
    local M = W:AddTab("Main", "user")
    return L, S, T, W, M, M:AddLeftGroupbox("Box")
end
local function want(name, expected, run)
    local out = table.pack(pcall(run))
    local got = not out[1] and "ERROR " .. tostring(out[2]):gsub("\n.*", "") or out[2]
    check(got == expected, ("%s: expected %s, got %s"):format(name, tostring(expected), tostring(got)))
end
local function shownText(fake, word)
    return fake.Find(function(o)
        local ok, t = pcall(function()
            return o.Text
        end)
        return ok and type(t) == "string" and t:find(word, 1, true) ~= nil
    end)
end
local function vis(item)
    return item:Visible()
end

test("obsidian create", function(fake, E)
    local L, S, T, W, M, B = old(E)
    want("same idx in Toggles and Options", true, function()
        B:AddToggle("Fly", { Text = "Fly" }):AddKeyPicker("Fly", { Default = "F" })
        return L.Options.Fly ~= nil and L.Toggles.Fly ~= nil
    end)
    want("toggle after option same idx", true, function()
        B:AddSlider("Spd", { Text = "s", Min = 0, Max = 5 })
        B:AddToggle("Spd", { Text = "Fly" })
        return L.Options.Spd ~= nil and L.Toggles.Spd ~= nil
    end)
    want("same idx twice", true, function()
        B:AddToggle("Two", { Text = "a" })
        B:AddToggle("Two", { Text = "b" })
        return true
    end)
    want("destroy then add again", true, function()
        local t = B:AddToggle("Dead", { Text = "a" })
        t:Destroy()
        B:AddToggle("Dead", { Text = "b" })
        return true
    end)
    want("empty text toggle", true, function()
        B:AddToggle("E1", { Text = "" })
        return true
    end)
    want("empty text dropdown", true, function()
        B:AddDropdown("E2", { Text = "", Values = { "a" } })
        return true
    end)
    want("empty label key picker", true, function()
        B:AddLabel(""):AddKeyPicker("E3", { Default = "F" })
        return true
    end)
    want("slider min=max", true, function()
        B:AddSlider("E4", { Text = "s", Min = 1, Max = 1, Default = 1 })
        return true
    end)
    want("slider Max 0", true, function()
        B:AddSlider("E5", { Text = "s", Min = 0, Max = 0, Default = 0 })
        return true
    end)
    want("bad key name", true, function()
        B:AddLabel("k"):AddKeyPicker("E6", { Default = "LeftMouse" })
        return true
    end)
    want("lower key name", true, function()
        B:AddLabel("k"):AddKeyPicker("E7", { Default = "e" })
        return true
    end)
    want("no info", true, function()
        B:AddToggle("E8")
        return true
    end)
    want("numeric tab icon", true, function()
        W:AddTab("x", 95816097006870)
        return true
    end)
    want("label third arg", true, function()
        B:AddLabel("t", true, "TestLabel")
        return L.Labels.TestLabel ~= nil
    end)
    want("numbered label", true, function()
        B:AddLabel("t")
        return #L.Labels > 0
    end)
    want("subtab table", true, function()
        local t = W:AddTab({ Name = "Sub", SubTabs = true })
        t:AddSubTab({ Name = "One", Icon = "user" })
        return true
    end)
    want("subtab show", true, function()
        local t = W:AddTab({ Name = "Sub2", SubTabs = true })
        t:AddSubTab("a")
        local b = t:AddSubTab("Two")
        b:Show()
        return true
    end)
    want("subtab in Tabs", true, function()
        return L.Tabs["Sub2/Two"] ~= nil
    end)
    want("Side Right string", "right", function()
        return M:AddGroupbox({ Side = "Right", Name = "R" }).Section.Side
    end)
    want("Side right lower", "right", function()
        return (M:AddGroupbox({ Side = "right", Name = "R2" }).Section.Side):lower()
    end)
    want("groupbox Visible=false", false, function()
        local g = M:AddGroupbox({ Side = 1, Name = "H", Visible = false })
        return g:AddToggle("HT", { Text = "x" }).Visible
    end)
    want("groupbox Collapsed", true, function()
        return M:AddGroupbox({ Side = 1, Name = "C", Collapsed = true }).Section.Closed
    end)
    want("AddTabbox", true, function()
        return M:AddTabbox({ Side = 1, Name = "T" }):AddTab("a") ~= nil
    end)
    want("Groupbox:AddTabbox", true, function()
        return B:AddTabbox({ Name = "T" }):AddTab("a") ~= nil
    end)
    want("toggle AddSettings", true, function()
        B:AddToggle("Set", { Text = "s" }):AddSettings():AddToggle("Set2", { Text = "b" })
        return true
    end)
    want("key tab label", true, function()
        W:AddKeyTab("Key"):AddLabel({ Text = "Key: Banana" })
        return true
    end)
    want("custom tab", true, function()
        local frame, tab = W:AddCustomTab("Cust")
        tab:AddLabel("hi")
        return fake.Env.typeof(frame) == "Instance"
    end)
    for _, n in
        {
            "KeybindFrame",
            "KeybindMenu",
            "NotifySide",
            "ShowCustomCursor",
            "ToggleKeybind",
            "AddDraggableLabel",
            "AddDraggableButton",
            "AddDraggableMenu",
            "AddContextMenu",
            "AddTooltip",
            "CreateLoading",
            "MakeDraggable",
            "DropdownDivider",
            "ImageManager",
            "Notifications",
            "Cursor",
            "TweenInfo",
            "ActiveTab",
            "DependencyBoxes",
            "MakeOutline",
            "SearchText",
            "NotifyOnError",
            "ForceCheckbox",
        }
    do
        want("Library." .. n, true, function()
            return L[n] ~= nil
        end)
    end
    for _, n in { "GetPaths", "CheckSubFolder", "SetLoadingOrder" } do
        want("SaveManager." .. n, true, function()
            return S[n] ~= nil
        end)
    end
    T:SetLibrary(L)
    for _, n in
        {
            "Library",
            "Folder",
            "BuiltInThemes",
            "GetPaths",
            "CheckFolderTree",
            "ReloadCustomThemes",
            "GetCustomTheme",
            "SaveCustomTheme",
            "Delete",
            "GetDefaultTheme",
            "DeleteDefaultTheme",
            "ApplyThemeData",
            "SaveJSON",
            "LoadJSON",
            "GetContrastReport",
            "UpdateContrastWarning",
        }
    do
        want("ThemeManager." .. n, true, function()
            return T[n] ~= nil
        end)
    end
    local I = B:AddImage("Img", { Image = "user" })
    for _, n in { "SetColor", "SetRectOffset", "SetRectSize", "SetScaleType", "SetTransparency" } do
        want("Image." .. n, true, function()
            return I[n] ~= nil
        end)
    end
    local first = I.Object.Image
    want("Image:SetImage icon name", true, function()
        I:SetImage("star")
        return I.Object.Image ~= first and I.Object.Image ~= ""
    end)
    local V = B:AddViewport("Vp", {})
    for _, n in
        { "SetObject", "SetCameraCFrame", "GetCameraCFrame", "Rotate", "Zoom", "LookAt", "SetDistance", "GetDistance", "SetFieldOfView" }
    do
        want("Viewport." .. n, true, function()
            return V[n] ~= nil
        end)
    end
    fake.Step(1)
end)

test("obsidian dropdown", function(fake, E)
    local L, S, T, W, M, B = old(E)
    local D = B:AddDropdown("Dict", { Text = "d", Values = { item01 = "Excalibur", item05 = "Shield" }, Default = "item01" })
    want("dict value", "item01", function()
        return D.Value
    end)
    want("dict set", "item05", function()
        D:SetValue("item05")
        return D.Value
    end)
    local got = {}
    local P = B:AddDropdown("Req", {
        Text = "r",
        Values = { "A", "B" },
        Default = "B",
        Callback = function(v)
            table.insert(got, tostring(v))
        end,
    })
    want("SetValues drops the pick", nil, function()
        P:SetValues({ "X", "Y" })
        return P.Value
    end)
    want("SetValues callback", "nil", function()
        return table.concat(got, ",")
    end)
    want("SetValue(nil) clears", nil, function()
        P:SetValue(nil)
        return P.Value
    end)
    want("GetActiveValues type", "table", function()
        return type(P:GetActiveValues())
    end)
    want("numbers default is an index", 30, function()
        return B:AddDropdown("Num", { Text = "n", Values = { 30, 20, 1 }, Default = 1 }).Value
    end)
    want("Default field", true, function()
        return P.Default ~= nil
    end)
    want("Team list", true, function()
        return #B:AddDropdown("Team", { Text = "t", SpecialType = "Team" }).Values >= 0 and B == B
    end)
    local pl = B:AddDropdown("Pl", { Text = "p", SpecialType = "Player" })
    want("player Values filled", 2, function()
        return #pl.Values
    end)
    fake.Step(1)
    local ok = B:AddDropdown("Fmt", {
        Text = "f",
        Values = { "formatted" },
        Default = 1,
        FormatDisplayValue = function(v)
            return "PRETTY " .. v
        end,
    })
    fake.Step(1)
    want("FormatDisplayValue shown", true, function()
        return shownText(fake, "PRETTY formatted") ~= nil
    end)
end)

test("obsidian player pick", function(fake, E)
    local Pl = fake.Services.Players
    local bob = Pl:GetPlayers()[2]
    bob.DisplayName = "Bobby"
    Pl.GetPlayers = function(self)
        return { self.LocalPlayer, bob }
    end
    Pl.FindFirstChild = function(_, name)
        return name == "bob" and bob or nil
    end
    local L, S, T, W, M, B = old(E)
    local got
    local P = B:AddDropdown("Pl", {
        Text = "Target",
        SpecialType = "Player",
        Callback = function(v)
            got = v
        end,
    })
    fake.Step(1)
    local button = fake.Find(function(o)
        return o.ClassName == "TextButton" and o.Text == "None"
    end)
    fake.Click(button)
    fake.Step(0.2)
    local row = shownText(fake, "Bobby @bob")
    check(row ~= nil, "row is there")
    fake.Click(row)
    fake.Step(0.2)
    want("player callback", bob, function()
        return got
    end)
    want("player value", bob, function()
        return P.Value
    end)
end)

test("obsidian input", function(fake, E)
    local L, S, T, W, M, B = old(E)
    want("numeric no default", "", function()
        return B:AddInput("N1", { Text = "n", Numeric = true }).Value
    end)
    want("numeric cleared", "", function()
        local n = B:AddInput("N2", { Text = "n", Numeric = true, Default = "5" })
        n:SetValue("")
        return n.Value
    end)
    want("numeric bad text keeps", "5", function()
        local n = B:AddInput("N22", { Text = "n", Numeric = true, Default = "5" })
        n:SetValue("abc")
        return n.Value
    end)
    want("15 digit id", "139123456789012", function()
        local n = B:AddInput("N3", { Text = "n", Numeric = true })
        n:SetValue("139123456789012")
        return n.Value
    end)
    want("300 letters", 300, function()
        local n = B:AddInput("N4", { Text = "n" })
        n:SetValue(("a"):rep(300))
        return #n.Value
    end)
    want("AllowEmpty=false", "---", function()
        local n = B:AddInput("N5", { Text = "n", Default = "x", AllowEmpty = false })
        n:SetValue("")
        return n.Value
    end)
    want("VerifyValue", "---", function()
        local n = B:AddInput("N6", {
            Text = "n",
            Default = "x",
            VerifyValue = function(v)
                return v == "x"
            end,
        })
        n:SetValue("bad")
        return n.Value
    end)
    local n = 0
    local typed = B:AddInput("Live", {
        Text = "Live",
        Default = "start",
        Callback = function()
            n += 1
        end,
    })
    fake.Step(1)
    local box = fake.Find(function(o)
        return o.ClassName == "TextBox" and o.Text == "start"
    end)
    want("live typing calls back", 1, function()
        fake.State[box].Focused = true
        box.Focused:Fire()
        box.Text = "start2"
        return n
    end)
end)

test("obsidian slider", function(fake, E)
    local L, S, T, W, M, B = old(E)
    local n = 0
    local A = B:AddSlider("A", { Text = "a", Min = 0, Max = 10, Default = 1 })
    local C = B:AddSlider("C", { Text = "c", Min = 0, Max = 10, Default = 1 })
    A:OnChanged(function(v)
        n += 1
        C:SetValue(v)
    end)
    C:OnChanged(function(v)
        n += 1
        A:SetValue(v)
    end)
    want("linked sliders calls", 2, function()
        A:SetValue(5)
        return n
    end)
    local m = 0
    local Q = B:AddSlider("Q", {
        Text = "a",
        Min = 0,
        Max = 10,
        Default = 1,
        Callback = function()
            m += 1
        end,
    })
    want("same value is silent", 0, function()
        Q:SetValue(1)
        Q:SetValue("abc")
        return m
    end)
    want("Rounding from non-round Min", 1, function()
        local s = B:AddSlider("R", { Text = "a", Min = 0.5, Max = 10, Default = 1 })
        return s.Value
    end)
    want("SetValue keeps decimals", 2.5, function()
        Q:SetValue(2.5)
        return Q.Value
    end)
    want("Default field", 1, function()
        return Q.Default
    end)
    for _, f in { "Rounding", "Suffix", "Callback", "Idx" } do
        want("slider." .. f, true, function()
            return Q[f] ~= nil
        end)
    end
end)

test("obsidian keys", function(fake, E)
    local L, S, T, W, M, B = old(E)
    local tog = B:AddToggle("T", { Text = "t" })
    tog:AddKeyPicker("TK", { Default = "F", SyncToggleState = true, Text = "k" })
    tog:SetDisabled(true)
    fake.Press("F")
    want("key on a disabled toggle", false, function()
        return tog.Value
    end)
    local got = {}
    B:AddLabel("p"):AddKeyPicker("PK", {
        Default = "X",
        Mode = "Press",
        Callback = function(v)
            table.insert(got, tostring(v))
        end,
    })
    fake.Press("X")
    want("Press callback arg", "true", function()
        return table.concat(got, ",")
    end)
    local ch, mods
    B:AddLabel("c"):AddKeyPicker("CK", {
        Default = "G",
        ChangedCallback = function(k, m)
            ch, mods = k, m
        end,
    })
    L.Options.CK:SetValue({ "H", "Toggle" })
    want("ChangedCallback gets an Enum", fake.Env.Enum.KeyCode.H, function()
        return ch
    end)
    want("ChangedCallback modifiers", "table", function()
        return type(mods)
    end)
    want("Modifiers field", "table", function()
        return type(L.Options.CK.Modifiers)
    end)
    want("MB1", "MB1", function()
        B:AddLabel("m"):AddKeyPicker("M1", { Default = "MB1", Mode = "Hold" })
        return L.Options.M1.Value
    end)
    local fired = 0
    want("key picker on a button", 1, function()
        B:AddButton({
            Text = "Go",
            Func = function()
                fired += 1
            end,
        }):AddKeyPicker("BK", { Default = "J", Mode = "Press", Text = "go" })
        fake.Press("J")
        return fired
    end)
    local mc = 0
    B:AddLabel("mod"):AddKeyPicker("MD", {
        Default = "K",
        DefaultModifiers = { "LCtrl" },
        Callback = function()
            mc += 1
        end,
    })
    fake.Press("K")
    want("Ctrl+K on plain K", 0, function()
        return mc
    end)
    local al = {}
    B:AddLabel("al"):AddKeyPicker("AL", {
        Default = "L",
        Mode = "Always",
        Callback = function(v)
            table.insert(al, tostring(v))
        end,
    })
    fake.Press("L")
    want("Always press", 0, function()
        return #al
    end)
    local h = {}
    B:AddLabel("h"):AddKeyPicker("HL", {
        Default = "N",
        Mode = "Hold",
        Callback = function(v)
            table.insert(h, tostring(v))
        end,
    })
    fake.Press("N")
    want("Hold press callbacks", 0, function()
        return #h
    end)
    local proc = 0
    B:AddLabel("pr"):AddKeyPicker("PR", {
        Default = "P",
        Callback = function()
            proc += 1
        end,
    })
    fake.Input.InputBegan:Fire({ UserInputType = fake.Env.Enum.UserInputType.Keyboard, KeyCode = fake.Env.Enum.KeyCode.P }, true)
    want("key the game also uses", 1, function()
        return proc
    end)
    want("both Callback and Clicked", 2, function()
        local n = 0
        B:AddLabel("bc"):AddKeyPicker("BC", {
            Default = "Q",
            Callback = function()
                n += 1
            end,
            Clicked = function()
                n += 1
            end,
        })
        fake.Press("Q")
        return n
    end)
end)

test("obsidian color", function(fake, E)
    local L, S, T, W, M, B = old(E)
    local C3 = fake.Env.Color3
    local got = {}
    B:AddLabel("c"):AddColorPicker("C", {
        Default = C3.new(1, 0, 0),
        Transparency = 0,
        Callback = function(v)
            table.insert(got, v:ToHex())
        end,
    })
    L.Options.C:SetValueRGB(C3.new(0, 1, 0), 0.5)
    want("color + transparency callbacks", "00ff00", function()
        return table.concat(got, ",")
    end)
    want("transparency", 0.5, function()
        return math.round(L.Options.C.Transparency * 100) / 100
    end)
end)

test("obsidian visibility", function(fake, E)
    local L, S, T, W, M, B = old(E)
    local t = B:AddToggle("T", { Text = "t" })
    t:AddKeyPicker("TK", { Default = "F" }):AddColorPicker("TC", {})
    t:SetVisible(false)
    want("hidden toggle hides its key", false, function()
        return vis(L.Options.TK.Item)
    end)
    want("hidden toggle hides its color", false, function()
        return vis(L.Options.TC.Item)
    end)
    local lab = B:AddLabel("lab")
    lab:AddColorPicker("LC", {})
    lab:SetVisible(false)
    want("hidden label hides its color", false, function()
        return vis(L.Options.LC.Item)
    end)
    local G = M:AddRightGroupbox("G")
    local g = G:AddToggle("GT", { Text = "g" })
    g:AddKeyPicker("GK", { Default = "G" })
    local dep = G:AddDependencyBox()
    local inner = dep:AddToggle("GI", { Text = "i" })
    dep:SetupDependencies({ { L.Toggles.GT, false } })
    G:SetVisible(false)
    want("hidden box hides toggle", false, function()
        return vis(g.Item)
    end)
    want("hidden box hides key row", false, function()
        return vis(L.Options.GK.Item)
    end)
    want("hidden box hides dependency box", false, function()
        return vis(inner.Item)
    end)
    want("added to hidden box", false, function()
        return vis(G:AddToggle("Late", { Text = "l" }).Item)
    end)
    G:SetVisible(true)
    want("disabled source closes dependency box", false, function()
        g:SetDisabled(true)
        fake.Step(0.1)
        return vis(inner.Item)
    end)
    want("disabled toggle locks its color", true, function()
        t:SetDisabled(true)
        return L.Options.TC.Item.Locked ~= nil
    end)
    want("slider dependency ignored", true, function()
        B:AddSlider("S", { Text = "s", Min = 0, Max = 3 })
        local d = B:AddDependencyBox()
        local x = d:AddToggle("DS", { Text = "x" })
        d:SetupDependencies({ { L.Options.S, 2 } })
        return vis(x.Item)
    end)
    local other = W:AddTab("Vault")
    other:AddLeftGroupbox("Secret")
    other:SetVisible(false)
    fake.Step(1)
    want("Tab:SetVisible(false)", nil, function()
        return shownText(fake, "Vault") and "tab still listed" or nil
    end)
    want("rich text name", nil, function()
        B:AddToggle("RT", { Text = '<font color="rgb(255,0,0)">Kill</font>' })
        M:Show()
        fake.Step(1)
        return shownText(fake, "&lt;font") and "tags shown as text" or nil
    end)
    want("rich text button", "Bold", function()
        B:AddButton("<b>Bold</b>", function() end)
        fake.Step(1)
        return shownText(fake, "Bold").Text
    end)
end)

test("obsidian window", function(fake, E)
    local L0 = E.Obsidian()
    want("Notify before window", true, function()
        L0:Notify("Wrong game!", 5)
        fake.Step(0.5)
        return shownText(fake, "Wrong game!") ~= nil
    end)
    want("Notify before window methods", true, function()
        L0:Notify("x"):ChangeDescription("y")
        return true
    end)
    local L, S, T, W, M, B = old(E, { Title = "Hide", AutoShow = false })
    want("AutoShow=false Toggled", false, function()
        return L.Toggled
    end)
    want("Toggle at once", true, function()
        L:Toggle()
        return L.Toggled
    end)
    local note = L:Notify({ Title = "Load", Description = "Step 1", Time = 60 })
    fake.Step(0.5)
    note:ChangeDescription("Step 2")
    fake.Step(0.5)
    want("ChangeDescription", true, function()
        return shownText(fake, "Step 2") ~= nil
    end)
    note:Destroy()
    fake.Step(1)
    want("notification Destroy", nil, function()
        return shownText(fake, "Load") and "still there" or nil
    end)
    L:Notify({ Title = "Stay", Description = "x", Persist = true })
    fake.Step(8)
    want("Persist", true, function()
        return shownText(fake, "Stay") ~= nil
    end)
    local d = W:AddDialog("Dlg", {
        Title = "Sure?",
        Description = "Really",
        AutoDismiss = false,
        FooterButtons = { Yes = { Title = "Yes", Callback = function() end } },
    })
    fake.Step(0.5)
    want("dialog shown", true, function()
        return shownText(fake, "Sure?") ~= nil
    end)
    want("dialog Dismiss", nil, function()
        d:Dismiss()
        fake.Step(1)
        return shownText(fake, "Sure?") and "still open" or nil
    end)
    want("dialog button gone", nil, function()
        d:SetTitle("x")
        return nil
    end)
    want("dialog controls", true, function()
        d:AddToggle("DT", { Text = "x" })
        return true
    end)
    want("GetValidate", "table", function()
        return type(L:Validate({}, { a = 1 }))
    end)
end)

test("obsidian saves", function(fake, E)
    local L, S, T, W, M, B = old(E)
    S:SetLibrary(L)
    S:SetFolder("Old")
    B:AddLabel("k"):AddKeyPicker("K", { Default = "F", Mode = "Toggle" })
    B:AddDropdown("D", { Text = "d", Values = { "A", "B" }, Default = "A" })
    B:AddDropdown("Mu", { Text = "d", Values = { "A", "B" }, Multi = true, Default = { "A" } })
    B:AddLabel("c"):AddColorPicker("C", { Transparency = 0 })
    M:AddLeftGroupbox("Fold")
    local ok = S:LoadJSON(
        '{"objects":[{"type":"KeyPicker","idx":"K","key":"G","mode":"Toggle","modifiers":["LCtrl"],"toggled":true},{"type":"Dropdown","idx":"D","multi":false,"value":"B"},{"type":"Dropdown","idx":"Mu","multi":true,"value":{"B":true}},{"type":"ColorPicker","idx":"C","value":"00ff00","transparency":0.25},{"type":"Groupbox","idx":"Fold","tabIdx":"Main","collapsed":true}]}'
    )
    want("load ok", true, function()
        return ok
    end)
    want("toggled restored", true, function()
        return L.Options.K:GetState()
    end)
    want("modifiers restored", "LCtrl", function()
        return L.Options.K.Modifiers and L.Options.K.Modifiers[1]
    end)
    want("dropdown", "B", function()
        return L.Options.D.Value
    end)
    want("multi", true, function()
        return L.Options.Mu.Value.B and not L.Options.Mu.Value.A
    end)
    want("collapse restored", true, function()
        return M.Groupboxes.Fold.Section.Closed == true
    end)
    local key = W:AddKeyTab("Key")
    key:AddKeyBox(function() end)
    local text = S:SaveJSON("x")
    want("key box in the config", nil, function()
        return text:find("KeyBox") and "written to config" or nil
    end)
    want("transparency", 0.25, function()
        return math.round(L.Options.C.Transparency * 100) / 100
    end)
end)

test("obsidian the calls of the Obsidian example", function(fake, E)
    local C3 = fake.Env.Color3
    local L, S, T = E.Obsidian()
    local O, G = L.Options, L.Toggles
    local calls, Win, Tabs, LB = 0, nil, {}, nil
    local function cb()
        calls += 1
    end
    local function step(name, run)
        local ok, problem = pcall(run)
        check(ok, "example step '" .. name .. "': " .. tostring(problem):gsub("\n.*", ""))
    end
    step("window", function()
        L.ForceCheckbox, L.ShowToggleFrameInKeybinds = false, true
        Win = L:CreateWindow({ Title = "demo", Footer = "v", Icon = 95816097006870, NotifySide = "Right", ShowCustomCursor = true })
        Tabs.Main, Tabs.Key, Tabs.UI = Win:AddTab("Main", "user"), Win:AddKeyTab("Key System"), Win:AddTab("UI Settings", "settings")
    end)
    step("warning box", function()
        Tabs.UI:UpdateWarningBox({ Visible = true, Title = "Warning", Text = "Hey" })
    end)
    step("left box", function()
        LB = Tabs.Main:AddGroupbox({ Side = "Left", Name = "Groupbox", Description = "boxes", IconName = "boxes" })
    end)
    step("toggle + colors", function()
        LB:AddToggle("MyToggle", {
            Text = "Toggle",
            Tooltip = "x",
            DisabledTooltip = "y",
            Default = true,
            Risky = false,
            Visible = true,
            Disabled = false,
            Callback = cb,
        })
            :AddColorPicker("ColorPicker1", { Default = C3.new(1, 0, 0), Title = "One", Transparency = 0, Callback = cb })
            :AddColorPicker("ColorPicker2", { Default = C3.new(0, 1, 0), Title = "Two", Callback = cb })
        G.MyToggle:OnChanged(cb)
        G.MyToggle:SetValue(false)
        check(calls == 2, "toggle fires callback and OnChanged once each: " .. calls)
        LB:AddCheckbox("MyCheckbox", { Text = "Check", Default = true, Callback = cb })
        G.MyCheckbox:OnChanged(cb)
    end)
    step("buttons", function()
        LB:AddButton({ Text = "Button", Func = cb, DoubleClick = false, Disabled = false, Visible = true })
            :AddButton({ Text = "Sub", Func = cb, DoubleClick = true })
        LB:AddButton({ Text = "Off", Func = cb, Disabled = true })
    end)
    step("labels", function()
        LB:AddLabel("one")
        LB:AddLabel("two\n\nlines", true)
        LB:AddLabel("three", true, "TestLabel")
        LB:AddLabel("SecondTestLabel", { Text = "four", DoesWrap = true })
        LB:AddLabel("SecondTestLabel", { Text = "five", DoesWrap = false })
        LB:AddDivider()
    end)
    step("sliders", function()
        LB:AddSlider("MySlider", { Text = "S", Default = 0, Min = 0, Max = 5, Rounding = 1, Compact = false, Callback = cb })
        O.MySlider:SetValue(3)
        LB:AddSlider("MySlider2", {
            Text = "S2",
            Default = 0,
            Min = 0,
            Max = 5,
            Rounding = 0,
            FormatDisplayValue = function(s, v)
                if v == s.Max then
                    return "Everything"
                end
                if v == s.Min then
                    return "Nothing"
                end
            end,
        })
    end)
    step("textbox", function()
        LB:AddInput("MyTextbox", {
            Default = "My textbox!",
            Numeric = false,
            Finished = false,
            ClearTextOnFocus = true,
            Text = "Box",
            Placeholder = "p",
            Callback = cb,
        })
    end)
    step("dropdowns", function()
        local D = Tabs.Main:AddGroupbox({ Side = "Right", Name = "Dropdowns" })
        D:AddDropdown(
            "MyDropdown",
            { Values = { "This", "is" }, Default = 1, Multi = false, Text = "A", Searchable = false, Callback = cb }
        )
        O.MyDropdown:SetValue("This")
        D:AddDropdown("MyMultiDropdown", { Values = { "This", "is", "a" }, Default = 1, Multi = true, Text = "M", Callback = cb })
        O.MyMultiDropdown:SetValue({ This = true, is = true })
        check(O.MyMultiDropdown.Value.This and O.MyMultiDropdown.Value.is and not O.MyMultiDropdown.Value.a, "multi")
        D:AddDropdown(
            "MyDisabledValueDropdown",
            { Values = { "This", "disabled" }, DisabledValues = { "disabled" }, Default = 1, Text = "D", Callback = cb }
        )
        D:AddDropdown(
            "MyVeryLongDropdown",
            { Values = { "a", "b", "a", "values", "values" }, Default = 1, Text = "L", MaxVisibleDropdownItems = 12 }
        )
        D:AddDropdown("MyPlayerDropdown", { SpecialType = "Player", ExcludeLocalPlayer = true, Text = "P", Callback = cb })
        D:AddDropdown("MyTeamDropdown", { SpecialType = "Team", Text = "T", Callback = cb })
    end)
    step("dictionary dropdown callback", function()
        LB:AddDropdown("Dic", { Values = { item01 = "Excalibur", item05 = "Shield" }, Default = "item01", Multi = true, Text = "Dic" })
        for key in O.Dic.Value do
            check(O.Dic.Values[key] ~= nil, "dictionary key " .. tostring(key) .. " has a label")
        end
        check(next(O.Dic.Value) == "item01", "dictionary default is " .. tostring(next(O.Dic.Value)))
    end)
    step("color", function()
        LB:AddLabel("Color"):AddColorPicker("ColorPicker", { Default = C3.new(0, 1, 0), Title = "c", Transparency = 0, Callback = cb })
        O.ColorPicker:OnChanged(cb)
        O.ColorPicker:SetValueRGB(C3.new(0, 1, 0.5))
    end)
    step("keybind", function()
        LB:AddLabel("Keybind"):AddKeyPicker("KeyPicker", {
            Default = "MB2",
            SyncToggleState = false,
            Mode = "Toggle",
            Text = "Auto",
            NoUI = false,
            Callback = cb,
            ChangedCallback = function(_, mods)
                table.unpack(mods or {})
            end,
        })
        O.KeyPicker:OnClick(cb)
        O.KeyPicker:OnChanged(cb)
        O.KeyPicker:SetValue({ "MB2", "Hold" })
        check(O.KeyPicker:GetState() == false, "state")
        LB:AddLabel("Press")
            :AddKeyPicker("KeyPicker2", { Default = "X", Mode = "Press", WaitForCallback = false, Text = "Inc", Callback = cb })
    end)
    step("tabbox", function()
        local tb = Tabs.Main:AddRightTabbox()
        tb:AddTab("Tab 1"):AddToggle("Tab1Toggle", { Text = "1" })
        tb:AddTab("Tab 2"):AddToggle("Tab2Toggle", { Text = "2" })
    end)
    step("key tab label", function()
        Tabs.Key:AddLabel({ Text = "Key: Banana", DoesWrap = true, Size = 16 })
    end)
    step("key box", function()
        Tabs.Key:AddKeyBox(function() end)
    end)
    step("draggable label", function()
        L:AddDraggableLabel("Drag")
    end)
    local Menu = Tabs.UI:AddGroupbox({ Side = "Left", Name = "Menu", IconName = "wrench" })
    step("KeybindFrame", function()
        Menu:AddToggle("KeybindMenuOpen", { Default = L.KeybindFrame.Visible, Text = "Open Keybind Menu" })
    end)
    step("KeybindMenu", function()
        L.KeybindMenu:SetVisibilityControl(true)
    end)
    step("cursor", function()
        Menu:AddToggle("ShowCustomCursor", { Text = "Cursor", Default = L.ShowCustomCursor })
    end)
    step("top", function()
        Menu:AddToggle("AlwaysOnTop", { Text = "Top", Default = Win.AlwaysOnTop })
        Win:SetAlwaysOnTop(true)
    end)
    step("menu rest", function()
        L:SetNotifySide("Left")
        L:SetDPIScale(100)
        Menu:AddSlider("UICornerSlider", { Text = "Corner", Default = L.CornerRadius, Min = 0, Max = 20, Rounding = 0 })
        Win:SetCornerRadius(4)
        Menu:AddDivider()
        Menu:AddLabel("Menu bind"):AddKeyPicker("MenuKeybind", { Default = "RightShift", NoUI = true, Text = "Menu keybind" })
        Menu:AddButton("Unload", function()
            L:Unload()
        end)
        L.ToggleKeybind = O.MenuKeybind
    end)
    step("addons", function()
        T:SetLibrary(L)
        S:SetLibrary(L)
        S:IgnoreThemeSettings()
        S:SetIgnoreIndexes({ "MenuKeybind" })
        T:SetFolder("H")
        S:SetFolder("H/game")
        S:SetSubFolder("place")
        S:BuildConfigSection(Tabs.UI)
        T:ApplyToTab(Tabs.UI)
        S:LoadAutoloadConfig()
    end)
    fake.Step(1)
    check(shownText(fake, "Nothing") ~= nil, "custom slider text")
    step("unload", function()
        L:Unload()
    end)
end)

local function cardShown(fake, word)
    local object = shownText(fake, word)
    while object and object ~= fake.Holder do
        if object.ClassName ~= "ScreenGui" and object.Visible == false then
            return false
        end
        object = object.Parent
    end
    return object ~= nil
end

local function boxWith(fake, text)
    return fake.Find(function(object)
        return object.ClassName == "TextBox" and object.Text == text
    end)
end

test("obsidian ids, empty names and Destroy", function(fake, Emberpine)
    local L, _, _, _, M, B = old(Emberpine)
    local one = B:AddToggle("Fly", { Text = "Fly" })
    one:AddKeyPicker("Fly", { Default = "F" })
    local two = B:AddToggle("Fly", { Text = "Again" })
    one:Destroy()
    check(L.Toggles.Fly == two and L.Options.Fly == nil, "destroying the old one keeps the new one")
    local items = #L.Hub.Order
    for _ = 1, 5 do
        B:AddToggle("Temp", { Text = "Temp" }):AddColorPicker("TempColor", {})
        fake.Step(0.1)
        L.Toggles.Temp:Destroy()
    end
    check(#L.Hub.Order == items and L.Toggles.Temp == nil and L.Options.TempColor == nil, "nothing is left behind")
    fake.Step(1)
    check(shownText(fake, "Temp") == nil, "rows are gone")
    B:AddSlider("Later", { Text = "After", Max = 5 })
    fake.Step(1)
    check(shownText(fake, "After") ~= nil, "new rows still show")
    check(B:AddSlider("Zero", { Text = "z", Max = 0 }).Value == 0 and L.Options.Zero.Max == 0, "empty slider")
    B:AddLabel("k"):AddKeyPicker("Low", { Default = "e", Mode = "Hold" })
    check(L.Options.Low.Value == "None" and L.Options.Low:GetState() == false, "unknown key")
    local box = M:AddGroupbox({ Name = "Doomed" })
    box:AddToggle("Doom", { Text = "Doom" })
    box:Destroy()
    check(L.Toggles.Doom == nil and M.Groupboxes.Doomed == nil and box:AddToggle("X") == nil, "a destroyed box is empty")
end)

test("obsidian picks", function(fake, Emberpine)
    local L, S, _, _, _, B = old(Emberpine)
    local seen = {}
    local pick = B:AddDropdown("P", {
        Text = "Pick It",
        Values = { "A", "B", "C" },
        Default = "A",
        DisabledValues = { "C" },
        Callback = function(v)
            table.insert(seen, tostring(v))
        end,
    })
    pick.Item:Set("C (off)")
    check(pick.Value == "A" and pick.Item.Value == "A" and #seen == 0, "a disabled value cannot be clicked")
    pick.Item:Set("")
    check(pick.Value == "A" and pick.Item.Value == "A" and seen[1] == "A", "no empty pick without AllowNull")
    pick.Item:Set("B")
    check(pick.Value == "B" and seen[2] == "B", "clicking works")
    pick:SetValue("nope")
    check(pick.Value == "B", "unknown values are ignored")
    pick:SetValues({ "A", "B" })
    check(#seen == 3 and pick.Value == "B", "a refresh that keeps the pick is silent")
    pick:AddValues("D")
    check(#pick.Values == 3 and pick.Item.Values[3] == "D", "AddValues")
    pick:SetDisabledValues({ "A" })
    check(pick.Item.Values[3] == "A (off)", "disabled ones go last")
    local many = B:AddDropdown("Q", { Text = "Many", Values = { a = "One", b = "Two" }, Multi = true, Default = "a" })
    local live = many.Value
    many.Item:Set({ "One", "Two" })
    check(live.a and live.b and many:GetActiveValues(true) == 2, "the same table is kept")
    many.Item:Set({ "Two" })
    many.Item:Set({})
    check(many.Value.b and not many.Value.a and many.Item.Value[1] == "Two", "the last one stays")
    many:SetValue(nil)
    check(next(many.Value) == nil, "cleared from code")
    local split = B:AddDropdown("S", { Text = "S", Values = { "x", L:DropdownDivider("More"), "x", "y" }, Default = 2 })
    check(#split.Item.Values == 2 and split.Value == nil, "dividers and doubles")
    S:SetLibrary(L)
    local numbers = B:AddDropdown("N", { Text = "N", Values = { 10, 20, 30 }, Multi = true, Default = { 10, 30 } })
    local text = S:SaveJSON("x")
    numbers:SetValue({})
    S:LoadJSON(text)
    check(numbers.Value[10] and numbers.Value[30] and not numbers.Value[20], "number values survive a config")
    fake.Step(1)
end)

test("obsidian players and teams", function(fake, Emberpine)
    local players = fake.Services.Players
    local bob, amy = players:GetPlayers()[2], { Name = "amy", DisplayName = "Amy", UserId = 3 }
    local here = { players.LocalPlayer, bob }
    players.GetPlayers = function()
        return table.clone(here)
    end
    local red, blue = { Name = "Red" }, { Name = "Blue" }
    fake.Services.Teams = {
        ChildAdded = fake.Signal(),
        ChildRemoved = fake.Signal(),
        GetTeams = function()
            return { red, blue }
        end,
    }
    local L, S, _, _, _, B = old(Emberpine)
    local pick = B:AddDropdown("P", { Text = "P", SpecialType = "Player", ExcludeLocalPlayer = true })
    check(#pick.Values == 1 and pick.Values[1] == bob, "without me")
    pick:SetValue(bob)
    table.insert(here, amy)
    players.PlayerAdded:Fire(amy)
    check(#pick.Values == 2 and pick.Value == bob, "joining")
    S:SetLibrary(L)
    local text = S:SaveJSON("x")
    pick:SetValue(nil)
    S:LoadJSON(text)
    check(pick.Value == bob, "a saved player comes back")
    players.PlayerRemoving:Fire(bob)
    check(#pick.Values == 1 and pick.Value == nil, "leaving")
    local team = B:AddDropdown("T", { Text = "T", SpecialType = "Team" })
    check(team.Values[1] == blue and #team.Values == 2, "teams")
end)

test("obsidian typing", function(fake, Emberpine)
    fake.Input.TextBoxFocused = fake.Signal()
    local L, _, _, _, _, B = old(Emberpine)
    local seen = {}
    local done = B:AddInput("Done", {
        Text = "Done",
        Default = "first",
        Finished = true,
        Callback = function(v)
            table.insert(seen, v)
        end,
    })
    local number = B:AddInput("Num", { Text = "Num", Default = 7, Numeric = true })
    fake.Step(1)
    local function type(box, text, enter)
        fake.State[box].Focused = true
        fake.Input.TextBoxFocused:Fire(box)
        box.Focused:Fire()
        box.Text = text
        fake.State[box].Focused = false
        box.FocusLost:Fire(enter)
        fake.Step(0.1)
    end
    local box = boxWith(fake, "first")
    type(box, "second", false)
    check(#seen == 0 and done.Value == "first" and box.Text == "first", "leaving does not finish: " .. done.Value .. " " .. box.Text)
    type(box, "second", true)
    check(#seen == 1 and done.Value == "second", "enter finishes")
    type(box, "second", true)
    check(#seen == 2, "enter again runs again")
    local small = boxWith(fake, "7")
    type(small, "-", true)
    check(number.Value == "7" and small.Text == "7", "half a number goes back")
    type(small, "-5", true)
    check(number.Value == "-5", "negative")
    check(B:AddInput("Cut", { Text = "c", MaxLength = 3 }) and L.Options.Cut, "made")
    L.Options.Cut:SetValue("héllo")
    check(L.Options.Cut.Value == "hé", "cut between letters: " .. L.Options.Cut.Value)
end)

test("obsidian sliders", function(fake, Emberpine)
    local _, _, _, _, _, B = old(Emberpine)
    local seen = {}
    local slider = B:AddSlider("S", {
        Text = "S",
        Min = 0,
        Max = 10,
        Default = 5,
        Rounding = 0,
        Callback = function(v)
            table.insert(seen, v)
        end,
    })
    slider.Item:Set(7.9)
    check(slider.Value == 7 and slider.Item.Value == 7 and seen[1] == 7, "dragging rounds")
    slider.Item:Set(7.4)
    check(#seen == 1, "the same step is silent")
    slider:SetValue("8.25")
    check(slider.Value == 8.25 and slider.Item.Value == 8.25, "code keeps decimals")
    slider:SetMax(6)
    check(slider.Value == 6 and slider.Max == 6 and seen[#seen] == 6, "SetMax")
    slider:SetMin(6)
    check(slider.Min == 6 and slider.Value == 6, "SetMin up to Max")
    slider.Value = 6
    check(#seen == 3, "writing Value is silent")
    local fine = B:AddSlider("F", { Text = "F", Min = 0.5, Max = 2, Rounding = 2 })
    fine.Item:Set(1.2345)
    check(fine.Value == 1.23, "two decimals")
    fake.Step(1)
end)

test("obsidian keys in detail", function(fake, Emberpine)
    local L, S, _, _, _, B = old(Emberpine)
    local O = L.Options
    local toggle = B:AddToggle("T", { Text = "T", Default = true })
    toggle:AddKeyPicker("TK", { Default = "F", SyncToggleState = true, Mode = "Hold" })
    toggle:SetValue(false)
    fake.KeyMove("F", true)
    check(toggle.Value == true and O.TK:GetState(), "on while held")
    fake.KeyMove("F", false)
    check(toggle.Value == false, "off after")
    fake.KeyMove("F", true)
    fake.Input.WindowFocusReleased:Fire()
    check(toggle.Value == false and not O.TK:GetState(), "off when the game loses focus")
    local hits = 0
    B:AddLabel("m"):AddKeyPicker("M", {
        Default = "K",
        DefaultModifiers = { "LCtrl" },
        Callback = function()
            hits += 1
        end,
    })
    fake.Press("K")
    fake.KeyMove("LeftControl", true)
    fake.Press("K")
    fake.KeyMove("LeftControl", false)
    check(hits == 1 and O.M.DisplayValue == "LCtrl + K", "needs Ctrl")
    S:SetLibrary(L)
    local text = S:SaveJSON("x")
    check(text:find('"LCtrl"', 1, true) ~= nil, "modifiers are saved")
    O.M.Item:Set("LeftShift")
    fake.KeyMove("LeftShift", false)
    check(O.M.Value == "LeftShift", "a modifier alone")
    O.M:SetValue({ "K", "Toggle" })
    O.M.Item:Set("LeftShift")
    fake.KeyMove("LeftShift", true)
    fake.KeyMove("G", true)
    fake.KeyMove("G", false)
    fake.KeyMove("LeftShift", false)
    check(O.M.Value == "G" and O.M.Modifiers[1] == "LShift", "picking Shift + G")
    check(hits == 1, "picking does not press")
    B:AddLabel("b"):AddKeyPicker("Only", { Default = "Q", Blacklisted = { "W" } })
    O.Only.Item:Set("W")
    check(O.Only.Value == "Q" and O.Only.Item.Value == "Q", "blocked key")
    local clicks = 0
    B:AddLabel("mb"):AddKeyPicker("Mouse", {
        Default = "MB1",
        Mode = "Press",
        Callback = function()
            clicks += 1
        end,
    })
    fake.Mouse("MouseButton1", true)
    fake.Mouse("MouseButton1", false)
    L:Toggle(false)
    fake.Mouse("MouseButton1", true)
    fake.Mouse("MouseButton1", false)
    check(clicks == 1, "mouse keys only work with the menu closed")
    B:AddLabel("menu"):AddKeyPicker("Menu", { Default = "RightShift", NoUI = true })
    L.ToggleKeybind = O.Menu
    fake.Press("RightShift")
    check(L.Toggled == true, "opens once")
    O.Menu:SetValue({ "P", "Toggle", { "LAlt" } })
    fake.Press("P")
    check(L.Toggled == true, "plain P does nothing")
    fake.KeyMove("LeftAlt", true)
    fake.Press("P")
    fake.KeyMove("LeftAlt", false)
    check(L.Toggled == false, "Alt + P closes")
    L.ToggleKeybind = fake.Env.Enum.KeyCode.M
    fake.Press("M")
    check(L.Toggled == true and L.ToggleKeybind.Name == "M", "a plain key")
    toggle:SetValue(false)
    toggle:SetDisabled(true)
    fake.Press("F")
    check(O.TK.Item.Locked ~= nil and toggle.Value == false, "disabled")
end)

test("obsidian hiding", function(fake, Emberpine)
    local L, _, _, W, M, B = old(Emberpine)
    B:AddToggle("Keep", { Text = "Keep" })
    local box = M:AddLeftGroupbox("Secret")
    box:AddToggle("In", { Text = "Inside" })
    fake.Step(1)
    check(cardShown(fake, "Secret") and cardShown(fake, "Inside"), "shown first")
    box:Hide()
    fake.Step(1)
    check(not cardShown(fake, "Secret") and not cardShown(fake, "Inside"), "the whole box hides")
    box:Show()
    fake.Step(1)
    check(cardShown(fake, "Secret") and cardShown(fake, "Inside"), "and comes back")
    local late = M:AddGroupbox({ Name = "Later", Visible = false })
    late:AddToggle("Late", { Text = "Late One" })
    fake.Step(1)
    check(shownText(fake, "Later") == nil, "a hidden box is not drawn")
    late:SetVisible(true)
    fake.Step(1)
    check(cardShown(fake, "Later") and cardShown(fake, "Late One"), "until it is shown")
    local dep = B:AddDependencyBox()
    local child = dep:AddToggle("Child", { Text = "Child" })
    check(not child.Visible, "hidden before it is set up")
    dep:SetupDependencies({ { L.Toggles.Keep, true } })
    L.Toggles.Keep:SetValue(true)
    check(child.Visible, "shown")
    L.Toggles.Keep:SetDisabled(true)
    check(not child.Visible, "a disabled control hides what depends on it")
    local other = W:AddTab("Other")
    other:Show()
    fake.Step(1)
    check(L.ActiveTab == other, "ActiveTab")
    other:SetVisible(false)
    fake.Step(1)
    check(L.ActiveTab == M and shownText(fake, "Other") == nil, "moves to a tab that shows")
    other:SetVisible(true)
    fake.Step(1)
    check(shownText(fake, "Other") ~= nil, "back in the list")
    other:Destroy()
    fake.Step(1)
    check(L.Tabs.Other == nil and shownText(fake, "Other") == nil, "destroyed")
    M:UpdateWarningBox({ Visible = true, Title = "Careful", Text = "<b>Hot</b>" })
    fake.Step(1)
    check(cardShown(fake, "Careful"), "warning shows")
    M:UpdateWarningBox({ Visible = false })
    fake.Step(1)
    check(not cardShown(fake, "Careful"), "warning hides")
    local parent = W:AddTab({ Name = "Pages", SubTabs = true })
    local one, two = parent:AddSubTab("One"), parent:AddSubTab({ Name = "Two" })
    one:AddLeftGroupbox("A")
    two:AddLeftGroupbox("B")
    two:Show()
    fake.Step(1)
    check(L.ActiveTab == parent and parent.ActiveSubTab == two, "sub tab shows")
    two:SetVisible(false)
    fake.Step(1)
    check(parent.ActiveSubTab == one, "hidden sub tab")
end)

test("obsidian notes, dialogs and loading", function(fake, Emberpine)
    local L = Emberpine.Obsidian()
    local loading = L:CreateLoading({ Title = "Getting Ready", TotalSteps = 3 })
    loading:SetMessage("Maps")
    loading:SetCurrentStep(2)
    loading.Sidebar:AddLabel("x"):SetText("y")
    fake.Step(0.5)
    check(shownText(fake, "2 of 3") ~= nil, "loading before a window")
    local early = L:Notify({ Title = "Early", Description = "One", Persist = true })
    local window = L:CreateWindow({ Title = "Load" })
    check(L.Toggled == false, "closed while loading")
    fake.Step(1)
    early:ChangeDescription("Two")
    check(shownText(fake, "Two") ~= nil, "early notes move to the window")
    loading:Continue()
    fake.Step(1)
    check(L.Toggled == true and shownText(fake, "Getting Ready") == nil, "opens after loading")
    early:Destroy()
    local why = {}
    local part = fake.Env.Instance.new("Folder")
    L:Notify({
        Title = "Linked",
        Time = part,
        Callback = function(reason)
            table.insert(why, reason)
        end,
    })
    L:Notify({
        Title = "Short",
        Time = 1,
        Callback = function(reason)
            table.insert(why, reason)
        end,
    })
    fake.Step(30)
    check(shownText(fake, "Linked") ~= nil and shownText(fake, "Short") == nil and why[1] == "timer", "waits for the part")
    part:Destroy()
    fake.Step(1)
    check(shownText(fake, "Linked") == nil and #why == 2, "gone with the part")
    local steps = L:Notify({ Title = "Work", Description = "Go", Steps = 4, Time = 20 })
    steps:ChangeStep(3)
    fake.Step(0.2)
    check(shownText(fake, "Step 3 of 4") ~= nil, "steps")

    local pressed = {}
    local dialog = window:AddDialog("D", {
        Title = "Sure?",
        Description = "Really",
        AutoDismiss = false,
        FooterButtons = {
            No = {
                Title = "Nope",
                Order = 2,
                Callback = function(d)
                    d:Dismiss()
                end,
            },
            Yes = {
                Title = "Yep",
                Order = 1,
                WaitTime = 2,
                Callback = function()
                    table.insert(pressed, "yes")
                end,
            },
        },
    })
    dialog:AddToggle("InDialog", { Text = "Inside It" })
    dialog:AddDropdown("DialogPick", { Text = "Pick", Values = { "Q" } })
    dialog:SetTitle("Really Sure?")
    fake.Step(0.5)
    check(L.ActiveDialog == dialog and cardShown(fake, "Inside It") and shownText(fake, "Really Sure?") ~= nil, "dialog with controls")
    local yes = shownText(fake, "Yep")
    fake.Click(yes)
    check(#pressed == 0, "waits first")
    fake.Step(3)
    fake.Click(yes)
    check(#pressed == 1 and L.ActiveDialog == dialog, "stays open")
    dialog:SetButtonDisabled("Yes", true)
    fake.Click(yes)
    check(#pressed == 1, "disabled button")
    dialog:RemoveFooterButton("Yes")
    dialog:AddFooterButton("Ok", { Title = "Okay" })
    dialog:SetButtonOrder("Ok", 5)
    fake.Click(shownText(fake, "Nope"))
    fake.Step(0.5)
    check(L.ActiveDialog == nil and L.Toggles.InDialog == nil and shownText(fake, "Inside It") == nil, "dismissed")
    window:AddDialog("E", { Title = "Plain", FooterButtons = { Fine = { Title = "Fine" } } })
    fake.Press("Escape")
    fake.Step(0.2)
    check(L.ActiveDialog == nil, "escape closes it")
end)

test("obsidian extras never error", function(fake, Emberpine)
    local L, S, T, W, M, B = old(Emberpine)
    local label = L:AddDraggableLabel("Hi")
    label:SetText("x")
    label:SetIcon("user")
    label:SetIconPosition("right")
    label:SetVisible(false)
    label:Destroy()
    local runs = 0
    local button = L:AddDraggableButton("Lock", function(self)
        runs += 1
        self:SetText("Unlock")
    end)
    fake.Hold(button.Button, 10, 10)
    fake.Mouse("MouseButton1", false)
    fake.Step(0.1)
    check(runs == 1 and button.Button.Text == "Unlock", "draggable button works")
    button:Destroy()
    L:AddDraggableImageButton({ Icon = "user", Callback = function() end }):Destroy()
    local holder, container = L:AddDraggableMenu("Menu")
    check(fake.Env.typeof(holder) == "Instance" and fake.Env.typeof(container) == "Instance", "menu parts")
    local menu = L:AddContextMenu(holder)
    menu:Open()
    menu:Toggle()
    menu:Destroy()
    L:AddTooltip("a", "b", holder):Destroy()
    L:SetWatermark("x")
    L:SetWatermarkVisibility(true)
    L:SetNotifySide("TopLeft")
    L:SetDPIScale(75)
    check(L.DPIScale == 0.75 and L.Hub.Look.Size == 75, "scale")
    L.Cursor:ResetCursor()
    check(L.GroupboxTweenInfo ~= nil and L.TabTransitionInfo ~= nil, "tween infos")
    check(L.ImageManager.GetAsset("x") == "" and L:GetKeyString(fake.Env.Enum.KeyCode.A) ~= nil, "helpers")
    check(L:GetDarkerColor(fake.Env.Color3.new(1, 0, 0)).R == 0.5, "colors")
    L:AddOutline(holder)
    L:MakeLine(holder, { Size = fake.Env.UDim2.new() })
    L:CreateIcon("user", { ImageColor3 = "AccentColor", Parent = holder })
    local filled = L:Validate({ A = 1 }, { A = 2, B = 3, C = { D = 4 } })
    check(filled.A == 1 and filled.B == 3 and filled.C.D == 4, "Validate")
    local video = B:AddVideo("Vid", { Video = "x" })
    video:Play()
    video:SetVolume(1)
    video:SetHeight(10)
    check(L.Options.Vid == video and video.Playing, "video")
    local image = B:AddImage("Img", { Image = "user", Transparency = 0.5 })
    image:SetColor(fake.Env.Color3.new(1, 0, 0))
    check(image.Object.ImageTransparency == 0.5 and image.Object.ImageColor3.R == 1 and image.Color.R == 1, "image")
    B:SetPoppedOut(true)
    B:SetMaxHeight(100)
    check(fake.Env.typeof(B.Container) == "Instance" and fake.Env.typeof(B.Holder) == "Instance", "containers")
    local child = fake.Env.Instance.new("Frame")
    child.Parent = B.Container
    B.Elements[1].Holder.Visible = false
    local box = T:ApplyToTab(M)
    box:AddLabel("Extra")
    T.BuiltInThemes.Mine = { 2, {} }
    check(T:ApplyToGroupbox(B) == B and L.Options.ThemeManager_ThemeList.Value == "Default", "theme stand-ins")
    L.Options.ThemeManager_ThemeList:SetValue("Default")
    L.Options.AccentColor:SetValueRGB(fake.Env.Color3.new(1, 0, 0))
    L.KeybindFrame.Visible = false
    check(L.Hub.Look.List == false, "keybind frame drives the side list")
    L.KeybindMenu:SetVisibilityControl(true)
    L.KeybindMenu:SetSettingsOpen(true)
    L.KeybindMenu:ToggleCollapsed()
    S:SetLibrary(L)
    S:SetFolder("Hub")
    S:SetSubFolder("place")
    check(S:GetPaths()[3] == "Hub/settings/place" and S:CheckSubFolder(), "folders")
    S:SetLoadingOrder(true, { "Slider", "Toggle" })
    local order = {}
    B:AddToggle("OT", {
        Text = "t",
        Callback = function()
            table.insert(order, "toggle")
            while not L.Unloaded do
                fake.Env.task.wait(1)
            end
        end,
    })
    B:AddSlider("OS", {
        Text = "s",
        Max = 5,
        Callback = function()
            table.insert(order, "slider")
        end,
    })
    check(S:LoadJSON('{"objects":[{"type":"Toggle","idx":"OT","value":true},{"type":"Slider","idx":"OS","value":"3"}]}'), "loads")
    check(order[1] == "slider" and order[2] == "toggle", "loading order, and a looping callback blocks nothing")
    check(fake.Env.getgenv().Library == L, "shared")
    W:SetCompact(true)
    check(W:IsSidebarCompacted(), "compact")
    fake.Step(2)
    local ran = 0
    local fired = 0
    B:AddToggle("Stays", { Text = "Stays", Default = true }):OnChanged(function()
        fired += 1
    end)
    L:OnUnload(function()
        ran += 1
        check(L.Toggles.OT ~= nil, "controls are still there while unloading")
    end)
    L:Unload()
    fake.Step(2)
    check(ran == 1 and fired == 0 and next(L.Toggles) == nil and L.Unloaded, "unload")
    check(fake.Env.getgenv().Library == nil, "not shared anymore")
    L:Notify("bye")
end)

test("obsidian settings, buttons and key boxes", function(fake, Emberpine)
    local L, _, _, W, M, B = old(Emberpine)
    local toggle = B:AddToggle("T", { Text = "T", DisabledTooltip = "Not yet" })
    local inside = toggle:AddSettings():AddSlider("In", { Text = "In", Max = 5 })
    toggle:SetVisible(false)
    check(not inside.Visible, "settings hide with their control")
    toggle:SetVisible(true)
    toggle:SetDisabled(true)
    check(inside.Item.Locked and toggle.Item.Locked == "Not yet", "settings lock with their control")
    toggle:SetDisabled(false)
    check(not inside.Item.Locked, "and unlock")
    local first = B:AddButton("Go", function() end, "GoIdx")
    local second = first:AddButton({ Text = "Two", Func = function() end })
    check(L.Buttons.GoIdx == first and first.SubButton == second, "button ids")
    first:Destroy()
    check(L.Buttons.GoIdx == nil and second.Destroyed, "destroys both")
    local key, typed = W:AddKeyTab("Key"), nil
    key:AddKeyBox(function(text)
        typed = text
    end)
    key:Show()
    fake.Step(1)
    local box = fake.Find(function(object)
        return object.ClassName == "TextBox" and object.PlaceholderText == "Paste your key"
    end)
    fake.Text(box, "Banana")
    check(typed == nil, "typing alone sends nothing")
    fake.Click(shownText(fake, "Check Key"))
    fake.Step(0.1)
    check(typed == "Banana", "the button sends it")
    local tabs = M:AddRightTabbox("Pair")
    local a, b = tabs:AddTab("A"), tabs:AddTab()
    check(tabs.Tabs.A == a and tabs.Tabs["2"] == b and tabs.ActiveTab == a and M.Tabboxes.Pair == tabs, "tab boxes")
    b:Show()
    check(tabs.ActiveTab == b, "active tab")
    local fixed = M:AddLeftGroupbox("Fixed", nil, true, true, true)
    fixed:SetCollapsed(true)
    check(fixed.Collapsed == false and M:AddLeftGroupbox("Shut", nil, true, true).Collapsed, "collapsing")
end)

local function rowParts(L, tab, element, class)
    local found
    for _, object in L.Hub.Window.Pages[tab.Tab].Rows[element.Item].Frame:GetDescendants() do
        if object.ClassName == class then
            found = object
        end
    end
    return found
end
local function openRow(fake, L, tab, element, label)
    local button = rowParts(L, tab, element, "TextButton")
    fake.Click(button)
    fake.Step(0.2)
    return fake.Find(function(object)
        return object.ClassName == "TextButton" and object ~= button and object.Text == label
    end)
end

test("obsidian words in a player dropdown", function(fake, Emberpine)
    local _, _, _, _, _, B = old(Emberpine)
    local pick = B:AddDropdown("Who", { Text = "Who", SpecialType = "Player" })
    pick:AddValues("Everyone")
    check(table.find(pick.Item.Values, "Everyone") ~= nil, "AddValues shows the word, got " .. table.concat(pick.Item.Values, ", "))
    want("SetValues with numbers", "1", function()
        pick:SetValues({ 1, 2 })
        return pick.Item.Values[1]
    end)
end)

test("obsidian clicking a disabled row", function(fake, Emberpine)
    local L, _, _, _, M, B = old(Emberpine)
    local one = B:AddDropdown("One", { Text = "One", AllowNull = true, Values = { "a", "b" }, Default = "b", DisabledValues = { "b" } })
    fake.Step(1)
    fake.Click(openRow(fake, L, M, one, "b (off)"))
    check(one.Value == "b", "a disabled pick cannot be clicked away, got " .. tostring(one.Value))
end)

test("obsidian clicking a disabled row, multi", function(fake, Emberpine)
    local L, _, _, _, M, B = old(Emberpine)
    local calls = 0
    local lots = B:AddDropdown("Lots", {
        Text = "Lots",
        Multi = true,
        Values = { "a", "b" },
        Default = { "a" },
        DisabledValues = { "b" },
        Callback = function()
            calls += 1
        end,
    })
    fake.Step(1)
    fake.Click(openRow(fake, L, M, lots, "b (off)"))
    check(calls == 0, "a disabled row runs no callback, got " .. calls)
end)

test("obsidian hidden button with a second half", function(_, Emberpine)
    local _, _, _, _, _, B = old(Emberpine)
    local first = B:AddButton({ Text = "Prim", Func = function() end })
    local second = first:AddButton({ Text = "Side", Func = function() end })
    first:SetVisible(false)
    check(not second.Item:Visible(), "hiding a button hides its sub-button")
    first:SetVisible(true)
    check(second.Item:Visible(), "and shows it again")
    second:Destroy()
    first:SetVisible(false)
    check(not first.Visible, "a removed half is left alone")
end)

test("obsidian loading error buttons", function(fake, Emberpine)
    local L = Emberpine.Obsidian()
    local loading = L:CreateLoading({ Title = "Load" })
    local retries = 0
    loading:SetErrorButtons({
        Retry = {
            Title = "Try Again",
            Variant = "Secondary",
            Callback = function()
                retries += 1
            end,
        },
        Zed = {
            Title = "Continue",
            Callback = function(this)
                this:Destroy()
            end,
        },
    })
    check(shownText(fake, "Continue") == nil, "no buttons without an error")
    loading:ShowErrorPage(true)
    fake.Click(shownText(fake, "Try Again"))
    L:CreateWindow({ Title = "Late" })
    fake.Step(1)
    fake.Click(shownText(fake, "Try Again"))
    check(retries == 2 and L.ActiveLoading == loading, "buttons work before and after the window")
    loading:ShowErrorPage(false)
    check(shownText(fake, "Continue") == nil, "gone with the error")
    loading:ShowErrorPage(true)
    fake.Click(shownText(fake, "Continue"))
    fake.Step(1)
    check(L.Toggled and L.ActiveLoading == nil and shownText(fake, "Continue") == nil, "the menu opens")
end)

test("obsidian dropdown formats", function(fake, Emberpine)
    local L, _, _, _, M, B = old(Emberpine)
    local both = B:AddDropdown("Both", {
        Text = "Both",
        Values = { "a", "b" },
        Default = "a",
        FormatDisplayValue = function(value)
            return "Now " .. value
        end,
        FormatListValue = function(value)
            return "Row " .. value
        end,
    })
    local who = B:AddDropdown("Who", {
        Text = "Who",
        SpecialType = "Player",
        Default = "me",
        FormatDisplayValue = function(name)
            return "At " .. name
        end,
    })
    fake.Step(1)
    check(both.Item.Values[1] == "Row a", "FormatListValue draws the rows")
    local closed = rowParts(L, M, both, "TextButton").Text
    check(closed == "Now a", "FormatDisplayValue draws the closed box, got " .. closed)
    local shown = rowParts(L, M, who, "TextButton").Text
    check(shown == "At me", "FormatDisplayValue gets the player's name, got " .. shown)
end)

test("obsidian false in a dropdown", function(_, Emberpine)
    local L, S, _, _, _, B = old(Emberpine)
    local pick = B:AddDropdown("Flag", { Text = "Flag", Values = { true, false }, Default = 2 })
    check(pick.Value == false, "Default = 2 is false, got " .. tostring(pick.Value))
    pick:SetValue(true)
    pick:SetValue(false)
    check(pick.Value == false, "SetValue(false), got " .. tostring(pick.Value))
    S:SetLibrary(L)
    local many = B:AddDropdown("Flags", { Text = "Flags", Values = { true, false }, Multi = true, Default = { false } })
    local text = S:SaveJSON("x")
    pick:SetValue(true)
    many:SetValue({})
    S:LoadJSON(text)
    check(pick.Value == false and many.Value[false] and not many.Value[true], "false comes back from a config")
end)

test("obsidian key picker Modes", function(_, Emberpine)
    local L, _, _, _, _, B = old(Emberpine)
    B:AddLabel("Key"):AddKeyPicker("Key", { Default = "F", Mode = "Toggle", Modes = { "Toggle" } })
    L.Options.Key:SetValue({ "F", "Hold" })
    check(L.Options.Key.Mode == "Toggle", "a mode outside Modes is refused, got " .. L.Options.Key.Mode)
    L.Options.Key.Item:SetMode("Hold")
    check(L.Options.Key.Mode == "Toggle" and L.Options.Key.Item.Mode == "Toggle", "also from the menu")
end)

test("obsidian writing Disabled", function(fake, Emberpine)
    local L, _, _, _, M, B = old(Emberpine)
    local toggle = B:AddToggle("T", { Text = "Tee" })
    fake.Step(1)
    toggle.Disabled = true
    fake.Click(L.Hub.Window.Pages[M.Tab].Rows[toggle.Item].Frame)
    check(toggle.Value == false, "a toggle with Disabled = true ignores clicks")
end)

test("obsidian loading an untouched input", function(fake, Emberpine)
    local L, S, _, _, _, B = old(Emberpine)
    S:SetLibrary(L)
    local input = B:AddInput("I", { Text = "I", AllowEmpty = false })
    S:LoadJSON(S:SaveJSON("x"))
    fake.Step(0.1)
    check(input.Value == "", "loading what was just saved changes nothing, got " .. input.Value)
end)

test("obsidian loading step past the end", function(_, Emberpine)
    local L = old(Emberpine)
    local loading = L:CreateLoading({ Title = "Load", CurrentStep = 20, TotalSteps = 10 })
    check(loading.CurrentStep == 10, "starts at the last step, got " .. loading.CurrentStep)
end)

test("obsidian turning every toggle off keeps the start config", function(_, Emberpine)
    local L, S, _, _, M, B = old(Emberpine)
    B:AddToggle("Farm", { Text = "Farm", Default = true })
    S:SetLibrary(L)
    S:SetFolder("hub")
    S:Save("one")
    S:SaveAutoloadConfig("one")
    S:BuildConfigSection(M)
    L:OnUnload(function()
        for _, toggle in L.Toggles do
            toggle:SetValue(false)
        end
    end)
    L:Unload()
    check((S:GetAutoloadConfig()) == "one", "start config is gone: " .. tostring((S:GetAutoloadConfig())))
end)

test("obsidian slider limits set as fields", function(_, Emberpine)
    local L, _, _, _, _, B = old(Emberpine)
    B:AddSlider("Lim", { Text = "Lim", Min = 0, Max = 10, Default = 5 })
    local slider = L.Options.Lim
    slider.Max = 100
    slider:Display()
    slider:SetValue(80)
    check(slider.Value == 80 and slider.Item.Value == 80, "bar shows " .. tostring(slider.Item.Value))
    slider.Item:Set(60)
    check(slider.Value == 60, "dragging to 60 gives " .. tostring(slider.Value))
end)

test("obsidian Display follows the hue fields", function(fake, Emberpine)
    local L, _, _, _, _, B = old(Emberpine)
    B:AddLabel("c"):AddColorPicker("Rain", { Default = fake.Env.Color3.new(1, 0, 0) })
    local picker, seen = L.Options.Rain, nil
    picker:OnChanged(function(color)
        seen = color
    end)
    picker:SetHSVFromRGB(fake.Env.Color3.new(0, 1, 0))
    picker:Update()
    check(seen.G == 1 and seen.R == 0 and picker.Value.G == 1, "still the old color")
    picker.Value = fake.Env.Color3.new(0, 0, 1)
    picker:Display()
    check(picker.Value.B == 1 and picker.Item.Value.B == 1, "writing Value is kept")
end)

test("obsidian Disabled set as a field", function(fake, Emberpine)
    local L, _, _, _, _, B = old(Emberpine)
    B:AddToggle("Dis", { Text = "Dissy" })
    L.Toggles.Dis.Disabled = true
    fake.Step(0.3)
    L.Toggles.Dis.Item:Set(true)
    check(L.Toggles.Dis.Value == false, "a click still flips a disabled toggle")
end)

test("a locked key picker does nothing", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    local box = library:CreateWindow({ Title = "Old" }):AddTab("Main"):AddLeftGroupbox("Box")
    local count = 0
    box:AddLabel("Key"):AddKeyPicker("Dash", {
        Default = "E",
        Mode = "Toggle",
        Callback = function()
            count += 1
        end,
    })
    fake.Step(1)
    library.Options.Dash:SetDisabled(true)
    fake.Press("E")
    check(count == 0, "locked, ran " .. count)
    library.Options.Dash:SetDisabled(false)
    fake.Press("E")
    check(count == 1, "open, ran " .. count)
end)

test("floating buttons follow the text size", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    library:CreateWindow({ Title = "Old" })
    local one, two = library:AddDraggableButton("One", print).Button, library:AddDraggableButton("Two", print).Button
    fake.Step(0.5)
    local small = one.TextSize
    two.Position = fake.Env.UDim2.fromOffset(300, 300)
    library.Hub:SetLook("Text", 160)
    fake.Step(0.5)
    check(one.TextSize > small and one.Size.Y.Offset > 44, "grew to " .. one.TextSize)
    check(two.Position.X.Offset == 300, "a moved button stays")
    check(#fake.Errors == 0, table.concat(fake.Errors, " | "))
end)

test("scripts hear about the text size", function(fake, Emberpine)
    local library, heard = Emberpine.Obsidian(), {}
    library:OnTextScale(function(scale)
        table.insert(heard, scale)
    end)
    check(math.abs(library.TextScale - 1.15) < 0.001, "starts at " .. library.TextScale)
    library:CreateWindow({ Title = "Old" })
    fake.Step(1)
    check(#heard == 0, "nothing changed yet")
    library.Hub:SetLook("Text", 140)
    fake.Step(1.5)
    check(#heard == 1 and math.abs(heard[1] - 1.61) < 0.001 and library.TextScale == heard[1], "heard " .. #heard)
    library:Unload()
    library = Emberpine.Obsidian()
    heard = library.TextScale
    library:CreateWindow({ Title = "Old" })
    check(math.abs(library.TextScale - 1.61) < 0.001, "saved size " .. heard .. " " .. library.TextScale)
    check(#fake.Errors == 0, table.concat(fake.Errors, " | "))
end)

test("a hold key let go while its toggle was locked", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    local box = library:CreateWindow({ Title = "Old" }):AddTab("Main"):AddLeftGroupbox("Box")
    box:AddToggle("Aim", { Text = "Aim" }):AddKeyPicker("AimKey", { Default = "E", Mode = "Hold", SyncToggleState = true })
    fake.Step(1)
    fake.KeyMove("E", true)
    fake.Step(0.1)
    check(library.Toggles.Aim.Value == true, "on")
    library.Toggles.Aim:SetDisabled(true)
    fake.KeyMove("E", false)
    fake.Step(0.1)
    library.Toggles.Aim:SetDisabled(false)
    fake.Step(0.1)
    check(library.Toggles.Aim.Value == false, "stays on with the key up")
    library.Toggles.Aim:SetValue(true)
    library.Toggles.Aim:SetDisabled(true)
    library.Toggles.Aim:SetDisabled(false)
    check(library.Toggles.Aim.Value == true, "a switch set by the script stays")
end)

test("a control removed from an open dialog goes away", function(fake, Emberpine)
    local library = Emberpine.Obsidian()
    library:CreateWindow({ Title = "Old" }):AddTab("Main")
    local dialog = library.Window:AddDialog("Ask", { Title = "Ask" })
    dialog:AddToggle("Gone", { Text = "GoneRow" })
    fake.Step(1)
    local function row()
        return fake.Find(function(object)
            return object:IsA("TextLabel") and object.Text == "GoneRow"
        end)
    end
    check(row() ~= nil, "drawn")
    library.Toggles.Gone:Destroy()
    fake.Step(1)
    local object = row()
    while object and object:IsA("GuiObject") and object.Visible do
        object = object.Parent
    end
    check(object == nil or object:IsA("GuiObject"), "still shown")
end)

for _, deferred in { false, true } do
    local kind = deferred and " with deferred events" or ""

    test("an old script saves what Pause Everything turned off" .. kind, function(fake, Emberpine)
        fake.Deferred = deferred
        local calls = {}
        local function make()
            local library, saves = Emberpine.Obsidian()
            local box = library:CreateWindow({ Title = "Old" }):AddTab("Main"):AddLeftGroupbox("Box")
            for _, name in { "Farm", "Other", "Off" } do
                box:AddToggle(name, {
                    Default = name == "Other",
                    Text = name,
                    Callback = function(on)
                        table.insert(calls, name .. tostring(on))
                    end,
                })
            end
            box:AddToggle("Keyed", { Text = "Keyed" }):AddKeyPicker("KeyedKey", { Default = "K", SyncToggleState = true })
            saves:SetLibrary(library)
            saves:SetFolder("OldFolder")
            fake.Step(1)
            return library, saves, library.Toggles, box
        end
        local function read()
            local seen = {}
            for _, object in fake.Env.game:GetService("HttpService"):JSONDecode(fake.Files["OldFolder/settings/Main.json"]).objects do
                seen[object.idx] = if object.type == "KeyPicker" then object.toggled else object.value
            end
            return seen
        end
        local library, saves, toggles, box = make()
        toggles.Farm:SetValue(true)
        toggles.Keyed:SetValue(true)
        fake.Step(1)
        library.Hub:Pause(true)
        fake.Step(1)
        check(not toggles.Farm.Value and not toggles.Other.Value and not toggles.Keyed.Value, "all off while paused")
        check(saves:Save("Main"), "saves while paused")
        local seen = read()
        check(seen.Farm == true and seen.Other == true and seen.Keyed == true and seen.KeyedKey == true, "saved as on")
        check(seen.Off == false, "an off switch is saved as off")

        toggles.Farm:SetValue(false)
        saves:Save("Main")
        check(read().Farm == false, "turned off on purpose while paused is saved as off")
        library.Hub:Pause(false)
        fake.Step(1)
        check(not toggles.Farm.Value and toggles.Other.Value and toggles.Keyed.Value, "the right ones are back")

        toggles.Farm:SetValue(true)
        saves:Save("Main")
        toggles.Farm:SetValue(false)
        toggles.Keyed:SetValue(false)
        library.Hub:Pause(true)
        fake.Step(1)
        table.clear(calls)
        check(saves:Load("Main"), "loads while paused")
        fake.Step(1)
        check(not toggles.Farm.Value and not toggles.Keyed.Value and not table.find(calls, "Farmtrue"), "loading starts nothing")
        saves:Save("Main")
        check(read().Farm == true and read().Keyed == true, "the loaded setup is saved again")
        local late = box:AddToggle("Late", { Default = true, Text = "Late" })
        fake.Step(1)
        check(late.Value == false, "a new switch waits too")
        library.Hub:Pause(false)
        fake.Step(1)
        check(toggles.Farm.Value and toggles.Keyed.Value and late.Value, "the loaded setup starts after the pause")
        check(table.find(calls, "Farmtrue") ~= nil, "and tells the script")

        library.Hub:Pause(true)
        fake.Step(1)
        library:OnUnload(function()
            saves:Save("Main")
        end)
        library.Hub:Unload()
        fake.Step(1)
        check(read().Farm == true and read().Other == true and read().Keyed == true, "saving on unload while paused keeps them")
        library, saves, toggles = make()
        saves:Load("Main")
        fake.Step(1)
        check(toggles.Farm.Value and toggles.Keyed.Value and toggles.Keyed.Item.Rest == nil, "a new run has them on")
        library.Hub:Unload()
        fake.Step(1)
        check(#fake.Errors == 0, "no errors: " .. tostring(fake.Errors[1]))
    end)
end

test("Pause Everything and saving, the rare cases", function(fake, Emberpine)
    local library, saves = Emberpine.Obsidian()
    local first = library:CreateWindow({ Title = "One" }):AddTab("Main"):AddLeftGroupbox("Box")
    local one = library.Hub
    first:AddToggle("A", { Text = "A" })
    first:AddToggle("Owner", { Text = "Owner" }):AddKeyPicker("OwnerKey", { Default = "K", SyncToggleState = true })
    library:CreateWindow({ Title = "Two" }):AddTab("Main"):AddLeftGroupbox("Box"):AddToggle("B", { Text = "B" })
    local two = library.Hub
    saves:SetLibrary(library)
    saves:SetFolder("Rare")
    saves:SetIgnoreIndexes({ "Owner" })
    fake.Step(1)
    local toggles = library.Toggles
    local function read()
        local seen = {}
        for _, object in fake.Env.game:GetService("HttpService"):JSONDecode(fake.Files["Rare/settings/Main.json"]).objects do
            seen[object.idx] = if object.type == "KeyPicker" then object.toggled else object.value
        end
        return seen
    end
    toggles.A:SetValue(true)
    toggles.Owner:SetValue(true)
    toggles.B:SetValue(true)
    saves:Save("Main")
    toggles.A:SetValue(false)
    toggles.Owner:SetValue(false)
    toggles.B:SetValue(false)
    two:Pause(true)
    fake.Step(1)
    saves:Load("Main")
    fake.Step(1)
    check(toggles.A.Value == true, "a pause in one window leaves the other alone")
    check(toggles.B.Value == false and toggles.B.Item.Rest == true, "the paused one waits")
    two:Pause(false)
    fake.Step(1)
    check(toggles.B.Value == true, "and starts after")

    toggles.Owner:SetValue(false)
    one:Pause(true)
    fake.Step(1)
    saves:Load("Main")
    fake.Step(1)
    check(toggles.Owner.Value == false, "a linked key starts nothing while paused")
    saves:Save("Main")
    check(read().OwnerKey == true, "and is saved as on")
    toggles.A.Value = false
    saves:Save("Main")
    check(read().A == false, "a value written straight in while paused counts")
    one:Pause(false)
    fake.Step(1)
    check(toggles.Owner.Value == true and toggles.A.Value == false, "the linked switch is back, the other stays off")
    check(#fake.Errors == 0, "no errors: " .. tostring(fake.Errors[1]))
end)
