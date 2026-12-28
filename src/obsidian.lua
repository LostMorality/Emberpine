local Controls = use("controls")
local Fit = use("fit")
local Env = use("env")
local Hub = use("hub")
local Icons = use("icons")
local Pointer = use("pointer")
local Safe = use("safe")
local Scope = use("scope")
local Section = use("section")
local Surface = use("surface")
local Theme = use("theme")
local Toast = use("toast")
local Util = use("util")
local Level = use("level")

local Obsidian = {}

local function nothing() end

local function quiet(names, target)
    for name in names:gmatch("%a+") do
        target[name] = nothing
    end
end

local function trim(text)
    return text:match("^%s*(.-)%s*$")
end

local function plain(text)
    text = tostring(text):gsub("<[/%a!][^<>]*>", "")
    return (text:gsub("&lt;", "<"):gsub("&gt;", ">"):gsub("&quot;", '"'):gsub("&apos;", "'"):gsub("&amp;", "&"))
end

local function named(...)
    for index = 1, select("#", ...) do
        local text = select(index, ...)
        if text ~= nil and tostring(text) ~= "" then
            return tostring(text)
        end
    end
    return " "
end

local function drop(list, thing)
    local at = table.find(list, thing)
    if at then
        table.remove(list, at)
    end
end

local function count(list)
    local total = 0
    for _ in list do
        total += 1
    end
    return total
end

local function cut(text, most)
    if #text <= most then
        return text
    end
    text = text:sub(1, most)
    for _ = 1, 3 do
        if utf8.len(text) then
            break
        end
        text = text:sub(1, -2)
    end
    return text
end

local function set(object, property, value)
    pcall(function()
        object[property] = value
    end)
end

local mouse = { MB1 = "MouseButton1", MB2 = "MouseButton2", MB3 = "MouseButton3" }
local fromMouse = { MouseButton1 = "MB1", MouseButton2 = "MB2", MouseButton3 = "MB3" }
local extras = {
    LAlt = "LeftAlt",
    RAlt = "RightAlt",
    LCtrl = "LeftControl",
    RCtrl = "RightControl",
    LShift = "LeftShift",
    RShift = "RightShift",
    Tab = "Tab",
    CapsLock = "CapsLock",
}
local modes = { "Always", "Toggle", "Hold" }
local fromExtra = {}
for short, name in extras do
    fromExtra[name] = short
end

local function keyCode(name)
    if type(name) ~= "string" or name == "" or name == "None" or name == "Unknown" then
        return nil
    end
    if mouse[name] then
        return Enum.UserInputType[mouse[name]]
    end
    local ok, code = pcall(function()
        return Enum.KeyCode[name]
    end)
    return ok and code or nil
end

local function keyName(value, bad)
    if typeof(value) == "EnumItem" then
        value = value.Name
    end
    if value == nil or value == "" or value == "None" then
        return "None"
    end
    value = fromMouse[value] or value
    return keyCode(value) and value or bad or "None"
end

local function modifiers(list)
    local good = {}
    for _, name in type(list) == "table" and list or {} do
        if typeof(name) == "EnumItem" then
            name = fromExtra[name.Name]
        end
        if extras[name] and not table.find(good, name) then
            table.insert(good, name)
        end
    end
    return good
end

local function inputName(input)
    local kind = input.UserInputType
    if kind == Enum.UserInputType.Keyboard then
        return input.KeyCode.Name
    end
    return fromMouse[kind.Name]
end

local function array(list)
    for key in list do
        if type(key) ~= "number" or key < 1 or key % 1 ~= 0 then
            return false
        end
    end
    return true
end

local function title(value)
    if typeof(value) == "Instance" or type(value) == "table" and type(value.Name) == "string" then
        return value.Name
    end
    return tostring(value)
end

local function divider(value)
    return type(value) == "table" and value.DropdownDivider == true
end

local parts = {
    Base = "TextButton",
    BoxHolder = "Frame",
    Button = "TextButton",
    Container = "Frame",
    Holder = "Frame",
    Label = "TextLabel",
    TextLabel = "TextLabel",
}

local function part(owner, name)
    if not parts[name] or rawget(owner, "Destroyed") then
        return nil
    end
    local object = Instance.new(parts[name])
    rawset(owner, name, object)
    return object
end

local made = 0
local function fresh()
    made += 1
    return "Obsidian" .. made
end

local gone = { Kind = "gone", Text = "", Options = {} }

local function views(hub)
    local list = { hub.Window.Results }
    for _, view in hub.Window.Pages do
        table.insert(list, view)
    end
    for dialog in hub.Boxes or {} do
        table.insert(list, dialog)
    end
    return list
end

local function discard(item)
    local hub = item.Hub
    item.Shown = false
    drop(hub.Order, item)
    if hub.Items[item.Id] == item then
        hub.Items[item.Id] = nil
    end
    local at = table.find(item.Place.Items, item)
    if at then
        item.Place.Items[at] = gone
    end
    for _, view in views(hub) do
        if view.Rows[item] then
            view.Rows[item]:Sweep()
            view.Rows[item] = nil
        end
    end
    hub:Signal("marks")
end

local Element = {}

function Element:Forget()
    if self.Type == "Toggle" and self.Item and self.Item.Rest and not self.Hub.Pausing then
        self.Item.Rest = nil
    end
end

function Element:Seen()
    if not self.Wants then
        return false
    end
    if self.Owner then
        return self.Owner:Seen()
    end
    if self.Main then
        return self.Main:Seen()
    end
    return self.Group:Seen()
end

function Element:Muted()
    return self.Disabled or self.Owner ~= nil and self.Owner.Disabled
end

function Element:Stuck()
    if self.Disabled then
        return true
    end
    if self.Owner then
        return self.Owner:Stuck()
    end
    return self.Group:Stuck()
end

function Element:Settle()
    if self.Item then
        self.Item:Show(self:Seen() and not (self.Type == "Label" and #self.Addons > 0))
    end
    for _, addon in self.Addons do
        addon:Settle()
    end
    if self.Settings then
        self.Settings:Settle()
    end
    if self.SubButton then
        self.SubButton:Settle()
    end
end

function Element:Freeze()
    if self.Item then
        local stuck = self:Stuck()
        self.Item:SetTip(self.Tooltip or self.Hint)
        self.Item:Lock(stuck and named(self.DisabledTooltip and plain(self.DisabledTooltip), "Locked") or nil)
    end
    for _, addon in self.Addons do
        addon:Freeze()
    end
    if self.Settings then
        self.Settings:Freeze()
    end
end

function Element:SetText(text)
    self.Text = text
    if self.Type == "Label" then
        self.Item:SetText(text or "")
        for _, addon in self.Addons do
            addon.Item:SetText(named(plain(text or ""), addon.Title, addon.Idx))
        end
    elseif self.Type ~= "KeyPicker" or self.Owner.Type ~= "Label" then
        self.Item:SetText(named(plain(text or "")))
    end
end

function Element:SetVisible(shown)
    self.Wants = shown ~= false
    self:Settle()
end

function Element:SetDisabled(disabled)
    self.Blocked = disabled == true
    self:Freeze()
    for _, addon in self.Addons do
        if addon.Late and not self.Disabled then
            addon.Late = nil
            addon:Update()
        end
    end
    if self.Type == "Toggle" or self.Type == "Dropdown" then
        self.Library:UpdateDependencyBoxes()
    end
end

function Element:SetTooltip(text, disabled)
    self.Tooltip, self.DisabledTooltip = text, disabled or self.DisabledTooltip
    self:Freeze()
end

function Element:OnChanged(listener)
    self.Changed = listener
end

function Element:OnClick(listener)
    self.Clicked = listener
end

function Element:RunChanged()
    if self:Muted() then
        return
    end
    local library = self.Library
    if self.Type == "KeyPicker" then
        local codes = {}
        for _, name in self.Modifiers do
            table.insert(codes, Enum.KeyCode[extras[name]])
        end
        library:SafeCallback(self.ChangedCallback, keyCode(self.Now), codes)
        library:SafeCallback(self.Changed, keyCode(self.Now), codes)
        return
    end
    library:SafeCallback(self.Callback, self.Now)
    library:SafeCallback(self.Changed, self.Now)
end

local draws = {}

function draws.Toggle(self, item)
    item.Value = self.Now and true or false
    item:Drive()
end

function draws.Slider(self, item)
    local options = item.Options
    options.Min, options.Max = self.Min, self.Max > self.Min and self.Max or self.Min + 1
    item.Value = math.clamp(self.Now, options.Min, options.Max)
end

function draws.Input(self, item)
    item.Value = tostring(self.Now)
end

function draws.ColorPicker(self, item)
    local hue, sat, vib = self.Now:ToHSV()
    if self.Hue ~= hue or self.Sat ~= sat or self.Vib ~= vib then
        self.Now = Color3.fromHSV(self.Hue, self.Sat, self.Vib)
    end
    item.Value = self.Now
    if item.Options.Alpha then
        item.Alpha = 1 - math.clamp(self.Transparency, 0, 1)
    end
end

function draws.KeyPicker(self, item)
    self.DisplayValue = #self.Modifiers > 0 and table.concat(self.Modifiers, " + ") .. " + " .. self.Now or self.Now
    item.Value = self.DisplayValue
    item.Mode = self.Mode ~= "Press" and self.Mode or nil
    self.Library.Follow(self)
end

function draws.Dropdown(self, item)
    if not self.Multi then
        item.Value = self.Now ~= nil and self.Marks[self.Now] or ""
        return
    end
    local shown = {}
    for _, label in item.Values do
        if self.Now and self.Now[self.Picks[label]] then
            table.insert(shown, label)
        end
    end
    item.Value = shown
end

function Element:Draw()
    local item, draw = self.Item, draws[self.Type]
    if not item or self.Hub.Closed or self.Destroyed then
        return
    end
    if draw then
        draw(self, item)
    end
    item:Refresh()
end

Element.Display = Element.Draw
Element.UpdateColors = Element.Draw

function Element:Update()
    self:Draw()
    if self.Type == "ColorPicker" then
        self:RunChanged()
    elseif self.Type == "KeyPicker" and self.SyncToggleState and not self.Owner.Disabled then
        local state = self:GetState()
        if self.Mode == "Hold" then
            self.Down = state or nil
        end
        if self.Owner.Value ~= state then
            self.Owner:SetValue(state)
        end
    end
end

local sets = {}

function sets.Toggle(self, value)
    self.Now = value and true or false
    self:Forget()
    for _, addon in self.Addons do
        if addon.SyncToggleState then
            addon.Toggled = self.Now
        end
    end
    self:Draw()
    self.Library:UpdateDependencyBoxes()
    self:RunChanged()
end

function sets.Slider(self, value)
    value = tonumber(value)
    if not value or value ~= value or value == self.Now then
        return
    end
    self.Now = math.clamp(value, self.Min, math.max(self.Min, self.Max))
    self:Draw()
    self:RunChanged()
end

function sets.Input(self, text)
    text = text == nil and "" or tostring(text)
    local reset = tostring(self.EmptyReset or "---")
    if self.AllowEmpty == false and trim(text) == "" then
        text = reset
    end
    if tonumber(self.MaxLength) then
        text = cut(text, self.MaxLength)
    end
    if self.Numeric and text ~= "" and not tonumber(text) then
        text = self.Now
    end
    if type(self.VerifyValue) == "function" and text ~= reset and self.Library:SafeCallback(self.VerifyValue, text) ~= true then
        text = reset
    end
    self.Now = text
    self:Draw()
    self:RunChanged()
end

function sets.ColorPicker(self, value, transparency)
    if typeof(value) == "table" then
        value = Color3.fromHSV(value[1], value[2], value[3])
    end
    if typeof(value) ~= "Color3" then
        return
    end
    self.Transparency = self.Clear and tonumber(transparency) or 0
    self:SetHSVFromRGB(value)
    self.Now = value
    self:Update()
end

function sets.KeyPicker(self, value)
    if type(value) ~= "table" then
        value = { value }
    end
    self.Now = keyName(value[1], "Unknown")
    if type(value[3]) == "table" then
        self.Modifiers = modifiers(value[3])
    end
    if table.find(self.Modes, value[2]) then
        self.Mode = value[2]
    end
    self:Update()
    self:RunChanged()
end

function sets.Dropdown(self, value)
    if self.Multi then
        if value == "" or value == nil then
            value = {}
        elseif type(value) ~= "table" or self:Has(value) then
            value = { [value] = true }
        end
        local picked = {}
        for key, active in value do
            if type(active) ~= "boolean" or type(key) == "number" and not self:Has(key) and self:Has(active) then
                picked[self:Match(active)] = true
            elseif active and self:Has(self:Match(key)) then
                picked[self:Match(key)] = true
            end
        end
        self.Now = picked
    elseif self:Has(self:Match(value)) then
        self.Now = self:Match(value)
    elseif not value then
        self.Now = nil
    end
    self:Draw()
    self.Library:UpdateDependencyBoxes()
    self:RunChanged()
end

function Element:SetValue(...)
    local change = sets[self.Type]
    if change then
        change(self, ...)
    end
end

Element.SetValueRGB = Element.SetValue

function Element:SetHSVFromRGB(color)
    self.Hue, self.Sat, self.Vib = color:ToHSV()
end

function Element:Round(value)
    local places = tonumber(self.Rounding) or 0
    if places <= 0 then
        return math.floor(value)
    end
    return tonumber(("%." .. math.floor(places) .. "f"):format(value)) or value
end

local takes = {}

function takes.Toggle(self, item)
    self:SetValue(item.Value)
end

function takes.Slider(self, item)
    local value = math.clamp(self:Round(item.Value), self.Min, math.max(self.Min, self.Max))
    local same = value == self.Now
    self.Now = value
    self:Draw()
    if not same then
        self:RunChanged()
    end
end

function takes.Input(self, item)
    local text = item.Value
    if self.Finished and self.Watched then
        return
    end
    if text == self.Now or self.Numeric and text ~= "" and not tonumber(text) and tonumber(text .. "0") then
        return
    end
    self:SetValue(text)
end

function takes.ColorPicker(self, item)
    self.Now = item.Value
    self.Transparency = self.Clear and 1 - (item.Alpha or 1) or 0
    self:SetHSVFromRGB(self.Now)
    self:RunChanged()
end

function takes.Dropdown(self, item)
    if self.Multi then
        local left = {}
        for _, label in item.Value do
            left[self.Picks[label]] = true
        end
        local clicked = false
        for value in self.Marks do
            clicked = clicked or not self:Off(value) and left[value] ~= (self.Now[value] or nil)
        end
        if not clicked then
            self:Draw()
            return
        end
        local before = table.clone(self.Now)
        for value in self.Marks do
            if not self:Off(value) then
                self.Now[value] = left[value]
            end
        end
        if next(self.Now) == nil and not self.AllowNull then
            self.Now = before
        end
    else
        local value = self.Picks[item.Value]
        if value == nil then
            if self.Now ~= nil and self:Off(self.Now) then
                self:Draw()
                return
            end
            if self.AllowNull then
                self.Now = nil
            end
        elseif self:Off(value) then
            self:Draw()
            return
        else
            self.Now = value
        end
    end
    self:Draw()
    self.Library:UpdateDependencyBoxes()
    self:RunChanged()
end

function takes.KeyPicker(self, item)
    if item.Mode and item.Mode ~= self.Mode then
        if table.find(self.Modes, item.Mode) then
            self.Mode = item.Mode
        end
        self:Update()
        return
    end
    local name = keyName(item.Value)
    if not self:Allows(name) then
        self:Draw()
        return
    end
    local library, with = self.Library, {}
    if name ~= "None" then
        for short, code in extras do
            if code ~= name and library.Keys[code] then
                table.insert(with, short)
            end
        end
    end
    self.Toggled = self.Owner.Type == "Toggle" and self.Owner.Value or false
    library.Chord, Env.Shared.EmberpineChord = nil, nil
    if fromExtra[name] then
        library.Chord = { Picker = self, Names = { fromExtra[name] }, Key = name, With = with }
        Env.Shared.EmberpineChord = library.Chord
        return
    end
    self:SetValue({ name, self.Mode, with })
end

function Element:Allows(name)
    local extra = fromExtra[name]
    if name == "None" then
        return true
    end
    local good, bad = extra and self.WhitelistedModifiers or self.Whitelisted, extra and self.BlacklistedModifiers or self.Blacklisted
    name = extra or name
    if type(good) == "table" and #good > 0 and not table.find(good, name) then
        return false
    end
    return not (type(bad) == "table" and table.find(bad, name))
end

function Element:Has(value)
    if value == nil or divider(value) then
        return false
    end
    if array(self.Values) then
        return table.find(self.Values, value) ~= nil
    end
    return self.Values[value] ~= nil
end

function Element:Match(value)
    if self.SpecialType and type(value) == "string" then
        for _, object in self.Values do
            if title(object) == value then
                return object
            end
        end
    end
    return value
end

function Element:Off(value)
    local list = self.DisabledValues
    return table.find(list, value) ~= nil or self.Values[value] ~= nil and table.find(list, self.Values[value]) ~= nil
end

function Element:List()
    local values = self.Values
    local simple = array(values)
    local keys, first, last = {}, {}, {}
    for key in values do
        table.insert(keys, key)
    end
    table.sort(keys, function(a, b)
        if type(a) == type(b) and (type(a) == "number" or type(a) == "string") then
            return a < b
        end
        return tostring(a) < tostring(b)
    end)
    local format = self.FormatListValue or self.FormatValue
    self.Picks, self.Marks = {}, {}
    for _, key in keys do
        local raw = values[key]
        local value = key
        if simple then
            value = raw
        end
        if divider(raw) or self.Marks[value] then
            continue
        end
        local text
        if type(format) == "function" then
            local ok, given = pcall(format, raw)
            text = ok and given or nil
        end
        if text == nil then
            text = (self.SpecialType or typeof(raw) == "Instance") and title(raw) or tostring(raw)
            if self.SpecialType == "Player" and type(raw) ~= "string" then
                local ok, other = pcall(function()
                    return raw.DisplayName
                end)
                if ok and other and other ~= text then
                    text = other .. " @" .. text
                end
            end
        end
        local off = self:Off(value)
        text = named(plain(text)) .. (off and " (off)" or "")
        local label, copy = text, 1
        while self.Picks[label] ~= nil do
            copy += 1
            label = ("%s (%d)"):format(text, copy)
        end
        self.Picks[label], self.Marks[value] = value, label
        table.insert(off and not self.KeepDisabledValuePosition and last or first, label)
    end
    table.move(last, 1, #last, #first + 1, first)
    return first
end

function Element:Closed()
    local format = self.FormatDisplayValue
    if type(format) ~= "function" then
        if type(self.FormatValue) == "function" or type(self.FormatListValue) ~= "function" then
            return nil
        end
        format = title
    end
    local simple, parts = array(self.Values), {}
    if not self.Multi then
        local raw = self.Now
        if raw ~= nil and not simple then
            raw = self.Values[raw]
        end
        if raw == nil then
            return nil
        end
        return plain(format(title(raw)))
    end
    for _, label in self.Item.Values do
        local value = self.Picks[label]
        if value ~= nil and self.Now[value] then
            local raw = value
            if not simple then
                raw = self.Values[value]
            end
            table.insert(parts, plain(format(raw)))
        end
    end
    return #parts > 0 and table.concat(parts, ", ") or nil
end

function Element:BuildDropdownList()
    if self.Item then
        self.Item.Values = self:List()
        self:Draw()
    end
end

function Element:SetValues(values)
    self.Values = type(values) == "table" and values or {}
    local changed = false
    if self.Multi then
        for value in table.clone(self.Now) do
            if not self:Has(value) then
                self.Now[value] = nil
                changed = true
            end
        end
    elseif self.Now ~= nil and not self:Has(self.Now) then
        self.Now = nil
        changed = true
    end
    self:BuildDropdownList()
    if changed then
        self.Library:UpdateDependencyBoxes()
        self:RunChanged()
    end
end

function Element:AddValues(values)
    if values == nil then
        return
    end
    if type(values) ~= "table" then
        values = { values }
    end
    local all = self.Values
    if array(all) then
        for _, value in values do
            table.insert(all, value)
        end
    else
        local simple = array(values)
        for key, value in values do
            if simple then
                key = value
            end
            all[key] = value
        end
    end
    self:BuildDropdownList()
end

function Element:SetDisabledValues(values)
    self.DisabledValues = type(values) == "table" and values or {}
    self:BuildDropdownList()
end

function Element:AddDisabledValues(values)
    for _, value in type(values) == "table" and values or { values } do
        table.insert(self.DisabledValues, value)
    end
    self:BuildDropdownList()
end

function Element:GetActiveValues(number)
    local list = {}
    if self.Multi then
        for value in self.Now do
            table.insert(list, value)
        end
    elseif self.Now ~= nil then
        table.insert(list, self.Now)
    end
    return number == true and #list or list
end

function Element:Limit(low, high)
    self.Min, self.Max = low, high
    local value = math.clamp(self.Now, low, math.max(low, high))
    local changed = value ~= self.Now
    self.Now = value
    self:Draw()
    if changed then
        self:RunChanged()
    end
end

function Element:SetMin(value)
    value = tonumber(value)
    if value then
        self:Limit(value, self.Max)
    end
end

function Element:SetMax(value)
    value = tonumber(value)
    if value then
        self:Limit(self.Min, value)
    end
end

function Element:SetSuffix(text)
    self.Suffix = text
    self:Draw()
end

function Element:SetPrefix(text)
    self.Prefix = text
    self:Draw()
end

function Element:Ready()
    local keys = self.Library.Keys
    for _, name in self.Modifiers do
        if not keys[extras[name]] then
            return false
        end
    end
    return not (mouse[self.Now] and self.Hub.Open) and not Env.Input:GetFocusedTextBox() and not Env.Chatting()
end

function Element:GetState()
    if self.Mode == "Always" then
        return true
    elseif self.Mode == "Hold" then
        return self.Library.Keys[self.Now] == true and self:Ready() and not Env.Shared.EmberpineCapture and not self.Library.Chord
    end
    return self.Toggled == true
end

function Element:Strike()
    if self.Mode == "Hold" then
        self.Down = true
    else
        if self.Mode == "Toggle" then
            self.Toggled = not self.Toggled
        end
        self:DoClick(true)
    end
    self:Update()
end

function Element:DoClick(struck)
    local owner, library = self.Owner, self.Library
    if self.Type ~= "KeyPicker" or owner.Disabled or Env.Shared.EmberpineCapture then
        return
    end
    if self.Mode == "Press" then
        if self.Toggled and self.WaitForCallback == true then
            return
        end
        self.Toggled = true
    end
    library:SafeCallback(self.Callback, self.Toggled)
    library:SafeCallback(self.Clicked, self.Toggled)
    if owner.Func then
        library:SafeCallback(owner.Func, self.Toggled)
    end
    if
        library.ToggleKeybind == self
        and not (struck == true and self.Hub.Look.Key == self.Now and not mouse[self.Now] and #self.Modifiers == 0)
    then
        library:Toggle()
    end
    if self.Mode == "Press" then
        self.Toggled = false
    end
end

function Element:SetMenuVisibility(shown)
    self.MenuVisible = shown == true
end

function Element:Begin(item)
    self.Item = item
    item.Options.Quiet = true
    local take = takes[self.Type]
    if self.Type == "KeyPicker" then
        item.Again = function()
            if not self.Hub.Closed and not self.Destroyed and not self:Stuck() then
                take(self, item)
            end
        end
    end
    if take then
        item:On(function()
            if self.Hub.Closed or self.Destroyed then
                return
            end
            if self:Stuck() then
                self:Draw()
            else
                take(self, item)
            end
        end)
    end
    self:Draw()
    self:Settle()
    self:Freeze()
    return self
end

function Element:Shelve(shelf)
    self.Shelf = shelf
    if self.Idx ~= nil then
        shelf[self.Idx] = self
    elseif shelf == self.Library.Labels or shelf == self.Library.Buttons then
        table.insert(shelf, self)
    end
    return self
end

function Element:Destroy()
    if self.Destroyed then
        return
    end
    self.Destroyed = true
    for _, addon in table.clone(self.Addons) do
        addon:Destroy()
    end
    if self.Settings then
        self.Settings:Destroy()
    end
    if self.SubButton then
        self.SubButton:Destroy()
    end
    if self.Main then
        self.Main.SubButton = nil
    end
    local owner, shelf = self.Owner, self.Shelf
    drop(owner and owner.Addons or self.Group.Elements, self)
    drop(self.Library.Pickers, self)
    if shelf and self.Idx ~= nil then
        if shelf[self.Idx] == self then
            shelf[self.Idx] = nil
        end
    elseif shelf then
        drop(shelf, self)
    end
    if self.Item then
        discard(self.Item)
    end
    if self.Object and self.Type ~= "UIPassthrough" then
        self.Object:Destroy()
    end
    if owner and not owner.Destroyed then
        owner:Settle()
    end
end

function Element:Caption(info)
    if self.Type == "Label" then
        return named(plain(self.Text), info.Text, info.Title)
    end
    return nil
end

function Element:AddKeyPicker(idx, info)
    if self.Destroyed then
        return nil
    end
    info = info or {}
    local picker = self.Group:Make("KeyPicker", idx, info, self)
    picker.Now = keyName(info.Default)
    picker.Modifiers = modifiers(info.DefaultModifiers)
    picker.Modes = {}
    for _, mode in type(info.Modes) == "table" and info.Modes or {} do
        if table.find(modes, mode) then
            table.insert(picker.Modes, mode)
        end
    end
    if #picker.Modes == 0 then
        picker.Modes = table.clone(modes)
    end
    picker.Mode = info.Mode or "Toggle"
    if self.Func or info.Mode == "Press" then
        picker.Mode, picker.Modes, picker.SyncToggleState = "Press", { "Press" }, false
    elseif not table.find(modes, picker.Mode) then
        picker.Mode = "Toggle"
    end
    picker.SyncToggleState = picker.SyncToggleState == true and self.Type == "Toggle"
    if picker.SyncToggleState then
        picker.Modes = { "Toggle", "Hold" }
        picker.Mode = picker.Mode == "Always" and "Toggle" or picker.Mode
    end
    picker.Toggled = picker.SyncToggleState and self.Now or false
    picker.NoUI = info.NoUI == true
    picker.MenuVisible = not picker.NoUI
    picker.Text = info.Text or "KeyPicker"
    picker.Default, picker.DefaultModifiers = picker.Now, table.clone(picker.Modifiers)
    table.insert(self.Library.Pickers, picker)
    picker:Begin(self.Group.Section:Key({
        Id = fresh(),
        Save = false,
        Text = self:Caption(info) or named(info.Text and plain(info.Text), plain(named(self.Text, idx)) .. " Key"),
    }))
    picker:Shelve(self.Library.Options)
    self:Settle()
    return self
end

function Element:AddColorPicker(idx, info)
    if self.Destroyed then
        return nil
    end
    info = info or {}
    local picker = self.Group:Make("ColorPicker", idx, info, self)
    picker.Now = typeof(info.Default) == "Color3" and info.Default or Color3.new(1, 1, 1)
    picker.Default = picker.Now
    picker.Clear = tonumber(info.Transparency) ~= nil
    picker.Transparency = picker.Clear and tonumber(info.Transparency) or 0
    picker:SetHSVFromRGB(picker.Now)
    picker:Begin(self.Group.Section:Color({
        Alpha = picker.Clear and 1 - picker.Transparency or nil,
        Default = picker.Now,
        Id = fresh(),
        Save = false,
        Text = self:Caption(info) or named(info.Title and plain(info.Title), plain(named(self.Text, idx)) .. " Color"),
    }))
    picker:Shelve(self.Library.Options)
    self:Settle()
    return self
end

function Element:SetHeight(height)
    height = tonumber(height)
    if height and height > 0 then
        self.Height = height
        self.Item.Options.Height = height
        self.Item:Refresh()
    end
end

function Element:SetInstance(object)
    self.Instance, self.Object = object, object
    self.Item.Options.Object = object
    self.Item:Refresh()
end

function Element:SetImage(image)
    local icon = self.Library:GetCustomIcon(image)
    if icon and self.Object then
        self.Image = icon.Url
        set(self.Object, "Image", icon.Url)
    end
end

for method, property in
    {
        SetColor = "ImageColor3",
        SetRectOffset = "ImageRectOffset",
        SetRectSize = "ImageRectSize",
        SetScaleType = "ScaleType",
        SetTransparency = "ImageTransparency",
    }
do
    local field = method:sub(4)
    Element[method] = function(self, value)
        if self.Object then
            self[field] = value
            set(self.Object, property, value)
        end
    end
end

quiet("SetIcon SetValueImages AddValueImages SetDragSelect RecalculateListSize RefreshPool", Element)

local View = {}

function View:Middle()
    return self.Object:GetPivot().Position
end

function View:Focus()
    local object = self.Object
    if not object then
        return
    end
    local size = object:IsA("Model") and object:GetExtentsSize() or object.Size
    local away = size.Magnitude / 2 / math.sin(math.rad(self.Camera.FieldOfView / 2)) * 1.05
    local middle = self:Middle()
    self.Camera.CFrame = CFrame.lookAt(middle + Vector3.new(0.5, 0.35, 0.8).Unit * away, middle)
end

function View:SetObject(object, clone)
    if typeof(object) ~= "Instance" then
        return
    end
    if clone then
        local before = object.Archivable
        object.Archivable = true
        local copy = object:Clone()
        object.Archivable = before
        object = copy
    end
    if self.Object and self.Object ~= object then
        self.Object:Destroy()
    end
    self.Object = object
    object.Parent = self.Frame
end

function View:SetCamera(camera)
    if typeof(camera) == "Instance" and camera:IsA("Camera") then
        self.Camera = camera
        self.Frame.CurrentCamera = camera
    end
end

function View:SetCameraCFrame(frame)
    self.Camera.CFrame = frame
end

function View:GetCameraCFrame()
    return self.Camera.CFrame
end

function View:Rotate(yaw, pitch)
    if not self.Object then
        return
    end
    local middle = self:Middle()
    local offset = self.Camera.CFrame.Position - middle
    local away = offset.Magnitude
    if away == 0 then
        return
    end
    local turn = math.atan2(offset.X, offset.Z) + math.rad(yaw or 0)
    local tilt = math.clamp(math.asin(math.clamp(offset.Y / away, -1, 1)) - math.rad(pitch or 0), -1.5, 1.5)
    local flat = math.cos(tilt) * away
    self.Camera.CFrame = CFrame.lookAt(middle + Vector3.new(math.sin(turn) * flat, math.sin(tilt) * away, math.cos(turn) * flat), middle)
end

function View:GetDistance()
    return self.Object and (self.Camera.CFrame.Position - self:Middle()).Magnitude or 0
end

function View:SetDistance(away)
    if not self.Object or type(away) ~= "number" or away <= 0 then
        return
    end
    local middle = self:Middle()
    local offset = self.Camera.CFrame.Position - middle
    local way = offset.Magnitude > 0 and offset.Unit or Vector3.new(0, 0, 1)
    self.Camera.CFrame = CFrame.lookAt(middle + way * away, middle)
end

function View:Zoom(amount)
    self:SetDistance(math.max(0.1, self:GetDistance() - (tonumber(amount) or 0)))
end

function View:LookAt(target)
    if target or self.Object then
        self.Camera.CFrame = CFrame.lookAt(self.Camera.CFrame.Position, target or self:Middle())
    end
end

function View:SetFieldOfView(angle)
    self.Camera.FieldOfView = math.clamp(tonumber(angle) or 70, 1, 120)
end

function View:SetInteractive(on)
    self.Interactive = on == true
    self.Frame.Active = self.Interactive
end

local Clip = {}

function Clip:SetVideo(video)
    self.Video = video
end

function Clip:SetLooped(on)
    self.Looped = on
end

function Clip:SetVolume(volume)
    self.Volume = volume
end

function Clip:SetPlaying(on)
    self.Playing = on
end

function Clip:Play()
    self.Playing = true
end

function Clip:Pause()
    self.Playing = false
end

function Clip:SetHeight(height)
    self.Height = height
end

local kinds = { Viewport = View, Video = Clip }
local live = { Disabled = true, Value = true, Visible = true }

local shape = {
    __index = function(self, key)
        if key == "Value" then
            return rawget(self, "Now")
        elseif key == "Disabled" then
            return rawget(self, "Blocked")
        elseif key == "Visible" then
            return self:Seen()
        end
        local kind = kinds[rawget(self, "Type")]
        local found = kind and kind[key]
        if found == nil then
            found = Element[key]
        end
        if found == nil then
            return part(self, key)
        end
        return found
    end,
    __newindex = function(self, key, value)
        if key == "Value" then
            rawset(self, "Now", value)
            if self.Type == "ColorPicker" and typeof(value) == "Color3" then
                self:SetHSVFromRGB(value)
            end
            self:Forget()
            self:Draw()
        elseif key == "Disabled" then
            self:SetDisabled(value)
        elseif key == "Visible" then
            self:SetVisible(value)
        else
            rawset(self, key, value)
        end
    end,
}

local Group = {}

function Group:Seen()
    return self.Visible ~= false and (self.Owner == nil or self.Owner:Seen()) and (self.Parent == nil or self.Parent:Seen())
end

function Group:Stuck()
    return self.Owner ~= nil and self.Owner:Stuck() or self.Parent ~= nil and self.Parent:Stuck()
end

function Group:Settle()
    if self.Boxed then
        local hidden = self.Lazy == true or not self:Seen()
        if self.Away ~= hidden then
            self.Away = hidden
            self:Place()
        end
    end
    for _, element in self.Elements do
        element:Settle()
    end
    for _, inner in self.Inner do
        inner:Settle()
    end
end

function Group:Place()
    local section, tab, hub = self.Section, self.Tab, self.Hub
    local list = tab.Tab.Sections
    section.Title = not self.Away and self.Heading or nil
    if self.Away then
        drop(list, section)
    elseif not table.find(list, section) then
        local at = 1
        for _, other in self.Top and {} or tab.Groups do
            if other == self then
                break
            end
            at = (table.find(list, other.Section) or at - 1) + 1
        end
        table.insert(list, at, section)
    end
    hub:Signal("titles")
    hub:Signal("content")
    self:Cover()
end

function Group:Cover()
    local section, hub = self.Section, self.Hub
    local view = hub.Window.Pages[self.Tab.Tab]
    if not view or hub.Closed then
        return
    end
    local card, waiting
    for _, item in section.Items do
        local scope = item ~= gone and view.Rows[item]
        if scope then
            for object in scope.Made do
                if object.Parent and not scope.Made[object.Parent] and object:IsA("GuiObject") then
                    card = object.Parent.Parent
                end
            end
        elseif item ~= gone then
            waiting = true
        end
        if card then
            break
        end
    end
    if card then
        card.Visible = not self.Away
        if self.Top then
            Safe.Put(card, "LayoutOrder", -1)
        end
    elseif waiting and not self.Waiting and (view.Done[section] or hub.Open and view.Frame.Visible) then
        self.Waiting = true
        task.delay(0.1, function()
            self.Waiting = nil
            self:Cover()
        end)
    end
end

function Group:Freeze()
    for _, element in self.Elements do
        element:Freeze()
    end
    for _, inner in self.Inner do
        inner:Freeze()
    end
end

function Group:Make(kind, idx, info, owner)
    local library = self.Library
    local element = setmetatable({}, shape)
    for name, value in info do
        if type(name) == "string" and not live[name] and Element[name] == nil then
            rawset(element, name, value)
        end
    end
    for name, value in
        {
            Addons = {},
            Blocked = info.Disabled == true,
            Callback = info.Callback or nothing,
            Changed = info.Changed or nothing,
            Clicked = info.Clicked or nothing,
            Destroyed = false,
            Group = self,
            Hub = self.Hub,
            Library = library,
            Type = kind,
            Wants = info.Visible ~= false,
        }
    do
        rawset(element, name, value)
    end
    element.Idx, element.Owner = idx, owner
    if info.Risky then
        element.Risky = true
    end
    table.insert(owner and owner.Addons or self.Elements, element)
    if self.Lazy then
        self.Lazy = nil
        self:Settle()
    end
    return element
end

local function split(idx, info)
    if type(idx) == "table" then
        return idx.Idx or idx.Id, idx
    end
    return idx, type(info) == "table" and info or {}
end

local function common(element, info)
    element.Text = named(info.Text, element.Idx)
    return {
        Id = fresh(),
        Risk = info.Risky and "The script's maker marked this as risky." or nil,
        Save = false,
        Text = named(plain(info.Text == nil and element.Idx or info.Text)),
    }
end

function Group:AddToggle(idx, info)
    idx, info = split(idx, info)
    local element = self:Make("Toggle", idx, info)
    local options = common(element, info)
    element.Now = info.Default and true or false
    element.Default = element.Now
    options.Default = element.Now
    options.Listed = info.Listed ~= false and not self.Loose
    local item = self.Section:Toggle(options)
    if item.Rest then
        element.Now = false
    end
    element:Begin(item)
    return element:Shelve(self.Library.Toggles)
end

Group.AddCheckbox = Group.AddToggle

function Group:AddSlider(idx, info)
    idx, info = split(idx, info)
    local element = self:Make("Slider", idx, info)
    local options = common(element, info)
    local low, high = tonumber(info.Min) or 0, tonumber(info.Max) or 100
    element.Min, element.Max = low, high
    element.Rounding, element.Prefix, element.Suffix = tonumber(info.Rounding) or 0, info.Prefix or "", info.Suffix or ""
    element.Now = tonumber(info.Default) or low
    element.Default = element.Now
    options.Min, options.Max = low, high > low and high or low + 1
    options.Step = 1e-9
    options.Format = function(value)
        if value == math.clamp(element.Now, element.Item.Options.Min, element.Item.Options.Max) then
            value = element.Now
        else
            value = element:Round(value)
        end
        if type(element.FormatDisplayValue) == "function" then
            local ok, text = pcall(element.FormatDisplayValue, element, value)
            if ok and text then
                return plain(text)
            end
        end
        return plain((element.Prefix or "") .. Util.Commas(value) .. (element.Suffix or ""))
    end
    element:Begin(self.Section:Slider(options))
    return element:Shelve(self.Library.Options)
end

local function people(all, leaving)
    local list = {}
    for _, player in Env.Players:GetPlayers() do
        if player ~= leaving and (all or player ~= Env.Player) then
            table.insert(list, player)
        end
    end
    table.sort(list, function(a, b)
        return a.Name:lower() < b.Name:lower()
    end)
    return list
end

local crews
local function teams()
    local list = {}
    pcall(function()
        crews = crews or Env.Service("Teams")
        list = crews:GetTeams()
        table.sort(list, function(a, b)
            return a.Name:lower() < b.Name:lower()
        end)
    end)
    return list
end

function Group:AddDropdown(idx, info)
    idx, info = split(idx, info)
    local element = self:Make("Dropdown", idx, info)
    local options = common(element, info)
    element.Multi, element.AllowNull = info.Multi == true, info.AllowNull == true
    element.DisabledValues = type(info.DisabledValues) == "table" and info.DisabledValues or {}
    element.Values = type(info.Values) == "table" and info.Values or {}
    if info.SpecialType == "Player" then
        element.Values, element.AllowNull = people(info.ExcludeLocalPlayer ~= true), true
    elseif info.SpecialType == "Team" then
        element.Values, element.AllowNull = teams(), true
    end
    local start, resolved = info.Default, {}
    if type(start) == "table" then
        for _, value in start do
            if element:Has(element:Match(value)) then
                table.insert(resolved, element:Match(value))
            end
        end
    elseif type(start) == "number" and element.Values[start] ~= nil then
        if not divider(element.Values[start]) then
            if array(element.Values) then
                start = element.Values[start]
            end
            table.insert(resolved, start)
        end
    elseif element:Has(element:Match(start)) then
        table.insert(resolved, element:Match(start))
    end
    if element.Multi then
        element.Now = {}
        for _, value in resolved do
            element.Now[value] = true
        end
    else
        element.Now = resolved[1]
    end
    element.Default, element.DefaultValues = resolved, element.Values
    options.Many, options.Optional = element.Multi, true
    options.Values = element:List()
    options.Display = function()
        return element.Item and element:Closed()
    end
    element:Begin(self.Section:Pick(options))
    return element:Shelve(self.Library.Options)
end

function Group:AddInput(idx, info)
    idx, info = split(idx, info)
    local element = self:Make("Input", idx, info)
    local options = common(element, info)
    element.Finished = info.Finished == true or type(info.VerifyValue) == "function"
    element.Now = info.Default == nil and "" or tostring(info.Default)
    options.Default = ""
    options.Empty = info.Placeholder and plain(info.Placeholder)
    options.Live = not element.Finished
    options.Max = math.huge
    element:Begin(self.Section:Text(options))
    element.Default = element.Now
    if type(element.VerifyValue) == "function" then
        local reset = tostring(element.EmptyReset or "---")
        if element.Now ~= reset and self.Library:SafeCallback(element.VerifyValue, element.Now) ~= true then
            element:SetValue(reset)
            element.Default = reset
        end
    end
    return element:Shelve(self.Library.Options)
end

function Group:AddLabel(first, second, third)
    local idx, info
    if type(first) == "table" then
        idx, info = first.Idx, first
    elseif type(second) == "table" then
        idx, info = first, second
    else
        idx, info = third, { Text = first, DoesWrap = second }
    end
    local element = self:Make("Label", idx, info)
    element.Text = tostring(info.Text or "")
    element:Begin(self.Section:Label({ Text = element.Text }))
    return element:Shelve(self.Library.Labels)
end

function Group:AddButton(first, second, third)
    local idx, info
    if type(first) == "table" then
        idx, info = first.Idx, first
    elseif type(second) == "table" then
        idx, info = first, second
    else
        idx, info = third, { Text = first, Func = second }
    end
    local element = self:Make("Button", idx, info)
    element.Text = named(info.Text, idx)
    element.Func = info.Func or info.Callback or nothing
    element.Hint = info.DoubleClick and "Hold it down to confirm." or nil
    element:Begin(self.Section:Button({
        Confirm = info.DoubleClick == true or nil,
        Pressed = function()
            if not element.Disabled then
                self.Library:SafeCallback(element.Func)
            end
        end,
        Style = info.Risky and "danger" or nil,
        Text = named(plain(element.Text)),
    }))
    return element:Shelve(self.Library.Buttons)
end

function Element:AddButton(...)
    local other = self.Group:AddButton(...)
    if other and not self.Item.Half then
        self.Item.Half, other.Item.Half = 1, 2
        self.SubButton, other.Main = other, self
        self.Item:Refresh()
        other:Settle()
    end
    return other
end

function Element:AddSettings()
    if self.Destroyed then
        return nil
    end
    if not self.Settings or self.Settings.Destroyed then
        self.Settings = self.Group:Within({ Owner = self, Type = "Settings" })
        self.Settings.Parent = nil
        quiet("SetWidth Open Close Toggle Update", self.Settings)
    end
    return self.Settings
end

function Group:AddDivider(info)
    local text = type(info) == "table" and info.Text or type(info) == "string" and info or nil
    local element = self:Make("Divider", nil, {})
    element.Text = text
    return element:Begin(self.Section:Divider({ Text = text and plain(text) or nil }))
end

function Group:Frame(kind, idx, info, height, object)
    local element = self:Make(kind, idx, info)
    element.Height = tonumber(info.Height) or height
    if object ~= nil then
        element.Object = object
    end
    return element
end

function Group:AddImage(idx, info)
    idx, info = split(idx, info)
    local object = Instance.new("ImageLabel")
    local element = self:Frame("Image", idx, info, 200, object)
    Safe.Put(object, "BackgroundTransparency", 1)
    object.BorderSizePixel = 0
    object.ScaleType = Enum.ScaleType.Fit
    object.Size = UDim2.fromScale(1, 1)
    element.Color = info.Color or Color3.new(1, 1, 1)
    element.Transparency = tonumber(info.Transparency) or 0
    element:SetImage(info.Image)
    for method, value in
        {
            SetColor = info.Color,
            SetRectOffset = info.RectOffset,
            SetRectSize = info.RectSize,
            SetScaleType = info.ScaleType,
            SetTransparency = info.Transparency,
        }
    do
        element[method](element, value)
    end
    element:Begin(self.Section:Custom({ Height = element.Height, Object = object }))
    return element:Shelve(self.Library.Options)
end

function Group:AddViewport(idx, info)
    idx, info = split(idx, info)
    local frame = Instance.new("ViewportFrame")
    Safe.Put(frame, "BackgroundTransparency", 1)
    frame.BorderSizePixel = 0
    frame.Size = UDim2.fromScale(1, 1)
    local element = self:Frame("Viewport", idx, info, 200)
    element.Object, element.Frame = nil, frame
    element.Camera = typeof(info.Camera) == "Instance" and info.Camera or Instance.new("Camera")
    if not element.Camera.Parent then
        element.Camera.Parent = frame
    end
    element:SetCamera(element.Camera)
    element:SetInteractive(info.Interactive)
    if typeof(info.Object) == "Instance" then
        element:SetObject(info.Object, info.Clone ~= false)
        if info.AutoFocus ~= false then
            pcall(element.Focus, element)
        end
    end
    local last
    Pointer.Drag(self.Hub.Scope, frame, {
        Start = function(input)
            last = input.Position
            return element.Interactive == true and not element.Destroyed
        end,
        Move = function(input)
            local gap = input.Position - last
            last = input.Position
            element:Rotate(-gap.X * 0.5, -gap.Y * 0.5)
        end,
    })
    local page
    local function leave()
        if page then
            page.ScrollingEnabled = true
            page = nil
        end
    end
    local scope = self.Hub.Scope
    scope:Connect(frame.MouseEnter, function()
        leave()
        page = element.Interactive == true and frame:FindFirstAncestorWhichIsA("ScrollingFrame") or nil
        if page then
            page.ScrollingEnabled = false
        end
    end)
    scope:Connect(frame.MouseLeave, leave)
    scope:Connect(frame.Destroying, leave)
    local function wheel(input)
        if element.Interactive == true and input.UserInputType == Enum.UserInputType.MouseWheel then
            element:Zoom(input.Position.Z * 2)
        end
    end
    scope:Connect(frame.InputBegan, wheel)
    scope:Connect(frame.InputChanged, wheel)
    element:Begin(self.Section:Custom({ Height = element.Height, Object = frame }))
    return element:Shelve(self.Library.Options)
end

function Group:AddUIPassthrough(idx, info)
    idx, info = split(idx, info)
    local element = self:Frame("UIPassthrough", idx, info, 24, info.Instance)
    element:Begin(self.Section:Custom({ Height = element.Height, Object = info.Instance }))
    return element:Shelve(self.Library.Options)
end

function Group:AddVideo(idx, info)
    idx, info = split(idx, info)
    local element = self:Frame("Video", idx, info, 200)
    element.Playing, element.Looped, element.Volume = info.Playing == true, info.Looped == true, tonumber(info.Volume) or 1
    element:Begin(self.Section:Label({ Text = "Videos are not supported here." }))
    return element:Shelve(self.Library.Options)
end

local groupShape = {
    __index = function(self, key)
        if key == "Collapsed" then
            return self.Section.Closed == true
        elseif key == "Container" and not rawget(self, "Destroyed") then
            local frame = Instance.new("Frame")
            Safe.Put(frame, "AutomaticSize", Enum.AutomaticSize.Y)
            Safe.Put(frame, "BackgroundTransparency", 1)
            frame.Size = UDim2.fromScale(1, 0)
            local list = Instance.new("UIListLayout")
            list.Padding = UDim.new(0, 8)
            list.SortOrder = Enum.SortOrder.LayoutOrder
            list.Parent = frame
            rawset(self, "Container", frame)
            self:Make("Custom", nil, {}):Begin(self.Section:Custom({ Object = frame }))
            return frame
        end
        local found = Group[key]
        if found == nil then
            return part(self, key)
        end
        return found
    end,
}

local function newGroup(fields)
    fields.DependencyBoxes = {}
    fields.Destroyed = false
    fields.Elements = {}
    fields.Inner = {}
    if fields.Visible == nil then
        fields.Visible = true
    end
    return setmetatable(fields, groupShape)
end

function Group:Within(fields)
    fields.Hub, fields.Library, fields.Section, fields.Tab = self.Hub, self.Library, self.Section, self.Tab
    fields.Loose, fields.Parent = self.Loose, self
    local group = newGroup(fields)
    if not fields.Owner then
        table.insert(self.Inner, group)
    end
    return group
end

function Group:AddDependencyBox()
    local box = self:Within({ Dependencies = {}, Type = "DependencyBox", Visible = false })
    table.insert(self.DependencyBoxes, box)
    table.insert(self.Library.DependencyBoxes, box)
    return box
end

Group.AddDependencyGroupbox = Group.AddDependencyBox

function Group:Update()
    if not self.Dependencies then
        return
    end
    local open = true
    for _, need in self.Dependencies do
        local element, wanted = need[1], need[2]
        local value = element.Value
        if element.Disabled then
            open = false
        elseif element.Type == "Toggle" then
            open = open and value == wanted
        elseif element.Type == "Dropdown" then
            if element.Multi then
                open = open and value[wanted] == true
            else
                open = open and value == wanted
            end
        end
    end
    if self.Visible ~= open then
        self.Visible = open
        self:Settle()
    end
end

function Group:SetupDependencies(needs)
    for _, need in needs do
        if type(need) ~= "table" or need[1] == nil or need[2] == nil then
            Level.Fail("Emberpine: each dependency needs a control and a value, like { Toggles.Farm, true }")
        end
    end
    self.Dependencies = needs
    self:Update()
end

function Group:AddTabbox(info)
    info = type(info) == "table" and info or { Name = info }
    return self.Tab:Tabbox(info, self.Section.Side == "right" and 2 or 1, self)
end

function Group:SetCollapsed(closed)
    if self.Fixed ~= true then
        self.Section:Collapse(closed == true)
    end
end

function Group:ToggleCollapsed()
    self:SetCollapsed(not self.Collapsed)
end

function Group:SetVisible(shown)
    self.Visible = shown ~= false
    self:Settle()
end

function Group:Hide()
    if self.Tabbox then
        return
    end
    self:SetVisible(false)
end

function Group:Show()
    if self.Tabbox then
        self.Tabbox.ActiveTab = self
        self.Section:Collapse(false)
        return
    end
    self:SetVisible(true)
end

function Group:SetDescription(text)
    self.Description = text
    local shown = text ~= nil and text ~= ""
    if not self.Note then
        if not shown then
            return
        end
        self.Note = self:Make("Label", nil, {})
        self.Note:Begin(self.Section:Label({ Text = "" }))
    end
    self.Note:SetText(text or "")
    self.Note:SetVisible(shown)
end

function Group:Destroy()
    if self.Destroyed then
        return
    end
    for _, element in table.clone(self.Elements) do
        element:Destroy()
    end
    for _, inner in table.clone(self.Inner) do
        inner:Destroy()
    end
    self.Visible = false
    self:Settle()
    self.Destroyed = true
    drop(self.Library.DependencyBoxes, self)
    if self.Parent then
        drop(self.Parent.Inner, self)
        drop(self.Parent.DependencyBoxes, self)
    end
    if self.Boxed then
        drop(self.Tab.Groups, self)
        for name, group in self.Tab.Groupboxes do
            if group == self then
                self.Tab.Groupboxes[name] = nil
            end
        end
    end
end

local adders = {}
for name, run in Group do
    if name:sub(1, 3) == "Add" then
        adders[name] = function(self, ...)
            if self.Destroyed then
                return nil
            end
            return run(self, ...)
        end
    end
end
for name, run in adders do
    Group[name] = run
end

quiet(
    "Resize SetMaxHeight AddBlank SetPoppedOut TogglePoppedOut RefreshPopOutPlaceholder SetMaxPopOutHeight SetPopOutWidth UpdateCorners RefreshBoxHolderLayout",
    Group
)

local function loose(hub, library, name)
    local tab = { Hub = hub, Name = name, Pages = {}, Sections = {} }
    local section = setmetatable({ Folds = false, Hub = hub, Items = {}, Tab = tab }, Section)
    return newGroup({ Hub = hub, Library = library, Loose = true, Section = section })
end

local Tab = {}

function Tab:Box(title, side, fields)
    fields = fields or {}
    title = title ~= nil and trim(plain(title)) or ""
    fields.Boxed, fields.Hub, fields.Library, fields.Tab = true, self.Hub, self.Library, self
    fields.Section = self.Tab:Section(title ~= "" and title or nil, side, { Folds = fields.Fixed ~= true })
    fields.Away, fields.Heading = false, fields.Section.Title
    local group = newGroup(fields)
    table.insert(self.Groups, group)
    if fields.Parent then
        table.insert(fields.Parent.Inner, group)
    end
    group:Settle()
    return group
end

local function sideOf(side)
    side = type(side) == "string" and side:lower() or side
    return (side == 2 or side == "right") and "Right" or "Left"
end

function Tab:AddGroupbox(info)
    info = type(info) == "table" and info or { Name = info }
    local name = info.Name or info.Title or "Groupbox"
    local group = self:Box(name, sideOf(info.Side), { Fixed = info.DisableCollapsing == true, Name = name, Type = "Groupbox" })
    self.Groupboxes[name] = group
    if info.Description then
        group:SetDescription(info.Description)
    end
    if info.Visible == false then
        group:Hide()
    end
    if info.Collapsed == true then
        group:SetCollapsed(true)
    end
    return group
end

local function boxed(side)
    return function(self, name, icon, shown, closed, fixed)
        return self:AddGroupbox({
            Collapsed = closed,
            DisableCollapsing = fixed,
            IconName = icon,
            Name = name,
            Side = side,
            Visible = shown,
        })
    end
end

Tab.AddLeftGroupbox = boxed(1)
Tab.AddRightGroupbox = boxed(2)

function Tab:Tabbox(info, side, parent)
    local tab = self
    local box = { Destroyed = false, MaxHeight = info.MaxHeight, Name = info.Name, Tabs = {}, Type = "Tabbox", Visible = true }
    local total = 0
    function box:AddTab(name)
        if self.Destroyed then
            return nil
        end
        total += 1
        name = name ~= nil and trim(tostring(name)) ~= "" and name or tostring(total)
        local group = tab:Box(name, sideOf(side), { Name = name, Parent = parent, Tabbox = self, Type = "TabboxTab" })
        self.Tabs[name] = group
        self.ActiveTab = self.ActiveTab or group
        return group
    end
    function box:Destroy()
        self.Destroyed = true
        for _, group in self.Tabs do
            group:Destroy()
        end
        for name, other in tab.Tabboxes do
            if other == self then
                tab.Tabboxes[name] = nil
            end
        end
    end
    quiet("Resize SetMaxHeight UpdateCorners SetPoppedOut TogglePoppedOut RefreshPopOutPlaceholder SetMaxPopOutHeight SetPopOutWidth", box)
    if info.Name then
        self.Tabboxes[info.Name] = box
    else
        table.insert(self.Tabboxes, box)
    end
    Level.Wrap(box)
    return box
end

function Tab:AddTabbox(info)
    info = type(info) == "table" and info or { Name = info }
    return self:Tabbox(info, info.Side)
end

function Tab:AddLeftTabbox(name)
    return self:Tabbox({ Name = name }, 1)
end

function Tab:AddRightTabbox(name)
    return self:Tabbox({ Name = name }, 2)
end

local tabShape = {}

local function newTab(window, hubTab, fields)
    for name, value in
        {
            DependencyGroupboxes = {},
            Destroyed = false,
            Groupboxes = {},
            Groups = {},
            Hub = window.Library.Hub,
            Library = window.Library,
            Listed = true,
            Sides = {},
            SubTabCount = 0,
            SubTabs = {},
            Tab = hubTab,
            Tabboxes = {},
            WarningBox = { IsNormal = false, LockSize = false, Text = "", Title = "Warning", Visible = false },
            Window = window,
        }
    do
        fields[name] = value
    end
    return setmetatable(fields, tabShape)
end

local function tabInfo(...)
    local first, icon, about, order = ...
    if type(first) == "table" then
        return {
            Description = first.Description,
            Icon = first.Icon,
            Name = tostring(first.Name or first.Title or "Tab"),
            Order = tonumber(first.Order),
            Tooltip = first.Tooltip,
        }
    end
    return { Description = about, Icon = icon, Name = tostring(first or "Tab"), Order = tonumber(order) }
end

local function icon(name)
    local kind = type(name)
    return (kind == "string" or kind == "number") and Icons.Find(name) and name or nil
end

function Tab:AddSubTab(...)
    local info = tabInfo(...)
    local page = self.Tab:Page(plain(info.Name), icon(info.Icon))
    self.SubTabCount += 1
    info.Order = info.Order or self.SubTabCount
    page.Index = info.Order
    info.ParentTab = self
    local inner = newTab(self.Window, page, info)
    table.insert(self.SubTabs, inner)
    inner:Arrange()
    self.Library.Tabs[self.Name .. "/" .. info.Name] = inner
    return inner
end

function Tab:Arrange()
    local parent = self.ParentTab
    local list = parent and parent.Tab.Pages or self.Hub.Tabs
    local place = {}
    for index, tab in list do
        place[tab] = index
    end
    table.sort(list, function(a, b)
        if a.Last ~= b.Last then
            return b.Last == true
        elseif a.Index ~= b.Index then
            return a.Index < b.Index
        end
        return place[a] < place[b]
    end)
    self.Hub:Signal("tabs")
end

function Tab:SetOrder(order)
    order = tonumber(order)
    if order then
        self.Order, self.Tab.Index = order, order
        self:Arrange()
    end
end

function Tab:SetVisible(shown)
    shown = shown ~= false
    if self.Destroyed or self.Listed == shown then
        return
    end
    self.Listed = shown
    self.Tab:Show(shown)
end

function Tab:Show()
    if not self.Destroyed then
        self.Hub:Select(self.Tab)
    end
end

function Tab:Hide()
    local library = self.Library
    if library.ActiveTab ~= self then
        return
    end
    for _, tab in library.Order do
        if tab ~= self and tab.Listed then
            tab:Show()
            return
        end
    end
end

function Tab:Destroy()
    if self.Destroyed then
        return
    end
    local library = self.Library
    self:SetVisible(false)
    self.Destroyed = true
    for _, inner in table.clone(self.SubTabs) do
        inner:Destroy()
    end
    for _, group in table.clone(self.Groups) do
        group:Destroy()
    end
    if self.ParentTab then
        drop(self.ParentTab.SubTabs, self)
        drop(self.ParentTab.Tab.Pages, self.Tab)
    elseif self.Tab ~= self.Hub.SettingsTab then
        drop(self.Hub.Tabs, self.Tab)
    end
    self.Hub:Signal("tabs")
    drop(library.Order, self)
    for name, tab in library.Tabs do
        if tab == self then
            library.Tabs[name] = nil
        end
    end
end

function Tab:Home()
    if not self.Main then
        self.Main = self:Box(nil, "Full", {})
    end
    return self.Main
end

for name in Group do
    if name:sub(1, 3) == "Add" and not Tab[name] then
        Tab[name] = function(self, ...)
            if self.Destroyed then
                return nil
            end
            local home = self:Home()
            return home[name](home, ...)
        end
    end
end

function Tab:AddKeyBox(first, second)
    local listener, expected = first, nil
    if type(first) ~= "function" then
        listener, expected = second, tostring(first)
    end
    if type(listener) ~= "function" then
        Level.Fail("Emberpine: AddKeyBox needs a function that gets the typed key")
    end
    local home, library = self:Home(), self.Library
    local input = home:Make("Input", nil, {})
    input.Now, input.Text = "", "Key"
    input:Begin(home.Section:Text({ Empty = "Paste your key", Id = fresh(), Live = true, Max = math.huge, Save = false, Text = "Key" }))
    local button = home:Make("Button", nil, {})
    button.Text = "Check Key"
    button.Func = function()
        if expected then
            library:SafeCallback(listener, input.Now == expected, input.Now)
        else
            library:SafeCallback(listener, input.Now)
        end
    end
    button:Begin(home.Section:Button({ Pressed = button.Func, Text = button.Text }))
end

function Tab:UpdateWarningBox(info)
    local box = self.WarningBox
    for _, name in { "IsNormal", "LockSize", "Visible" } do
        if type(info[name]) == "boolean" then
            box[name] = info[name]
        end
    end
    for _, name in { "Title", "Text" } do
        if info[name] ~= nil then
            box[name] = tostring(info[name])
        end
    end
    if not self.Warning then
        local group = self:Box(nil, "Full", { Top = true })
        drop(self.Tab.Sections, group.Section)
        table.insert(self.Tab.Sections, 1, group.Section)
        self.Warning = group:Make("Label", nil, {})
        self.Warning:Begin(group.Section:Label({ Text = "" }))
    end
    self.Warning.Item.Options.State = box.IsNormal and "strong" or "bad"
    self.Warning:SetText(("<b>%s</b>\n%s"):format(box.Title, box.Text))
    self.Warning.Group:SetVisible(box.Visible)
end

function Tab:SetTooltip(text)
    self.Tooltip = text
end

quiet("Resize Hover RefreshSides SetMaxHeight UpdateCorners UpdateTabInfo", Tab)

function tabShape.__index(self, key)
    if key == "ActiveSubTab" then
        local first
        for _, page in self.Tab.Pages do
            for _, inner in self.SubTabs do
                if inner.Tab == page and inner.Listed then
                    if page == self.Tab.Current then
                        return inner
                    end
                    first = first or inner
                end
            end
        end
        return first
    elseif key == "Container" and not rawget(self, "Destroyed") then
        return self:Home().Container
    elseif key == "Elements" then
        return self:Home().Elements
    end
    local found = Tab[key]
    if found == nil then
        return part(self, key)
    end
    return found
end

local function press(scope, parent, name, given)
    local style = given.Variant or "Primary"
    return scope:Make("TextButton", {
        AutomaticSize = Enum.AutomaticSize.X,
        Bold = true,
        Corner = 6,
        LayoutOrder = tonumber(given.Order) or 0,
        Pad = { 0, 14, 0, 14 },
        Paint = {
            BackgroundColor3 = style == "Primary" and "lamp" or "raise",
            TextColor3 = style == "Primary" and "ink" or style == "Destructive" and "bad" or "text",
        },
        Size = UDim2.fromOffset(60, Fit.Row(34)),
        Text = plain(given.Title or name),
        TextXAlignment = Enum.TextXAlignment.Center,
    }, parent)
end

local function dialogs(library, hub, idx, info)
    local scope = Scope.new(hub.Scope)
    local dialog = loose(hub, library, "Dialog")
    dialog.Type, dialog.OutsideClickDismiss = "Dialog", info.OutsideClickDismiss ~= false
    dialog.Rows = {}
    hub.Boxes = hub.Boxes or {}
    hub.Boxes[dialog] = true
    local footer = {}
    local back = scope:Make("TextButton", {
        BackgroundColor3 = Color3.new(),
        BackgroundTransparency = 0.45,
        Modal = true,
        Size = UDim2.fromScale(1, 1),
        Visible = hub.Open,
        ZIndex = 45,
    })
    local frame = scope:Make("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Active = true,
        AutomaticSize = Enum.AutomaticSize.Y,
        Corner = 10,
        Pad = { 16, 4, 14, 4 },
        Paint = { BackgroundColor3 = "surf" },
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(math.min(400, Surface.Area(hub).X / Surface.Factor(hub) - 24), 0),
    }, back)
    Surface.Scale(hub, scope, frame)
    scope:Make("UIListLayout", { Padding = UDim.new(0, 8) }, frame)
    local function words(order, size, color, own)
        local label = scope:Make("TextLabel", {
            AutomaticSize = Enum.AutomaticSize.Y,
            Bold = size == 22,
            LayoutOrder = order,
            Pad = { 0, 14, 0, 14 },
            Paint = { TextColor3 = color },
            RichText = true,
            Size = UDim2.fromScale(1, 0),
            TextSize = size,
            TextWrapped = true,
        }, frame)
        if typeof(own) == "Color3" then
            label.TextColor3 = own
        end
        return label
    end
    local head = words(1, 22, "text", info.TitleColor)
    local text = words(2, 19, "dim", info.DescriptionColor)
    local body = scope:Make("Frame", {
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        LayoutOrder = 3,
        Size = UDim2.fromScale(1, 0),
    }, frame)
    scope:Make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Wraps = true }, body)
    local row = scope:Make("Frame", {
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        LayoutOrder = 9,
        Pad = { 4, 14, 0, 14 },
        Size = UDim2.fromScale(1, 0),
    }, frame)
    scope:Make("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        HorizontalAlignment = Enum.HorizontalAlignment.Right,
        Padding = UDim.new(0, 8),
        Wraps = true,
    }, row)

    function dialog:SetTitle(title)
        head.Text = tostring(title or "")
    end

    function dialog:SetDescription(about)
        text.Text = tostring(about or "")
        text.Visible = text.Text ~= ""
    end

    function dialog:Dismiss()
        if self.Destroyed then
            return
        end
        Group.Destroy(self)
        hub.Boxes[self] = nil
        if library.ActiveDialog == self then
            library.ActiveDialog = nil
        end
        if idx ~= nil and library.Dialogues[idx] == self then
            library.Dialogues[idx] = nil
        end
        scope:Sweep()
    end
    dialog.Destroy = dialog.Dismiss

    function dialog:RemoveFooterButton(name)
        if footer[name] then
            footer[name].Scope:Sweep()
            footer[name] = nil
        end
    end

    function dialog:SetButtonDisabled(name, disabled)
        local button = footer[name]
        if button then
            button.Off = disabled == true
            Safe.Put(button.Object, "TextTransparency", button.Off and 0.6 or 0)
        end
    end

    function dialog:SetButtonOrder(name, order)
        if footer[name] then
            footer[name].Object.LayoutOrder = tonumber(order) or 0
        end
    end

    function dialog:AddFooterButton(name, given)
        self:RemoveFooterButton(name)
        given = given or {}
        local own = Scope.new(scope)
        local button = { Object = press(own, row, name, given), Scope = own }
        footer[name] = button
        own:Connect(button.Object.Activated, function()
            if button.Off or self.Destroyed then
                return
            end
            library:SafeCallback(given.Callback, self)
            if info.AutoDismiss ~= false then
                self:Dismiss()
            end
        end)
        local wait = tonumber(given.WaitTime) or 0
        if wait > 0 then
            self:SetButtonDisabled(name, true)
            own:Add(task.delay(wait, function()
                if footer[name] == button then
                    self:SetButtonDisabled(name, false)
                end
            end))
        end
    end

    local drawn = 0
    local function fill()
        while drawn < #dialog.Section.Items do
            drawn += 1
            local item = dialog.Section.Items[drawn]
            dialog.Rows[item] = Controls.Draw(scope, item, body, drawn, hub)
        end
    end
    hub:Listen("content", scope, fill)
    hub:Listen("open", scope, function()
        back.Visible = hub.Open
    end)
    scope:Connect(back.Activated, function()
        if dialog.OutsideClickDismiss then
            dialog:Dismiss()
        end
    end)
    dialog:SetTitle(info.Title or "Dialog")
    dialog:SetDescription(info.Description)
    for name, given in info.FooterButtons or {} do
        if type(name) == "number" and given.Id then
            name = given.Id
        end
        dialog:AddFooterButton(name, given)
    end
    back.Parent = hub.Gui
    if idx ~= nil then
        library.Dialogues[idx] = dialog
    end
    library.ActiveDialog = dialog
    Level.Wrap(dialog)
    return dialog
end

local Note = {}
Note.__index = Note

function Note:Words()
    local title, text = self.Title, self.Description
    if title == nil or title == "" then
        title, text = text or "", nil
    end
    text = text and plain(text) or ""
    if tonumber(self.Steps) then
        text ..= (text ~= "" and "\n" or "") .. ("Step %s of %s"):format(tostring(self.Step), tostring(self.Steps))
    end
    return plain(title), text
end

function Note:Post(toast, muted)
    local left = math.huge
    if self.Ends then
        left = math.max(0.1, self.Ends - os.clock())
    end
    local title, text = self:Words()
    local alone = not self.Ends or self.Steps or self.Changed
    self.Entry = toast:Push(title, text, nil, left, { Alone = alone }, muted)
    self.Entry.Fixed = self.Fixed
    if self.Entry.Closed and self.Ends then
        task.delay(left, self.Destroy, self, "timer")
    end
end

function Note:Redraw()
    if not self.Destroyed then
        local entry = self.Entry
        self.Changed = true
        for other in self.Library.Notifications do
            if other ~= self and other.Entry == entry and not entry.Closed then
                self:Post(entry.Toast)
                return
            end
        end
        local ends = entry.Until
        entry:Set(self:Words())
        entry.Until, entry.Key = ends, {}
    end
end

function Note:ChangeTitle(text)
    self.Title = tostring(text)
    self:Redraw()
end

function Note:ChangeDescription(text)
    self.Description = tostring(text)
    self:Redraw()
end

function Note:ChangeStep(step)
    if tonumber(self.Steps) then
        self.Step = math.clamp(tonumber(step) or 0, 0, tonumber(self.Steps))
        self:Redraw()
    end
end

function Note:Destroy(reason)
    if self.Destroyed then
        return
    end
    self.Destroyed = true
    local library, entry = self.Library, self.Entry
    library.Notifications[self] = nil
    if self.Link then
        self.Link:Disconnect()
    end
    if typeof(self.Time) == "Instance" then
        pcall(self.Time.Destroy, self.Time)
    end
    local shared = false
    for other in library.Notifications do
        shared = shared or other.Entry == entry
    end
    if entry and not shared then
        entry:Close()
    end
    if self.Callback then
        task.spawn(library.SafeCallback, library, self.Callback, reason or "script")
    end
end

quiet("Resize", Note)

local function scheme(target)
    local colors = Theme.Colors
    target.BackgroundColor = colors.bg
    target.MainColor = colors.raise
    target.AccentColor = colors.lamp
    target.OutlineColor = colors.line
    target.FontColor = colors.text
    target.RedColor, target.Red = colors.bad, colors.bad
    target.DestructiveColor = colors.bad
    target.DarkColor, target.Dark = Color3.new(), Color3.new()
    target.WhiteColor, target.White = Color3.new(1, 1, 1), Color3.new(1, 1, 1)
    target.Font = Scope.Regular
    target.BackgroundImage = target.BackgroundImage or ""
    return target
end

local helpers = {}

function helpers:DropdownDivider(title)
    return { DropdownDivider = true, Title = title }
end

function helpers:Validate(given, template)
    if type(given) ~= "table" then
        return template
    end
    for name, value in template or {} do
        if type(name) == "number" then
            continue
        end
        if type(value) == "table" then
            given[name] = self:Validate(given[name], value)
        elseif given[name] == nil then
            given[name] = value
        end
    end
    return given
end

function helpers:GetIcon(name)
    local kind = type(name)
    local image = (kind == "string" or kind == "number") and Icons.Find(name) or nil
    return image and { IconName = tostring(name), ImageRectOffset = Vector2.zero, ImageRectSize = Vector2.zero, Url = image } or nil
end

helpers.GetCustomIcon = helpers.GetIcon

function helpers:GetBetterColor(color, add)
    local step = add * 2 / 255
    return Color3.new(math.clamp(color.R + step, 0, 1), math.clamp(color.G + step, 0, 1), math.clamp(color.B + step, 0, 1))
end

function helpers:GetLighterColor(color)
    local h, s, v = color:ToHSV()
    return Color3.fromHSV(h, math.max(0, s - 0.1), math.min(1, v + 0.1))
end

function helpers:GetDarkerColor(color)
    local h, s, v = color:ToHSV()
    return Color3.fromHSV(h, s, v / 2)
end

function helpers:GetKeyString(code)
    if code.EnumType == Enum.KeyCode and code.Value > 33 and code.Value < 127 then
        return string.char(code.Value)
    end
    return code.Name
end

function helpers:GetTextBounds(text, font, size, width)
    local ok, bounds = pcall(function()
        local params = Instance.new("GetTextBoundsParams")
        params.Text, params.RichText, params.Font, params.Size = text, true, font, size
        params.Width = width or workspace.CurrentCamera.ViewportSize.X - 32
        return Env.Text:GetTextBoundsAsync(params)
    end)
    if ok and bounds then
        return math.ceil(bounds.X), math.ceil(bounds.Y)
    end
    return math.ceil(#tostring(text) * size / 2), size
end

function helpers:MouseIsOverFrame(frame, point)
    local at, size = frame.AbsolutePosition, frame.AbsoluteSize
    return point.X >= at.X and point.X <= at.X + size.X and point.Y >= at.Y and point.Y <= at.Y + size.Y
end

function helpers:IsInsideFrame(outer, inner)
    local at, size = inner.AbsolutePosition, inner.AbsoluteSize
    return self:MouseIsOverFrame(outer, at) and self:MouseIsOverFrame(outer, at + size)
end

local function piece(class, props, parent)
    local object = Instance.new(class)
    for name, value in props do
        set(object, name, value)
    end
    object.Parent = parent
    return object
end

function helpers:MakeCover(holder)
    return piece("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, holder)
end

function helpers:MakeLine(frame, info)
    info = info or {}
    return piece("Frame", {
        AnchorPoint = info.AnchorPoint or Vector2.zero,
        BackgroundColor3 = self.Scheme.OutlineColor,
        BorderSizePixel = 0,
        LayoutOrder = info.LayoutOrder or 0,
        Position = info.Position or UDim2.new(),
        Size = info.Size or UDim2.new(1, 0, 0, 1),
        ZIndex = info.ZIndex or 1,
    }, frame)
end

function helpers:AddOutline(frame)
    local border = Enum.ApplyStrokeMode.Border
    return piece("UIStroke", { ApplyStrokeMode = border, Color = self.Scheme.OutlineColor }, frame),
        piece("UIStroke", { ApplyStrokeMode = border, Color = self.Scheme.DarkColor, Thickness = 1.5 }, frame)
end

function helpers:MakeOutline(frame, corner, order)
    local holder = piece("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = order or 1 }, frame)
    self:AddOutline(holder)
    if tonumber(corner) then
        piece("UICorner", { CornerRadius = UDim.new(0, corner) }, holder)
    end
    return holder, holder
end

function helpers:AddBlank(frame, size)
    return piece("Frame", { BackgroundTransparency = 1, Size = size or UDim2.new() }, frame)
end

function helpers:CreateIcon(icon, props, button)
    local object = piece(button and "ImageButton" or "ImageLabel", { BackgroundTransparency = 1 })
    for name, value in props or {} do
        if name ~= "Parent" then
            set(object, name, type(value) == "string" and self.Scheme[value] or value)
        end
    end
    self:ApplyIcon(object, icon)
    object.Parent = props and props.Parent
    return object
end

function helpers:ApplyIcon(target, icon)
    if type(icon) ~= "table" then
        icon = self:GetCustomIcon(icon)
    end
    set(target, "Image", icon and icon.Url or "")
    return target
end

function helpers:ApplyLucideIcon(target, icon, turn)
    self:ApplyIcon(target, icon)
    set(target, "Rotation", turn or 0)
end

quiet(
    "SetWatermark SetWatermarkVisibility SetFont SetIconModule SetBackgroundImage UpdateSearch UpdateAddons UpdateNotificationPositions ResetCursorIcon ResetCursorCross ChangeCursorIcon ChangeCursorIconColor ChangeCursorIconSize ChangeCursorCrossColor PlayTabAnimation MakeResizable MakeBoxPopOut",
    helpers
)

for _, class in { Element, View, Clip, Group, Tab, Note } do
    Level.Wrap(class)
end

Level.Wrap(helpers)

function Obsidian.Library()
    local touch = Safe.Read(Env.Input, "TouchEnabled", false) and not Safe.Read(Env.Input, "MouseEnabled", true)
    local Library = {
        Animations = {},
        Buttons = {},
        CantDragForced = false,
        ContextMenus = {},
        CornerRadius = 6,
        Corners = {},
        Cursor = {},
        DependencyBoxes = {},
        Dialogues = {},
        DPIScale = 1,
        DraggableElements = {},
        ForceCheckbox = false,
        GlobalSearch = false,
        ImageManager = {
            GetAsset = function()
                return ""
            end,
        },
        IsLightTheme = false,
        IsMobile = touch,
        IsRobloxFocused = true,
        KeybindToggles = {},
        Keys = {},
        Labels = {},
        LocalPlayer = Env.Player,
        MinSize = Vector2.new(440, 300),
        NotifyOnError = false,
        NotifySide = "Right",
        Notifications = {},
        NotifyTweenInfo = TweenInfo.new(0.25),
        Options = {},
        Order = {},
        OriginalMinSize = Vector2.new(440, 300),
        Pickers = {},
        Registry = {},
        Scales = {},
        ScalesOffset = {},
        Scheme = scheme({}),
        Searching = false,
        SearchText = "",
        ShowCustomCursor = true,
        ShowToggleFrameInKeybinds = true,
        Signals = {},
        SpecificCorners = {},
        TabButtons = {},
        Tabs = {},
        TextScale = Fit.Ratio(),
        TextScaleSignals = {},
        Toggles = {},
        TweenInfo = TweenInfo.new(0.1),
        Unloaded = false,
        UnloadSignals = {},
    }
    for _, name in
        { "ColorPickerTransition", "DropdownTransition", "GroupboxTween", "KeyPickerTransition", "RotatingChevronTween", "TabTransition" }
    do
        Library[name .. "Info"] = TweenInfo.new(0.2)
    end
    pcall(function()
        Library.DevicePlatform = Env.Input:GetPlatform()
    end)
    quiet("AddAsset DownloadAsset", Library.ImageManager)
    quiet("ResetCross ResetIcon ResetCursor ChangeCrossColor ChangeIcon ChangeIconColor ChangeIconSize", Library.Cursor)
    local hub, early, bind, finished, rehost
    local noted, windows, names = 0, {}, {}

    local function bare(id)
        return (tostring(id):gsub("[^%w\128-\255]", ""):lower())
    end

    function Library:SafeCallback(listener, ...)
        if type(listener) ~= "function" then
            return
        end
        local results = table.pack(Level.Trace(listener, ...))
        if results[1] then
            return table.unpack(results, 2, results.n)
        end
        if hub then
            hub:Log(results[2])
        end
        if Library.NotifyOnError then
            Library:Notify((results[2]:match("^[^\n]*")))
        end
        return nil
    end

    function Library:UpdateDependencyBoxes()
        for _, box in table.clone(Library.DependencyBoxes) do
            box:Update()
        end
    end

    local function recolor(only)
        scheme(Library.Scheme)
        for object, props in only and { [only] = Library.Registry[only] } or Library.Registry do
            for property, name in props do
                local value
                if type(name) == "function" then
                    local ok, given = Level.Call(name)
                    value = ok and given or nil
                else
                    value = Library.Scheme[name]
                end
                if value ~= nil then
                    set(object, property, value)
                end
            end
        end
    end

    function Library:UpdateColorsUsingRegistry()
        recolor()
    end

    function Library:AddToRegistry(object, props)
        Library.Registry[object] = props
        recolor(object)
    end

    function Library:RemoveFromRegistry(object)
        Library.Registry[object] = nil
    end

    local function hook(toast)
        local close = toast.Close
        toast.Close = function(self, entry)
            close(self, entry)
            local late = entry.Until and os.clock() >= entry.Until - 0.01
            for note in table.clone(Library.Notifications) do
                if note.Entry == entry then
                    note:Destroy(late and "timer" or "user")
                end
            end
        end
        return toast
    end

    local function board()
        if hub then
            return hub.Toast
        end
        if not early then
            early = {
                Closed = false,
                Listen = Hub.Listen,
                Log = nothing,
                Look = { Messages = true, Size = 100, Text = 100 },
                Scope = Scope.new(),
                Signals = {},
            }
            early.Gui = early.Scope:Make("ScreenGui", {
                DisplayOrder = 900,
                IgnoreGuiInset = true,
                Name = Env.Name(),
                ResetOnSpawn = false,
                ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
            })
            Env.Place(early.Gui)
            Toast.Attach(early)
            hook(early.Toast)
            Library:SetNotifySide(Library.NotifySide)
        end
        return early.Toast
    end

    local function adopt()
        hook(hub.Toast)
        if not early then
            return
        end
        local old = early
        early = nil
        local notes = {}
        for note in Library.Notifications do
            table.insert(notes, note)
        end
        table.sort(notes, function(a, b)
            return a.Index < b.Index
        end)
        for _, note in notes do
            note:Post(hub.Toast, hub.Look.Messages == false)
        end
        if rehost then
            rehost()
        end
        old.Closed = true
        old.Scope:Sweep()
    end

    function Library:Notify(...)
        local info, seconds, sound, volume = ...
        if type(info) ~= "table" then
            info = { Description = tostring(info), SoundId = sound, Time = seconds, Volume = volume }
        end
        noted += 1
        local note = setmetatable({
            Index = noted,
            Callback = type(info.Callback) == "function" and info.Callback or nil,
            Description = info.Description ~= nil and tostring(info.Description) or nil,
            Destroyed = false,
            Library = Library,
            Persist = info.Persist == true,
            Step = tonumber(info.Steps),
            Steps = info.Steps,
            Time = info.Time or 5,
            Title = info.Title ~= nil and tostring(info.Title) or nil,
        }, Note)
        if typeof(note.Time) == "Instance" then
            note.Link = note.Time.Destroying:Connect(function()
                note:Destroy("timer")
            end)
        elseif not note.Persist then
            note.Ends = os.clock() + (tonumber(note.Time) or 5)
        end
        note:Post(board(), hub ~= nil and (hub.Closed or hub.Look.Messages == false))
        Library.Notifications[note] = note
        if info.SoundId then
            pcall(function()
                local id = info.SoundId
                local noise = Instance.new("Sound")
                noise.SoundId = type(id) == "number" and "rbxassetid://" .. id or id
                noise.Volume = tonumber(info.Volume) or 3
                noise.PlayOnRemove = true
                noise.Parent = game:GetService("SoundService")
                noise:Destroy()
            end)
        end
        return note
    end

    function Library:SetNotifySide(side)
        side = tostring(side)
        Library.NotifySide = side
        local toast = hub and not hub.Closed and hub.Toast or early and early.Toast
        if toast then
            local word = side:lower()
            local left, top = word:find("left") ~= nil, word:find("top") ~= nil
            local holder = toast.Holder
            Safe.Put(holder, "AnchorPoint", Vector2.new(left and 0 or 1, top and 0 or 1))
            holder.Position = UDim2.new(left and 0 or 1, left and 14 or -14, top and 0 or 1, top and 14 or -14)
        end
    end

    function Library:SetDPIScale(percent)
        percent = tonumber(percent)
        if not percent then
            return
        end
        Library.DPIScale = percent / 100
        if hub and not hub.Closed then
            hub.Look.Size = Fit.Percent(percent, 60, 150)
            hub:Signal("look")
        end
    end

    function Library:MakeDraggable(object, handle)
        if not hub or typeof(object) ~= "Instance" then
            return
        end
        local from, start
        Pointer.Drag(hub.Scope, typeof(handle) == "Instance" and handle or object, {
            Start = function(input)
                from, start = input.Position, object.Position
                return not Library.CantDragForced
            end,
            Move = function(input)
                local gap = input.Position - from
                object.Position = UDim2.new(start.X.Scale, start.X.Offset + gap.X, start.Y.Scale, start.Y.Offset + gap.Y)
            end,
        })
    end

    local waiting, slots = {}, setmetatable({}, { __mode = "k" })

    local function float(text, image, size, run, button)
        button = button or { Connections = {}, Destroyed = false }
        if not hub or hub.Closed then
            button.Button = Instance.new("TextButton")
            local early = { text, image, size, run, button }
            if not hub then
                table.insert(waiting, early)
            end
            function button:SetText(words)
                early[1] = words
            end
            function button:SetIcon(name)
                early[2] = early[2] and name
            end
            function button:SetIconSize(pixels)
                early[3] = pixels
            end
            function button:Destroy()
                self.Destroyed = true
                drop(waiting, early)
            end
            Level.Wrap(button)
            return button
        end
        local slot, taken = 0, {}
        for _, other in Library.DraggableElements do
            taken[slots[other] or -1] = true
        end
        while taken[slot] do
            slot += 1
        end
        local scope = Scope.new(hub.Scope)
        local function high()
            return image and 44 or Fit.Row(40)
        end
        local function home()
            return UDim2.fromOffset(6, 6 + math.max(50, Fit.Row(46)) * slot)
        end
        local rest = home()
        local object = scope:Make("TextButton", {
            AutomaticSize = Enum.AutomaticSize.X,
            Bold = true,
            Corner = 8,
            Pad = { 0, 12, 0, 12 },
            Paint = { BackgroundColor3 = "bg", TextColor3 = "text" },
            Position = rest,
            Size = UDim2.fromOffset(44, high()),
            Text = image and "" or plain(text or "Button"),
            TextXAlignment = Enum.TextXAlignment.Center,
            ZIndex = 9,
        }, hub.Gui)
        button.Button = object
        slots[object] = slot
        table.insert(Library.DraggableElements, object)
        local picture
        if image then
            picture = scope:Make("ImageLabel", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Image = Icons.Find(image) or "",
                Position = UDim2.fromScale(0.5, 0.5),
                Size = UDim2.fromOffset(size or 24, size or 24),
            }, object)
        end
        hub:Listen("text", scope, function()
            Safe.Put(object, "TextSize", Fit.Size(19))
            object.Size = UDim2.fromOffset(44, high())
            if object.Position == rest then
                rest = home()
                object.Position = rest
            end
        end)
        local from, start, moved
        Pointer.Drag(scope, object, {
            Start = function(input)
                from, start, moved = input.Position, object.Position, false
            end,
            Move = function(input)
                local gap = input.Position - from
                if not Library.CantDragForced and (moved or gap.Magnitude > 6) then
                    moved = true
                    object.Position = UDim2.new(start.X.Scale, start.X.Offset + gap.X, start.Y.Scale, start.Y.Offset + gap.Y)
                end
            end,
            Stop = function(lost)
                if not lost and not moved and not scope.Dead then
                    task.spawn(Library.SafeCallback, Library, run, button)
                end
            end,
        })
        function button:SetText(words)
            object.Text = plain(words)
        end
        function button:SetIcon(name)
            if picture and Icons.Find(name) then
                picture.Image = Icons.Find(name)
            end
        end
        function button:SetIconSize(pixels)
            if picture then
                picture.Size = UDim2.fromOffset(pixels, pixels)
            end
        end
        function button:Destroy()
            self.Destroyed = true
            drop(Library.DraggableElements, object)
            scope:Sweep()
        end
        Level.Wrap(button)
        return button
    end

    function Library:AddDraggableButton(first, run)
        if type(first) == "table" then
            first, run = first.Text, first.Callback or first.Func
        end
        return float(first, nil, nil, run)
    end

    function Library:AddDraggableImageButton(first, size, run)
        if type(first) == "table" then
            first, size, run = first.Icon, first.IconSize, first.Callback or first.Func
        end
        return float(nil, first or "circle", tonumber(size), run)
    end

    function Library:AddDraggableLabel(given)
        local label = { Connections = {}, Destroyed = false, Label = Instance.new("TextLabel") }
        label.Label.Text = tostring(type(given) == "table" and given.Text or given or "")
        function label:SetText(text)
            set(self.Label, "Text", tostring(text))
        end
        function label:SetVisible(shown)
            set(self.Label, "Visible", shown)
        end
        function label:Destroy()
            self.Destroyed = true
            self.Label:Destroy()
        end
        quiet("SetIcon SetIconPosition", label)
        Level.Wrap(label)
        return label
    end

    function Library:AddDraggableMenu(name)
        local label = Instance.new("TextLabel")
        label.Text = tostring(name or "")
        return Instance.new("Frame"), Instance.new("Frame"), label, Instance.new("Frame"), Instance.new("UIPadding")
    end

    function Library:AddContextMenu(holder)
        local menu = { Active = false, Holder = holder, Menu = Instance.new("ScrollingFrame") }
        quiet("SetSize SetPosition", menu)
        function menu:Open()
            self.Active = true
        end
        function menu:Close()
            self.Active = false
        end
        function menu:Toggle()
            self.Active = not self.Active
        end
        function menu:Destroy()
            self.Active = false
            self.Menu:Destroy()
        end
        return menu
    end

    function Library:AddTooltip(text, disabled, object)
        local tip = { Disabled = false }
        local scope = hub and Scope.new(hub.Scope)
        if hub and not hub.Closed and typeof(object) == "Instance" then
            hub.Tip.Bind(scope, object, function()
                local words = tip.Disabled and disabled or not tip.Disabled and text or nil
                return words and plain(words)
            end)
        end
        function tip:Destroy()
            if scope then
                scope:Sweep()
            end
        end
        return tip
    end

    function Library:CreateLoading(info)
        if Library.ActiveLoading then
            return Library.ActiveLoading
        end
        info = info or {}
        local stand = {}
        setmetatable(stand, {
            __index = function()
                return function()
                    return stand
                end
            end,
        })
        local loading = {
            CurrentStep = tonumber(info.CurrentStep) or 0,
            Destroyed = false,
            IsError = false,
            ShowSidebar = info.ShowSidebar == true,
            Sidebar = stand,
            TotalSteps = tonumber(info.TotalSteps) or 10,
        }
        loading.TotalSteps = math.max(0, loading.TotalSteps)
        local message, about, problem = "Loading", nil, "Something went wrong."
        local choices, card = {}, nil
        local note = Library:Notify({ Persist = true, Title = info.Title or "Loading" })
        note.Fixed, note.Entry.Fixed = true, true
        local function show()
            if loading.IsError then
                note:ChangeDescription(problem)
                return
            end
            local step = ("%s of %s"):format(tostring(loading.CurrentStep), tostring(loading.TotalSteps))
            note:ChangeDescription(message .. (about and "\n" .. about or "") .. "\n" .. step)
        end
        local function offer()
            if card then
                card:Sweep()
                card = nil
            end
            if loading.Destroyed or not loading.IsError or #choices == 0 then
                return
            end
            local toast = board()
            card = Scope.new(toast.Hub.Scope)
            local frame = card:Make("Frame", {
                AutomaticSize = Enum.AutomaticSize.Y,
                Corner = 8,
                LayoutOrder = 1000000,
                Pad = { 10, 10, 10, 10 },
                Paint = { BackgroundColor3 = "bg" },
                Size = UDim2.fromScale(1, 0),
            }, toast.Holder)
            card:Make("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal,
                HorizontalAlignment = Enum.HorizontalAlignment.Right,
                Padding = UDim.new(0, 8),
                Wraps = true,
            }, frame)
            for _, choice in choices do
                card:Connect(press(card, frame, choice.Name, choice.Given).Activated, function()
                    Library:SafeCallback(choice.Given.Callback, loading)
                end)
            end
        end
        rehost = offer
        function loading:SetErrorButtons(buttons)
            choices = {}
            for name, given in type(buttons) == "table" and buttons or {} do
                if type(given) == "table" then
                    table.insert(choices, { Given = given, Name = tostring(name) })
                end
            end
            table.sort(choices, function(a, b)
                return a.Name < b.Name
            end)
            offer()
        end
        function loading:SetMessage(text)
            message = tostring(text)
            show()
        end
        function loading:SetDescription(text)
            about = text ~= nil and text ~= "" and tostring(text) or nil
            show()
        end
        function loading:SetCurrentStep(step)
            self.CurrentStep = math.clamp(tonumber(step) or 0, 0, self.TotalSteps)
            show()
        end
        function loading:SetTotalSteps(steps)
            self.TotalSteps = math.max(0, tonumber(steps) or self.TotalSteps)
            self:SetCurrentStep(self.CurrentStep)
        end
        function loading:ShowErrorPage(on)
            self.IsError = on == true
            show()
            offer()
        end
        function loading:SetErrorMessage(text)
            problem = tostring(text)
            show()
        end
        function loading:ShowSidebarPage(on)
            self.ShowSidebar = on == true
        end
        function loading:Destroy()
            if self.Destroyed then
                return
            end
            self.Destroyed = true
            Library.ActiveLoading, rehost = nil, nil
            offer()
            note:Destroy()
            if hub and not hub.Closed and not hub.Open then
                Library:Toggle(true)
            end
        end
        loading.Continue = loading.Destroy
        for _, name in { "WindowHeight", "WindowWidth", "ContentWidth", "SidebarWidth" } do
            loading[name] = tonumber(info[name])
            loading["Set" .. name] = function(self, size)
                self[name] = size
            end
        end
        quiet(
            "UpdateLayout RecalculateLoadingHeight RecalculateErrorHeight SetLoadingIcon SetLoadingIconTweenTime SetLoadingIconColor",
            loading
        )
        if hub and hub.Open then
            Library:Toggle(false)
        end
        Level.Wrap(loading)
        Library.ActiveLoading = loading
        loading:SetCurrentStep(loading.CurrentStep)
        return loading
    end

    function Library:Toggle(open)
        if not hub or hub.Closed then
            return
        end
        if type(open) ~= "boolean" then
            open = not hub.Open
        end
        hub:Toggle(open)
    end

    function Library:OnUnload(listener)
        table.insert(Library.UnloadSignals, listener)
    end

    function Library:OnTextScale(listener)
        table.insert(Library.TextScaleSignals, listener)
    end

    local function rescale()
        if Library.Unloaded or Library.TextScale == Fit.Ratio() then
            return
        end
        Library.TextScale = Fit.Ratio()
        for _, listener in table.clone(Library.TextScaleSignals) do
            Library:SafeCallback(listener, Library.TextScale)
        end
    end

    function Library:GiveSignal(connection)
        local kind = typeof(connection)
        if kind == "RBXScriptConnection" or kind == "RBXScriptSignal" or kind == "table" then
            table.insert(Library.Signals, connection)
        end
        return connection
    end

    local themed = function()
        recolor()
    end

    local function finish()
        if finished then
            return
        end
        finished = true
        Library.Unloaded = true
        if Library.Chord and Env.Shared.EmberpineChord == Library.Chord then
            Env.Shared.EmberpineChord = nil
        end
        Theme.Listeners[themed] = nil
        for _, connection in Library.Signals do
            pcall(function()
                connection:Disconnect()
            end)
        end
        for _, listener in table.clone(Library.UnloadSignals) do
            Library:SafeCallback(listener)
        end
        if Library.ActiveLoading then
            Library.ActiveLoading:Destroy()
        end
        if early then
            early.Closed = true
            early.Scope:Sweep()
        end
        for note in table.clone(Library.Notifications) do
            note:Destroy()
        end
        for _, window in windows do
            if not window.Closed then
                window:Unload()
            end
        end
        for _, name in
            {
                "Buttons",
                "DependencyBoxes",
                "Dialogues",
                "DraggableElements",
                "Keys",
                "Labels",
                "Options",
                "Order",
                "Pickers",
                "Registry",
                "Signals",
                "Tabs",
                "TextScaleSignals",
                "Toggles",
                "UnloadSignals",
            }
        do
            table.clear(Library[name])
        end
        Library.ScreenGui, Library.KeybindFrame, Library.KeybindContainer, Library.KeybindMenu = nil, nil, nil, nil
        if Env.Shared.Library == Library then
            Env.Shared.Library = nil
        end
    end

    function Library:Unload()
        finish()
    end

    function Library.Follow(picker)
        if bind ~= picker or not hub or hub.Closed then
            return
        end
        if picker.Now ~= "None" and picker.Now ~= "Unknown" and not mouse[picker.Now] and #picker.Modifiers == 0 then
            hub:SetLook("Key", picker.Now)
        else
            hub.Look.Key = picker.DisplayValue
            hub:Signal("look")
        end
    end

    local function release()
        for _, picker in table.clone(Library.Pickers) do
            if Library.Unloaded then
                return
            end
            if picker.Down and not picker:GetState() then
                picker.Down = nil
                picker.Late = picker.Owner.Disabled or nil
                task.spawn(picker.Update, picker)
            end
        end
    end

    local function unchord(last)
        local mine = Library.Chord
        Library.Chord = nil
        if mine then
            mine.Last = last or ""
        end
        task.defer(function()
            if mine and Env.Shared.EmberpineChord == mine then
                Env.Shared.EmberpineChord = nil
            end
        end)
    end

    local function chord(name)
        local mine = Library.Chord
        local short = fromExtra[name]
        if short then
            if not table.find(mine.Names, short) and mine.Picker:Allows(name) then
                table.insert(mine.Names, short)
            end
        elseif name == "Escape" then
            unchord(name)
            mine.Picker:Draw()
        elseif mine.Picker:Allows(name) then
            unchord(name)
            mine.Picker:SetValue({ name, mine.Picker.Mode, mine.Names })
        end
    end

    local function press(input)
        local name = inputName(input)
        if name == "Escape" and Library.ActiveDialog and Library.ActiveDialog.OutsideClickDismiss then
            Library.ActiveDialog:Dismiss()
            return
        end
        if not name then
            return
        end
        Library.Keys[name] = true
        if Env.Shared.EmberpineCapture or Library.Unloaded then
            return
        end
        if Library.Chord then
            chord(name)
            return
        end
        local other = Env.Shared.EmberpineChord
        if other and (not other.Last or other.Last == name) then
            return
        end
        for _, picker in table.clone(Library.Pickers) do
            if Library.Unloaded then
                return
            end
            if picker.Now == name and picker.Mode ~= "Always" and not picker.Disabled and not picker.Owner.Disabled and picker:Ready() then
                task.spawn(picker.Strike, picker)
            end
        end
    end

    local function rowOf(box)
        for _, element in Library.Options do
            if element.Type == "Input" then
                for _, view in views(element.Item.Hub) do
                    local scope = view.Rows[element.Item]
                    if scope and scope.Frame and box:IsDescendantOf(scope.Frame) then
                        return element
                    end
                end
            end
        end
        return nil
    end

    local function watch(box)
        local element = rowOf(box)
        if not element or element.Watched then
            return
        end
        element.Watched = true
        local link
        link = box.FocusLost:Connect(function(enter)
            link:Disconnect()
            task.defer(function()
                element.Watched = nil
            end)
            if element.Finished and enter and not element:Stuck() then
                element:SetValue(box.Text)
            else
                element:Draw()
            end
        end)
    end

    local function listen()
        local scope, input = hub.Scope, Env.Input
        scope:Connect(input.InputBegan, press)
        scope:Connect(input.InputEnded, function(change)
            local name = inputName(change)
            if name then
                Library.Keys[name] = nil
                local mine = Library.Chord
                if mine and mine.Key == name then
                    unchord()
                    if not mine.Picker.Destroyed then
                        mine.Picker:SetValue({ name, mine.Picker.Mode, mine.With })
                    end
                end
                release()
            end
        end)
        scope:Connect(input.WindowFocusReleased, function()
            Library.IsRobloxFocused = false
            local mine = Library.Chord
            unchord()
            if mine and not mine.Picker.Destroyed then
                mine.Picker:Draw()
            end
            table.clear(Library.Keys)
            release()
        end)
        pcall(function()
            scope:Connect(input.WindowFocused, function()
                Library.IsRobloxFocused = true
            end)
        end)
        pcall(function()
            scope:Connect(input.TextBoxFocused, watch)
        end)
        local function refill(kind, make)
            for _, element in table.clone(Library.Options) do
                if element.Type == "Dropdown" and element.SpecialType == kind then
                    task.spawn(element.SetValues, element, make(element))
                end
            end
        end
        local function crowd(leaving)
            refill("Player", function(element)
                return people(element.ExcludeLocalPlayer ~= true, leaving)
            end)
        end
        scope:Connect(Env.Players.PlayerAdded, function()
            crowd()
        end)
        scope:Connect(Env.Players.PlayerRemoving, crowd)
        teams()
        if crews then
            for _, name in { "ChildAdded", "ChildRemoved" } do
                scope:Connect(crews[name], function()
                    refill("Team", teams)
                end)
            end
        end
    end

    local function binds()
        local frame = Instance.new("Frame")
        Safe.Put(frame, "BackgroundTransparency", 1)
        frame.Position = UDim2.new(0, 6, 0.5, 0)
        frame.Visible = hub.Look.List
        frame.Parent = hub.Gui
        hub.Scope:Add(frame)
        local last = frame.Visible
        hub.Scope:Connect(frame:GetPropertyChangedSignal("Visible"), function()
            last = frame.Visible
            if hub.Look.List ~= frame.Visible then
                hub.Look.List = frame.Visible
                hub:Signal("look")
            end
        end)
        hub:Listen("look", hub.Scope, function()
            if frame.Visible == last and last ~= hub.Look.List then
                last = hub.Look.List
                frame.Visible = last
            end
        end)
        local spare = Instance.new("Frame")
        spare.Visible = false
        local menu = {
            Collapsed = false,
            Container = Instance.new("Frame"),
            Frame = frame,
            SettingsContainer = Instance.new("Frame"),
            SettingsFrame = spare,
            SettingsOpen = false,
            VisibilityControl = false,
        }
        spare.Position = UDim2.fromOffset(6, 6)
        function menu:SetCollapsed(on)
            self.Collapsed = on == true
        end
        function menu:ToggleCollapsed()
            self.Collapsed = not self.Collapsed
        end
        function menu:SetSettingsOpen(on)
            self.SettingsOpen = on == true and self.VisibilityControl
        end
        function menu:ToggleSettings()
            self:SetSettingsOpen(not self.SettingsOpen)
        end
        function menu:SetVisibilityControl(on)
            self.VisibilityControl = on == true
            self.SettingsOpen = self.SettingsOpen and self.VisibilityControl
        end
        function menu:Destroy()
            Library.KeybindMenu = nil
        end
        quiet("RefreshSettings", menu)
        Library.KeybindFrame, Library.KeybindContainer, Library.KeybindMenu = frame, menu.Container, menu
    end

    function Library:CreateWindow(info)
        info = type(info) == "table" and info or {}
        local title = named(info.Title and plain(info.Title), "Script")
        local open = keyName(info.ToggleKeybind)
        local id = info.Id or (title:find("[\128-\255]") and title or title:gsub("[^%w]", "")) .. "Menu"
        local base, turn = id, 1
        while names[bare(id)] do
            turn += 1
            id = base .. turn
        end
        names[bare(id)] = true
        local mine = Hub.new({
            Configs = false,
            Id = id,
            OpenKey = open ~= "None" and not mouse[open] and open or "RightControl",
            Server = false,
            StartHidden = info.AutoShow == false or Library.ActiveLoading ~= nil,
            Title = title,
        }, true)
        hub = mine
        table.insert(windows, mine)
        hub.Busy = function()
            return Library.ActiveLoading ~= nil
        end
        hub:Ready()
        Library.Hub, Library.ScreenGui = hub, hub.Gui
        hub:Listen("text", hub.Scope, rescale)
        rescale()
        Theme.Listeners[themed] = true
        recolor()
        adopt()
        hub:OnClose(finish)
        if #windows == 1 then
            listen()
        end
        binds()
        local queued = waiting
        waiting = {}
        for _, early in queued do
            float(early[1], early[2], early[3], early[4], early[5])
        end
        Library:SetNotifySide(info.NotifySide or Library.NotifySide)
        if Library.DPIScale ~= 1 then
            Library:SetDPIScale(Library.DPIScale * 100)
        end
        if tonumber(info.CornerRadius) then
            Library.CornerRadius = info.CornerRadius
        end
        if info.ShowCustomCursor ~= nil then
            Library.ShowCustomCursor = info.ShowCustomCursor
        end

        local compact, wide = info.SidebarCompacted == true or info.Compact == true, 164
        local Window = { Library = Library, Tabs = Library.Tabs }
        local function enter(given)
            local own = given.Name == "Settings" and mine.SettingsTab
            local hubTab = own or mine:Tab(plain(given.Name), icon(given.Icon))
            local tab = newTab(Window, hubTab, given)
            if given.Order then
                tab:SetOrder(given.Order)
            end
            Library.Tabs[given.Name] = tab
            table.insert(Library.Order, tab)
            return tab
        end
        function Window:AddTab(...)
            return enter(tabInfo(...))
        end
        function Window:AddKeyTab(...)
            local given = tabInfo(...)
            given.Icon, given.IsKeyTab = given.Icon or "key", true
            return enter(given)
        end
        function Window:AddCustomTab(...)
            local given = tabInfo(...)
            given.IsCustomTab = true
            local tab = enter(given)
            local frame = Instance.new("Frame")
            Safe.Put(frame, "BackgroundTransparency", 1)
            frame.Size = UDim2.fromScale(1, 1)
            local home = tab:Home()
            home:Make("Custom", nil, {}):Begin(home.Section:Custom({ Height = 400, Object = frame }))
            rawset(tab, "Container", frame)
            return frame, tab
        end
        function Window:ChangeTitle(text)
            mine:SetTitle(plain(text))
        end
        function Window:Toggle(shown)
            if not mine.Closed then
                mine:Toggle(if type(shown) == "boolean" then shown else not mine.Open)
            end
        end
        function Window:AddDialog(idx, given)
            idx, given = split(idx, given)
            return dialogs(Library, mine, idx, given)
        end
        function Window:GetSidebarWidth()
            return compact and 48 or wide
        end
        function Window:SetSidebarWidth(width)
            wide = tonumber(width) or wide
        end
        function Window:IsSidebarCompacted()
            return compact
        end
        function Window:SetCompact(on)
            compact = on == true
        end
        function Window:SetFooter(text)
            self.Footer = text
        end
        function Window:SetCornerRadius(radius)
            Library.CornerRadius = math.min(tonumber(radius) or Library.CornerRadius, 20)
        end
        quiet("SetBackgroundImage SetAnimations SetAlwaysOnTop SetSnapping ShowTabInfo HideTabInfo RefreshTitleSize", Window)
        Level.Wrap(Window)
        setmetatable(Window, {
            __index = function(_, key)
                if key == "MainFrame" then
                    return mine.Window.Frame or mine.Gui
                end
                return nil
            end,
        })
        Library.Window = Window
        return Window
    end

    local live = {
        ActiveTab = function()
            for _, tab in Library.Order do
                if hub and tab.Tab == hub.Window.Tab then
                    return tab
                end
            end
            return Library.Order[1]
        end,
        Toggled = function()
            return hub ~= nil and not hub.Closed and hub.Open
        end,
        ToggleKeybind = function()
            return bind or keyCode(hub and hub.Look.Key) or Enum.KeyCode.RightControl
        end,
    }
    Level.Wrap(Library, "SafeCallback")
    setmetatable(Library, {
        __index = function(_, key)
            local read = live[key]
            if read then
                return read()
            end
            return helpers[key]
        end,
        __newindex = Level.Cover(function(_, key, value)
            if key == "ToggleKeybind" then
                local picker = type(value) == "table" and value.Type == "KeyPicker"
                bind = picker and value or nil
                if picker then
                    Library.Follow(value)
                    local own = hub and hub.Items["Emberpine.Key"]
                    if own then
                        own:Show(false)
                    end
                elseif hub and keyName(value) ~= "None" and not mouse[keyName(value)] then
                    hub:SetLook("Key", keyName(value))
                end
            elseif key == "Toggled" then
                Library:Toggle(value == true)
            else
                rawset(Library, key, value)
            end
        end),
    })
    Env.Shared.Library = Library
    return Library
end

local function saved(value)
    if type(value) == "string" or type(value) == "number" or type(value) == "boolean" or value == nil then
        return value
    end
    local ok, name = pcall(function()
        return value.Name
    end)
    return ok and type(name) == "string" and name or tostring(value)
end

local function pack(place)
    return { X = { Offset = place.X.Offset, Scale = place.X.Scale }, Y = { Offset = place.Y.Offset, Scale = place.Y.Scale } }
end

local function unpackPlace(place)
    local ok, made = pcall(function()
        return UDim2.new(place.X.Scale, place.X.Offset, place.Y.Scale, place.Y.Offset)
    end)
    return ok and made or nil
end

local function kept(element)
    return element.Value or element.Item ~= nil and element.Item.Rest == true
end

local writers = {
    Toggle = function(element)
        return { value = kept(element) }
    end,
    Slider = function(element)
        return { value = tostring(element.Value) }
    end,
    Dropdown = function(element)
        if not element.Multi then
            return { multi = false, value = saved(element.Now) }
        end
        local list, map, words = {}, {}, true
        for value in element.Now do
            value = saved(value)
            words = words and type(value) == "string"
            table.insert(list, value)
            map[value] = true
        end
        return { multi = true, value = words and map or list }
    end,
    Input = function(element)
        return { text = tostring(element.Value) }
    end,
    KeyPicker = function(element)
        local on = element.Toggled
        if element.SyncToggleState and element.Mode == "Toggle" then
            on = kept(element.Owner)
        end
        return { key = element.Value, mode = element.Mode, modifiers = element.Modifiers, toggled = on }
    end,
    ColorPicker = function(element)
        return { transparency = element.Transparency, value = element.Value:ToHex() }
    end,
}

function Obsidian.SaveManager()
    local Save = { Folder = "ObsidianLibSettings", Ignore = {}, LoadingOrder = {}, Made = {}, SubFolder = "", UseLoadingOrder = false }

    local function folder()
        return Save.Folder .. "/settings" .. (Save.SubFolder ~= "" and "/" .. Save.SubFolder or "")
    end

    local function path(name)
        return folder() .. "/" .. name .. ".json"
    end

    local function bad(name)
        return type(name) ~= "string" or name:gsub("%s", "") == "" or name:lower() == "autoload" or name:find('[/\\:%*%?"<>|]') ~= nil
    end

    function Save:SetLibrary(library)
        Save.Library = library
    end

    function Save:SetLoadingOrder(on, order)
        Save.UseLoadingOrder = on == true
        Save.LoadingOrder = type(order) == "table" and order or Save.LoadingOrder
    end

    function Save:SetIgnoreIndexes(list)
        for _, idx in list or {} do
            Save.Ignore[idx] = true
        end
    end

    function Save:IgnoreThemeSettings()
        Save:SetIgnoreIndexes({
            "BackgroundColor",
            "MainColor",
            "AccentColor",
            "OutlineColor",
            "FontColor",
            "FontFace",
            "BackgroundImage",
            "ThemeManager_ThemeList",
            "ThemeManager_CustomThemeList",
            "ThemeManager_CustomThemeName",
            "ThemeManager_ThemeJSON",
        })
    end

    function Save:GetPaths()
        local list, built = {}, nil
        for name in folder():gmatch("[^/]+") do
            built = built and built .. "/" .. name or name
            table.insert(list, built)
        end
        return list
    end

    function Save:CheckFolderTree()
        if not Env.Files then
            return false
        end
        for _, name in Save:GetPaths() do
            local ok, found = pcall(isfolder, name)
            if not (ok and found) then
                pcall(makefolder, name)
            end
        end
        return true
    end
    Save.BuildFolderTree = Save.CheckFolderTree

    function Save:CheckSubFolder(create)
        if Save.SubFolder == "" or not Env.Files then
            return false
        end
        if create then
            return Save:CheckFolderTree()
        end
        local ok, found = pcall(isfolder, folder())
        return ok and found == true
    end

    function Save:SetFolder(name)
        Save.Folder = name
        Save:CheckFolderTree()
    end

    function Save:SetSubFolder(name)
        Save.SubFolder = name or ""
        Save:CheckFolderTree()
    end

    function Save:RefreshConfigList()
        local names = {}
        if Env.Files and type(listfiles) == "function" then
            local ok, files = pcall(listfiles, folder())
            for _, file in ok and files or {} do
                local name = file:match("([^/\\]+)%.json$")
                if name and name:lower() ~= "autoload" then
                    table.insert(names, name)
                end
            end
        end
        local listed = {}
        for _, name in names do
            listed[name:lower()] = true
        end
        for name in Save.Made do
            if not listed[name:lower()] and Env.Has(path(name)) then
                listed[name:lower()] = true
                table.insert(names, name)
            end
        end
        table.sort(names)
        return names
    end

    function Save:SaveJSON(name)
        local library, objects = Save.Library, {}
        for _, shelf in { library.Toggles, library.Options } do
            for idx, element in shelf do
                local write = writers[element.Type]
                if write and not Save.Ignore[idx] then
                    local data = write(element)
                    data.idx, data.type = idx, element.Type
                    table.insert(objects, data)
                end
            end
        end
        for tabName, tab in library.Tabs do
            for boxName, box in tab.Groupboxes do
                if type(boxName) == "string" and not Save.Ignore[boxName] then
                    table.insert(
                        objects,
                        { collapsed = box.Collapsed, idx = boxName, poppedOut = false, tabIdx = tabName, type = "Groupbox" }
                    )
                end
            end
        end
        local data = { name = name or "", objects = objects, timestamp = os.date("%d.%m.%Y %H:%M:%S") }
        local frame, menu = library.KeybindFrame, library.KeybindMenu
        if frame then
            local hidden = {}
            for idx, element in library.Options do
                if element.Type == "KeyPicker" and not element.NoUI and element.MenuVisible == false then
                    hidden[idx] = true
                end
            end
            data.keybindMenu = {
                collapsed = menu ~= nil and menu.Collapsed == true,
                hidden = hidden,
                position = pack(frame.Position),
                settingsOpen = false,
                settingsPosition = menu and menu.SettingsFrame and pack(menu.SettingsFrame.Position) or nil,
                visible = frame.Visible,
            }
        end
        local ok, text = pcall(Env.Encode, data)
        if not ok then
            return "", false, "Could not pack this config"
        end
        return text, true
    end

    local function loadKeys(given)
        local library = Save.Library
        local frame, menu = library.KeybindFrame, library.KeybindMenu
        if type(given) ~= "table" or not frame then
            return
        end
        frame.Visible = given.visible == true
        frame.Position = unpackPlace(given.position) or frame.Position
        local switch = library.Toggles.KeybindMenuOpen
        if switch then
            task.spawn(switch.SetValue, switch, frame.Visible)
        end
        if menu then
            menu:SetCollapsed(given.collapsed == true)
            menu:SetSettingsOpen(false)
        end
        for idx, element in library.Options do
            if type(given.hidden) == "table" and element.Type == "KeyPicker" and not element.NoUI then
                element:SetMenuVisibility(given.hidden[idx] ~= true)
            end
        end
    end

    local function rests(element)
        local item = element.Item
        if element.Value or not item or not element.Hub.Paused or not item:Pausable() then
            return false
        end
        item.Rest = true
        item:Refresh()
        return true
    end

    local function loadOne(data)
        local library = Save.Library
        if data.type == "Groupbox" then
            local tab = library.Tabs[data.tabIdx]
            local box = tab and tab.Groupboxes[data.idx]
            if box and box.Collapsed ~= (data.collapsed == true) then
                box:SetCollapsed(data.collapsed == true)
            end
            return
        end
        local element = (data.type == "Toggle" and library.Toggles or library.Options)[data.idx]
        if not element or element.Type ~= data.type then
            return
        end
        local paused = element.Hub.Paused
        if data.type == "Toggle" and data.value and rests(element) then
            return
        end
        if data.type == "KeyPicker" then
            element:SetValue({ data.key, data.mode, data.modifiers })
            if element.Mode == "Toggle" and paused and element.SyncToggleState then
                if data.toggled == true then
                    rests(element.Owner)
                elseif data.toggled == false and element.Owner.Item.Rest then
                    element.Owner:SetValue(false)
                end
            elseif element.Mode == "Toggle" and data.toggled ~= nil then
                element.Toggled = data.toggled == true
                element:Update()
            end
        elseif data.type == "ColorPicker" then
            local ok, color = pcall(Color3.fromHex, data.value)
            if ok then
                element:SetValueRGB(color, data.transparency)
            end
        elseif data.type == "Input" then
            if data.text == element.Value then
                element:RunChanged()
            elseif type(data.text) == "string" then
                element:SetValue(data.text)
            end
        else
            element:SetValue(data.value)
        end
    end

    function Save:LoadJSON(text, late)
        local data = type(text) == "string" and Env.Decode(text)
        if not data or type(data.objects) ~= "table" then
            return false, "That config is broken"
        end
        local list = {}
        for index, given in data.objects do
            if type(given) == "table" and given.idx ~= nil and not Save.Ignore[given.idx] then
                local rank = Save.UseLoadingOrder and table.find(Save.LoadingOrder, given.type) or math.huge
                table.insert(list, { Data = given, Index = index, Rank = rank })
            end
        end
        table.sort(list, function(a, b)
            if a.Rank ~= b.Rank then
                return a.Rank < b.Rank
            end
            return a.Index < b.Index
        end)
        loadKeys(data.keybindMenu)
        for _, entry in list do
            local run = late and task.defer or task.spawn
            run(loadOne, entry.Data)
        end
        return true
    end

    function Save:Save(name)
        if bad(name) then
            return false, "That name cannot be used for a config"
        end
        if not Env.Files then
            return false, "This executor cannot save files"
        end
        Save:CheckFolderTree()
        local text, ok, problem = Save:SaveJSON(name)
        if not ok then
            return false, problem
        end
        local wrote, failure = pcall(writefile, path(name), text)
        if not wrote then
            return false, "Could not save: " .. tostring(failure)
        end
        Save.Made[name] = true
        return true
    end

    function Save:Load(name, late)
        if bad(name) or not Env.Files or not Env.Has(path(name)) then
            return false, "There is no config with that name"
        end
        local ok, text = pcall(readfile, path(name))
        if not ok then
            return false, "Could not open that config"
        end
        return Save:LoadJSON(text, late)
    end

    function Save:Delete(name)
        if bad(name) or not Env.Files or not Env.Has(path(name)) then
            return false, "There is no config with that name"
        end
        if type(delfile) ~= "function" then
            return false, "This executor cannot delete files"
        end
        local ok, problem = pcall(delfile, path(name))
        if ok and Save:GetAutoloadConfig() == "none" then
            Save:DeleteAutoLoadConfig()
        end
        return ok, not ok and tostring(problem) or nil
    end

    function Save:GetAutoloadConfig()
        local spot = folder() .. "/autoload.txt"
        if not Env.Files or not Env.Has(spot) then
            return "none", false, "No config loads on start"
        end
        local ok, name = pcall(readfile, spot)
        if ok and name == "" then
            return "none", false, "No config loads on start"
        end
        if not ok or bad(name) or not Env.Has(path(name)) then
            return "none", false, "There is no config with that name"
        end
        Save.AutoloadConfig = name
        return name, true
    end

    function Save:SaveAutoloadConfig(name)
        if bad(name) or not Env.Files or not Env.Has(path(name)) then
            return false, "There is no config with that name to load on start"
        end
        local ok, problem = pcall(writefile, folder() .. "/autoload.txt", name)
        Save.AutoloadConfig = ok and name or Save.AutoloadConfig
        return ok, not ok and tostring(problem) or nil
    end

    function Save:DeleteAutoLoadConfig()
        local spot = folder() .. "/autoload.txt"
        if not Env.Files or not Env.Has(spot) then
            return false, "No config loads on start"
        end
        local ok, problem
        if type(delfile) == "function" then
            ok, problem = pcall(delfile, spot)
        else
            ok, problem = pcall(writefile, spot, "")
        end
        if not ok then
            return false, tostring(problem)
        end
        Save.AutoloadConfig = nil
        return true
    end

    function Save:LoadAutoloadConfig()
        local name, found, problem = Save:GetAutoloadConfig()
        if not found then
            if problem ~= "No config loads on start" then
                Save.Library:Notify("Could not load the config: " .. tostring(problem))
            end
            return
        end
        local ok, failure = Save:Load(name, true)
        Save.Library:Notify(ok and "Loaded " .. name or "Could not load " .. name .. ": " .. tostring(failure))
    end

    function Save:BuildConfigSection(tab)
        local library = Save.Library
        if not library then
            Level.Fail("Emberpine: call SaveManager:SetLibrary(Library) first")
        end
        local box = tab:AddRightGroupbox("Configuration", "folder-cog")
        Save:SetIgnoreIndexes({ "SaveManager_ConfigList", "SaveManager_ConfigName", "SaveManager_Start" })
        local first, started = Save:GetAutoloadConfig()
        local list = box:AddDropdown("SaveManager_ConfigList", {
            AllowNull = true,
            Default = started and first or nil,
            Text = "Config",
            Tooltip = "Pick a saved setup.",
            Values = Save:RefreshConfigList(),
        })
        local name =
            box:AddInput("SaveManager_ConfigName", { Placeholder = "New name", Text = "Name", Tooltip = "Type a name, then press Save." })
        local start
        local function say(ok, problem, done)
            library:Notify(ok and done or "That did not work: " .. tostring(problem), 3)
        end
        local function sync()
            local current, found = Save:GetAutoloadConfig()
            start.Value = found and current == list.Value
        end
        box:AddButton({
            Text = "Save",
            Tooltip = "Saves your setup. Uses the name above if you typed one.",
            Func = function()
                local target = name.Value ~= "" and name.Value or list.Value
                local ok, problem = Save:Save(target)
                if ok then
                    local names = Save:RefreshConfigList()
                    for _, other in names do
                        target = other:lower() == target:lower() and other or target
                    end
                    list:SetValues(names)
                    list:SetValue(target)
                    name:SetValue("")
                end
                say(ok, problem, "Saved " .. tostring(target))
            end,
        }):AddButton({
            Text = "Load",
            Tooltip = "Loads the picked setup.",
            Func = function()
                local ok, problem = Save:Load(list.Value)
                say(ok, problem, "Loaded " .. tostring(list.Value))
            end,
        })
        start = box:AddToggle("SaveManager_Start", {
            Default = started,
            Listed = false,
            Text = "Load On Start",
            Tooltip = "Uses this config every time the script runs.",
            Callback = function(on)
                if not on then
                    Save:DeleteAutoLoadConfig()
                    return
                end
                local ok, problem = Save:SaveAutoloadConfig(list.Value)
                if not ok then
                    say(ok, problem)
                    sync()
                end
            end,
        })
        library.Toggles.SaveManager_Start = nil
        list:OnChanged(sync)
        box:AddButton({
            DoubleClick = true,
            Text = "Hold to Delete",
            Tooltip = "Deletes this config for good.",
            Func = function()
                local target = list.Value
                local ok, problem = Save:Delete(target)
                list:SetValues(Save:RefreshConfigList())
                say(ok, problem, "Deleted " .. tostring(target))
            end,
        })
        return box
    end

    Level.Wrap(Save)
    return Save
end

function Obsidian.ThemeManager()
    local themes = { AppliedToTab = false, Folder = "ObsidianLibSettings" }
    themes.BuiltInThemes = {
        Default = {
            1,
            {
                AccentColor = "7d55ff",
                BackgroundColor = "0f0f0f",
                BackgroundImage = "",
                FontColor = "ffffff",
                MainColor = "191919",
                OutlineColor = "282828",
            },
        },
    }
    local reason = "This menu uses its own themes. Pick one in Settings."

    function themes:SetLibrary(library)
        themes.Library = library
    end

    function themes:SetFolder(name)
        themes.Folder = name
    end

    function themes:CreateThemeManager(box)
        themes.AppliedToTab = true
        local library = themes.Library or box.Library
        if not themes.Attic then
            local attic = loose(library.Hub, library, "Themes")
            attic.Visible = false
            themes.Attic = attic
            local colors = attic:AddLabel("Colors")
            for _, name in { "BackgroundColor", "MainColor", "AccentColor", "OutlineColor", "FontColor" } do
                colors:AddColorPicker(name, { Default = library.Scheme[name] })
            end
            drop(library.Labels, colors)
            local fonts = { "BuilderSans", "Code", "Fantasy", "Gotham", "Jura", "Roboto", "RobotoMono", "SourceSans" }
            attic:AddDropdown("FontFace", { Default = "Code", Text = "Font", Values = fonts })
            attic:AddInput("BackgroundImage", { Text = "Picture" })
            local names = {}
            for name in themes.BuiltInThemes do
                table.insert(names, name)
            end
            table.sort(names)
            attic:AddDropdown("ThemeManager_ThemeList", { Default = "Default", Text = "Theme", Values = names })
            attic:AddDropdown("ThemeManager_CustomThemeList", { AllowNull = true, Text = "Own Themes", Values = {} })
            attic:AddInput("ThemeManager_CustomThemeName", { Text = "Theme Name" })
            attic:AddInput("ThemeManager_ThemeJSON", { Text = "Theme Code" })
        end
        return box
    end

    function themes:CreateGroupBox(tab)
        local box = tab:AddLeftGroupbox("Themes", "paintbrush")
        box.Lazy = true
        box:Settle()
        return box
    end

    function themes:ApplyToTab(tab)
        return themes:CreateThemeManager(themes:CreateGroupBox(tab))
    end

    function themes:ApplyToGroupbox(box)
        return themes:CreateThemeManager(box)
    end

    function themes:GetPaths()
        return {}
    end

    function themes:ReloadCustomThemes()
        return {}
    end

    function themes:GetDefaultTheme()
        return "none", false, "No start theme picked"
    end

    function themes:GetContrastReport()
        return { PairName = "", Passes = true, Ratio = math.huge }
    end

    function themes:SaveJSON()
        return "{}", true
    end

    for _, name in { "BuildFolderTree", "CheckFolderTree", "ApplyTheme", "ApplyThemeData", "LoadJSON" } do
        themes[name] = function()
            return true
        end
    end
    for _, name in { "SaveCustomTheme", "Delete", "SaveDefault", "DeleteDefaultTheme" } do
        themes[name] = function()
            return false, reason
        end
    end
    quiet("LoadDefault SetDefaultTheme ThemeUpdate UpdateContrastWarning GetCustomTheme", themes)
    Env.Shared.ObsidianThemeManager = themes
    Level.Wrap(themes)
    return themes
end

return Obsidian
