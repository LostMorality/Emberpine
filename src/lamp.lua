local Safe = use("safe")

local Lamp = {}

local steps = {}
for index = 0, 6 do
    local at = index / 7
    table.insert(steps, NumberSequenceKeypoint.new(at, index % 2))
    table.insert(steps, NumberSequenceKeypoint.new(index == 6 and 1 or at + 1 / 7 - 0.001, index % 2))
end
local dashes = NumberSequence.new(steps)

function Lamp.new(scope, props, parent)
    props.Paint = { BackgroundColor3 = "lamp" }
    props.Visible = false
    local frame = scope:Make("Frame", props)
    local entry = scope.Painted[#scope.Painted]
    local dash
    frame.Parent = parent
    return function(state)
        frame.Visible = state ~= "off"
        scope:Repaint(entry, "BackgroundColor3", state == "problem" and "bad" or "lamp")
        if state == "waiting" and not dash then
            dash = Safe.New("UIGradient")
            Safe.Put(dash, "Rotation", 90)
            Safe.Put(dash, "Transparency", dashes)
            dash.Parent = frame
        end
        if dash then
            Safe.Put(dash, "Enabled", state == "waiting")
        end
    end,
        frame
end

return Lamp
