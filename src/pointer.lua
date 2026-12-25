local Env = use("env")

local Pointer = { Owner = nil }

local press = {
    [Enum.UserInputType.MouseButton1] = true,
    [Enum.UserInputType.Touch] = true,
}

function Pointer.Drag(scope, object, handlers)
    scope:Connect(object.InputBegan, function(input)
        if not press[input.UserInputType] or Pointer.Owner or input.UserInputState == Enum.UserInputState.Change then
            return
        end
        local touch = input.UserInputType == Enum.UserInputType.Touch
        local owner = {}
        Pointer.Owner = owner
        if handlers.Start then
            local ok, accepted = pcall(handlers.Start, input)
            if not ok or accepted == false then
                Pointer.Owner = nil
                if not ok then
                    warn("Emberpine: " .. tostring(accepted))
                end
                return
            end
        end
        local moved, ended, left

        local function finish(lost)
            if Pointer.Owner ~= owner then
                return
            end
            Pointer.Owner = nil
            scope:Remove(moved)
            scope:Remove(ended)
            scope:Remove(left)
            scope:Remove(finish)
            if handlers.Stop then
                handlers.Stop(lost == true)
            end
        end

        scope:Add(finish)
        moved = scope:Connect(Env.Input.InputChanged, function(change)
            if (touch and change == input) or (not touch and change.UserInputType == Enum.UserInputType.MouseMovement) then
                handlers.Move(change)
            end
        end)
        ended = scope:Connect(Env.Input.InputEnded, function(change)
            if change == input or (not touch and change.UserInputType == input.UserInputType) then
                finish()
            end
        end)
        left = scope:Connect(Env.Input.WindowFocusReleased, function()
            finish(true)
        end)
    end)
end

return Pointer
