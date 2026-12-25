local Env = use("env")
local Safe = use("safe")
local Screen = use("screen")

local Report = {}

local function say(run)
    local ok, first, second = pcall(run)
    if not ok or first == nil or first == "" then
        return "unknown"
    end
    return tostring(first) .. (second ~= nil and second ~= "" and " " .. tostring(second) or "")
end

local function missing()
    local list = {}
    for _, entry in
        {
            { "cloneref", cloneref },
            { "delfile", delfile },
            { "getgenv", getgenv },
            { "gethui", gethui },
            { "isfile", isfile },
            { "isfolder", isfolder },
            { "listfiles", listfiles },
            { "makefolder", makefolder },
            { "queue_on_teleport", Env.Queue() },
            { "readfile", readfile },
            { "setclipboard", setclipboard or toclipboard },
            { "writefile", writefile },
        }
    do
        if type(entry[2]) ~= "function" then
            table.insert(list, entry[1])
        end
    end
    for name, key in { GuiService = "Gui", HttpService = "Http", TeleportService = "Teleport", TweenService = "Tween" } do
        if not Env[key] then
            table.insert(list, name)
        end
    end
    if not Font or not use("scope").Regular then
        table.insert(list, "Font")
    end
    table.sort(list)
    return list
end

local function joined(list)
    return #list > 0 and table.concat(list, ", ") or "nothing"
end

local function hide(text, word, stand)
    word = tostring(word or "")
    if word == "" then
        return text
    end
    local pattern = word:gsub("%p", "%%%0")
    pattern = (word:match("^[%w_]") and "%f[%w_]" or "") .. pattern .. (word:match("[%w_]$") and "%f[^%w_]" or "")
    return (text:gsub(pattern, stand))
end

function Report.Clean(text)
    text = text:gsub("%f[%a]%a:[\\/][^\n:\"'*?<>|]*[\\/]", ""):gsub("/Users/[^/\n]+/", "/"):gsub("/home/[^/\n]+/", "/")
    pcall(function()
        text = hide(text, game.JobId, "server")
    end)
    pcall(function()
        for _, player in Env.Players:GetPlayers() do
            if player ~= Env.Player then
                text = hide(text, player.Name, "someone")
            end
        end
    end)
    local me = Env.Player
    if me then
        for _, key in { "Name", "DisplayName", "UserId" } do
            local word = Safe.Read(me, key, "")
            if key ~= "UserId" or #tostring(word) > 3 then
                text = hide(text, word, "player")
            end
        end
    end
    return text
end

function Report.Text(hub)
    local lines = {
        "Emberpine @@VERSION@@",
        "Script: " .. Report.Clean(hub.Title),
        "Executor: " .. say(function()
            return (identifyexecutor or getexecutorname)()
        end),
        "Roblox: " .. say(function()
            return version()
        end),
        "Device: " .. (Screen.Touch and "phone" or "PC"),
        "Missing: " .. joined(missing()),
        "Skipped: " .. joined(Safe.Skipped),
        "",
        #hub.Logs > 0 and Report.Clean(table.concat(hub.Logs, "\n")) or "The log is empty",
    }
    return table.concat(lines, "\n")
end

return Report
