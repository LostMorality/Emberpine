local Safe = use("safe")
local Fit = use("fit")
local Env = use("env")
local Scope = use("scope")
local Screen = use("screen")
local Popup = use("popup")
local Pointer = use("pointer")

local Rowmenu = {}

local width = 210

local near = { choice = true, number = true, pick = true, slider = true }

local function plain(item)
    if item.Rest then
        return item.Default == true
    end
    return item:AtDefault() or near[item.Kind] and select(3, item:Peek(item.Default))
end

function Rowmenu.Items(item)
    local hub, kind, list = item.Hub, item.Kind, {}
    if hub.Old or item.Options.Menu == false or item.Place and item.Place.Tab == hub.SettingsTab then
        return list
    end
    local key = item.KeyItem
    if not Screen.Touch and (kind == "toggle" or kind == "button" and not item.Options.Confirm) then
        if not key then
            table.insert(list, { Name = "Set Key", Key = true })
        elseif key.Own then
            table.insert(list, {
                Name = "Remove Key",
                Run = function()
                    key:Set("None")
                    hub:DropKey(item)
                end,
            })
        end
    end
    if kind == "toggle" and not item.Options.Risk and hub.Look.List then
        local pinned = hub:Pinned(item)
        table.insert(list, {
            Name = "Pin to Side List",
            On = pinned,
            Run = function()
                hub:Pin(item, not pinned)
            end,
        })
    end
    if item.Value ~= nil and not item.Locked and not plain(item) then
        table.insert(list, {
            Name = "Back to Default",
            Run = function()
                if not item.Locked then
                    item:Reset()
                end
            end,
        })
    end
    return list
end

local function listen(scope, item)
    local hub = item.Hub
    if Env.Shared.EmberpineCapture or item.KeyItem then
        return
    end
    hub:GiveKey(item)
    item:Refresh()
    task.defer(function()
        local key = item.KeyItem
        local started = scope.Chip and key and use("controls").Capture(scope, hub, key, scope.Chip)
        if not started and key and key.Own and key.Value == "None" then
            hub:DropKey(item)
        end
    end)
end

function Rowmenu.Open(scope, item, anchor, note)
    local hub = item.Hub
    local list = Rowmenu.Items(item)
    if #list == 0 or scope.Dead or hub.Closed then
        return false
    end
    local line = Fit.Row((Screen.Phone or Screen.Touch) and 44 or 32)
    local top = 0
    if note then
        for part in note:gmatch("[^\n]+") do
            top += math.ceil(#part / 24) * Fit.Wide(24)
        end
        top = math.min(top, Fit.Wide(144)) + 10
    end
    Popup.Open(hub, anchor, Fit.Wide(width), #list * line + 10 + top, function(pop, frame)
        if note then
            pop:Make("TextLabel", {
                Paint = { TextColor3 = "dim" },
                Position = UDim2.fromOffset(12, 6),
                Size = UDim2.new(1, -24, 0, top - 6),
                Text = note,
                TextSize = 17,
                TextTruncate = Enum.TextTruncate.AtEnd,
                TextWrapped = true,
                TextYAlignment = Enum.TextYAlignment.Top,
            }, frame)
        end
        for index, entry in list do
            local button = pop:Make("TextButton", {
                BackgroundTransparency = 1,
                Corner = 5,
                Pad = { 0, 10, 0, 18 },
                Paint = { BackgroundColor3 = "line", TextColor3 = "text" },
                Position = UDim2.fromOffset(5, 5 + top + (index - 1) * line),
                Size = UDim2.new(1, -10, 0, line),
                Text = entry.Name,
                TextXAlignment = Enum.TextXAlignment.Left,
            }, frame)
            if entry.On then
                pop:Make("Frame", {
                    AnchorPoint = Vector2.new(0, 0.5),
                    Corner = 2,
                    Paint = { BackgroundColor3 = "lamp" },
                    Position = UDim2.new(0, -12, 0.5, 0),
                    Size = UDim2.fromOffset(4, 14),
                }, button)
            end
            pop:Connect(button.MouseEnter, function()
                Safe.Put(button, "BackgroundTransparency", 0)
            end)
            pop:Connect(button.MouseLeave, function()
                Safe.Put(button, "BackgroundTransparency", 1)
            end)
            pop:Connect(button.Activated, function()
                if hub.Holding then
                    return
                end
                Popup.Close(hub)
                if entry.Key then
                    listen(scope, item)
                else
                    entry.Run()
                end
            end)
        end
    end)
    return true
end

local function press(scope, item, object, input)
    local hub, from = item.Hub, input.Position
    local wait = Scope.new(scope)
    local opened, timer = false, nil
    local function stop()
        wait:Sweep()
    end
    wait:Add(function()
        if timer then
            pcall(task.cancel, timer)
        end
        if opened then
            task.delay(0.15, function()
                hub.Holding = nil
            end)
        end
    end)
    local tip = hub.Look.Tips and (item.Tip or item.Kind == "button" and item.Locked) or nil
    timer = task.delay(tip and 1 or 0.5, function()
        timer = nil
        if Pointer.Owner or hub.Popup or not Rowmenu.Open(scope, item, object, tip and tostring(tip)) then
            stop()
            return
        end
        opened, hub.Holding = true, true
    end)
    wait:Connect(Env.Input.InputChanged, function(change)
        if change == input and not opened then
            local x, y = change.Position.X - from.X, change.Position.Y - from.Y
            if x * x + y * y > 100 then
                stop()
            end
        end
    end)
    wait:Connect(Env.Input.InputEnded, function(change)
        if change == input then
            stop()
        end
    end)
    task.defer(function()
        if not wait.Dead then
            wait:Connect(Env.Input.InputBegan, function(other)
                if other ~= input then
                    stop()
                end
            end)
        end
    end)
    wait:Connect(Env.Input.WindowFocusReleased, stop)
    if scope.Page then
        wait:Connect(scope.Page:GetPropertyChangedSignal("CanvasPosition"), function()
            if not opened then
                stop()
            end
        end)
    end
    return stop
end

function Rowmenu.Bind(scope, item, object)
    if item.Hub.Old or item.Options.Menu == false then
        return
    end
    local stop
    scope:Connect(object.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton2 then
            if not Env.Shared.EmberpineCapture then
                Rowmenu.Open(scope, item, object)
            end
        elseif input.UserInputType == Enum.UserInputType.Touch and input.UserInputState ~= Enum.UserInputState.Change then
            if stop then
                stop()
            end
            stop = press(scope, item, object, input)
        end
    end)
end

return Rowmenu
