local Env = use("env")
local Theme = use("theme")
local Scope = use("scope")
local Screen = use("screen")
local Util = use("util")
local Icons = use("icons")
local Surface = use("surface")
local Fit = use("fit")
local Safe = use("safe")

local build = {}

local center, right = Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
local tall = Enum.AutomaticSize.Y
local cut = Enum.TextTruncate.AtEnd

local function watch(...)
    return use("controls").Watch(...)
end

local function tip(scope, frame)
    if scope.Item.Kind ~= "code" then
        scope.Hub.Tip.Bind(scope, frame, function()
            return scope.Item.Tip
        end)
    end
end

local function block(scope, parent, order, props)
    props.AutomaticSize = props.AutomaticSize or tall
    props.BackgroundTransparency = 1
    props.LayoutOrder = order
    props.Size = props.Size or UDim2.fromScale(1, 0)
    local frame = scope:Make("Frame", props, parent)
    scope.Frame = frame
    tip(scope, frame)
    return frame
end

local function words(scope, parent, props)
    props.AutomaticSize = tall
    props.Size = props.Size or UDim2.fromScale(1, 0)
    props.RichText, props.TextWrapped = true, true
    props.Paint = props.Paint or { TextColor3 = "text" }
    return scope:Make("TextLabel", props, parent)
end

function build.label(scope, item, parent, order)
    local label = words(
        scope,
        parent,
        { LayoutOrder = order, Pad = { 3, 14, 5, item.Owner and 26 or 14 }, Paint = { TextColor3 = "dim" }, RichText = true }
    )
    local paint = scope.Painted[#scope.Painted]
    scope.Frame = label
    tip(scope, label)
    local roles = { good = "good", bad = "bad", accent = "lamp", strong = "text" }
    watch(scope, item, function()
        label.Visible = item:Visible()
        label.Text = item.Text
        scope:Repaint(
            paint,
            "TextColor3",
            item.State == "problem" and "bad" or item.State == "working" and "text" or roles[item.Options.State] or "dim"
        )
    end)
end

function build.paragraph(scope, item, parent, order)
    local frame = block(scope, parent, order, { Pad = { 4, 14, 8, 14 } })
    scope:Make("UIListLayout", { Padding = UDim.new(0, 2) }, frame)
    if item.Options.Title then
        words(scope, frame, { Bold = true, Text = Util.Escape(item.Options.Title) })
    end
    local body = words(scope, frame, { LayoutOrder = 2, Paint = { TextColor3 = item.Options.Markdown and "text" or "dim" } })
    watch(scope, item, function()
        frame.Visible = item:Visible()
        local text = Util.Body(item.Options.Body) or item.Text
        body.Text = item.Options.Markdown and Util.Markdown(text) or Util.Escape(text)
    end)
end

function build.code(scope, item, parent, order, hub)
    local frame = block(scope, parent, order, { Pad = { 4, 14, 6, 14 } })
    local button = scope:Make("TextButton", {
        AutomaticSize = tall,
        Corner = 6,
        Pad = { 8, 10, 8, 10 },
        Paint = { BackgroundColor3 = "bg", TextColor3 = "text" },
        Size = UDim2.fromScale(1, 0),
        RichText = true,
        TextSize = 16,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, frame)
    pcall(function()
        button.FontFace = Font.new("rbxasset://fonts/families/RobotoMono.json")
    end)
    scope:Connect(button.Activated, function()
        hub:Say(Env.Copy(Util.Body(item.Options.Body) or item.Text) and "Copied" or "This executor cannot copy", nil, "good", 2)
    end)
    hub.Tip.Bind(scope, button, function()
        return item.Tip or "Click to copy."
    end)
    watch(scope, item, function()
        frame.Visible = item:Visible()
        button.Text = Util.Escape(Util.Body(item.Options.Body) or item.Text)
    end)
end

function build.divider(scope, item, parent, order)
    local frame = block(scope, parent, order, { AutomaticSize = Enum.AutomaticSize.None })
    local label = scope:Make("TextLabel", {
        Paint = { TextColor3 = "dim" },
        Position = UDim2.fromOffset(14, 0),
        Size = UDim2.new(1, -28, 1, 0),
        TextSize = 17,
        TextTruncate = cut,
    }, frame)
    local mark = scope:Make("Frame", { Paint = { BackgroundColor3 = "line" }, Size = UDim2.new(1, -28, 0, 1) }, frame)
    watch(scope, item, function()
        local named = item.Text ~= ""
        frame.Visible = item:Visible()
        frame.Size = UDim2.new(1, 0, 0, named and Fit.Row(24) or 11)
        label.Visible, label.Text = named, item.Text
        mark.Position = UDim2.new(0, 14, 1, named and -2 or -6)
    end)
end

function build.progress(scope, item, parent, order, hub)
    local frame = block(scope, parent, order, { Pad = { 5, 14, 9, 14 } })
    scope:Make("UIListLayout", { Padding = UDim.new(0, 5) }, frame)
    local head = scope:Make("Frame", { AutomaticSize = tall, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 0) }, frame)
    local label = words(scope, head, { Size = UDim2.new(1, -Fit.Wide(96) - 4, 0, 0) })
    local value = scope:Make("TextLabel", {
        AnchorPoint = Vector2.new(1, 0),
        Bold = true,
        Paint = { TextColor3 = "text" },
        Position = UDim2.fromScale(1, 0),
        Size = UDim2.fromOffset(Fit.Wide(96), Fit.Wide(29)),
        TextTruncate = cut,
        TextXAlignment = right,
        TextYAlignment = Enum.TextYAlignment.Top,
    }, head)
    local track =
        scope:Make("Frame", { Corner = 4, LayoutOrder = 2, Paint = { BackgroundColor3 = "bg" }, Size = UDim2.new(1, 0, 0, 8) }, frame)
    local fill = scope:Make("Frame", { Corner = 4, Paint = { BackgroundColor3 = "lamp" }, Size = UDim2.fromScale(0, 1) }, track)
    watch(scope, item, function()
        frame.Visible = item:Visible()
        local most = item.Options.Max or 100
        local amount = item.Amount or tonumber(item.Options.Value) or 0
        local at = most > 0 and math.clamp(amount / most, 0, 1) or 0
        label.Text = Util.Escape(item.Status and item.Text .. "\n" .. item.Status or item.Text)
        value.Text = item:Word(math.floor(at * 100 + 1e-6) .. "%", amount, most)
        fill.Visible = at > 0
        scope:Tween(fill, 0.2, { Size = UDim2.fromScale(at, 1) })
    end)
end

function build.graph(scope, item, parent, order, hub)
    local height = item.Options.Height or 84
    local frame = block(scope, parent, order, { Pad = { 5, 14, 8, 14 } })
    scope:Make("UIListLayout", { Padding = UDim.new(0, 4) }, frame)
    local head = scope:Make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, Fit.Row(28)) }, frame)
    local label = scope:Make("TextLabel", { Paint = { TextColor3 = "text" }, Size = UDim2.new(1, -Fit.Wide(106) - 4, 1, 0), TextTruncate = cut }, head)
    local value = scope:Make("TextLabel", {
        AnchorPoint = Vector2.new(1, 0),
        Bold = true,
        Paint = { TextColor3 = "lamp" },
        Position = UDim2.fromScale(1, 0),
        Size = UDim2.new(0, Fit.Wide(106), 1, 0),
        TextTruncate = cut,
        TextXAlignment = right,
    }, head)
    local plot = scope:Make(
        "Frame",
        { ClipsDescendants = true, Corner = 6, LayoutOrder = 2, Paint = { BackgroundColor3 = "bg" }, Size = UDim2.new(1, 0, 0, height) },
        frame
    )
    local high = scope:Make(
        "TextLabel",
        { Paint = { TextColor3 = "dim" }, Position = UDim2.fromOffset(7, 2), Size = UDim2.new(1, -14, 0, Fit.Row(20)), TextSize = 16 },
        plot
    )
    local low = scope:Make(
        "TextLabel",
        { Paint = { TextColor3 = "dim" }, Position = UDim2.new(0, 7, 1, -2 - Fit.Row(20)), Size = UDim2.new(1, -14, 0, Fit.Row(20)), TextSize = 16 },
        plot
    )
    local lines = {}
    local function show(number)
        return item:Word(Util.Short(number) .. tostring(item.Options.Unit or ""), number)
    end
    local function draw()
        frame.Visible = item:Visible()
        label.Text = item.Text
        local points = item.Points or {}
        local width = plot.AbsoluteSize.X / Surface.Factor(hub)
        value.Text = #points > 0 and show(points[#points]) or "No data yet"
        local least, most = math.huge, -math.huge
        for _, point in points do
            least, most = math.min(least, point), math.max(most, point)
        end
        high.Visible, low.Visible = #points > 1, #points > 1
        if #points > 1 then
            high.Text, low.Text = show(most), show(least)
        end
        local span = most - least
        local function at(index)
            local x = 8 + (index - 1) / (math.max(item.Options.Points or 40, 2) - 1) * (width - 16)
            local y = span > 0 and (points[index] - least) / span or 0.5
            return Vector2.new(x, height - 14 - y * (height - 28))
        end
        for index = 1, math.max(#points - 1, #lines) do
            local line = lines[index]
            if index < #points and width > 20 then
                if not line then
                    line = scope:Make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Paint = { BackgroundColor3 = "lamp" } }, plot)
                    lines[index] = line
                end
                local a, b = at(index), at(index + 1)
                local gap = b - a
                line.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
                line.Size = UDim2.fromOffset(gap.Magnitude + 1, 2)
                Safe.Put(line, "Rotation", math.deg(math.atan2(gap.Y, gap.X)))
                line.Visible = true
            elseif line then
                line.Visible = false
            end
        end
    end
    scope:Connect(plot:GetPropertyChangedSignal("AbsoluteSize"), draw)
    watch(scope, item, draw)
end

function build.stats(scope, item, parent, order)
    local names = item.Options.Names
    local function cell()
        local columns = math.min(#names, item.Place.Side ~= "top" and 3 or Screen.Size.X < 620 and 2 or 4)
        return UDim2.new(1 / columns, 0, 0, Fit.Wide(48))
    end
    local frame = block(scope, parent, order, { Pad = { 2, 14, 6, 14 } })
    local grid = scope:Make("UIGridLayout", {
        CellPadding = UDim2.new(),
        CellSize = cell(),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, frame)
    Screen.Watch(scope, function()
        Safe.Put(grid, "CellSize", cell())
    end)
    local cells = {}
    for index, name in names do
        local cell = scope:Make("Frame", { BackgroundTransparency = 1, LayoutOrder = index }, frame)
        scope:Make(
            "TextLabel",
            { Paint = { TextColor3 = "dim" }, Size = UDim2.new(1, -6, 0, Fit.Wide(22)), Text = name, TextSize = 18, TextTruncate = cut },
            cell
        )
        cells[name] = scope:Make("TextLabel", {
            Bold = true,
            Paint = { TextColor3 = "text" },
            Position = UDim2.fromOffset(0, Fit.Wide(20)),
            Size = UDim2.new(1, -6, 0, Fit.Wide(27)),
            TextSize = 21,
            TextTruncate = cut,
        }, cell)
    end
    watch(scope, item, function()
        frame.Visible = item:Visible()
        for name, cell in cells do
            cell.Text = item.Cells and item.Cells[name] or "-"
        end
    end)
end

function build.table(scope, item, parent, order)
    local columns = item.Options.Columns
    local count = #columns
    local first = count == 1 and 1 or math.max(0.34, 1.4 / (count + 0.4))
    local rest = count > 1 and (1 - first) / (count - 1) or 0
    local frame = block(scope, parent, order, { Pad = { 2, 14, 8, 14 } })
    scope:Make("UIListLayout", {}, frame)
    local note = words(scope, frame, { LayoutOrder = 1, Paint = { TextColor3 = "lamp" }, Pad = { 0, 0, 4, 0 } })
    local function line(index, height)
        local holder = scope:Make("Frame", { BackgroundTransparency = 1, LayoutOrder = index, Size = UDim2.new(1, 0, 0, height) }, frame)
        local cells = {}
        for column = 1, count do
            cells[column] = scope:Make("TextLabel", {
                Paint = { TextColor3 = "text" },
                Position = UDim2.fromScale(column == 1 and 0 or first + rest * (column - 2), 0),
                Size = UDim2.new(column == 1 and first or rest, column == 1 and -4 or 0, 1, 0),
                TextTruncate = cut,
                TextXAlignment = column == 1 and Enum.TextXAlignment.Left or right,
            }, holder)
        end
        return { Frame = holder, Cells = cells, Paints = table.move(scope.Painted, #scope.Painted - count + 1, #scope.Painted, 1, {}) }
    end
    local head = line(2, Fit.Row(26))
    for column, name in columns do
        head.Cells[column].Text = name
        Safe.Put(head.Cells[column], "TextSize", Fit.Size(18))
        scope:Repaint(head.Paints[column], "TextColor3", "dim")
    end
    scope:Make("Frame", { LayoutOrder = 3, Paint = { BackgroundColor3 = "line" }, Size = UDim2.new(1, 0, 0, 1) }, frame)
    local lines = {}
    watch(scope, item, function()
        frame.Visible = item:Visible()
        note.Visible = item.Note ~= nil
        note.Text = Util.Escape(item.Note or "")
        local rows = item.Lines or {}
        if #rows == 0 then
            rows = { { item.Options.Empty or "Nothing yet" } }
        end
        for index = 1, math.max(#rows, #lines) do
            local row = rows[index]
            if row ~= nil and type(row) ~= "table" then
                row = { row }
            end
            local drawn = lines[index]
            if row and not drawn then
                drawn = line(3 + index, Fit.Row(27))
                lines[index] = drawn
            end
            if drawn then
                drawn.Frame.Visible = row ~= nil
            end
            if row then
                local best = item.Best ~= nil and row[1] == item.Best
                local bare = not item.Lines or #item.Lines == 0
                local short = count > 1 and not bare
                for column = 2, count do
                    short = short and row[column] == nil
                end
                drawn.Cells[1].Size = UDim2.new(bare and 1 or first, bare and 0 or -4, 1, 0)
                for column, cell in drawn.Cells do
                    local text = row[column]
                    if short and column == count then
                        text = item.Options.Empty or "No data"
                    end
                    cell.Text = text == nil and "" or tostring(text)
                    Scope.Face(cell, best)
                    scope:Repaint(drawn.Paints[column], "TextColor3", best and "lamp" or (bare or short and column > 1) and "dim" or "text")
                    if column == count and count > 2 then
                        cell.Size = short and UDim2.fromScale(1 - first, 1) or UDim2.fromScale(rest, 1)
                        cell.Position = short and UDim2.fromScale(first, 0) or UDim2.fromScale(1 - rest, 0)
                    end
                end
            end
        end
    end)
end

function build.list(scope, item, parent, order)
    local most = item.Options.Rows or 8
    local frame = block(scope, parent, order, { Pad = { 2, 14, 8, 14 } })
    scope:Make("UIListLayout", {}, frame)
    local empty = words(scope, frame, { Paint = { TextColor3 = "dim" }, Text = Util.Escape(item.Options.Empty or "Nothing yet") })
    local rows = {}
    watch(scope, item, function()
        frame.Visible = item:Visible()
        local lines = item.Lines or {}
        empty.Visible = #lines == 0
        for index = 1, math.min(most, math.max(#lines, #rows)) do
            local entry, drawn = lines[index], rows[index]
            if entry and not drawn then
                drawn = {
                    Frame = scope:Make(
                        "Frame",
                        { AutomaticSize = tall, BackgroundTransparency = 1, LayoutOrder = index, Size = UDim2.new(1, 0, 0, Fit.Row(28)) },
                        frame
                    ),
                }
                drawn.Text = words(scope, drawn.Frame, { Size = UDim2.new(1, -Fit.Wide(74), 0, Fit.Row(28)) })
                drawn.Side = scope:Make("TextLabel", {
                    AnchorPoint = Vector2.new(1, 0),
                    Paint = { TextColor3 = "dim" },
                    Position = UDim2.fromScale(1, 0),
                    Size = UDim2.fromOffset(Fit.Wide(74), Fit.Row(28)),
                    TextSize = 18,
                    TextTruncate = cut,
                    TextXAlignment = right,
                }, drawn.Frame)
                rows[index] = drawn
            end
            if drawn then
                drawn.Frame.Visible = entry ~= nil
                if entry then
                    drawn.Text.Text, drawn.Side.Text = Util.Escape(entry[1]), tostring(entry[2] or "")
                end
            end
        end
    end)
end

function build.image(scope, item, parent, order)
    local frame = block(scope, parent, order, { Pad = { 4, 14, 8, 14 } })
    scope:Make("UIListLayout", { Padding = UDim.new(0, 4) }, frame)
    local picture = scope:Make(
        "ImageLabel",
        { Corner = 6, ScaleType = Enum.ScaleType.Fit, Size = UDim2.new(1, 0, 0, item.Options.Height or 120) },
        frame
    )
    if item.Options.Caption then
        words(
            scope,
            frame,
            { LayoutOrder = 2, Paint = { TextColor3 = "dim" }, Text = Util.Escape(item.Options.Caption), TextXAlignment = center }
        )
    end
    local warned
    watch(scope, item, function()
        frame.Visible = item:Visible()
        local name = item.Options.Image
        local image = Icons.Find(name)
        Safe.Put(picture, "Image", image or "")
        if not image and name ~= nil and name ~= "" and name ~= warned then
            warned = name
            local near = Icons.Near(tostring(name))
            item.Hub:Warn(('there is no icon called "%s".%s'):format(tostring(name), near and (' Did you mean "%s"?'):format(near) or ""))
        end
    end)
end

function build.viewport(scope, item, parent, order, hub)
    local frame = block(scope, parent, order, { Pad = { 4, 14, 8, 14 } })
    local view = scope:Make("ViewportFrame", {
        BorderSizePixel = 0,
        Corner = 6,
        Paint = { BackgroundColor3 = "bg" },
        Size = UDim2.new(1, 0, 0, item.Options.Height or 150),
    }, frame)
    local camera = scope:Make("Camera", { FieldOfView = 40 }, view)
    Safe.Put(view, "CurrentCamera", camera)
    local shown, copy, middle, away
    local angle = 0.6
    local function aim()
        if copy then
            camera.CFrame = CFrame.new(middle) * CFrame.Angles(0, angle, 0) * CFrame.Angles(-0.25, 0, 0) * CFrame.new(0, 0, away)
        end
    end
    watch(scope, item, function()
        frame.Visible = item:Visible()
        local object = item.Options.Object
        if object == shown then
            return
        end
        shown = object
        if copy then
            copy:Destroy()
            copy = nil
        end
        if typeof(object) ~= "Instance" then
            return
        end
        local before = object.Archivable
        object.Archivable = true
        copy = object:Clone()
        object.Archivable = before
        if not copy then
            return
        end
        local size
        if copy:IsA("Model") then
            local box
            box, size = copy:GetBoundingBox()
            middle = box.Position
        elseif copy:IsA("BasePart") then
            middle, size = copy.Position, copy.Size
        else
            copy:Destroy()
            copy = nil
            hub:Warn("a viewport can only show a Model or a Part")
            return
        end
        away = size.Magnitude / 2 / math.tan(math.rad(20)) * 1.1
        copy.Parent = view
        aim()
    end)
    if item.Options.Spin and Env.Run then
        scope:Connect(Env.Run.Heartbeat, function(step)
            if copy and Surface.Shown(hub, frame) then
                angle += step * 0.6
                aim()
            end
        end)
    end
end

function build.custom(scope, item, parent, order)
    local object = item.Options.Object
    local frame = block(scope, parent, order, { Pad = { 2, 14, 6, 14 } })
    local holder = scope:Make("Frame", {
        AutomaticSize = item.Options.Height and Enum.AutomaticSize.None or tall,
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, item.Options.Height or 0),
    }, frame)
    if typeof(object) == "Instance" then
        object.Parent = holder
    end
    scope:Add(function()
        if typeof(object) == "Instance" and not item.Hub.Closed then
            object.Parent = nil
        end
    end)
    watch(scope, item, function()
        frame.Visible = item:Visible()
        item.Holder = holder
        if item.Options.Height then
            holder.Size = UDim2.new(1, 0, 0, item.Options.Height)
        end
        if item.Options.Object ~= object then
            if typeof(object) == "Instance" then
                object.Parent = nil
            end
            object = item.Options.Object
            if typeof(object) == "Instance" then
                object.Parent = holder
            end
        end
    end)
end

function build.players(scope, item, parent, order, hub)
    local options = item.Options
    local short, high, wide = Fit.Row(40), Fit.Row(28), Fit.Wide(66)
    local line = short
    local frame = block(scope, parent, order, { Pad = { 2, 14, 8, 14 } })
    local list = scope:Make("ScrollingFrame", {
        AutomaticCanvasSize = tall,
        Paint = { ScrollBarImageColor3 = "dim" },
        Size = UDim2.new(1, 0, 0, line),
    }, frame)
    scope:Make("UIListLayout", { SortOrder = Enum.SortOrder.Name }, list)
    local none =
        scope:Make("TextLabel", { Paint = { TextColor3 = "dim" }, Size = UDim2.new(1, 0, 0, high), Text = "Nobody else is here" }, frame)
    local buttons = options.Buttons or options.Pressed and { { "Pick", options.Pressed } } or {}
    local rows = {}
    local function measure()
        local count, many = 0, #buttons
        local stacked = many * wide > list.AbsoluteSize.X / Surface.Factor(hub) * 0.6
        line = stacked and short + high + 6 or short
        for _, row in rows do
            count += 1
            row.Holder.Size = UDim2.new(1, -6, 0, line)
            row.Label.Size = UDim2.new(1, stacked and -40 or -40 - many * wide, 0, short)
            for index, button in row.Buttons do
                if stacked then
                    button.Position = UDim2.new((index - 1) / many, 36 - 36 * (index - 1) / many, 0, short)
                    button.Size = UDim2.new(1 / many, -36 / many - 4, 0, high)
                else
                    button.Position = UDim2.new(1, (index - many - 1) * wide + 4, 0, (short - high) // 2)
                    button.Size = UDim2.fromOffset(wide - 4, high)
                end
            end
        end
        none.Visible = count == 0
        list.Size = UDim2.new(1, 0, 0, math.min(count, 6) * line)
    end
    local function fade(row)
        Safe.Put(row.Label, "TextTransparency", item.Locked and 0.5 or 0)
        for _, button in row.Buttons do
            Safe.Put(button, "TextTransparency", item.Locked and 0.5 or 0)
        end
    end
    local function drop(player)
        if rows[player] then
            rows[player]:Sweep()
            rows[player] = nil
            measure()
        end
    end
    local function put(player)
        if rows[player] or player == Env.Player and not options.Me then
            return
        end
        local row = Scope.new(scope)
        rows[player] = row
        local holder =
            row:Make("Frame", { BackgroundTransparency = 1, Name = player.DisplayName:lower(), Size = UDim2.new(1, -6, 0, line) })
        row:Make("ImageLabel", {
            AnchorPoint = Vector2.new(0, 0.5),
            BackgroundTransparency = 0,
            Corner = 14,
            Image = ("rbxthumb://type=AvatarHeadShot&id=%d&w=48&h=48"):format(player.UserId),
            Paint = { BackgroundColor3 = "bg" },
            Position = UDim2.fromOffset(0, short // 2),
            Size = UDim2.fromOffset(28, 28),
        }, holder)
        local name = row:Make("TextLabel", {
            Paint = { TextColor3 = "text" },
            Position = UDim2.fromOffset(36, 0),
            RichText = true,
            TextTruncate = cut,
        }, holder)
        row.Holder, row.Label, row.Buttons = holder, name, {}
        row.Update = function()
            local text = Util.Escape(player.DisplayName)
            if options.Distance ~= false then
                local mine, theirs = Env.Player.Character, player.Character
                if mine and theirs and mine.PrimaryPart and theirs.PrimaryPart then
                    local far = math.floor((mine:GetPivot().Position - theirs:GetPivot().Position).Magnitude)
                    text ..= ('  <font size="%d" color="%s">%s studs</font>'):format(Fit.Size(17), Theme.Hex("dim"), Util.Commas(far))
                end
            end
            name.Text = text
        end
        row.Update()
        for index, entry in buttons do
            local button = row:Make("TextButton", {
                Corner = 5,
                Paint = { BackgroundColor3 = "raise", TextColor3 = "text" },
                Text = entry[1],
                TextSize = 18,
                TextTruncate = cut,
                TextXAlignment = center,
            }, holder)
            row.Buttons[index] = button
            hub.Tip.Bind(row, button, function()
                return item.Locked == "true" and "Locked" or item.Locked or item.Tip
            end)
            row:Connect(button.Activated, function()
                if item.Locked then
                    return
                end
                hub:Call(item.Text ~= "" and item.Text or tostring(entry[1]), entry[2], player)
            end)
        end
        fade(row)
        holder.Parent = list
        measure()
    end
    for _, player in Env.Players:GetPlayers() do
        put(player)
    end
    scope:Connect(Env.Players.PlayerAdded, put)
    scope:Connect(Env.Players.PlayerRemoving, drop)
    scope:Connect(list:GetPropertyChangedSignal("AbsoluteSize"), measure)
    measure()
    if options.Distance ~= false then
        scope:Add(task.spawn(function()
            while not scope.Dead do
                task.wait(1)
                if Surface.Shown(hub, frame) then
                    for _, row in rows do
                        row.Update()
                    end
                end
            end
        end))
    end
    watch(scope, item, function()
        frame.Visible = item:Visible()
        for _, row in rows do
            fade(row)
        end
    end)
end

return build
