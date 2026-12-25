local Env = use("env")
local Theme = use("theme")
local Scope = use("scope")
local Screen = use("screen")
local Lamp = use("lamp")
local Pointer = use("pointer")
local Popup = use("popup")
local Util = use("util")
local Surface = use("surface")
local Safe = use("safe")
local Level = use("level")
local Guard = use("guard")
local Rowmenu = use("rowmenu")
local Fit = use("fit")

local Controls = {}

local top, left = Enum.TextXAlignment.Center, Enum.TextXAlignment.Left
local right = Enum.TextXAlignment.Right
local cut = Enum.TextTruncate.AtEnd
local tall = Enum.AutomaticSize.Y

local function big()
    return Screen.Phone or Screen.Touch
end

function Controls.Height()
    return Fit.Row(big() and 44 or 34)
end

local function describe(item)
    local text = Util.Escape(item.Text)
    local note, role = item.Status, "dim"
    local risk = item.Options.Risk
    if risk then
        text ..= ('  <font size="%d" color="%s">Risky</font>'):format(Fit.Size(17), Theme.Hex("bad"))
        if not note and Screen.Touch and type(risk) == "string" then
            note = risk
        end
    end
    if item.Locked then
        note = item.Locked ~= "true" and item.Locked or "Locked"
    elseif item.Rest and not note then
        note = "Paused"
    elseif item.State == "problem" then
        note, role = "! " .. (note or "Needs you"), "bad"
    end
    if note and note ~= "" then
        text ..= ('\n<font size="%d" color="%s">%s</font>'):format(Fit.Size(item.Main and 19 or 17), Theme.Hex(role), Util.Escape(note))
    end
    return text
end

local function row(scope, item, parent, order, room, class)
    local height = Controls.Height()
    local frame = scope:Make(class or "Frame", {
        AutomaticSize = tall,
        BackgroundTransparency = 1,
        LayoutOrder = order,
        Paint = { BackgroundColor3 = "raise" },
        Size = UDim2.new(1, 0, 0, height),
    })
    local gap = math.max(0, (height - Fit.Wide(29)) // 2)
    local label = scope:Make("TextLabel", {
        AutomaticSize = tall,
        Pad = { gap, 0, gap, item.Owner and 26 or 14 },
        Paint = { TextColor3 = "text" },
        RichText = true,
        Size = UDim2.new(1 - room.Scale, -room.Offset, 0, height),
        TextWrapped = true,
        TextYAlignment = Enum.TextYAlignment.Center,
    }, frame)
    scope.Hub.Tip.Bind(scope, frame, function()
        return item.Tip
    end)
    Rowmenu.Bind(scope, item, label)
    scope.Frame = frame
    frame.Parent = parent
    return frame, label
end

local function watch(scope, item, refresh)
    local function view()
        refresh(item)
    end
    item.Views[view] = scope.Frame or true
    scope:Add(function()
        item.Views[view] = nil
    end)
    view()
end

local function basic(frame, label, item)
    frame.Visible = item:Visible()
    label.Text = describe(item)
    Safe.Put(label, "TextTransparency", item.Locked and 0.5 or 0)
end

local short = {
    RightControl = "RCtrl",
    LeftControl = "LCtrl",
    RightShift = "RShift",
    LeftShift = "LShift",
    LeftAlt = "LAlt",
    RightAlt = "RAlt",
    Return = "Enter",
    Unknown = "None",
    MouseButton2 = "RMB",
    MouseButton3 = "MMB",
}

local function rival(hub, item)
    local other = hub:Rival(item)
    if other then
        hub:Say(short[item.Value] or Util.Pad(item.Value), "Also used by " .. other)
    end
end

local function capture(scope, hub, item, button)
    local shared, mine = Env.Shared, {}
    if shared.EmberpineCapture then
        return
    end
    function mine.Live()
        return not scope.Dead and not hub.Closed and Surface.Shown(hub, button)
    end
    shared.EmberpineCapture = mine
    button.Text = "Press a key"
    local link
    local function finish()
        if link then
            local found = link
            link = nil
            scope:Remove(found)
            task.defer(function()
                if shared.EmberpineCapture == mine then
                    shared.EmberpineCapture = nil
                end
                if item.Own and item.Value == "None" and item.Own.KeyItem == item then
                    hub:DropKey(item.Own)
                end
            end)
        end
    end
    link = scope:Connect(Env.Input.InputBegan, function(input)
        if item.Locked or not mine.Live() then
            finish()
            item:Refresh()
        elseif input.UserInputType == Enum.UserInputType.Keyboard or Util.PadKey(input) then
            local name = input.KeyCode.Name
            finish()
            if name == "Backspace" or name == "Delete" then
                item:Set("None")
            elseif name ~= "Escape" and name ~= "Unknown" then
                local same = item.Value == name
                item:Set(name)
                rival(hub, item)
                if same and item.Again then
                    item.Again()
                end
            end
            item:Refresh()
        elseif
            not item.Options.KeysOnly
            and (input.UserInputType == Enum.UserInputType.MouseButton2 or input.UserInputType == Enum.UserInputType.MouseButton3)
        then
            finish()
            item:Set(input.UserInputType.Name)
            rival(hub, item)
            item:Refresh()
        elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            finish()
            item:Refresh()
        end
    end)
    scope:Add(finish)
    return true
end

local function caption(key)
    if key.Value == "None" then
        return "No key"
    end
    return (key.Mode == "Hold" and "Hold " or "") .. (short[key.Value] or Util.Pad(key.Value))
end

local function keyButton(scope, hub, item, parent, offset, small)
    local button = scope:Make("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        AutomaticSize = Enum.AutomaticSize.X,
        Corner = 5,
        Pad = { 0, 8, 0, 8 },
        Paint = { BackgroundColor3 = "bg", TextColor3 = small and "dim" or "text" },
        Position = UDim2.new(1, -offset, 0.5, 0),
        Size = UDim2.fromOffset(28, Fit.Row(big() and 32 or small and 22 or 26)),
        TextSize = small and 16 or 19,
        TextXAlignment = top,
    }, parent)
    scope:Connect(button.Activated, function()
        if not item.Locked then
            task.defer(capture, scope, hub, item, button)
        end
    end)
    if item.Mode then
        scope:Connect(button.InputBegan, function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton2 and not Env.Shared.EmberpineCapture and not item.Locked then
                item:SetMode(item.Mode == "Hold" and "Toggle" or "Hold")
            end
        end)
    end
    if item.Mode or item.Own then
        hub.Tip.Bind(scope, button, function()
            local other = hub:Rival(item)
            local text = item.Mode == "Hold" and "On while you hold the key. Right click to change."
                or item.Mode and "Press to switch. Right click for hold."
                or "Press the key to use this button."
            return other and text .. "\nAlso used by " .. other or text
        end)
    end
    watch(scope, item, function()
        button.Text = caption(item)
    end)
    return button
end

local function chips(scope, hub, item, frame, offset)
    local key, inner
    return function()
        if key ~= item.KeyItem then
            key = item.KeyItem
            if inner then
                inner:Sweep()
                inner, scope.Chip = nil, nil
            end
            if key and not Screen.Touch then
                inner = Scope.new(scope)
                scope.Chip = keyButton(inner, hub, key, frame, offset, true)
            end
        end
        return inner and math.max(Fit.Wide(key.Mode == "Hold" and 104 or 66), #caption(key) * Fit.Wide(8) + 16) or 0
    end
end

local build = use("display")

local scale = { k = 1e3, m = 1e6, b = 1e9 }

function build.toggle(scope, item, parent, order, hub)
    local main = item.Main
    local width, height = main and 48 or 34, main and 26 or 18
    if big() and not main then
        width, height = 44, 26
    end
    local room = UDim.new(0, width + 24)
    local frame, label = row(scope, item, parent, order, room, "TextButton")
    if main then
        Safe.Put(label, "TextSize", Fit.Size(21))
        Scope.Face(label, true)
        label.Size = UDim2.new(1, -room.Offset, 0, Fit.Row(62))
    end
    local lamp = Lamp.new(scope, {
        Corner = 2,
        Position = UDim2.fromOffset(0, main and 10 or 6),
        Size = main and UDim2.new(0, 5, 1, -20) or UDim2.new(0, 4, 1, -12),
    }, frame)
    local switch = scope:Make("Frame", {
        AnchorPoint = Vector2.new(1, 0.5),
        Corner = 6,
        Paint = { BackgroundColor3 = "line" },
        Position = UDim2.new(1, -14, 0.5, 0),
        Size = UDim2.fromOffset(width, height),
    }, frame)
    local back = scope.Painted[#scope.Painted]
    local knob = scope:Make("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Corner = 4,
        Paint = { BackgroundColor3 = "dim" },
        Position = UDim2.new(0, 3, 0.5, 0),
        Size = UDim2.fromOffset((width - 8) // 2, height - 6),
    }, switch)
    local face = scope.Painted[#scope.Painted]
    local chip = chips(scope, hub, item, frame, width + 24)
    scope:Connect(frame.MouseEnter, function()
        Safe.Put(frame, "BackgroundTransparency", main and 1 or 0)
    end)
    scope:Connect(frame.MouseLeave, function()
        Safe.Put(frame, "BackgroundTransparency", 1)
    end)
    scope:Connect(frame.Activated, function()
        if not item.Locked and not hub.Holding then
            item:Set(not item.Value)
        end
    end)
    local drawn
    watch(scope, item, function()
        basic(frame, label, item)
        label.Size = UDim2.new(1, -room.Offset - chip(), 0, label.Size.Y.Offset)
        lamp(item.Value and item.State or "off")
        scope:Repaint(back, "BackgroundColor3", item.Value and "lamp" or "line")
        scope:Repaint(face, "BackgroundColor3", item.Value and "ink" or "dim")
        if drawn ~= item.Value then
            local goal = { Position = item.Value and UDim2.new(1, -3 - (width - 8) // 2, 0.5, 0) or UDim2.new(0, 3, 0.5, 0) }
            if drawn == nil then
                knob.Position = goal.Position
            else
                scope:Tween(knob, 0.15, goal)
            end
            drawn = item.Value
        end
    end)
end

function build.slider(scope, item, parent, order, hub)
    local options = item.Options
    local side = Fit.Wide(90)
    local frame, label = row(scope, item, parent, order, UDim.new(0, side))
    local bar = big() and 32 or 18
    local grip = scope:Make("TextButton", {
        BackgroundTransparency = 1,
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, bar + 6),
    }, frame)
    scope:Make("UIListLayout", {}, frame)
    local head =
        scope:Make("Frame", { AutomaticSize = tall, BackgroundTransparency = 1, LayoutOrder = 1, Size = UDim2.fromScale(1, 0) }, frame)
    label.Parent = head
    label.Size = UDim2.new(1, -side - 14, 0, Fit.Row(30))
    local box = scope:Make("TextBox", {
        AnchorPoint = Vector2.new(1, 0),
        BackgroundTransparency = 1,
        Bold = true,
        Paint = { TextColor3 = "text" },
        Position = UDim2.new(1, -14, 0, 3),
        Size = UDim2.fromOffset(side, Fit.Row(26)),
        TextXAlignment = right,
    }, head)
    local track = scope:Make("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Corner = 3,
        Paint = { BackgroundColor3 = "bg" },
        Position = UDim2.new(0, 14, 0.5, -3),
        Size = UDim2.new(1, -28, 0, 6),
    }, grip)
    local fill = scope:Make("Frame", { Corner = 3, Paint = { BackgroundColor3 = "lamp" }, Size = UDim2.fromScale(0, 1) }, track)
    local knob = scope:Make("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Corner = 3,
        Paint = { BackgroundColor3 = "text" },
        Size = UDim2.fromOffset(big() and 14 or 8, big() and 26 or 16),
    }, track)
    local function move(input)
        if item.Locked or not Surface.Shown(hub, grip) then
            return
        end
        local width = track.AbsoluteSize.X
        if width > 0 then
            local at = math.clamp((input.Position.X - track.AbsolutePosition.X) / width, 0, 1)
            item:Set(options.Min + (options.Max - options.Min) * at)
        end
    end
    local page = scope.Page
    Pointer.Drag(scope, grip, {
        Start = function(input)
            if item.Locked then
                return false
            end
            if page then
                Safe.Put(page, "ScrollingEnabled", false)
            end
            item.Held = true
            move(input)
            return true
        end,
        Move = move,
        Stop = function()
            item.Held = nil
            if item.Let then
                item.Let(item.Value)
            end
            if page then
                Safe.Put(page, "ScrollingEnabled", true)
            end
        end,
    })
    local before
    scope:Connect(box.Focused, function()
        box.Text = tostring(item.Value)
        before = box.Text
    end)
    scope:Connect(box.FocusLost, function()
        local text = box.Text:lower():gsub("[,%s]", "")
        local digits, rest = text:match("^(%-?[%d%.]+)(.*)$")
        local typed = tonumber(text) or tonumber(digits)
        local unit = tostring(options.Unit or ""):lower():gsub("%s", "")
        local plain = unit == rest or rest ~= "k" and unit:sub(1, 1) == rest
        typed = typed and typed * (not plain and scale[rest] or 1)
        if typed and box.Text ~= before and not item.Locked then
            item:Set(typed)
        end
        item:Refresh()
    end)
    watch(scope, item, function()
        basic(frame, label, item)
        local at = (item.Value - options.Min) / (options.Max - options.Min)
        fill.Size = UDim2.fromScale(at, 1)
        knob.Position = UDim2.fromScale(at, 0.5)
        Safe.Put(box, "TextEditable", not item.Locked)
        if not box:IsFocused() then
            box.Text = item:Word(Util.Commas(item.Value) .. tostring(options.Unit or ""), item.Value)
        end
    end)
end

local function field(scope, frame, width, props)
    props.AnchorPoint = Vector2.new(1, 0.5)
    props.Corner = 6
    props.Position = UDim2.new(1, -14, 0.5, 0)
    props.Size = UDim2.new(width.Scale, width.Offset, 0, Fit.Row(big() and 36 or 28))
    props.Paint = props.Paint or { BackgroundColor3 = "bg", TextColor3 = "text" }
    return props
end

local function options(scope, hub, item, anchor)
    local line = Fit.Row(big() and 42 or 32)
    local values = item.Values
    local people = item.Options.Players
    local searchable = #values > 8
    local extra = searchable and line + 6 or 0
    local step = line * Surface.Factor(hub)
    local width = math.max(anchor.AbsoluteSize.X / Surface.Factor(hub), Fit.Wide(165))
    Popup.Open(hub, anchor, width, math.min(math.max(#values, 1), 8) * line + 10 + extra, function(pop, frame, height)
        local shown = values
        local list = pop:Make("ScrollingFrame", {
            Paint = { ScrollBarImageColor3 = "dim" },
            Position = UDim2.fromOffset(5, 5 + extra),
            Size = UDim2.new(1, -10, 1, -10 - extra),
        }, frame)
        local none = pop:Make("TextLabel", {
            Paint = { TextColor3 = "dim" },
            Position = UDim2.fromOffset(5, 5 + extra),
            Size = UDim2.new(1, -10, 0, line),
            Text = people and "Nobody else is here" or "Nothing to pick",
            TextXAlignment = top,
            Visible = false,
        }, frame)
        local rows = {}
        local function draw()
            Safe.Put(list, "CanvasSize", UDim2.fromOffset(0, #shown * line))
            none.Visible = #shown == 0
            local first = math.clamp(Safe.Read(list, "CanvasPosition", Vector2.zero).Y // step, 0, math.max(0, #shown - 1))
            for index, entry in rows do
                local value = shown[first + index]
                entry.Button.Visible = value ~= nil
                entry.Value = value
                if value then
                    local full = item.Options.Max and #item.Value >= item.Options.Max
                    local on = item.Options.Many and item:Has(value) or item.Value == value
                    entry.Button.Position = UDim2.fromOffset(0, (first + index - 1) * line)
                    entry.Button.Text = value
                    Scope.Face(entry.Button, on)
                    entry.Mark.Visible = on
                    Safe.Put(entry.Button, "TextTransparency", full and not on and 0.6 or 0)
                end
            end
        end
        for index = 1, math.ceil(height / line) + 1 do
            local entry = {}
            entry.Button = pop:Make("TextButton", {
                BackgroundTransparency = 1,
                Corner = 5,
                Pad = { 0, 10, 0, 18 },
                Paint = { BackgroundColor3 = "line", TextColor3 = "text" },
                Size = UDim2.new(1, -4, 0, line),
                TextTruncate = cut,
                TextXAlignment = left,
            }, list)
            entry.Mark = pop:Make("Frame", {
                AnchorPoint = Vector2.new(0, 0.5),
                Corner = 2,
                Paint = { BackgroundColor3 = "lamp" },
                Position = UDim2.new(0, -12, 0.5, 0),
                Size = UDim2.fromOffset(4, 14),
            }, entry.Button)
            pop:Connect(entry.Button.MouseEnter, function()
                Safe.Put(entry.Button, "BackgroundTransparency", 0)
            end)
            pop:Connect(entry.Button.MouseLeave, function()
                Safe.Put(entry.Button, "BackgroundTransparency", 1)
            end)
            pop:Connect(entry.Button.Activated, function()
                local value = entry.Value
                if not value or item.Locked then
                    return
                end
                if item.Options.Many then
                    local picked = table.clone(item.Value)
                    local at = table.find(picked, value)
                    if not at and item.Options.Max and #picked >= item.Options.Max then
                        return
                    end
                    if at then
                        table.remove(picked, at)
                    else
                        table.insert(picked, value)
                    end
                    if type(item.Wanted) == "table" then
                        table.move(item.Wanted, 1, #item.Wanted, #picked + 1, picked)
                    end
                    item:Set(picked)
                else
                    if item.Value == value and item.Options.Optional then
                        item:Set("")
                    else
                        item:Set(value)
                    end
                    Popup.Close(hub)
                end
            end)
            rows[index] = entry
        end
        Safe.Changed(pop, list, "CanvasPosition", draw)
        local word = ""
        local function filter()
            values = item.Values
            shown = values
            if word ~= "" then
                shown = {}
                for _, value in values do
                    if value:lower():find(word, 1, true) then
                        table.insert(shown, value)
                    end
                end
            end
        end
        if searchable then
            local find = pop:Make("TextBox", {
                Corner = 5,
                Pad = { 0, 10, 0, 10 },
                Paint = { BackgroundColor3 = "bg", TextColor3 = "text", PlaceholderColor3 = "dim" },
                PlaceholderText = "Search",
                Position = UDim2.fromOffset(5, 5),
                Size = UDim2.new(1, -10, 0, line),
            }, frame)
            pop:Connect(find:GetPropertyChangedSignal("Text"), function()
                word = find.Text:lower()
                filter()
                Safe.Put(list, "CanvasPosition", Vector2.zero)
                draw()
            end)
        end
        watch(pop, item, function()
            if item.Values ~= values then
                filter()
            end
            draw()
        end)
    end)
end

function build.pick(scope, item, parent, order, hub)
    local frame, label = row(scope, item, parent, order, UDim.new(0.52, 14))
    local button = scope:Make(
        "TextButton",
        field(scope, frame, UDim.new(0.5, 0), {
            Pad = { 0, 24, 0, 10 },
            TextTruncate = cut,
            TextXAlignment = left,
        }),
        frame
    )
    scope:Make("ImageLabel", {
        AnchorPoint = Vector2.new(1, 0.5),
        Image = use("icons").Find("chevron-down") or "",
        Paint = { ImageColor3 = "dim" },
        Position = UDim2.new(1, 18, 0.5, 0),
        Size = UDim2.fromOffset(15, 15),
    }, button)
    scope:Connect(button.Activated, function()
        if item.Locked then
            return
        end
        if item.Options.Source then
            item:Reload()
            if scope.Dead then
                return
            end
        end
        options(scope, hub, item, button)
    end)
    hub.Tip.Bind(scope, button, function()
        if item.Options.Many and #item.Value > 0 then
            return table.concat(item.Value, ", ")
        end
        local shown = type(item.Value) == "string" and item.Value ~= ""
        return shown and not button.TextFits and item.Value or item.Tip
    end)
    watch(scope, item, function()
        basic(frame, label, item)
        local value = item.Value
        if item.Options.Many then
            value = #value == 0 and (item.Options.Empty or "None") or #value <= 2 and table.concat(value, ", ") or #value .. " picked"
        end
        local display = item.Options.Display
        if display then
            local ok, text = Level.Call(display, item)
            value = ok and text ~= nil and tostring(text) or value
        end
        button.Text = value == "" and (item.Options.Empty or "None") or value
        Safe.Put(button, "TextTransparency", item.Locked and 0.5 or 0)
    end)
end

local function choice(outer, item, parent, order)
    local scope = Scope.new(outer)
    scope.Hub = outer.Hub
    local letters, room = 0, 16 / Fit.Wide(1000) * 1150
    for _, value in item.Values do
        letters += #value
    end
    local wide = letters > room or #item.Values > 3
    local frame, label = row(scope, item, parent, order, wide and UDim.new() or UDim.new(0.52, 14))
    local high = Fit.Row(big() and 38 or 30)
    if wide then
        scope:Make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center }, frame)
        scope:Make("UIPadding", { PaddingBottom = UDim.new(0, 6) }, frame)
    end
    local holder = scope:Make("Frame", {
        AnchorPoint = wide and Vector2.zero or Vector2.new(1, 0.5),
        Corner = 6,
        LayoutOrder = 2,
        Pad = { 2, 2, 2, 2 },
        Paint = { BackgroundColor3 = "bg" },
        Position = wide and UDim2.new() or UDim2.new(1, -14, 0.5, 0),
        Size = wide and UDim2.new(1, -28, 0, high) or UDim2.new(0.5, 0, 0, high),
    }, frame)
    scope:Make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal }, holder)
    local buttons = {}
    for index, value in item.Values do
        local button = scope:Make("TextButton", {
            Corner = 4,
            LayoutOrder = index,
            Paint = { BackgroundColor3 = "raise", TextColor3 = "text" },
            Size = UDim2.fromScale(1 / #item.Values, 1),
            Text = value,
            TextTruncate = cut,
            TextXAlignment = top,
        }, holder)
        buttons[value] = button
        scope:Connect(button.Activated, function()
            if not item.Locked then
                item:Set(value)
            end
        end)
    end
    outer.Frame = frame
    return scope,
        function()
            basic(frame, label, item)
            for value, button in buttons do
                local on = value == item.Value
                Safe.Put(button, "BackgroundTransparency", on and 0 or 1)
                Scope.Face(button, on)
                Safe.Put(button, "TextTransparency", item.Locked and 0.5 or on and 0 or 0.3)
            end
        end
end

function build.choice(scope, item, parent, order)
    local part, show, values
    watch(scope, item, function()
        if item.Values ~= values then
            values = item.Values
            if part then
                part:Sweep()
            end
            part, show = choice(scope, item, parent, order)
        end
        show()
    end)
end

local function box(scope, item, parent, order, width, read, write, align)
    local frame, label = row(scope, item, parent, order, UDim.new(width.Scale, width.Offset + 28))
    local input = scope:Make(
        "TextBox",
        field(scope, frame, width, {
            ClipsDescendants = true,
            Pad = { 0, 10, 0, 10 },
            Paint = { BackgroundColor3 = "bg", TextColor3 = "text", PlaceholderColor3 = "dim" },
            PlaceholderText = item.Options.Empty or "",
            TextTruncate = cut,
            TextXAlignment = align,
        }),
        frame
    )
    local before
    scope:Connect(input.Focused, function()
        Safe.Put(input, "TextTruncate", Enum.TextTruncate.None)
        input.Text = item.Kind == "number" and tostring(item.Value) or item.Value
        before = input.Text
    end)
    if item.Options.Live then
        scope:Connect(input:GetPropertyChangedSignal("Text"), function()
            if input:IsFocused() and not item.Locked then
                write(input.Text)
            end
        end)
    end
    scope:Connect(input.FocusLost, function()
        Safe.Put(input, "TextTruncate", cut)
        if not item.Locked and input.Text ~= before then
            write(input.Text)
        end
        item:Refresh()
    end)
    watch(scope, item, function()
        basic(frame, label, item)
        Safe.Put(input, "TextEditable", not item.Locked)
        if not input:IsFocused() then
            input.Text = read()
        end
    end)
end

function build.number(scope, item, parent, order)
    box(scope, item, parent, order, UDim.new(0, Fit.Wide(103)), function()
        return Util.Commas(item.Value)
    end, function(text)
        local typed = text:lower():gsub("[,%s]", "")
        local digits, suffix = typed:match("^(%-?[%d%.]+)([kmb]?)$")
        local value = digits and tonumber(digits)
        if value then
            item:Set(value * (scale[suffix] or 1))
        end
    end, right)
end

function build.text(scope, item, parent, order)
    box(scope, item, parent, order, UDim.new(0.5, 0), function()
        return item.Options.Secret and ("•"):rep(math.min(#item.Value, 12)) or item.Value
    end, function(text)
        item:Set(text)
    end, left)
end

function build.key(scope, item, parent, order, hub)
    local frame, label = row(scope, item, parent, order, UDim.new(0, Fit.Wide(103)))
    keyButton(scope, hub, item, frame, 14)
    watch(scope, item, function()
        basic(frame, label, item)
    end)
end

function build.button(scope, item, parent, order, hub)
    local height = Fit.Row(big() and 44 or 34)
    local danger = item.Options.Style == "danger" or item.Options.Confirm or item.Options.Risk
    local frame = scope:Make("Frame", {
        AutomaticSize = tall,
        BackgroundTransparency = 1,
        LayoutOrder = order,
        Pad = { 3, item.Half == 1 and 3 or 14, 3, item.Half == 2 and 3 or item.Owner and 26 or 14 },
        Size = UDim2.new(item.Half and 0.5 or 1, 0, 0, height + 6),
    })
    local button = scope:Make("TextButton", {
        AutomaticSize = tall,
        Bold = true,
        ClipsDescendants = true,
        Corner = 6,
        Pad = { 0, 10, 0, 10 },
        Paint = { BackgroundColor3 = "raise", TextColor3 = danger and "bad" or "text" },
        Size = UDim2.new(1, 0, 0, height),
        TextWrapped = true,
        TextXAlignment = top,
    }, frame)
    local paint = scope.Painted[#scope.Painted]
    frame.Parent = parent
    local chip = chips(scope, hub, item, frame, 0)
    Rowmenu.Bind(scope, item, button)
    local function run()
        if not hub.Holding then
            item:Press()
        end
    end
    if item.Options.Confirm then
        local fill = scope:Make("Frame", {
            BackgroundTransparency = 0.7,
            Paint = { BackgroundColor3 = "bad" },
            Position = UDim2.fromOffset(-10, 0),
            Size = UDim2.fromScale(0, 1),
        }, button)
        local hold, from
        local function stop()
            if hold then
                pcall(task.cancel, hold)
                hold = nil
            end
            if not scope.Dead then
                scope:Tween(fill, 0.1, { Size = UDim2.fromScale(0, 1) })
            end
        end
        Pointer.Drag(scope, button, {
            Start = function(input)
                if item.Locked then
                    return false
                end
                from = Vector2.new(input.Position.X, input.Position.Y)
                scope:Tween(fill, 0.8, { Size = UDim2.new(1, 20, 1, 0) })
                hold = task.delay(0.8, function()
                    hold = nil
                    if Surface.Shown(hub, button) then
                        run()
                    end
                end)
                return true
            end,
            Move = function(input)
                if hold and (Vector2.new(input.Position.X, input.Position.Y) - from).Magnitude > 12 then
                    stop()
                end
            end,
            Stop = stop,
        })
    else
        scope:Connect(button.Activated, run)
    end
    scope:Connect(button.MouseEnter, function()
        scope:Repaint(paint, "BackgroundColor3", "line")
    end)
    scope:Connect(button.MouseLeave, function()
        scope:Repaint(paint, "BackgroundColor3", "raise")
    end)
    local function reason()
        return item.Locked == "true" and "Locked" or item.Locked
    end
    hub.Tip.Bind(scope, button, function()
        return reason() or item.Tip
    end)
    watch(scope, item, function()
        frame.Visible = item:Visible()
        button.Size = UDim2.new(1, -chip(), 0, height)
        button.Text = item.Locked and Screen.Touch and item.Text .. "\n" .. reason() or item.Text
        Safe.Put(button, "TextTransparency", item.Locked and 0.5 or 0)
    end)
end

local function hueBar()
    local points = {}
    for index = 0, 6 do
        table.insert(points, ColorSequenceKeypoint.new(index / 6, Color3.fromHSV(index / 6 % 1, 1, 1)))
    end
    return ColorSequence.new(points)
end

local function palette(hub, item, anchor)
    local withAlpha = item.Alpha ~= nil
    Popup.Open(hub, anchor, 230, 202 + Fit.Row(30) + (withAlpha and 24 or 0), function(pop, frame)
        local h, s, v = item.Value:ToHSV()
        local square = pop:Make("TextButton", {
            BackgroundColor3 = Color3.fromHSV(h, 1, 1),
            Corner = 6,
            Position = UDim2.fromOffset(10, 10),
            Size = UDim2.new(1, -20, 0, 140),
        }, frame)
        local function shade(color, rotation)
            local layer = pop:Make("Frame", { BackgroundColor3 = color, Corner = 6, Size = UDim2.fromScale(1, 1) }, square)
            pop:Make("UIGradient", {
                Rotation = rotation,
                Transparency = NumberSequence.new(rotation == 0 and 0 or 1, rotation == 0 and 1 or 0),
            }, layer)
        end
        shade(Color3.new(1, 1, 1), 0)
        shade(Color3.new(), 90)
        local function dot(parent)
            local mark = pop:Make("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                BackgroundColor3 = Color3.new(1, 1, 1),
                Corner = 7,
                Size = UDim2.fromOffset(12, 12),
                ZIndex = 5,
            }, parent)
            pop:Make("UIStroke", { Color = Color3.new(), Thickness = 1.5 }, mark)
            return mark
        end
        local spot = dot(square)
        local function bar(y, colors)
            local track = pop:Make("TextButton", {
                BackgroundColor3 = Color3.new(1, 1, 1),
                Corner = 6,
                Position = UDim2.fromOffset(10, y),
                Size = UDim2.new(1, -20, 0, 14),
            }, frame)
            local gradient = pop:Make("UIGradient", { Color = colors }, track)
            return track, dot(track), gradient
        end
        local hue, hueDot = bar(160, hueBar())
        local alpha, alphaDot, alphaColor
        if withAlpha then
            alpha, alphaDot, alphaColor = bar(184, ColorSequence.new(Color3.new(), Color3.new(1, 1, 1)))
        end
        local hex = pop:Make("TextBox", {
            Corner = 5,
            Paint = { BackgroundColor3 = "bg", TextColor3 = "text" },
            Position = UDim2.new(0, 10, 1, -10 - Fit.Row(30)),
            Size = UDim2.new(1, -20, 0, Fit.Row(30)),
            TextXAlignment = top,
        }, frame)
        local function draw()
            Safe.Put(square, "BackgroundColor3", Color3.fromHSV(h, 1, 1))
            spot.Position = UDim2.fromScale(s, 1 - v)
            hueDot.Position = UDim2.fromScale(h, 0.5)
            if alpha then
                alphaDot.Position = UDim2.fromScale(item.Alpha, 0.5)
                Safe.Put(alphaColor, "Color", ColorSequence.new(Theme.Colors.bg, item.Value))
            end
            if not hex:IsFocused() then
                hex.Text = item:Saved()
            end
        end
        local function drag(object, move)
            local function at(input)
                if item.Locked then
                    return
                end
                local size = object.AbsoluteSize
                local point = Vector2.new(input.Position.X, input.Position.Y) - object.AbsolutePosition
                move(math.clamp(point.X / math.max(1, size.X), 0, 1), math.clamp(point.Y / math.max(1, size.Y), 0, 1))
                draw()
            end
            Pointer.Drag(pop, object, { Start = at, Move = at })
        end
        drag(square, function(x, y)
            s, v = x, 1 - y
            item:Set(Color3.fromHSV(h, s, v))
        end)
        drag(hue, function(x)
            h = math.min(x, 0.999)
            item:Set(Color3.fromHSV(h, s, v))
        end)
        if alpha then
            drag(alpha, function(x)
                item:SetAlpha(x)
            end)
        end
        local before
        pop:Connect(hex.Focused, function()
            before = hex.Text
        end)
        pop:Connect(hex.FocusLost, function()
            if not item.Locked and hex.Text ~= before and item:Set(hex.Text) then
                h, s, v = item.Value:ToHSV()
            end
            draw()
        end)
        watch(pop, item, function()
            if Color3.fromHSV(h, s, v):ToHex() ~= item.Value:ToHex() then
                h, s, v = item.Value:ToHSV()
            end
            draw()
        end)
    end)
end

function build.color(scope, item, parent, order, hub)
    local frame, label = row(scope, item, parent, order, UDim.new(0, 70))
    local swatch = scope:Make("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        Corner = 5,
        Position = UDim2.new(1, -14, 0.5, 0),
        Size = UDim2.fromOffset(big() and 48 or 36, big() and 32 or 20),
    }, frame)
    scope:Make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Paint = { Color = "line" } }, swatch)
    scope:Connect(swatch.Activated, function()
        if not item.Locked then
            palette(hub, item, swatch)
        end
    end)
    watch(scope, item, function()
        basic(frame, label, item)
        Safe.Put(swatch, "BackgroundColor3", item.Value)
        Safe.Put(swatch, "BackgroundTransparency", item.Alpha and 1 - item.Alpha or 0)
    end)
end

Controls.Row = row
Controls.Watch = watch
Controls.Build = build
Controls.Big = big
Controls.Basic = basic
Controls.Capture = capture

function Controls.Draw(owner, item, parent, order, hub, page)
    local scope = Scope.new(owner)
    scope.Hub = hub
    scope.Page = page
    scope.Item = item
    local make = build[item.Kind]
    if make then
        make(scope, item, parent, order, hub)
    end
    return scope
end

return Controls
