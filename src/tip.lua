local Env = use("env")
local Scope = use("scope")
local Surface = use("surface")
local Safe = use("safe")
local Fit = use("fit")

local Tip = {}

function Tip.Attach(hub)
    local tip = { Hub = hub }
    hub.Tip = tip
    function tip.Hide(owner)
        if owner and tip.Owner ~= owner then
            return
        end
        tip.Owner = nil
        if tip.Timer then
            pcall(task.cancel, tip.Timer)
            tip.Timer = nil
        end
        if tip.Scope then
            tip.Scope:Sweep()
            tip.Scope = nil
        end
    end
    function tip.Show(object, text)
        local scope = Scope.new(hub.Scope)
        tip.Scope = scope
        local label = scope:Make("TextLabel", {
            Name = "Tip",
            AutomaticSize = Enum.AutomaticSize.XY,
            BackgroundTransparency = 0,
            Corner = 6,
            Pad = { 5, 10, 6, 10 },
            Paint = { BackgroundColor3 = "text", TextColor3 = "bg" },
            Text = text,
            TextSize = 18,
            TextWrapped = true,
            ZIndex = 90,
        })
        local limit = Safe.New("UISizeConstraint")
        Safe.Put(limit, "MaxSize", Vector2.new(math.min(Fit.Wide(260), Surface.Area(hub).X / Surface.Factor(hub) - 12), math.huge))
        limit.Parent = label
        Surface.Scale(hub, scope, label)
        label.Visible = false
        label.Parent = hub.Gui
        scope:Add(task.spawn(function()
            while not scope.Dead do
                task.wait(0.2)
                if not scope.Dead and not Surface.Shown(hub, object) then
                    task.defer(tip.Hide, object)
                    return
                end
            end
        end))
        task.defer(function()
            if scope.Dead then
                return
            end
            local spot, size = Surface.Spot(hub, object)
            local own = label.AbsoluteSize
            local y = spot.Y + size.Y + 6
            if y + own.Y > Surface.Area(hub).Y - 6 then
                y = spot.Y - own.Y - 6
            end
            local x
            x, y = Surface.Clamp(hub, spot.X + 12, y, own.X, own.Y)
            label.Position = UDim2.fromOffset(x, y)
            label.Visible = true
        end)
    end
    function tip.Bind(scope, object, read)
        local function begin(delay)
            tip.Hide()
            if not hub.Look.Tips then
                return
            end
            tip.Owner = object
            tip.Timer = task.delay(delay, function()
                tip.Timer = nil
                local text = read()
                if text and text ~= "" and tip.Owner == object and Surface.Shown(hub, object) then
                    tip.Show(object, tostring(text))
                end
            end)
        end
        scope:Connect(object.MouseEnter, function()
            if Safe.Read(Env.Input, "MouseEnabled", true) then
                begin(0.35)
            end
        end)
        scope:Connect(object.MouseLeave, function()
            tip.Hide(object)
        end)
        scope:Connect(object.InputBegan, function(input)
            if input.UserInputType == Enum.UserInputType.Touch then
                begin(0.5)
            end
        end)
        scope:Connect(object.InputEnded, function(input)
            if input.UserInputType == Enum.UserInputType.Touch then
                tip.Hide(object)
            end
        end)
        scope:Add(function()
            tip.Hide(object)
        end)
    end
end

return Tip
