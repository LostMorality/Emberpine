local essential = {
    Parent = "nothing can be shown without it",
    Size = "every row and window has one",
    Position = "every row and window has one",
    Text = "a menu without words is no menu",
    Visible = "tabs, pages and closing the menu use it",
    AbsoluteSize = "the menu measures itself with it",
    AbsolutePosition = "pop-ups and drags are placed with it",
    LocalPlayer = "there is no player to show the menu to",
    Players = "there is no player to show the menu to",
    UserInputService = "keys, taps and drags come from it",
}

local functions = {
    "cloneref",
    "getgenv",
    "gethui",
    "setclipboard",
    "writefile",
    "readfile",
    "isfile",
    "isfolder",
    "makefolder",
    "delfile",
    "listfiles",
    "Font",
    "getthreadidentity",
    "setthreadidentity",
    "identifyexecutor",
    "queue_on_teleport",
    "version",
}

local function try(prepare)
    local fake = newFake()
    prepare(fake)
    local ok, problem = xpcall(function()
        local Emberpine = load(fake)
        local fired = 0
        local hub, _, tab = everything(Emberpine)
        local toggle = tab:Section("Extra"):Toggle("Still Works", function()
            fired += 1
        end)
        hub:Ready()
        fake.Step(1)
        assert(hub.Gui.Parent ~= nil, "the menu is nowhere")
        local row = fake.Find(function(object)
            return object:IsA("TextLabel") and object.Text == "Still Works"
        end)
        assert(row, "the row is missing")
        fake.Click(row.Parent)
        fake.Step(0.2)
        assert(toggle.Value == true and fired == 1, "the switch does not work")
        hub:Toggle(false)
        fake.Step(0.5)
        hub:Toggle(true)
        fake.Step(0.5)
        for _, name in { "Settings", "Paged", "Main" } do
            hub:Select(name)
            fake.Step(0.5)
        end
        hub:Say("Hello", "there")
        hub:Set("One", "B")
        fake.Click(fake.Find(function(object)
            return object:IsA("TextButton") and object.Text == "B"
        end))
        fake.Step(0.5)
        row.Parent.MouseEnter:Fire()
        fake.Step(1)
        hub:Theme("Clay")
        fake.Resize(700, 380)
        fake.Step(1)
        toggle:Set(false)
        fake.Step(3)
        for _, line in hub.Logs do
            assert(line:find("nil", 1, true) == nil, line)
        end
        hub:Unload()
        fake.Step(5)
        local Library, Save, Themes = Emberpine.Obsidian()
        local window = Library:CreateWindow({ Title = "Old" })
        local box = window:AddTab("Main", "user"):AddLeftGroupbox("Box")
        local old = box:AddToggle("Farm", { Text = "Farm", Default = false })
        box:AddDropdown("Pet", { Text = "Pet", Values = { "A", "B" }, Default = 1 })
        box:AddLabel("Key"):AddKeyPicker("Key", { Default = "F" })
        Save:SetLibrary(Library)
        Themes:SetLibrary(Library)
        fake.Step(2)
        old:SetValue(true)
        assert(old.Value == true, "the old style switch does not work")
        Library:Notify("Hi")
        fake.Step(1)
        Library:Unload()
        fake.Step(5)
        assert(#fake.Errors == 0, fake.Errors[1])
        assert(#fake.Warnings == 0, fake.Warnings[1])
    end, function(message)
        return tostring(message) .. "\n" .. debug.traceback()
    end)
    return ok, problem
end

current = "missing parts"
local names, seen = {}, {}
local fake = newFake()
for used in fake.Used do
    local class, member = used:match("^(%w+)%.(%w+)=?$")
    local name = used:match("^service (%w+)$") or used:match("^class (UI%w+)$")
    if class and class ~= "Enum" and class ~= "DataModel" and class ~= "Model" and class ~= "Part" then
        local kind = member and fake.Api[class] and fake.Api[class].members[member]
        if
            kind and kind:sub(1, 1) == "P"
            or member and member:match("^Absolute")
            or class:match("Service$") and member:match("Enabled$")
        then
            name = member
        end
    end
    if name and not seen[name] then
        seen[name] = true
        table.insert(names, name)
    end
end
table.sort(names)
check(#names > 60, "found what the menu uses, " .. #names)

for _, name in names do
    local ok, problem = try(function(fake)
        fake.Gone[name] = true
    end)
    if essential[name] then
        check(not ok, name .. " is not essential anymore, take it off the list")
    else
        check(ok, "without " .. name .. ": " .. tostring(problem))
    end
end

for _, name in functions do
    local ok, problem = try(function(fake)
        fake.Env[name] = false
    end)
    check(ok, "without " .. name .. ": " .. tostring(problem))
    ok, problem = try(function(fake)
        fake.Env[name] = function()
            error("broken " .. name)
        end
    end)
    check(ok, "with a broken " .. name .. ": " .. tostring(problem))
    ok, problem = try(function(fake)
        fake.Env[name] = function() end
    end)
    check(ok, "with an empty " .. name .. ": " .. tostring(problem))
end

local ok, problem = try(function(fake)
    for _, name in functions do
        fake.Env[name] = false
    end
end)
check(ok, "without any of them: " .. tostring(problem))
