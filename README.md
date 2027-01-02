<div align="center">

# Emberpine

**A menu library for Roblox scripts. You write the script, it handles the menu.**

One line to load. Works on PC and phone. Every menu comes with saving, themes and a Settings tab, and you don't write any of that yourself.

[Start here](#start-here) · [Controls](#the-controls) · [Settings tab](#the-settings-tab) · [Old Obsidian scripts](#old-obsidian-scripts) · [Something wrong?](#if-something-goes-wrong)

<img src="images/menu.png" width="820" alt="An Emberpine menu with a big switch, live numbers, a table and what is running along the bottom">

</div>

## What you get

- **Switches that clean up after themselves.** Turn one off and its loop stops right there. Nothing keeps running behind your back.
- **You can see what your script is doing.** Working, waiting or stuck, it says so on the switch and along the bottom.
- **Saving that just works.** Setups save by themselves, load on start, and copy to a friend as a code.
- **Eight themes, or your own color.** Text stays readable whatever you pick. Yes, even that yellow.
- **Phone support.** Bigger buttons, and a small bar to open the menu.
- **Typos get caught.** Write `Togle` and it asks if you meant `Toggle`.
- **Players make it theirs.** They can right click a switch to give it a key or pin it, and pause everything at once.
- **Old Obsidian scripts still run.** Change the lines that load the library and keep the rest.

## Start here

Copy the whole script below, paste it into your executor and run it. That's it, there is nothing to download.

It is a small demo that works in any game. The coins are pretend, and the camera zoom only changes your own screen. **Right Ctrl** opens and hides the menu. On a phone, tap the small bar with the script's name.

Nothing shows up? See [If something goes wrong](#if-something-goes-wrong).

```lua
local Emberpine = loadstring(game:HttpGet("https://raw.githubusercontent.com/LostMorality/Emberpine/main/dist/Emberpine.lua"))()

local Hub = Emberpine.new({ Title = "My First Menu", Id = "MyFirstMenu" })

local Farm = Hub:Tab("Farm", "coins")
local Fun = Hub:Tab("Fun", "star")

local Setup = Farm:Section("Setup", "Left")
local Results = Farm:Section("Results", "Right")

local coins = 0
local goal = Setup:Slider("Stop At", { Min = 5, Max = 50, Default = 10, Unit = " coins" })
local speed = Setup:Dropdown("Speed", { Values = { "Slow", "Fast" }, Default = "Fast" })
local progress = Results:Progress("Goal")
local log = Results:List("Activity")

Farm:Main("Auto Coins", {
    Tip = "Earns pretend coins until it reaches the goal.",
    Run = function(job)
        while job:Alive() do
            coins += 1
            job:Working("Coin " .. coins .. " of " .. goal.Value)
            progress:Set(math.min(coins / goal.Value * 100, 100))
            if coins >= goal.Value then
                log:Add("Earned " .. coins .. " coins")
                Hub:Say("All done", "Earned " .. coins .. " coins", "good")
                coins = 0
                job:Done()
            end
            job:Wait(speed.Value == "Fast" and 0.3 or 1)
        end
    end,
})

local Hello = Fun:Section("Say hello", "Left")
local name = Hello:Text("Your Name", { Empty = "Type here" })
Hello:Button("Say Hello", function()
    local who = name.Value ~= "" and name.Value or "stranger"
    Hub:Say("Hello, " .. who .. "!")
end)

local camera = workspace.CurrentCamera
local normal = camera.FieldOfView
local View = Fun:Section("Camera", "Right")
View:Toggle("Wide View", {
    Tip = "Lets you see more of the map.",
    Key = "V",
    Changed = function(on)
        camera.FieldOfView = on and 100 or normal
    end,
})

Hub:OnClose(function()
    camera.FieldOfView = normal
end)
```

### What each part does

| Line | What it does |
|---|---|
| `Emberpine.new({ ... })` | Makes the menu. `Title` is the name on top, `Id` is the name its settings are saved under |
| `Hub:Tab("Farm", "coins")` | Adds a tab. The second word is its icon |
| `Farm:Section("Setup", "Left")` | Adds a box to the tab, on the left or right |
| `Farm:Main("Auto Coins", ...)` | Adds the big switch at the top of the tab |
| `Run = function(job)` | Your code. It starts when the switch turns on |
| `while job:Alive() do` | Keep repeating until the switch is turned off. Always start your loop like this |
| `job:Working(...)` | The text shown under the switch |
| `job:Wait(1)` | Wait one second. Always keep one in the loop, or the game freezes |
| `job:Done()` | Turns the switch off |
| `Setup:Slider(...)` | Adds a slider. Read it later with `goal.Value` |
| `progress:Set(...)`, `log:Add(...)` | Moves the bar, adds a line to the list |
| `View:Toggle(...)` | A normal switch. `on` is `true` or `false`, and **V** flips it too |
| `Fun:Section(...)` then `:Button(...)` | Adds a button that runs your function |
| `Hub:Say(...)` | Pops up a message in the corner |
| `Hub:OnClose(...)` | Puts things back when the menu is unloaded |

### Make it yours

Change one thing, run it again, and see what happens. The new menu replaces the old one.

1. Change `Title = "My First Menu"` to your own title. Leave `Id` alone, that is how the new menu finds the old one.
2. Change `Max = 50` to `Max = 200`.
3. Swap the line `coins += 1` for what your script really does.

**Changed a `Default` and nothing happened?** Emberpine remembers your settings, so the old one is loaded again. Change it in the menu instead, or turn off **Settings > Load On Start**. A switch you left on also comes back on next time.

Icons that work: `house` `star` `coins` `swords` `shield` `box` `gauge` `settings` `shopping-cart` `backpack` `map` `eye` `user` `users` `wrench`. About 800 more from [Lucide](https://lucide.dev/icons) are built in, but not the newer ones. If one is missing, the console suggests the closest.

That's all you need to get going, kid. The rest of this page is for looking things up. For a bigger example with almost everything in it, run [`Demo.lua`](Demo.lua). That one opens with **F8**.

## The controls

The short version, on one page: [cheat sheet](CHEATSHEET.md).

Every control works the same way: a name, then either a function or a list of options.

<img src="images/controls.png" width="820" alt="A tab with a choice, text box, key, color, buttons, progress bar, list and code">

```lua
local Emberpine = loadstring(game:HttpGet("https://raw.githubusercontent.com/LostMorality/Emberpine/main/dist/Emberpine.lua"))()
local Hub = Emberpine.new("Controls")
local Tab = Hub:Tab("Main", "box")
local Box = Tab:Section("Stuff", "Left")

Box:Toggle("God Mode", function(on) end)
Box:Slider("Walk Speed", { Min = 16, Max = 200, Default = 16 })
Box:Dropdown("Map", { Values = { "Desert", "Snow" }, Default = "Desert" })
Box:Dropdown("Crates", { Values = { "Gold", "Steel", "Void" }, Many = true })
Box:Choice("Mode", { Values = { "Easy", "Hard" } })
Box:Number("Keep Gold", { Default = 5000 })
Box:Text("Name", { Empty = "Type here" })
Box:Keybind("Dash", { Default = "Q", Pressed = function() end })
Box:ColorPicker("Trail", { Default = "#ff8800" })
Box:Button("Go Home", function() end)
Box:Button("Hold to Reset", { Confirm = true, Pressed = function() end })
```

| Option | What it does |
|---|---|
| `Tip` | The little box that shows on hover |
| `Default` | The value it starts with |
| `Changed` | Runs when the value changes (same as the function form) |
| `Min`, `Max`, `Step`, `Unit` | For sliders. They move in whole numbers unless you set `Step = 0.1` |
| `Many = true` | On a dropdown: pick more than one |
| `Optional = true` | On a dropdown: it can be left empty |
| `Empty = "Type here"` | The grey text shown while there is nothing in it |
| `Live = true` | On a text box: `Changed` runs while you type, not only when you are done |
| `Confirm = true` | On a button: it has to be held down |
| `Key` | On a toggle: a key that flips it, like `Key = "F"` |
| `Save = false` | Leaves it out of saved configs |
| `KeyMode = "Hold"` | With `Key`: the toggle is on only while the key is held |
| `Risk = "Can get you banned"` | Marks it as risky and shows the reason on hover |
| `Half = true` | On two buttons in a row: puts them side by side |
| `Id` | The name it is saved under. Set it if you might rename the control later |

A dropdown with `Many = true` holds a list. Ask it with `crates:Has("Gold")`, or go through it with `for _, crate in crates.Value do`.

You can also put controls inside a switch. They only show while it is on:

```lua
local Emberpine = loadstring(game:HttpGet("https://raw.githubusercontent.com/LostMorality/Emberpine/main/dist/Emberpine.lua"))()
local Hub = Emberpine.new("Nested")
local Box = Hub:Tab("Main"):Section("Farm")

local farm = Box:Toggle("Auto Farm")
farm:Dropdown("Map", { Values = { "Desert", "Snow" } })
farm:On(function(on) end)
```

`:On(...)` runs your function on every change, on any control.

Coming from another library? `AddToggle`-style names get a "Did you mean" message, and options like `Callback`, `CurrentValue`, `CurrentOption`, `Range`, `Flag`, `Tooltip` and `Multi` just work.

## Things that keep running

Give a toggle a `Run` function and Emberpine looks after it. Turning the toggle off ends the loop at once, so nothing is left running.

```lua
local Emberpine = loadstring(game:HttpGet("https://raw.githubusercontent.com/LostMorality/Emberpine/main/dist/Emberpine.lua"))()
local Hub = Emberpine.new("Farmer")
local Tab = Hub:Tab("Farm", "sword")

Tab:Main("Auto Farm", {
    Tip = "Plays every wave for you.",
    Run = function(job)
        local wave = 0
        while job:Alive() do
            wave += 1
            job:Working("Wave " .. wave)
            if wave == 40 then
                job:Done("Finished all 40 waves")
            end
            job:Wait(1)
        end
    end,
})
```

| Call | What you see |
|---|---|
| `job:Working("Wave 3")` | A solid bar and the text |
| `job:Waiting("Next match in 20s")` | A dashed bar |
| `job:Problem("Not enough gold")` | A red bar and a message |
| `job:Done("Finished")` | The toggle turns itself off |
| `job:Connect(signal, run)` | An event that disconnects when the toggle turns off |
| `job:Change(object, "Size", new)` | Changes a property and puts the old value back when the toggle turns off |

- Use `job:Wait(1)` instead of `task.wait(1)`. It wakes up early when the toggle turns off.
- Write your loop as `while job:Alive() do`, not `while true do`.
- If `Run` reaches its end, it starts again after a second. `Every = 5` makes that five seconds, and `job:Done()` stops it. If you only used `job:Connect`, it stays connected and does not start again.
- After three errors in a row the toggle turns itself off and says so.
- Add `Stuck = 60` and the toggle turns red when your code has done nothing for a minute.

### Wait for something, and take turns

`job:Wait` also takes a function or an event. You get what it found, or `false` when the time is up.

`job:Turn` is for toggles that would fight over the same thing, like your character. One goes, the others show "After Boss" until it is done.

```lua
local Emberpine = loadstring(game:HttpGet("https://raw.githubusercontent.com/LostMorality/Emberpine/main/dist/Emberpine.lua"))()
local Hub = Emberpine.new("Turns")
local Farm = Hub:Tab("Farm", "swords"):Section("Farm")

Farm:Toggle("Boss", {
    Run = function(job)
        job:Waiting("Looking for the boss")
        local boss = job:Wait(function()
            return workspace:FindFirstChild("Boss")
        end, 60)
        if not boss then
            job:Done("No boss after a minute")
            return
        end
        job:Turn("Character", function()
            job:Working("Fighting " .. boss.Name)
            job:Wait(5)
        end)
    end,
})
Farm:Toggle("Chests", {
    Run = function(job)
        job:Turn("Character", function()
            job:Working("Opening chests")
            job:Wait(5)
        end)
        job:Wait(1)
    end,
})
```

### Work without a switch, and remember things

`Hub:Run` is a loop that needs no toggle. It gets the same `job` and stops when the menu is unloaded. `Hub:Data` saves your own numbers and text. It is not part of a setup or a share code.

```lua
local Emberpine = loadstring(game:HttpGet("https://raw.githubusercontent.com/LostMorality/Emberpine/main/dist/Emberpine.lua"))()
local Hub = Emberpine.new("Counter")
local Box = Hub:Tab("Main"):Section("Stats")
local data = Hub:Data({ Minutes = 0 })

Hub:Run("Clock", function(job)
    while job:Wait(60) do
        data:Add("Minutes", 1)
    end
end)

Box:Label(function()
    return "Played for " .. data:Get("Minutes") .. " minutes"
end)
```

A `Label`, a `Paragraph` and `stats:Set` take a function like this one. It runs about once a second, only while you can see it.

## Showing things

```lua
local Emberpine = loadstring(game:HttpGet("https://raw.githubusercontent.com/LostMorality/Emberpine/main/dist/Emberpine.lua"))()
local Hub = Emberpine.new("Numbers")
local Tab = Hub:Tab("Stats", "gauge")
local Box = Tab:Section("Session")

local stats = Box:Stats({ "Wins", "Losses" })
stats:Set("Wins", 12)

local quest = Box:Progress("Quest", { Max = 20 })
quest:Set(13)

local best = Box:Table({ "Mode", "Per min" })
best:Set({ { "Hard", 17.9 }, { "Nightmare", 21.4 } })
best:Highlight("Nightmare", "Best right now: Nightmare")

local gold = Box:Graph("Gold per minute")
gold:Add(120)
gold:Add(180)

local log = Box:List("Activity")
log:Add("Won on Nightmare")

Box:Label("Plain text")
Box:Markdown("**Bold**, *slanted* and `code`")
```

There is also `Paragraph`, `Code`, `Image`, `Viewport`, `Players`, `Divider` and `Custom` (your own Frame).

## On a phone

Nothing to set up. The menu fits itself to the screen and the buttons get bigger.

<img src="images/phone.png" width="820" alt="The menu on a phone screen">

## More you can do

```lua
local Emberpine = loadstring(game:HttpGet("https://raw.githubusercontent.com/LostMorality/Emberpine/main/dist/Emberpine.lua"))()
local Hub = Emberpine.new({ Title = "More", Id = "More" .. game.PlaceId })
local Tab = Hub:Tab("Main", "star")
local Box = Tab:Section("Extras")

local enemy = Box:Dropdown("Enemy", {
    Values = function()
        return { "Wolf", "Bear" }
    end,
})
local friend = Box:Dropdown("Friend", { Players = true })
local units = Box:Dropdown("Units", { Values = { "Archer", "Mage", "Tank" }, Many = true, Max = 2 })
units:SetValues({ "Archer", "Mage", "Tank", "Healer" })

local bag = Box:Slider("Bag Size", { Min = 1, Max = 50 })
bag:SetRange(1, 250)

Box:Toggle("Sprint", { Key = "LeftShift", KeyMode = "Hold" })
Box:Keybind("Aim", { Default = "MouseButton2", Hold = function(down) end })

Tab:Page("Second page"):Section("Hidden away"):Toggle("Rare Setting")
Tab:SetBadge("new")
```

- A list made by a function is read again every time the dropdown opens. Good for mobs and tools that come and go. A pick that went away stays picked. With `Many = true` it drops out of the list and comes back when it does.
- `Players = true` lists who is in the server. The value is the name shown, like `"Bob"`, or `"Bobby @bob"` when their display name is different. `friend:Player()` gives you the real player, or `nil` if they left.
- `Id` is the save folder. Adding `game.PlaceId` keeps separate settings for each game.
- Renaming a control in an update? `Emberpine.new({ Title = "My Script", Renamed = { WalkSpeed = "Speed" } })` keeps what players saved. Old name on the left, new name on the right, both without spaces.
- `Tab:Show(false)` hides a tab and `Tab:Show(true)` brings it back.
- Mouse keys are `MouseButton2` (right) and `MouseButton3` (middle). Controller buttons work too, like `ButtonX`.
- On a toggle, `Pin = true` puts it in the side list from the start and `Pause = false` keeps it on when everything is paused.
- `Words = "fast run"` adds words the search finds. `Menu = false` turns off the right click menu of a control.
- `Hub:Pause(true)` pauses everything, `Hub:Pause(false)` goes on.
- `Hub:Key({ Check = function(key) return key == "1234" end })` shows a key screen and gives back `true` or `false`.

## Messages and questions

```lua
local Emberpine = loadstring(game:HttpGet("https://raw.githubusercontent.com/LostMorality/Emberpine/main/dist/Emberpine.lua"))()
local Hub = Emberpine.new("Talker")

Hub:Say("Match won", "12 crates opened", "good")
Hub:Say("Out of gold", nil, "bad")

local note = Hub:Say("Boss spawned", { Text = "In the desert", Button = "Go", Pressed = function() end })
note:Set("Boss is almost dead", "Hurry up")

task.spawn(function()
    local answer = Hub:Ask({ Title = "Sell everything?", Yes = "Sell", No = "Keep" })
    if answer == "Sell" then
        Hub:Say("Sold")
    end
end)
```

## Reading and changing values

```lua
local Emberpine = loadstring(game:HttpGet("https://raw.githubusercontent.com/LostMorality/Emberpine/main/dist/Emberpine.lua"))()
local Hub = Emberpine.new("Values")
local Tab = Hub:Tab("Main")
local speed = Tab:Slider("Walk Speed", { Min = 16, Max = 200 })

speed:Set(50)
print(speed.Value, Hub:Get("Walk Speed"))

speed:Lock("Not in the lobby")
speed:Lock(false)
speed:Show(false)
```

`Lock` greys a control out and says why. `Show(false)` hides it.

## The Settings tab

You get this without writing anything.

<img src="images/settings.png" width="820" alt="The Settings tab with configs, look, share and menu boxes">

- **Configs:** save, load, load on start, save by itself, delete, and a code to share a setup with a friend. You see what a code changes before you use it, and there is an Undo.
- **Look:** theme, your own color, how see-through the window is (30% to 100%), animations, **Drag Off Screen** (lets the menu hang off the sides and the bottom, the title bar always stays in reach), and two sliders: **Menu Size** (60% to 150%) makes the whole menu bigger or smaller, **Text Size** (70% to 160%) only the words. Set your own starting point with `Size = 120` and `TextSize = 110` in `Emberpine.new`.
- **Server:** rejoin, or copy a line that brings a friend to your server.
- **Menu:** Pause Everything, the open key, the side list, messages, tooltips, center the window, copy the log, unload.

Files go in `workspace/Emberpine/<your script>/`. A backup is kept, so a crash while saving does not lose a setup.

To keep farming after the game moves you, tell Emberpine which file your script is. A **Run After Teleport** switch then shows up in Settings, off until the player turns it on.

```lua
local Emberpine = loadstring(game:HttpGet("https://raw.githubusercontent.com/LostMorality/Emberpine/main/dist/Emberpine.lua"))()
local Hub = Emberpine.new({ Title = "My Farm", Script = "MyFarm.lua" })
```

### For the player

<img src="images/rowmenu.png" width="715" alt="The small right-click menu on a row, and the side list with two pinned switches">

- **Right click a name** (hold it on a phone) for a small menu: **Set Key**, **Pin to Side List** and **Back to Default**.
- **Pinned switches** stay in the side list while the menu is hidden. Click or tap them there to flip them.
- **Pause Everything** turns off what is on. Switch it off and the same things come back.
- **Search** takes words in any order and also looks inside lists.

### Themes

<img src="images/themes.png" width="820" alt="The same menu in all eight themes">

`Pine`, `Clay`, `Black`, `Violet`, `Harbor`, `Plum`, `Slate`, `Contrast`. Use one with `Theme = "Clay"`, or make your own from two colors. Emberpine picks the rest and keeps the text readable.

```lua
local Emberpine = loadstring(game:HttpGet("https://raw.githubusercontent.com/LostMorality/Emberpine/main/dist/Emberpine.lua"))()
local Hub = Emberpine.new({ Title = "My Script", OpenKey = "RightShift", Theme = { Back = "101018", Accent = "ffcc00" } })
```

If a player picks another theme in Settings, theirs is kept. Two menus made by the same script share one theme, color, visibility and animation setting. `Hub:Theme("Black")` is different: it changes the theme every time it runs.

## Sticking to a game window

`Attach` shows controls beside one of the game's own windows, and only while that window is open. `Hub:Badge(button, "3")` puts a small label on one of the game's own buttons.

```lua
local Emberpine = loadstring(game:HttpGet("https://raw.githubusercontent.com/LostMorality/Emberpine/main/dist/Emberpine.lua"))()
local Hub = Emberpine.new("Shop Helper")
local Tab = Hub:Tab("Shop", "shopping-cart")
Tab:Toggle("Auto Buy", function(on) end)

Hub:Attach({
    Title = "Shop",
    Find = function()
        return Emberpine.Player.PlayerGui:FindFirstChild("ShopFrame", true)
    end,
}):Show("Auto Buy")
```

## Old Obsidian scripts

Change the lines that load the library. The rest stays the same, and old configs still load.

```lua
local Emberpine = loadstring(game:HttpGet("https://raw.githubusercontent.com/LostMorality/Emberpine/main/dist/Emberpine.lua"))()
local Library, SaveManager, ThemeManager = Emberpine.Obsidian()

local Window = Library:CreateWindow({ Title = "Old Script" })
local Box = Window:AddTab("Main", "swords"):AddLeftGroupbox("Farm")
Box:AddToggle("Farm", { Text = "Auto Farm", Callback = function(on) end })
```

Not carried over: videos, pop-out boxes, watermarks, and Obsidian's own theme colors (Emberpine's themes are used instead).

## Sharing your script?

The one line above always loads the newest Emberpine. If other people use your script, load one fixed version instead. It never changes, and this also keeps a copy so it still starts when GitHub is down.

```lua
local file = "Emberpine-1.4.2.lua"
local link = "https://raw.githubusercontent.com/LostMorality/Emberpine/v1.4.2/dist/Emberpine.lua"
local ending = 'return use%("main"%)%s*$'

local ok, code = pcall(function()
    return readfile(file)
end)
if not ok or not code or not code:find(ending) then
    code = game:HttpGet(link)
    assert(code:find(ending), "Emberpine did not download. Try again in a minute.")
    pcall(function()
        writefile(file, code)
    end)
end

local Emberpine = loadstring(code)()
local Hub = Emberpine.new("My Script")
```

To update, change `1.4.2` in both lines and try your script once. Calls that work today keep working: every example from older versions is tested again before a new one goes up.

## If something goes wrong

- **Nothing appears?** Your executor needs `loadstring` and `game:HttpGet`. Nearly all of them have both.
- **Want it to work without the download each time?** Save [`Emberpine.lua`](dist/Emberpine.lua) in your executor's `workspace` folder and load it with `loadstring(readfile("Emberpine.lua"))()`. It also stays on that version until you swap the file.
- A typo tells you what you meant: `Emberpine: section has no "Togle". Did you mean "Toggle"?`
- An error inside your function never breaks the menu. Open **Settings > Copy Log** to read it. It also says which executor and version you have, but not your name.
- Running the script again replaces the old menu, as long as the `Id` (or the title, if you gave no `Id`) is the same.
- Still stuck? Message **nolifepops** on Discord and say what you did and what went wrong.
- To clean up your own things when the menu closes, use `Hub:OnClose(function() end)`.

## Changing Emberpine itself

You need Python, [Luau](https://github.com/luau-lang/luau/releases) and [StyLua](https://github.com/JohnnyMorganz/StyLua/releases), with both in your PATH. Edit the files in `src`, then run:

```
python tools/build.py
python tools/sheet.py
python tests/run.py
```

That rebuilds `dist/Emberpine.lua` and the cheat sheet, and runs the tests, including every example on this page.

## Credits

Made by **Pops** · [GitHub](https://github.com/LostMorality) · Discord: **nolifepops**

- Icons: [Lucide](https://lucide.dev), using the Roblox image ids from [Fluent](https://github.com/dawid-scripts/Fluent). Their licenses are in [NOTICE.md](NOTICE.md).
- Font: Titillium Web, built into Roblox.
- The mode for old scripts follows how [Obsidian](https://github.com/deividcomsono/Obsidian) is used. It uses the same names and save format, so old scripts and configs keep working, but the code is our own.

## License

Copyright (c) 2026 Pops. Free to use, change and share under the [MIT License](LICENSE), as long as the copyright notice stays in.

Not made by or connected to Roblox.
