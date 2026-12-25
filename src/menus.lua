local Env = use("env")
local Surface = use("surface")

local Menus = {}

local version, base, step = 1, 900, 32

local function store()
    local shared = Env.Shared.EmberpineMenus
    if shared == nil then
        shared = { Version = version, Count = 0, List = {} }
        Env.Shared.EmberpineMenus = shared
    end
    if type(shared) == "table" and shared.Version == version and type(shared.List) == "table" and type(shared.Count) == "number" then
        return shared
    end
    return nil
end

local function ask(entry, name, ...)
    local ok, result = pcall(entry[name], ...)
    return ok and result or nil
end

local function inside(area, x, y)
    return area ~= nil and x >= area.X and y >= area.Y and x <= area.X + area.W and y <= area.Y + area.H
end

local function layers(shared)
    for index, entry in shared.List do
        ask(entry, "Layer", base + index - 1)
    end
end

function Menus.Front(hub)
    local shared, mine = store(), hub.Entry
    local at = shared and mine and table.find(shared.List, mine)
    if at and at < #shared.List then
        table.insert(shared.List, table.remove(shared.List, at))
        layers(shared)
    end
end

local function clicked(hub, input)
    local shared = store()
    local at = shared and table.find(shared.List, hub.Entry)
    if not at then
        return
    end
    local origin = hub.Gui.AbsolutePosition
    local x, y = input.Position.X - origin.X, input.Position.Y - origin.Y
    if not inside(hub.Entry.Window(), x, y) then
        return
    end
    for index = at + 1, #shared.List do
        if ask(shared.List[index], "Covers", x, y) then
            return
        end
    end
    Menus.Front(hub)
end

local function shape(hub, frame)
    if hub.Closed or not frame or not frame.Visible then
        return nil
    end
    local spot, size = Surface.Spot(hub, frame)
    return { X = spot.X, Y = spot.Y, W = size.X, H = size.Y }
end

function Menus.Shifted(hub)
    local shared = store()
    for _, entry in shared and hub.Entry and table.clone(shared.List) or {} do
        if entry.Index > hub.Entry.Index then
            ask(entry, "Moved")
        end
    end
end

function Menus.Attach(hub)
    local shared = store()
    if not shared then
        return
    end
    shared.Count += 1
    hub.Entry = {
        Covers = function(x, y)
            return not hub.Closed
                and (hub.Popup ~= nil or (hub.Cards or 0) > 0 or inside(hub.Entry.Window(), x, y) or inside(hub.Entry.List(), x, y))
        end,
        Index = shared.Count,
        Layer = function(order)
            hub.Gui.DisplayOrder = order
        end,
        List = function()
            return shape(hub, hub.Dock and hub.Dock.Frame)
        end,
        Moved = function()
            if not hub.Closed then
                hub.Dock:Place()
            end
        end,
        Window = function()
            return shape(hub, hub.Window and hub.Window.Frame)
        end,
    }
    table.insert(shared.List, hub.Entry)
    layers(shared)
    hub.Scope:Add(function()
        local at = table.find(shared.List, hub.Entry)
        if at then
            table.remove(shared.List, at)
        end
        layers(shared)
        Menus.Shifted(hub)
    end)
    hub.Scope:Connect(Env.Input.InputBegan, function(input)
        local kind = input.UserInputType
        if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
            clicked(hub, input)
        end
    end)
end

local function others(hub, name, early)
    local shared, list = store(), {}
    for _, entry in shared and hub.Entry and shared.List or {} do
        if entry ~= hub.Entry and (not early or entry.Index < hub.Entry.Index) then
            local area = ask(entry, name)
            if area then
                table.insert(list, area)
            end
        end
    end
    return list
end

function Menus.Slip(hub, x, y, width, height)
    local list = others(hub, "Window")
    for turn = 0, 10 do
        local atX, atY = Surface.Clamp(hub, x + turn * step, y + turn * step, width, height)
        local free = true
        for _, area in list do
            if math.abs(area.X - atX) < step - 8 and math.abs(area.Y - atY) < step - 8 then
                free = false
                break
            end
        end
        if free then
            return turn * step
        end
    end
    return 0
end

function Menus.Stack(hub, x, y, width, height)
    local list, room = others(hub, "List", true), Surface.Area(hub)
    local function free(atX, atY)
        if atX < 6 or atY < 6 or atX + width > room.X - 6 or atY + height > room.Y - 6 then
            return false
        end
        for _, area in list do
            if atX < area.X + area.W and area.X < atX + width and atY < area.Y + area.H and area.Y < atY + height then
                return false
            end
        end
        return true
    end
    if #list == 0 or free(x, y) then
        return x, y
    end
    for _, area in list do
        if free(x, area.Y + area.H + 6) then
            return x, area.Y + area.H + 6
        end
    end
    for _, area in list do
        if free(x, area.Y - height - 6) then
            return x, area.Y - height - 6
        end
    end
    for _, area in list do
        if free(area.X - width - 6, y) then
            return area.X - width - 6, y
        end
    end
    return x, y
end

return Menus
