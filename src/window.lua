local Env = use("env")
local Scope = use("scope")
local Screen = use("screen")
local Surface = use("surface")
local Pointer = use("pointer")
local Builder = use("builder")
local Controls = use("controls")
local Icons = use("icons")
local Popup = use("popup")
local Lamp = use("lamp")
local Util = use("util")
local Safe = use("safe")
local Menus = use("menus")
local Fit = use("fit")

local Window = {}
Window.__index = Window

local tall = Enum.AutomaticSize.Y
local cut = Enum.TextTruncate.AtEnd
local middle = Enum.TextXAlignment.Center
local least = Vector2.new(440, 300)

local function start(name)
    local ok, stop = pcall(utf8.offset, name, 3)
    if ok and not stop then
        return name
    end
    return name:sub(1, (ok and stop or 3) - 1)
end

local function hidden(tab)
    return tab.Hidden or tab.Parent ~= nil and tab.Parent.Hidden
end

local function pages(tab)
    local list = {}
    if #tab.Sections > 0 then
        table.insert(list, tab)
    end
    for _, page in tab.Pages do
        if not page.Hidden then
            table.insert(list, page)
        end
    end
    return list
end

function Window.new(hub)
    local self = setmetatable({ Hub = hub, Pages = {}, Query = "" }, Window)
    hub:Listen("open", hub.Scope, function()
        self:Update()
    end)
    Screen.Watch(hub.Scope, function()
        self:Update()
    end)
    hub:Listen("look", hub.Scope, function()
        self:Fit()
    end)
    hub:Listen("text", hub.Scope, function()
        self:Update()
    end)
    for _, name in { "content", "ready" } do
        hub:Listen(name, hub.Scope, function()
            self:Grow()
        end)
    end
    hub:Listen("tabs", hub.Scope, function()
        self:Rail()
        self:Grow()
        if self.Frame and self.Query ~= "" then
            self:Search(self.Query, true)
        end
    end)
    task.defer(function()
        self:Update()
    end)
    return self
end

function Window:Update()
    local hub = self.Hub
    if hub.Closed or not Screen.Ready then
        return
    end
    local mode = (Screen.Phone and "p" or "d") .. (Screen.Touch and "t" or "m")
    local size = Fit.Text
    if self.Frame and (self.Mode ~= mode or self.Size ~= size) then
        self.Back = self.Mode == mode and self:Keep() or nil
        self.Scope:Sweep()
        self.Frame, self.Pages, self.Results, self.Now = nil, {}, nil, nil
        self.Query, self.Dragging = "", false
    end
    self.Mode, self.Size = mode, size
    if hub.Open and not self.Frame then
        self:Draw()
        local back = self.Back
        self.Back = nil
        if back then
            back()
        end
    end
    if self.Frame then
        self.Frame.Visible = hub.Open
        if not hub.Open then
            self.Slip = nil
            Popup.Close(hub)
            hub.Tip.Hide()
        end
        self:Fit()
        self:Foot()
    end
end

function Window:Keep()
    local query, page = self.Query, self.Now
    local view = page and self.Pages[page]
    local function sizes(frame)
        return Safe.Read(frame, "CanvasPosition", Vector2.zero).Y, Safe.Read(frame, "AbsoluteCanvasSize", Vector2.zero).Y
    end
    local spot, long = 0, 0
    if view then
        spot, long = sizes(view.Frame)
        long -= view.Frame.AbsoluteSize.Y
    end
    return function()
        if query ~= "" then
            self.Find.Text = query
            self:Search(query)
            return
        end
        view = self.Now == page and page and self.Pages[page]
        if not view or spot <= 0 or long <= 0 then
            return
        end
        local frame = view.Frame
        view.Scope:Add(task.spawn(function()
            local last, calm = nil, 0
            for _ = 1, 30 do
                task.wait()
                local _, now = sizes(frame)
                local most = now - frame.AbsoluteSize.Y
                calm = most == last and calm + 1 or 0
                last = most
                if most > 0 then
                    Safe.Put(frame, "CanvasPosition", Vector2.new(0, math.clamp(spot / long, 0, 1) * most))
                    if calm >= 5 then
                        return
                    end
                end
            end
        end))
    end
end

function Window:Draw()
    local hub = self.Hub
    local scope = Scope.new(hub.Scope)
    self.Scope = scope
    local frame = scope:Make("Frame", {
        Active = true,
        Corner = Screen.Phone and 0 or 10,
        Fade = 1,
        Name = "Window",
        Paint = { BackgroundColor3 = "bg" },
        ZIndex = 10,
    })
    self.Frame = frame
    scope:Make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Paint = { Color = "line" } }, frame)
    Surface.Scale(hub, scope, frame)
    scope:Make("TextButton", { BackgroundTransparency = 1, Modal = true, Size = UDim2.new(1, 0, 0, 1) }, frame)

    self.Head = scope:Make("Frame", { Active = true, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, Fit.Row(52)) }, frame)
    scope:Make("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Corner = 2,
        Paint = { BackgroundColor3 = "lamp" },
        Position = UDim2.new(0, 16, 0.5, 0),
        Size = UDim2.fromOffset(5, 20),
    }, self.Head)
    self.Brand = scope:Make("TextLabel", {
        Bold = true,
        Paint = { TextColor3 = "text" },
        Position = UDim2.fromOffset(30, 0),
        Size = UDim2.new(0, Fit.Wide(118), 1, 0),
        Text = hub.Title,
        TextSize = 21,
        TextTruncate = cut,
    }, self.Head)
    hub:Listen("title", scope, function()
        self.Brand.Text = hub.Title
    end)
    hub.Tip.Bind(scope, self.Brand, function()
        return hub.Options.About or not self.Brand.TextFits and hub.Title or nil
    end)

    local touch = Controls.Big()
    local size = Fit.Row(touch and 40 or 32)
    self.Bar =
        scope:Make("Frame", { AnchorPoint = Vector2.new(1, 0), BackgroundTransparency = 1, Position = UDim2.fromScale(1, 0) }, self.Head)
    self.Find = scope:Make("TextBox", {
        AnchorPoint = Vector2.new(0, 0.5),
        ClipsDescendants = true,
        Corner = 6,
        Pad = { 0, 10, 0, 34 },
        Paint = { BackgroundColor3 = "surf", PlaceholderColor3 = "dim", TextColor3 = "text" },
        PlaceholderText = "Find a setting",
        Position = UDim2.new(0, 16, 0.5, 0),
    }, self.Bar)
    self.Find.Size = UDim2.new(1, -60, 0, size)
    scope:Make("ImageLabel", {
        AnchorPoint = Vector2.new(0, 0.5),
        Image = Icons.Find("search"),
        Paint = { ImageColor3 = "dim" },
        Position = UDim2.new(0, -24, 0.5, 0),
        Size = UDim2.fromOffset(16, 16),
    }, self.Find)
    local timer
    scope:Connect(self.Find:GetPropertyChangedSignal("Text"), function()
        if timer then
            pcall(task.cancel, timer)
        end
        timer = task.delay(0.12, function()
            timer = nil
            if not scope.Dead then
                self:Search(self.Find.Text)
            end
        end)
    end)
    self.Chip = scope:Make("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        BackgroundTransparency = 1,
        Corner = 6,
        Paint = { TextColor3 = "text" },
        Position = UDim2.new(1, -50, 0.5, 0),
        RichText = true,
        Size = UDim2.fromOffset(Fit.Wide(150), size),
        TextTruncate = cut,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, self.Bar)
    hub.Tip.Bind(scope, self.Chip, function()
        return "Your saved setup. Click to change it."
    end)
    scope:Connect(self.Chip.Activated, function()
        if os.clock() - (self.Slid or -1) > 0.2 and hub.SettingsTab then
            self:Select(hub.SettingsTab)
        end
    end)
    local function chip()
        local config = hub.Config
        self.Chip.Text = ('<b>%s</b>  <font color="%s">%s</font>'):format(
            Util.Escape(config.Current or "No config"),
            use("theme").Hex("dim"),
            config.State
        )
    end
    hub:Listen("config", scope, chip)
    hub:Listen("look", scope, chip)
    chip()
    local hide = scope:Make("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        BackgroundTransparency = 1,
        Corner = 6,
        Paint = { BackgroundColor3 = "surf" },
        Position = UDim2.new(1, -8, 0.5, 0),
        Size = UDim2.fromOffset(size, size),
    }, self.Bar)
    scope:Make("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Corner = 1,
        Paint = { BackgroundColor3 = "dim" },
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(14, 2),
    }, hide)
    hub.Tip.Bind(scope, hide, function()
        return Screen.Touch and "Hide the menu." or "Hide the menu. " .. Util.Pad(hub.Look.Key) .. " opens it again."
    end)
    scope:Connect(hide.MouseEnter, function()
        Safe.Put(hide, "BackgroundTransparency", 0)
    end)
    scope:Connect(hide.MouseLeave, function()
        Safe.Put(hide, "BackgroundTransparency", 1)
    end)
    scope:Connect(hide.Activated, function()
        hub:Toggle(false)
    end)

    self.Side = scope:Make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, Fit.Row(52)) }, frame)
    self.Split = scope:Make("Frame", { Paint = { BackgroundColor3 = "line" } }, frame)
    self.Upper = scope:Make("ScrollingFrame", {
        AutomaticCanvasSize = tall,
        Pad = { 0, 8, 0, 8 },
        ScrollBarImageTransparency = 1,
        ScrollBarThickness = 0,
    }, self.Side)
    scope:Make("UIListLayout", { Padding = UDim.new(0, 2) }, self.Upper)
    self.Lower = scope:Make("Frame", {
        AnchorPoint = Vector2.new(0, 1),
        AutomaticSize = tall,
        BackgroundTransparency = 1,
        Pad = { 0, 8, 8, 8 },
        Position = UDim2.fromScale(0, 1),
        Size = UDim2.fromScale(1, 0),
    }, self.Side)
    scope:Make("UIListLayout", { Padding = UDim.new(0, 2) }, self.Lower)
    self.Body = scope:Make("Frame", { BackgroundTransparency = 1, ClipsDescendants = true }, frame)

    self.Base =
        scope:Make("Frame", { AnchorPoint = Vector2.new(0, 1), BackgroundTransparency = 1, Position = UDim2.fromScale(0, 1) }, frame)
    scope:Make("Frame", { Paint = { BackgroundColor3 = "line" }, Size = UDim2.new(1, 0, 0, 1) }, self.Base)
    self.Lead = scope:Make("TextLabel", {
        Paint = { TextColor3 = "dim" },
        Position = UDim2.fromOffset(16, 0),
        RichText = true,
        Size = UDim2.new(0, 140, 1, 0),
        TextTruncate = cut,
    }, self.Base)
    self.Strip = scope:Make("ScrollingFrame", {
        AutomaticCanvasSize = Enum.AutomaticSize.X,
        ScrollBarImageTransparency = 1,
        ScrollBarThickness = 0,
        ScrollingDirection = Enum.ScrollingDirection.X,
    }, self.Base)
    scope:Make(
        "UIListLayout",
        { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), VerticalAlignment = Enum.VerticalAlignment.Center },
        self.Strip
    )
    self.Jobs = {}
    hub:Listen("marks", scope, function()
        self:Foot()
        self:Counts()
    end)
    scope:Add(task.spawn(function()
        while not scope.Dead do
            task.wait(1)
            if hub.Open then
                self:Clock()
            end
        end
    end))

    self:Handles(scope)
    frame.Parent = hub.Gui
    self:Fit()
    self:Rail()
    self:Grow()
end

function Window:Hold(x, y, width, height)
    local hub = self.Hub
    if not hub.Look.OffScreen then
        return Surface.Clamp(hub, x, y, width, height)
    end
    local area, factor = Surface.Area(hub), Surface.Factor(hub)
    local side = math.min(width, (Fit.Wide(150) + 60) * factor)
    local low = math.min(height, Fit.Row(52) * factor)
    return math.clamp(x, side - width, math.max(side - width, area.X - side)), math.clamp(y, 6, math.max(6, area.Y - low))
end

function Window:Handles(scope)
    if Screen.Phone then
        return
    end
    local hub, frame = self.Hub, self.Frame
    local from, start, moved
    local function keep()
        self.Dragging = false
        if not moved then
            if not scope.Dead then
                self:Fit()
            end
            return
        end
        local at, size = frame.Position, frame.Size
        hub:SetLook("Place", { X = at.X.Offset, Y = at.Y.Offset, W = size.X.Offset, H = size.Y.Offset })
    end
    for object, slack in { [self.Head] = 0, [self.Chip] = 6 } do
        Pointer.Drag(scope, object, {
            Start = function(input)
                from, start, moved = input.Position, frame.Position, false
                self.Dragging = true
            end,
            Move = function(input)
                local gap = input.Position - from
                if not moved and gap.Magnitude < slack then
                    return
                end
                moved = true
                self.Slid = slack > 0 and math.huge or nil
                hub.Tip.Hide()
                local size = frame.AbsoluteSize
                local x, y = self:Hold(start.X.Offset + gap.X, start.Y.Offset + gap.Y, size.X, size.Y)
                frame.Position = UDim2.fromOffset(x, y)
            end,
            Stop = function()
                self.Slid = moved and slack > 0 and os.clock() or nil
                keep()
            end,
        })
    end
    local grip = scope:Make("TextButton", {
        AnchorPoint = Vector2.new(1, 1),
        BackgroundTransparency = 1,
        Position = UDim2.fromScale(1, 1),
        Size = UDim2.fromOffset(20, 20),
        ZIndex = 5,
    }, frame)
    for index = 1, 2 do
        scope:Make("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Paint = { BackgroundColor3 = "dim" },
            Position = UDim2.fromOffset(9 + index * 2, 9 + index * 2),
            Rotation = -45,
            Size = UDim2.fromOffset(16 - index * 5, 1),
        }, grip)
    end
    local wide
    Pointer.Drag(scope, grip, {
        Start = function(input)
            from, wide, moved = input.Position, frame.Size, false
            self.Dragging = true
        end,
        Move = function(input)
            moved = true
            local gap = (input.Position - from) / Surface.Factor(hub)
            local spot = frame.Position
            local area = Surface.Area(hub)
            local factor = Surface.Factor(hub)
            local right, low = area.X - spot.X.Offset - 6, area.Y - spot.Y.Offset - 6
            if hub.Look.OffScreen then
                right, low = area.X - 24, area.Y - 24
            end
            local w = math.clamp(wide.X.Offset + gap.X, least.X, math.max(least.X, right / factor))
            local h = math.clamp(wide.Y.Offset + gap.Y, least.Y, math.max(least.Y, low / factor))
            frame.Size = UDim2.fromOffset(math.round(w), math.round(h))
            self:Arrange()
        end,
        Stop = keep,
    })
end

function Window:Fit()
    local hub, frame = self.Hub, self.Frame
    if not frame or self.Dragging or self.Size ~= Fit.Text then
        return
    end
    local area, factor = Surface.Area(hub), Surface.Factor(hub)
    if Screen.Phone then
        frame.Position = UDim2.new()
        frame.Size = UDim2.fromOffset(math.ceil(area.X / factor), math.ceil(area.Y / factor))
    else
        local place = hub.Look.Place or {}
        local width = math.min(tonumber(place.W) or tonumber(hub.Options.Width) or 820, (area.X - 24) / factor)
        local height = math.min(tonumber(place.H) or tonumber(hub.Options.Height) or 540, (area.Y - 24) / factor)
        width, height = math.floor(math.max(width, least.X)), math.floor(math.max(height, least.Y))
        local x = tonumber(place.X) or (area.X - width * factor) / 2
        local y = tonumber(place.Y) or (area.Y - height * factor) / 2
        if not place.X and hub.Open then
            self.Slip = self.Slip or Menus.Slip(hub, x, y, width * factor, height * factor)
            x, y = x + self.Slip, y + self.Slip
        end
        x, y = self:Hold(x, y, width * factor, height * factor)
        frame.Position, frame.Size = UDim2.fromOffset(math.round(x), math.round(y)), UDim2.fromOffset(width, height)
    end
    self:Arrange()
end

function Window:Arrange()
    local width = self.Frame.Size.X.Offset
    local full = math.max(Fit.Wide(150), 74 + Fit.Wide(86))
    local small = Screen.Phone or width < 600 or width - full < Fit.Wide(250)
    local rail = small and 58 or full
    local head, foot = Fit.Row(52), Fit.Row(Controls.Big() and 48 or 42)
    if self.Hub.Options.Bar == false then
        foot = 0
    end
    if self.Small ~= small then
        self.Small = small
        self:Rail()
    end
    self.Brand.Visible = not small
    self.Bar.Size = UDim2.new(1, -rail, 1, 0)
    local chip = width - rail > Fit.Wide(430)
    self.Chip.Visible = chip and self.Hub.Options.Configs ~= false
    self.Find.Size = UDim2.new(1, chip and -76 - Fit.Wide(150) or -72, 0, Fit.Row(Controls.Big() and 40 or 32))
    self.Side.Size = UDim2.new(0, rail, 1, -head - foot)
    self.Split.Position, self.Split.Size = UDim2.fromOffset(rail, head), UDim2.new(0, 1, 1, -head - foot)
    self.Body.Position, self.Body.Size = UDim2.fromOffset(rail + 1, head), UDim2.new(1, -rail - 1, 1, -head - foot)
    self.Base.Visible = foot > 0
    self.Base.Size = UDim2.new(1, 0, 0, foot)
    self.Lead.Visible = not small or self.Hub.Paused
    self.Lead.Size = UDim2.new(0, small and Fit.Wide(56) or rail - 12, 1, 0)
    self:Status()
    local start = small and (self.Hub.Paused and 24 + Fit.Wide(56) or 12) or rail + 12
    self.Strip.Position, self.Strip.Size = UDim2.fromOffset(start, 1), UDim2.new(1, -start - 26, 1, -1)
    local single = width - rail < Fit.Wide(430)
    if self.Single ~= single then
        self.Single = single
        for _, page in self.Pages do
            for _, pair in page.Pairs do
                self:Columns(pair)
            end
        end
        if self.Results then
            self:Columns(self.Results.Pairs[1])
        end
    end
end

function Window:Columns(pair)
    if not pair then
        return
    end
    local size = self.Single and UDim2.fromScale(1, 0) or UDim2.new(0.5, -6, 0, 0)
    Safe.Put(pair.Layout, "FillDirection", self.Single and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal)
    pair.Left.Size, pair.Right.Size = size, size
end

function Window:Rail()
    if not self.Frame then
        return
    end
    if self.RailScope then
        self.RailScope:Sweep()
    end
    local scope = Scope.new(self.Scope)
    self.RailScope = scope
    self.Buttons = {}
    local hub = self.Hub
    local height = Fit.Row(Controls.Big() and 44 or 36)
    local low = 0
    for index, tab in hub.Tabs do
        if tab.Hidden then
            continue
        end
        local icon = Icons.Find(tab.Icon)
        local button = scope:Make("TextButton", {
            BackgroundTransparency = 1,
            Corner = 6,
            LayoutOrder = index,
            Paint = { BackgroundColor3 = "raise" },
            Size = UDim2.new(1, 0, 0, height),
        }, tab.Last and self.Lower or self.Upper)
        low += tab.Last and height + 2 or 0
        local entry = { Button = button }
        if icon then
            entry.Icon = scope:Make("ImageLabel", {
                AnchorPoint = Vector2.new(self.Small and 0.5 or 0, 0.5),
                Image = icon,
                Paint = { ImageColor3 = "dim" },
                Position = self.Small and UDim2.fromScale(0.5, 0.5) or UDim2.new(0, 10, 0.5, 0),
                Size = UDim2.fromOffset(18, 18),
            }, button)
            entry.IconPaint = scope.Painted[#scope.Painted]
        end
        entry.Label = scope:Make("TextLabel", {
            Paint = { TextColor3 = "dim" },
            Position = UDim2.fromOffset(self.Small and 0 or icon and 38 or 12, 0),
            Size = self.Small and UDim2.fromScale(1, 1) or UDim2.new(1, icon and -64 or -38, 1, 0),
            Text = self.Small and start(tab.Name) or tab.Name,
            TextTruncate = cut,
            TextXAlignment = self.Small and middle or Enum.TextXAlignment.Left,
            Visible = not (self.Small and icon ~= nil),
        }, button)
        entry.LabelPaint = scope.Painted[#scope.Painted]
        entry.Count = scope:Make("TextLabel", {
            AnchorPoint = Vector2.new(1, 0),
            Bold = true,
            Paint = { TextColor3 = "lamp" },
            Position = UDim2.new(1, self.Small and -3 or -10, 0, self.Small and -2 or 0),
            Size = self.Small and UDim2.fromOffset(20, Fit.Row(18)) or UDim2.new(0, 34, 1, 0),
            Text = "",
            TextSize = self.Small and 16 or 19,
            TextXAlignment = Enum.TextXAlignment.Right,
        }, button)
        scope:Connect(button.Activated, function()
            self.Find.Text = ""
            self:Select(tab)
        end)
        hub.Tip.Bind(scope, button, function()
            return self.Small and tab.Name or not entry.Label.TextFits and tab.Name or nil
        end)
        self.Buttons[tab] = entry
    end
    self.Upper.Size = UDim2.new(1, 0, 1, -low - 10)
    self:Pick()
    self:Counts()
end

function Window:Pick()
    for tab, entry in self.Buttons or {} do
        local on = tab == self.Tab and self.Query == ""
        Safe.Put(entry.Button, "BackgroundTransparency", on and 0 or 1)
        Scope.Face(entry.Label, on)
        self.RailScope:Repaint(entry.LabelPaint, "TextColor3", on and "text" or "dim")
        if entry.IconPaint then
            self.RailScope:Repaint(entry.IconPaint, "ImageColor3", on and "text" or "dim")
        end
    end
end

function Window:Counts()
    if not self.Buttons then
        return
    end
    local counts = {}
    for _, item in self.Hub:Active() do
        local tab = item.Place.Tab
        tab = tab.Parent or tab
        counts[tab] = (counts[tab] or 0) + 1
    end
    for tab, entry in self.Buttons do
        entry.Count.Text = tab.Badge or counts[tab] and tostring(counts[tab]) or ""
    end
    for page, button in self.PageScope and self.Names or {} do
        local badge = page ~= self.Tab and page.Badge
        button.Text = Util.Escape(page.Name)
            .. (badge and ('  <b><font color="%s">%s</font></b>'):format(use("theme").Hex("lamp"), Util.Escape(badge)) or "")
    end
end

function Window:Select(tab)
    if hidden(tab) then
        return
    end
    local owner = tab.Parent or tab
    owner.Current = tab.Parent and tab or owner.Current
    self.Tab, self.Guess, self.Back = owner, false, nil
    if self.Query ~= "" then
        self.Query = ""
        if self.Find then
            self.Find.Text = ""
        end
    end
    self:Show()
end

function Window:Show()
    if not self.Frame then
        return
    end
    self:Pick()
    local tab = self.Tab
    local page = tab
    if tab and #tab.Pages > 0 then
        local list = pages(tab)
        page = table.find(list, tab.Current) and tab.Current or list[1] or tab
    end
    if self.Query ~= "" then
        page = nil
    elseif self.Results then
        self.Results.Scope:Sweep()
        self.Results = nil
    end
    if page ~= self.Now or not page then
        self.Now = page
        Popup.Close(self.Hub)
    end
    self:Tabs(page and tab)
    if page and not self.Pages[page] then
        self.Pages[page] = self:Page(page)
    end
    for other, view in self.Pages do
        view.Frame.Visible = other == page
    end
    if page then
        local frame = self.Pages[page].Frame
        frame.Position = UDim2.fromOffset(0, self.Offset or 0)
        frame.Size = UDim2.new(1, 0, 1, -(self.Offset or 0))
        self:Extend(self.Pages[page], page)
    end
end

function Window:Tabs(tab)
    if self.PageScope then
        self.PageScope:Sweep()
        self.PageScope = nil
    end
    self.Offset = 0
    if not tab or #tab.Pages == 0 then
        return
    end
    local scope = Scope.new(self.Scope)
    self.PageScope, self.Names = scope, {}
    local high = Fit.Row(Controls.Big() and 38 or 30)
    self.Offset = high + 8
    local strip = scope:Make("ScrollingFrame", {
        AutomaticCanvasSize = Enum.AutomaticSize.X,
        Position = UDim2.fromOffset(16, 2),
        ScrollBarImageTransparency = 1,
        ScrollBarThickness = 0,
        ScrollingDirection = Enum.ScrollingDirection.X,
        Size = UDim2.new(1, -32, 0, high),
    }, self.Body)
    scope:Make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4) }, strip)
    for index, page in pages(tab) do
        local on = page == self.Now
        local button = scope:Make("TextButton", {
            AutomaticSize = Enum.AutomaticSize.X,
            BackgroundTransparency = on and 0 or 1,
            Bold = on,
            Corner = 6,
            LayoutOrder = index,
            Pad = { 0, 12, 0, 12 },
            Paint = { BackgroundColor3 = "raise", TextColor3 = on and "text" or "dim" },
            RichText = true,
            Size = UDim2.fromScale(0, 1),
        }, strip)
        self.Names[page] = button
        scope:Connect(button.Activated, function()
            tab.Current = page
            self:Show()
        end)
    end
    self:Counts()
end

local function redraw(scope, frame)
    local stamp, busy = 0, false
    local function spot()
        return Safe.Read(frame, "CanvasPosition", Vector2.zero).Y
    end
    local function nudge()
        stamp += 1
        if busy then
            return
        end
        busy = true
        scope:Add(task.spawn(function()
            local seen
            repeat
                seen = stamp
                task.wait(0.05)
            until seen == stamp
            busy = false
            scope.Held[coroutine.running()] = nil
            local room = Safe.Read(frame, "AbsoluteCanvasSize", Vector2.zero).Y - frame.AbsoluteSize.Y
            local at = spot()
            local step = at + 1 <= room and 1 or -1
            if room < 1 or at + step < 0 or not frame.Visible then
                return
            end
            Safe.Put(frame, "CanvasPosition", Vector2.new(0, at + step))
            task.wait()
            if math.abs(spot() - at - step) < 0.5 then
                Safe.Put(frame, "CanvasPosition", Vector2.new(0, at))
            end
        end))
    end
    for _, name in { "AbsoluteCanvasSize", "AbsoluteSize", "Visible" } do
        Safe.Changed(scope, frame, name, nudge)
    end
end

function Window:Page()
    local scope = Scope.new(self.Scope)
    local frame = scope:Make("ScrollingFrame", {
        AutomaticCanvasSize = tall,
        Pad = { 4, 12, 14, 16 },
        Paint = { ScrollBarImageColor3 = "dim" },
        Position = UDim2.fromOffset(0, self.Offset or 0),
        Size = UDim2.new(1, 0, 1, -(self.Offset or 0)),
        VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
    }, self.Body)
    scope:Make("UIListLayout", { Padding = UDim.new(0, 12) }, frame)
    redraw(scope, frame)
    return { Scope = scope, Frame = frame, Pairs = {}, Done = {}, Views = {}, Count = 0, Rows = {} }
end

function Window:Pair(view)
    view.Count += 1
    local scope = view.Scope
    local holder = scope:Make(
        "Frame",
        { AutomaticSize = tall, BackgroundTransparency = 1, LayoutOrder = view.Count, Size = UDim2.fromScale(1, 0) },
        view.Frame
    )
    local pair = { Weight = { 0, 0 } }
    pair.Layout = scope:Make("UIListLayout", { Padding = UDim.new(0, 12) }, holder)
    for index, name in { "Left", "Right" } do
        pair[name] = scope:Make("Frame", { AutomaticSize = tall, BackgroundTransparency = 1, LayoutOrder = index }, holder)
        scope:Make("UIListLayout", { Padding = UDim.new(0, 12) }, pair[name])
    end
    self:Columns(pair)
    table.insert(view.Pairs, pair)
    view.Pair = pair
    return pair
end

function Window:Extend(view, tab)
    for index, section in tab.Sections do
        if not view.Done[section] then
            view.Done[section] = true
            local parent, order
            if section.Side == "top" or section.Side == "full" then
                view.Count += 1
                parent, order = view.Frame, section.Side == "top" and 0 or view.Count
                view.Pair = nil
            else
                local pair = view.Pair or self:Pair(view)
                local side = section.Side
                if not side then
                    side = pair.Weight[1] <= pair.Weight[2] and "left" or "right"
                end
                local column = side == "left" and 1 or 2
                pair.Weight[column] += #section.Items + 2
                parent, order = pair[column == 1 and "Left" or "Right"], index
            end
            table.insert(view.Views, self:Card(view, section, parent, order))
        end
    end
    for _, card in view.Views do
        card.Fill()
    end
end

function Window:Card(view, section, parent, order)
    local hub = self.Hub
    local scope = Scope.new(view.Scope)
    local frame = scope:Make("Frame", {
        AutomaticSize = tall,
        Corner = 8,
        Fade = 0.6,
        LayoutOrder = order,
        Paint = { BackgroundColor3 = "surf" },
        Size = UDim2.fromScale(1, 0),
    })
    scope:Make("UIListLayout", {}, frame)
    local body =
        scope:Make("Frame", { AutomaticSize = tall, BackgroundTransparency = 1, LayoutOrder = 2, Size = UDim2.fromScale(1, 0) }, frame)
    scope:Make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Wraps = true }, body)
    local pad = scope:Make("UIPadding", { PaddingBottom = UDim.new(0, section.Side == "top" and 0 or 7) }, body)
    local head, arrow
    local function make()
        head = scope:Make("TextButton", {
            Active = section.Folds,
            AutomaticSize = tall,
            BackgroundTransparency = 1,
            Bold = true,
            LayoutOrder = 1,
            Pad = { 8, 34, 5, 14 },
            Paint = { TextColor3 = "text" },
            Size = UDim2.new(1, 0, 0, Fit.Row(36)),
            TextSize = 20,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, frame)
        if section.Folds then
            arrow = scope:Make("ImageLabel", {
                AnchorPoint = Vector2.new(1, 0),
                Image = Icons.Find("chevron-down"),
                Paint = { ImageColor3 = "dim" },
                Position = UDim2.new(1, 22, 0, 4),
                Size = UDim2.fromOffset(15, 15),
            }, head)
            scope:Connect(head.Activated, function()
                section:Collapse(not section.Closed)
            end)
        end
    end
    local function titles()
        if section.Title and not head then
            make()
        end
        body.Visible = not section.Closed or not section.Title
        Safe.Put(pad, "PaddingTop", UDim.new(0, (section.Title or section.Side == "top") and 0 or 7))
        if head then
            head.Visible = section.Title ~= nil
            head.Text = section.Title or ""
        end
        if arrow then
            Safe.Put(arrow, "Rotation", section.Closed and -90 or 0)
        end
    end
    hub:Listen("titles", scope, titles)
    titles()
    frame.Parent = parent
    local drawn = 0
    local card = {}
    function card.Fill()
        while drawn < #section.Items do
            drawn += 1
            local index = drawn
            local item = section.Items[index]
            Builder.Push(scope, function()
                view.Rows[item] = Controls.Draw(scope, item, body, index, hub, view.Frame)
            end)
        end
    end
    return card
end

function Window:Grow()
    if not self.Frame then
        return
    end
    if self.Tab and (self.Tab.Hidden or self.Guess and self.Tab == self.Hub.SettingsTab) then
        self.Tab = nil
    end
    if not self.Tab then
        for _, tab in self.Hub.Tabs do
            if not tab.Hidden and (tab ~= self.Hub.SettingsTab or self.Hub.Started) then
                self.Tab, self.Guess = tab, true
                self:Pick()
                break
            end
        end
    end
    if self.Query == "" then
        self:Show()
    end
end

local function score(item, text)
    local options, place = item.Options, item.Place
    local tab = place.Tab
    local name = item.Text:lower()
    local parts = { name, item.Tip or "", place.Title or "", tab.Name, tab.Parent and tab.Parent.Name or "" }
    local extra = (Util.Body(options.Words) or ""):lower()
    table.insert(parts, extra)
    for index, part in parts do
        part = tostring(part):lower()
        parts[index] = part .. "\n" .. part:gsub("%s", "")
    end
    local rest, squeezed = table.concat(parts, "\n"), name:gsub("%s", "")
    local named, worded = true, true
    for word in text:gmatch("%S+") do
        if not name:find(word, 1, true) and not squeezed:find(word, 1, true) then
            named = false
            worded = worded and extra:find(word, 1, true) ~= nil
            local found = rest:find(word, 1, true) ~= nil
            for index = 1, found and 0 or math.min(#(item.Values or {}), 200) do
                local value = item.Values[index]:lower()
                if value:find(word, 1, true) or value:gsub("%s", ""):find(word, 1, true) then
                    found = true
                    break
                end
            end
            if not found then
                return nil
            end
        end
    end
    if not named then
        return worded and 4 or 5
    end
    local whole = text:gsub("%s", "")
    return squeezed == whole and 1 or squeezed:sub(1, #whole) == whole and 2 or 3
end

function Window:Search(text, again)
    if not self.Frame then
        return
    end
    text = text:lower():gsub("^%s+", ""):gsub("%s+$", "")
    if text == self.Query and not again then
        return
    end
    self.Query = text
    if self.Results then
        self.Results.Scope:Sweep()
        self.Results = nil
    end
    self:Show()
    if text == "" then
        return
    end
    local view = self:Page()
    self.Results = view
    local pair = self:Pair(view)
    local groups, order, hits, names = {}, {}, {}, {}
    for index, item in self.Hub.Order do
        local place = item.Place
        if
            place
            and not hidden(place.Tab)
            and item.Kind ~= "custom"
            and item.Text ~= ""
            and item:Visible()
            and not (item.Kind == "key" and (item.Options.Toggles or item.Own))
        then
            local rank = score(item, text)
            if rank then
                table.insert(hits, { Item = item, Rank = rank, Index = index })
            else
                table.insert(names, { Item = item, Index = index })
            end
        end
    end
    local close = #hits == 0
    if close then
        for _, entry in names do
            entry.Rank = Util.Apart(text, entry.Item.Text)
            if entry.Rank then
                table.insert(hits, entry)
            end
        end
    end
    table.sort(hits, function(a, b)
        if a.Rank ~= b.Rank then
            return a.Rank < b.Rank
        end
        return a.Index < b.Index
    end)
    for at = 1, math.min(#hits, close and 5 or 40) do
        local item = hits[at].Item
        local place = item.Place
        if not groups[place] then
            groups[place] = { Hub = self.Hub, Title = place.Title or item.Text, Items = {}, Folds = false, From = place.Tab.Name }
            table.insert(order, groups[place])
        end
        table.insert(groups[place].Items, item)
    end
    for index, group in order do
        group.Title = ("%s, in %s"):format(group.Title, group.From)
        self:Card(view, group, index % 2 == 1 and pair.Left or pair.Right, index).Fill()
    end
    if close then
        local near = #hits > 0
        view.Scope:Make("TextLabel", {
            AutomaticSize = tall,
            LayoutOrder = near and 0 or 2,
            Paint = { TextColor3 = "dim" },
            Size = UDim2.new(1, 0, 0, Fit.Row(near and 36 or 86)),
            Text = near and "Nothing has that name. These are close:" or "No setting matches that. Try a shorter word.",
            TextWrapped = true,
            TextXAlignment = middle,
        }, view.Frame)
    end
end

function Window:Jump(item)
    if not item.Place then
        return
    end
    if hidden(item.Place.Tab) then
        return
    end
    local tab = item.Place.Tab
    local owner = tab.Parent or tab
    owner.Current = tab
    self:Select(tab)
    if item.Place.Closed then
        item.Place:Collapse(false)
    end
    local view = self.Pages[item.Place.Tab]
    if not view then
        return
    end
    Builder.Push(view.Scope, function()
        task.defer(function()
            local row = view.Rows[item]
            if not row or row.Dead or not row.Frame then
                return
            end
            local gap = row.Frame.AbsolutePosition.Y - view.Frame.AbsolutePosition.Y
            Safe.Put(
                view.Frame,
                "CanvasPosition",
                Vector2.new(0, math.max(0, Safe.Read(view.Frame, "CanvasPosition", Vector2.zero).Y + gap - 60))
            )
            Safe.Put(row.Frame, "BackgroundTransparency", 0)
            task.wait(0.35)
            if not row.Dead then
                row:Tween(row.Frame, 0.5, { BackgroundTransparency = 1 })
            end
        end)
    end)
end

function Window:Foot()
    if not self.Frame then
        return
    end
    local hub = self.Hub
    local active, seen = hub:Active(), {}
    for index, item in active do
        seen[item] = true
        local job = self.Jobs[item]
        if not job then
            local scope = Scope.new(self.Scope)
            job = { Scope = scope }
            job.Button = scope:Make("TextButton", {
                AutomaticSize = Enum.AutomaticSize.X,
                Corner = 6,
                Fade = 0.6,
                Pad = { 0, 10, 0, 20 },
                Paint = { BackgroundColor3 = "surf", TextColor3 = "text" },
                RichText = true,
                Size = UDim2.fromOffset(0, Fit.Row(Controls.Big() and 38 or 30)),
            }, self.Strip)
            job.Lamp = Lamp.new(scope, {
                AnchorPoint = Vector2.new(0, 0.5),
                Corner = 2,
                Position = UDim2.new(0, -11, 0.5, 0),
                Size = UDim2.fromOffset(4, 14),
            }, job.Button)
            scope:Connect(job.Button.Activated, function()
                self:Jump(item)
            end)
            hub.Tip.Bind(scope, job.Button, function()
                return item.Status
            end)
            self.Jobs[item] = job
        end
        Safe.Put(job.Button, "LayoutOrder", item.State == "problem" and index - 1000 or index)
        job.Lamp(item.State)
    end
    for item, job in table.clone(self.Jobs) do
        if not seen[item] then
            job.Scope:Sweep()
            self.Jobs[item] = nil
        end
    end
    if self.Halted ~= hub.Paused then
        self.Halted = hub.Paused
        self:Arrange()
    end
    self:Status()
    self:Clock()
end

function Window:Status()
    local active, stuck = self.Hub:Active(), 0
    for _, item in active do
        stuck += item.State == "problem" and 1 or 0
    end
    local text = #active == 0 and "Nothing running" or #active .. " running"
    if self.Hub.Paused then
        text = (#active == 0 or self.Small) and "Paused" or "Paused, " .. text
    end
    if stuck > 0 then
        text ..= (', <b><font color="%s">%d %s you</font></b>'):format(use("theme").Hex("bad"), stuck, stuck == 1 and "needs" or "need")
    end
    self.Lead.Text = text
end

function Window:Clock()
    for item, job in self.Jobs or {} do
        local note = item.Since and Util.Clock(os.clock() - item.Since) or ""
        if item.State == "waiting" or item.State == "problem" then
            note = item.Status and #item.Status <= 24 and item.Status or ""
        end
        job.Button.Text = ('%s  <font color="%s">%s</font>'):format(Util.Escape(item.Text), use("theme").Hex("dim"), Util.Escape(note))
    end
end

return Window
