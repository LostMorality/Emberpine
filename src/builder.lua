local Level = use("level")

local Builder = { Budget = 0.002, Worst = 0 }

local queue, first, last = {}, 1, 0
local busy = false

local function work()
    Level.Raise()
    while first <= last do
        local started = os.clock()
        repeat
            local step = queue[first]
            queue[first] = nil
            first += 1
            if not step.Scope.Dead then
                local ok, problem = pcall(step.Run)
                if not ok then
                    warn("Emberpine build: " .. tostring(problem))
                end
            end
        until first > last or os.clock() - started >= Builder.Budget
        Builder.Worst = math.max(Builder.Worst, os.clock() - started)
        if first <= last then
            task.wait()
        end
    end
    busy = false
end

function Builder.Push(scope, run)
    last += 1
    queue[last] = { Scope = scope, Run = run }
    if not busy then
        busy = true
        task.defer(work)
    end
end

function Builder.Idle()
    return not busy
end

return Builder
