local Util = {}

function Util.Escape(text)
    return (tostring(text):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

function Util.Commas(value)
    local sign, whole, rest = tostring(value):match("^(%-?)(%d+)(.*)$")
    if not whole then
        return tostring(value)
    end
    whole = whole:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
    return sign .. whole .. rest
end

local suffixes = { "k", "M", "B", "T", "Qa", "Qi" }

function Util.Short(value)
    value = tonumber(value)
    if not value then
        return "0"
    end
    local size, index = math.abs(value), 0
    while size >= 999.95 and index < #suffixes do
        size /= 1000
        index += 1
    end
    if index == 0 then
        return (("%.1f"):format(value):gsub("%.0$", ""))
    end
    return (value < 0 and "-" or "") .. ("%.1f"):format(size):gsub("%.0$", "") .. suffixes[index]
end

function Util.Time(seconds)
    seconds = math.max(0, math.floor(tonumber(seconds) or 0))
    if seconds < 60 then
        return seconds .. "s"
    elseif seconds < 3600 then
        return seconds // 60 .. "m"
    elseif seconds < 86400 then
        local minutes = seconds % 3600 // 60
        return seconds // 3600 .. "h" .. (minutes > 0 and " " .. minutes .. "m" or "")
    end
    local hours = seconds % 86400 // 3600
    return seconds // 86400 .. "d" .. (hours > 0 and " " .. hours .. "h" or "")
end

function Util.Clock(seconds)
    seconds = math.max(0, math.floor(seconds))
    return ("%02d:%02d:%02d"):format(seconds // 3600, seconds % 3600 // 60, seconds % 60)
end

function Util.Stamp()
    return (os.date("%I:%M %p"):gsub("^0", ""))
end

function Util.FileName(text)
    text = tostring(text):gsub("[^%w%-_ ]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    return text:sub(1, 32)
end

function Util.Names(source)
    local ok, found = pcall(source)
    if not ok then
        return nil, found
    end
    if type(found) ~= "table" then
        return nil, "the Values function has to return a list"
    end
    local list = {}
    for _, value in found do
        table.insert(list, tostring(value))
    end
    return list
end

function Util.Body(value)
    if type(value) == "table" then
        local lines = {}
        for _, line in value do
            table.insert(lines, tostring(line))
        end
        return table.concat(lines, "\n")
    end
    return value ~= nil and tostring(value) or nil
end

function Util.Valid(value)
    if type(value) == "table" then
        for _, entry in value do
            if not Util.Valid(entry) then
                return false
            end
        end
        return true
    end
    return type(value) ~= "string" or utf8.len(value) ~= nil
end

function Util.Mend(text)
    if utf8.len(text) then
        return text
    end
    local parts, at = {}, 1
    while at <= #text do
        local ok, bad = utf8.len(text, at)
        if ok then
            table.insert(parts, text:sub(at))
            break
        end
        table.insert(parts, text:sub(at, bad - 1))
        at = bad + 1
    end
    return table.concat(parts)
end

function Util.Mark(text)
    local sum = 5381
    for index = 1, #text do
        sum = (sum * 33 + text:byte(index)) % 4294967296
    end
    return ("%08x"):format(sum)
end

local function wrap(tag)
    return function(inner, stars)
        inner ..= stars or ""
        if inner:gsub("<(%a+)>.-</%1>", ""):find("<", 1, true) then
            return nil
        end
        return ("<%s>%s</%s>"):format(tag, inner, tag)
    end
end

local function bold(inner, stars)
    inner = (inner .. stars):gsub("%*(.-)%*", wrap("i"))
    return "<b>" .. inner .. "</b>"
end

local function spans(text)
    local codes = {}
    text = text:gsub("`(.-)`", function(code)
        table.insert(codes, code)
        return "\1" .. #codes .. "\2"
    end)
    text = text:gsub("%*%*%*(.-)%*%*%*", "<b><i>%1</i></b>")
    text = text:gsub("%*%*(.-)(%**)%*%*", bold)
    text = text:gsub("%*(.-)%*", wrap("i"))
    text = text:gsub("~~(.-)~~", wrap("s"))
    text = text:gsub("\1(%d+)\2", function(index)
        return '<font size="14" family="rbxasset://fonts/families/RobotoMono.json">' .. codes[tonumber(index)] .. "</font>"
    end)
    return text
end

function Util.Markdown(source)
    local lines = {}
    for line in (source .. "\n"):gmatch("(.-)\n") do
        line = Util.Escape(line)
        local title = line:match("^#+%s+(.+)$")
        local bullet = line:match("^%s*[%-%*]%s+(.+)$")
        if title then
            table.insert(lines, '<font size="20"><b>' .. spans(title) .. "</b></font>")
        elseif bullet then
            table.insert(lines, "  •  " .. spans(bullet))
        else
            table.insert(lines, (spans(line)))
        end
    end
    while lines[#lines] == "" do
        table.remove(lines)
    end
    return table.concat(lines, "\n")
end

function Util.Closest(word, choices)
    local best, score
    word = tostring(word):lower()
    for _, choice in choices do
        local other = tostring(choice):lower()
        local row = {}
        for column = 0, #other do
            row[column] = column
        end
        for i = 1, #word do
            local corner = row[0]
            row[0] = i
            for column = 1, #other do
                local above = row[column]
                local cost = word:byte(i) == other:byte(column) and 0 or 1
                row[column] = math.min(above + 1, row[column - 1] + 1, corner + cost)
                corner = above
            end
        end
        if not score or row[#other] < score then
            best, score = choice, row[#other]
        end
    end
    if score and score <= math.max(2, #word // 3) then
        return best
    end
    return nil
end

return Util
