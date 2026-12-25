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
    local holder =
        scope:Make("Frame", { BackgroundTransparency = 1, LayoutOrder = 9, Pad = { 6, 0, 0, 0 }, Size = UDim2.new(1, 0, 0, 8 + Fit.Row(34)) }, frame)
    scope:Make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8) }, holder)
    for index, name in list do
        local button = scope:Make("TextButton", {
            Bold = true,
            Corner = 6,
            LayoutOrder = index,
            Paint = { BackgroundColor3 = index == 1 and "lamp" or "raise", TextColor3 = index == 1 and "ink" or "text" },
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
