Drag = {}

local MARKS = { 18.288, 100.584, 201.168, 304.8, 402.336 }

local function travelled(finish, length, x, y)
    local along = Track.Local(finish, x, y)
    return length + along
end

function Drag.Loop(r)
    local finish = r.track.finish
    local lane = r.track.grid[r.slot or 1]
    if not finish or not lane then return Race.Abort(r) end
    local length = math.abs(Track.Local(finish, lane.x, lane.y))
    local green = r.goAt
    local amberAt = green - r.amber
    Hud.Tree({ phase = 'stage', lane = r.slot, length = length, units = Config.Drag.units, opponent = (function()
        for _, e in ipairs(r.roster) do
            if e.src ~= r.me then return e.alias end
        end
        return nil
    end)() })
    while Race.current == r and GetGameTimer() < amberAt do
        DisableControlAction(0, 75, true)
        Wait(0)
    end
    if Race.current ~= r then return end
    Race.Unfreeze(r)
    Hud.Tree({ phase = 'tree', greenIn = green - GetGameTimer(), pro = Config.Drag.tree == 'pro' })

    local marks = {}
    for _, d in ipairs(MARKS) do
        if d < length - 0.5 then marks[#marks + 1] = d end
    end
    marks[#marks + 1] = length
    local splits, launchAt, foul = {}, nil, false
    local prevD, prevT, mark = nil, nil, 1
    local startD
    local deadline = green + Config.Drag.timeout * 1000
    while Race.current == r do
        local now = GetGameTimer()
        local veh = Vehicle.Current()
        if veh ~= 0 then
            local c = GetEntityCoords(veh)
            local d = travelled(finish, length, c.x, c.y)
            startD = startD or d
            if not launchAt and d - startD > 0.3 then
                local at = startD + 0.3
                launchAt = (prevD and d > prevD) and (prevT + (now - prevT) * (at - prevD) / (d - prevD)) or now
                if launchAt < green then
                    foul = true
                    Hud.Tree({ phase = 'red' })
                    PlaySoundFrontend(-1, 'LOSER', 'HUD_AWARDS', true)
                end
            end
            if launchAt and prevD and marks[mark] and d >= marks[mark] and prevD < marks[mark] then
                local frac = (marks[mark] - prevD) / math.max(0.001, d - prevD)
                local at = prevT + (now - prevT) * frac
                local speed = GetEntitySpeed(veh)
                splits[#splits + 1] = { d = marks[mark], t = math.floor(at - launchAt + 0.5), v = speed }
                if mark == #marks then
                    local run = {
                        rt = launchAt - green, et = math.floor(at - launchAt + 0.5), trap = speed,
                        splits = splits, foul = foul,
                    }
                    r.finished = true
                    PlaySoundFrontend(-1, 'CHECKPOINT_NORMAL', 'HUD_MINI_GAME_SOUNDSET', true)
                    if r.test then
                        Hud.Results({
                            id = r.id, track = r.name, type = 'drag', units = Config.Drag.units, test = true,
                            rows = { { pos = 1, alias = Text('test_run'), foul = foul, run = run, lane = r.slot or 1 } }, me = { pos = 1 },
                        })
                        Race.TestDone(r)
                    else
                        TriggerServerEvent('XS-Racing:server:dragRun', r.id, run)
                        Hud.Tree({ phase = 'done' })
                    end
                    return
                end
                mark = mark + 1
            end
            prevD, prevT = d, now
        end
        if now > deadline then return Race.Abort(r) end
        Wait(0)
    end
end
