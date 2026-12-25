local ref = cloneref or function(object)
    return object
end

local function service(name)
    return ref(game:GetService(name))
end

local Env = {
    Players = service("Players"),
    Input = service("UserInputService"),
    Text = service("TextService"),
    Tween = service("TweenService"),
    Http = service("HttpService"),
    Gui = service("GuiService"),
    Run = service("RunService"),
    Teleport = service("TeleportService"),
    Shared = getgenv and getgenv() or _G,
    Files = type(writefile) == "function"
        and type(readfile) == "function"
        and type(isfile) == "function"
        and type(makefolder) == "function"
        and type(isfolder) == "function",
}

Env.Player = Env.Players.LocalPlayer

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
        gui.Parent = Env.Root()
    end)
    if not ok then
        gui.Parent = Env.Player:WaitForChild("PlayerGui")
    end
end

function Env.Name()
    return Env.Http:GenerateGUID(false):gsub("%-", ""):sub(1, math.random(9, 16))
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
    return ok and focused == true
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
