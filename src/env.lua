local names = {
    Players = "Players",
    Input = "UserInputService",
    Text = "TextService",
    Tween = "TweenService",
    Http = "HttpService",
    Gui = "GuiService",
    Run = "RunService",
    Teleport = "TeleportService",
}

local function service(name)
    local ok, found = pcall(function()
        return game:GetService(name)
    end)
    if not ok or not found then
        return nil
    end
    local copied, copy = pcall(function()
        return cloneref(found)
    end)
    return copied and typeof(copy) == typeof(found) and copy or found
end

local Env = setmetatable({}, {
    __index = function(self, key)
        local value
        if names[key] then
            value = service(names[key]) or false
        elseif key == "Player" then
            value = self.Players and self.Players.LocalPlayer or nil
        elseif key == "Files" then
            value = type(writefile) == "function"
                and type(readfile) == "function"
                and type(isfile) == "function"
                and type(makefolder) == "function"
                and self.Http ~= false
        elseif key == "Shared" then
            local ok, shared = pcall(function()
                return getgenv()
            end)
            value = ok and type(shared) == "table" and shared or type(_G) == "table" and not table.isfrozen(_G) and _G or {}
        end
        if value ~= nil then
            rawset(self, key, value)
        end
        return value
    end,
})

Env.Service = service

function Env.Root()
    local ok, holder = pcall(function()
        return gethui()
    end)
    if ok and holder then
        return holder
    end
    return service("CoreGui")
end

function Env.Place(gui)
    local ok = pcall(function()
        gui.Parent = assert(Env.Root(), "no place for the menu")
    end)
    if not ok then
        gui.Parent = Env.Player:WaitForChild("PlayerGui")
    end
end

function Env.Name()
    local made = {}
    for index = 1, math.random(9, 16) do
        made[index] = ("%x"):format(math.random(0, 15))
    end
    return table.concat(made)
end

function Env.Copy(text)
    local put = setclipboard or toclipboard
    if not put then
        return false
    end
    return (pcall(put, text))
end

function Env.Queue()
    return queue_on_teleport or queueonteleport or syn and syn.queue_on_teleport
end

local chat
function Env.Chatting()
    local ok, focused = pcall(function()
        chat = chat or service("TextChatService"):FindFirstChildOfClass("ChatInputBarConfiguration")
        return chat.IsFocused
    end)
    if not ok or focused ~= true then
        return false
    end
    local seen, typing = pcall(function()
        local found
        for _, box in service("CoreGui"):FindFirstChild("ExperienceChat"):GetDescendants() do
            if box:IsA("TextBox") then
                found = true
                if box:IsFocused() then
                    return true
                end
            end
        end
        return not found
    end)
    return not seen or typing
end

function Env.Folder(path)
    local ok, found = pcall(function()
        return isfolder(path)
    end)
    if ok and found == true then
        return true
    end
    return (pcall(makefolder, path)) or not ok
end

function Env.Has(path)
    local ok, found = pcall(isfile, path)
    if not ok then
        return (pcall(readfile, path))
    end
    return found == true
end

function Env.Encode(value)
    return Env.Http:JSONEncode(value)
end

function Env.Decode(text)
    local ok, value = pcall(Env.Http.JSONDecode, Env.Http, text)
    if ok and type(value) == "table" then
        return value
    end
    return nil
end

return Env
