local Env = use("env")
local Safe = use("safe")

local Screen = { Size = Vector2.new(1280, 720), Ready = false, Phone = false, Listeners = {} }

local least = Vector2.new(320, 240)
local running
local users = 0

local function measure()
    local camera = workspace.CurrentCamera
    local size = camera and Safe.Read(camera, "ViewportSize", Screen.Size)
    if not size or size.X < least.X or size.Y < least.Y then
        return
    end
    local phone = size.Y < 480 or size.X < 620
    local touch = Safe.Read(Env.Input, "TouchEnabled", false) and not Safe.Read(Env.Input, "MouseEnabled", true)
    if Screen.Ready and size == Screen.Size and phone == Screen.Phone and touch == Screen.Touch then
        return
    end
    Screen.Size, Screen.Phone, Screen.Ready = size, phone, true
    Screen.Touch = touch
    for listener in table.clone(Screen.Listeners) do
        task.spawn(listener)
    end
end

function Screen.Start(scope)
    users += 1
    scope:Add(function()
        users -= 1
        if users == 0 then
            running:Sweep()
            running = nil
        end
    end)
    if running then
        measure()
        return
    end
    scope = use("scope").new()
    running = scope
    local link, pending

    local function request()
        if pending then
            return
        end
        pending = true
        task.defer(function()
            pending = false
            if not scope.Dead then
                measure()
            end
        end)
    end

    local function bind()
        if link then
            scope:Remove(link)
            link = nil
        end
        local camera = workspace.CurrentCamera
        if camera then
            link = Safe.Changed(scope, camera, "ViewportSize", request)
        end
        request()
    end

    scope:Connect(workspace:GetPropertyChangedSignal("CurrentCamera"), bind)
    bind()
    measure()
    scope:Add(task.spawn(function()
        while not scope.Dead do
            task.wait(Screen.Ready and 3 or 0.5)
            measure()
        end
    end))
end

function Screen.Watch(scope, listener)
    Screen.Listeners[listener] = true
    scope:Add(function()
        Screen.Listeners[listener] = nil
    end)
end

return Screen
