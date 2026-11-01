Drag = {}

local function splitList(input)
    local out = {}
    if type(input) ~= 'table' then return out end
    for i = 1, math.min(#input, 8) do
        local s = input[i]
        if type(s) == 'table' then
            out[#out + 1] = {
                d = Util.Round(Util.Clamp(s.d, 0, 1000), 2),
                t = math.floor(Util.Clamp(s.t, 0, 120000)),
                v = Util.Round(Util.Clamp(s.v, 0, 200), 2),
            }
        end
    end
    return out
end

function Drag.Run(src, raceId, run)
    local race = Races.list[raceId]
    if not race or race.type ~= 'drag' or race.status ~= 'racing' then return end
    local r = race.racers and race.racers[src]
    if not r or r.finished or r.dnf or type(run) ~= 'table' then return end
    local t = Tracks.Get(race.track)
    local length = t and t.length or 402.0
    local rt = math.floor(Util.Clamp(run.rt, -5000, 10000))
    if run.foul == true or rt < 0 then
        r.foul, r.rt = true, math.min(rt, -1)
        r.et = tonumber(run.et) and math.floor(Util.Clamp(run.et, 0, 120000)) or nil
        r.splits = splitList(run.splits)
        Races.Finish(race, src, 600000 - r.rt)
        return
    end
    local et = math.floor(Util.Clamp(run.et, 0, 120000))
    local fastest = length / Config.AntiCheat.maxSpeed * 1000
    local elapsed = GetGameTimer() - race.goAt
    if et < fastest or math.abs(elapsed - (rt + et)) > 3500 then
        r.dnf, r.dsq = true, true
        Framework.Notify(src, Text('race_dsq'), 'error')
        return
    end
    r.rt, r.et = rt, et
    r.splits = splitList(run.splits)
    local trap = Util.Clamp(run.trap, 0, 200)
    r.trap = Util.Round(trap, 2)
    Races.Finish(race, src, rt + et)
end

RegisterNetEvent('XS-Racing:server:dragRun', function(raceId, run)
    Drag.Run(source, raceId, run)
end)
