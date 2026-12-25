local Item = use("item")
local Util = use("util")
local Live = use("live")

local Shows = {}

local function list(value, message)
    if type(value) ~= "table" then
        error("Emberpine: " .. message, 3)
    end
end

local function class(kind)
    local made = setmetatable({}, { __index = Item })
    made.__index = made
    Shows[kind] = made
    return made
end

local Label = class("label")

function Label:Set(text)
    if type(text) == "function" then
        Live.Put(self, "Text", "Label", text, function(value)
            Item.SetText(self, value == nil and "" or value)
        end)
        return
    end
    Live.Drop(self, "Text")
    Item.SetText(self, text)
end

Label.SetText = Label.Set

local Paragraph = class("paragraph")

local function body(self, value)
    self.Options.Body = Util.Body(value) or ""
    self:Refresh()
end

function Paragraph:Set(value)
    if type(value) == "function" then
        Live.Put(self, "Body", tostring(self.Options.Title or "Paragraph"), value, function(found)
            if self.Options.Body ~= (Util.Body(found) or "") then
                body(self, found)
            end
        end)
        return
    end
    Live.Drop(self, "Body")
    body(self, value)
end

Paragraph.SetText = Paragraph.Set

local Code = class("code")
Code.Set, Code.SetText = body, body

local Progress = class("progress")

function Progress:Set(value, note)
    value = tonumber(value) or 0
    self.Amount = value == value and value or 0
    self.Status = note
    self:Refresh()
end

function Progress:SetMax(value)
    self.Options.Max = tonumber(value) or 100
    self:Refresh()
end

local Graph = class("graph")

local function point(value)
    value = tonumber(value) or 0
    return math.abs(value) < math.huge and value or 0
end

function Graph:Add(value)
    self.Points = self.Points or {}
    table.insert(self.Points, point(value))
    if #self.Points > (self.Options.Points or 40) then
        table.remove(self.Points, 1)
    end
    self:Refresh()
end

function Graph:Set(points)
    list(points, "a graph's Set needs a list of numbers")
    self.Points = {}
    for index = math.max(1, #points - (self.Options.Points or 40) + 1), #points do
        table.insert(self.Points, point(points[index]))
    end
    self:Refresh()
end

function Graph:Clear()
    self:Set({})
end

local Stats = class("stats")

local function cell(self, name, value)
    if type(value) ~= "function" then
        Live.Drop(self, name)
        return tostring(value)
    end
    Live.Put(self, name, tostring(name), value, function(found)
        found = found ~= nil and tostring(found) or nil
        if self.Cells[name] ~= found then
            self.Cells[name] = found
            self:Refresh()
        end
    end)
    return self.Cells[name]
end

function Stats:Set(name, value)
    self.Cells = self.Cells or {}
    if type(name) == "table" then
        for key, entry in name do
            self.Cells[key] = cell(self, key, entry)
        end
    else
        if not table.find(self.Options.Names, name) then
            local near = Util.Closest(name, self.Options.Names)
            error(("Emberpine: these stats have no %q.%s"):format(tostring(name), near and (" Did you mean %q?"):format(near) or ""), 2)
        end
        value = cell(self, name, value)
        if self.Cells[name] == value then
            return
        end
        self.Cells[name] = value
    end
    self:Refresh()
end

local Table = class("table")

function Table:Set(rows)
    list(rows, 'a table needs a list of rows, like { { "Hard", 17.9 } }')
    self.Lines = rows
    self:Refresh()
end

Table.SetRows = Table.Set

function Table:Highlight(first, note)
    self.Best, self.Note = first, note
    self:Refresh()
end

local List = class("list")

function List:Add(text, side)
    self.Lines = self.Lines or {}
    table.insert(self.Lines, 1, { tostring(text), side and tostring(side) or Util.Stamp() })
    while #self.Lines > math.max(60, self.Options.Rows or 0) do
        table.remove(self.Lines)
    end
    self:Refresh()
end

function List:Set(lines)
    list(lines, "a list's Set needs a list of lines")
    self.Lines = {}
    for _, line in lines do
        table.insert(self.Lines, type(line) == "table" and line or { tostring(line), "" })
    end
    self:Refresh()
end

function List:Clear()
    self.Lines = {}
    self:Refresh()
end

local Image = class("image")

function Image:Set(image)
    self.Options.Image = image
    self:Refresh()
end

local Viewport = class("viewport")

function Viewport:Set(object)
    self.Options.Object = object
    self:Refresh()
end

return Shows
