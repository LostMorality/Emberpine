# Emberpine cheat sheet

Every control, option and call on one page. New here? Start with the [guide](README.md).

## The menu

`Emberpine.new({ ... })` takes: `About`, `Bar`, `Configs`, `Height`, `Id`, `Name`, `OpenKey`, `Renamed`, `Save`, `Script`, `Server`, `Settings`, `SideList`, `Size`, `StartHidden`, `TextSize`, `Theme`, `Title`, `Version`, `Visibility`, `Width`

## Controls

Written as `Section:Name("Text", { options })`. Every control also takes: `Text`, `Id`, `Tip`, `Shown`, `Save`, `Alert`, `Owner`, `Risk`, `Menu`, `Words`

| Control | What it is | Options | Its own calls |
|---|---|---|---|
| `Toggle` | An on and off switch | `Default`, `Changed`, `Run`, `Every`, `Key`, `KeyMode`, `Children`, `Listed`, `Stuck`, `Pin`, `Pause` |  |
| `Slider` | A number to drag | `Default`, `Changed`, `Min`, `Max`, `Step`, `Unit`, `Format` |  |
| `Pick`, `Dropdown` | A list to pick from | `Default`, `Changed`, `Values`, `Many`, `Max`, `Optional`, `Players`, `Empty`, `Display` |  |
| `Choice` | A few buttons, one is picked | `Default`, `Changed`, `Values` |  |
| `Number` | A box for a number | `Default`, `Changed`, `Min`, `Max` |  |
| `Text`, `Input` | A box for text | `Default`, `Changed`, `Max`, `Empty`, `Secret`, `Live` |  |
| `Key`, `Keybind` | A key to press | `Default`, `Changed`, `Pressed`, `Hold`, `Toggles`, `KeysOnly` |  |
| `Color`, `ColorPicker` | A color | `Default`, `Changed`, `Alpha` |  |
| `Button` | Runs something once | `Pressed`, `Confirm`, `Icon`, `Style`, `Half` |  |
| `Label` | One line of text | `State` | `:Set(text)`, `:SetText` |
| `Paragraph`, `Markdown` | A title with text under it | `Title`, `Body`, `Markdown` | `:Set(value)`, `:SetText` |
| `Code` | Text to copy | `Body` |  |
| `Divider` | A line between things | none |  |
| `Progress` | A bar that fills up | `Value`, `Max`, `Format` | `:Set(value, note)`, `:SetMax(value)` |
| `Graph` | A line that moves over time | `Points`, `Unit`, `Height`, `Format` | `:Add(value)`, `:Set(points)`, `:Clear()` |
| `Stats` | Numbers side by side | `Names` | `:Set(name, value)` |
| `Table` | Rows and columns | `Columns`, `Empty`, `Rows` | `:Set(rows)`, `:Highlight(first, note)`, `:SetRows` |
| `List` | A log, newest on top | `Rows`, `Empty` | `:Add(text, side)`, `:Set(lines)`, `:Clear()` |
| `Image` | A picture | `Image`, `Height`, `Caption` | `:Set(image)` |
| `Viewport` | A 3D model | `Object`, `Height`, `Spin` | `:Set(object)` |
| `Players` | Everyone in the server | `Pressed`, `Buttons`, `Me`, `Distance` |  |
| `Custom` | Your own Frame | `Object`, `Height` |  |

## Every control

- `control:Get()`
- `control:Has(name)`
- `control:On(listener)`
- `control:Set(value)`
- `control:Reset()`
- `control:SetAlpha(alpha)`
- `control:SetMode(mode)`
- `control:SetRange(low, high)`
- `control:Reload()`
- `control:Player()`
- `control:SetValues(values, stay)`
- `control:SetText(text)`
- `control:SetTip(text)`
- `control:Show(shown)`
- `control:Lock(reason)`
- `control:Working(text)`
- `control:Waiting(text)`
- `control:Problem(text)`
- `control:Idle()`
- `control:Finish(text, bad)`
- `control:Press()`

## The job inside Run

- `job:Alive()`
- `job:Wait(what, limit)`
- `job:Turn(name, run)`
- `job:Change(object, property, value)`
- `job:Working(text)`
- `job:Waiting(text)`
- `job:Problem(text)`
- `job:Done(text)`
- `job:Connect(signal, handler)`
- `job:Add(thing)`

## The hub

- `Hub:Tab(name, icon, options)`
- `Hub:Find(id)`
- `Hub:Get(id)`
- `Hub:Set(id, value)`
- `Hub:Pause(on)`
- `Hub:Ready()`
- `Hub:SetTitle(title)`
- `Hub:Toggle(open)`
- `Hub:Select(tab)`
- `Hub:Say(title, text, kind, seconds)` Also takes a table: Title, Text, Kind, Time, Button, Pressed
- `Hub:Notify(options, text)`
- `Hub:Ask(options)` Title, Text, Yes, No, Buttons, Input
- `Hub:Key(options)` Title, Text, Check, Link, Remember
- `Hub:Log(text)`
- `Hub:Run(name, run)`
- `Hub:Data(defaults)`
- `Hub:Attach(options)` Find or To, Title, Width
- `Hub:Badge(object, options)`
- `Hub:Theme(name)`
- `Hub:OnClose(listener)`
- `Hub:Unload()`

## Tabs

- `Tab:Section(title, side, options)`
- `Tab:Page(name, icon)`
- `Tab:Main(first, second)`
- `Tab:Stats(names)`
- `Tab:SetBadge(text)`
- `Tab:Show(shown)`
- `Tab:Select()`

## Sections

- `Section:SetTitle(title)`
- `Section:Collapse(closed)`

## What Hub:Run gives back

- `work:Stop()`

## What Hub:Data gives back

- `data:Get(name)`
- `data:Set(name, value)`
- `data:Add(name, amount)`

## What Hub:Say gives back

- `note:Set(title, text)`
- `note:Close()`

## What Hub:Attach gives back

- `panel:Show(id)`
- `panel:SetVisible(shown)`
- `panel:Remove()`

## What Hub:Badge gives back

- `badge:Set(text, state)`
- `badge:Remove()`
