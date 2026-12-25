local Emberpine = loadstring(game:HttpGet("https://raw.githubusercontent.com/LostMorality/Emberpine/main/dist/Emberpine.lua"))()

local Hub = Emberpine.new({
    Title = "Emberpine Demo",
    About = "Emberpine demo",
    OpenKey = "F8",
})

local Fishing = Hub:Tab("Fishing", "anchor")
local Shop = Hub:Tab("Shop", "shopping-cart")
local Boat = Hub:Tab("Boat", "arrow-up")
local Parts = Hub:Tab("Parts", "box")

local cast = 0

Fishing:Main("Auto Fish", {
    Tip = "Casts, waits for a bite and reels in.",
    Default = true,
    Run = function(job)
        while job:Alive() do
            cast = cast % 40 + 1
            job:Working(("Cast %d of 40 at Old Harbor"):format(cast))
            job:Wait(1)
        end
    end,
})

local Stats = Fishing:Stats({ "Caught", "Rare", "Average", "Coins per hour" })
Stats:Set({ Caught = 312, Rare = 7, Average = "9s", ["Coins per hour"] = Emberpine.Short(1312) })

local Bait = Fishing:Section("Bait", "Left")
Bait:Toggle("Auto Bait", {
    Tip = "Puts new bait on the hook.",
    Default = true,
    Key = "R",
    Run = function(job)
        job:Waiting("After this cast")
        while job:Wait(10) do end
    end,
})
Bait:Toggle("Skip Small Fish", { Tip = "Lets go of anything too small to sell." })

local Night = Fishing:Section("Night", "Left")
local night = Night:Toggle("Fish At Night", { Tip = "Moves to another spot when it gets dark." })
night:Dropdown("Spot", { Values = { "Deep Reef", "Old Harbor", "Frozen Lake", "Coral Bay" } })

local Coins = Fishing:Section("Coins", "Left"):Graph("Coins per minute", { Height = 90 })
for index = 1, 24 do
    Coins:Add(900 + math.sin(index / 3) * 260 + index * 18)
end

local Sell = Fishing:Section("Selling", "Right")
local selling = Sell:Toggle("Auto Sell", {
    Tip = "Goes back to the market with a full bag.",
    Default = true,
    Run = function(job)
        for left = 19 * 60, 1, -1 do
            job:Waiting("Next trip in " .. Emberpine.Time(left))
            if not job:Wait(1) then
                return
            end
        end
    end,
})
selling:Choice("Go When", { Values = { "Time", "Bag full" } })
selling:Slider("Go Every", { Min = 5, Max = 60, Default = 20, Unit = " min" })

local Best = Fishing:Section("Best spot", "Right"):Table({ Columns = { "Spot", "Per min", "Rare" }, Empty = "Not tested" })
Best:Set({
    { "Deep Reef", 21.4, "4%" },
    { "Old Harbor", 17.9, "2%" },
    { "Coral Bay", 11.2, "2%" },
    { "Frozen Lake" },
})
Best:Highlight("Deep Reef", "Most coins: Deep Reef")

local Tackle = Shop:Section("Tackle", "Left")
Tackle:Toggle("Auto Buy", {
    Tip = "Buys bait before you run out.",
    Default = true,
    Alert = false,
    Run = function(job)
        job:Problem("Not enough coins")
        while job:Wait(10) do end
    end,
})
Tackle:Toggle("Only Good Bait", { Tip = "Leaves the cheap bait in the shop." })
Tackle:Number("Coins To Keep", { Tip = "Stops buying when you have less.", Default = 2500 })

local Kitchen = Shop:Section("Cooking", "Right")
Kitchen:Toggle("Auto Cook", { Tip = "Cooks what you picked." })
Kitchen:Dropdown("Recipes", { Values = { "Fish Soup", "Grilled Tuna", "Crab Cake" }, Many = true, Default = { "Fish Soup" } })

local Dock = Boat:Section("Upgrades", "Left")
Dock:Toggle("Upgrade Boat", { Tip = "Spends coins on the boat." })
Dock:Slider("Stop At Level", { Min = 2, Max = 10, Default = 8 })

local One = Parts:Section("Inputs", "Left")
One:Toggle("Keep Going", { Tip = "Starts over when it is done." })
One:Choice("Speed", { Values = { "Slow", "Normal", "Fast", "Turbo" } })
One:Text("Your Name", { Empty = "Type here" })
One:Keybind("Dash Key", { Default = "Q" })
One:ColorPicker("Trail Color", { Default = "#ffb26b", Alpha = 1 })
One:Button("One Time Action", function()
    Hub:Say("It worked", "This is a message.", "good")
end)
One:Button("Hold to Reset", { Confirm = true })
One:Progress("Quest", { Max = 20 }):Set(13)

local Two = Parts:Section("Showing things", "Right")
Two:Markdown("# Big title\nNormal, **bold**, *slanted* and `code`.\n- First point\n- Second point")
Two:Divider()
local log = Two:List("Activity")
log:Add("Went to the market", "4:08 PM")
log:Add("Sold 48 fish", "4:09 PM")
log:Add("Caught a swordfish", "4:12 PM")
Two:Code('Tab:Toggle("Fly", function(on) end)')
local crate = Instance.new("Part")
crate.Material = Enum.Material.WoodPlanks
crate.Color = Color3.fromHex("b9824a")
crate.Size = Vector3.new(3, 3, 3)
Two:Viewport(crate, { Height = 130, Spin = true })

Hub:Ready()
