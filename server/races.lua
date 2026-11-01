Races = { list = {}, bySrc = {}, seq = 0 }

local GHOSTS = { off = true, lap = true, race = true }

local function account(race)
    if race.official then return Config.Official.account end
    if race.tournament then return Config.Tournaments.account end
    if race.legit then return Config.Events.account end
    return Config.Street.account
end

local function send(race, name, ...)
    for src in pairs(race.entrants) do
        if GetPlayerName(src) then TriggerClientEvent(name, src, ...) end
    end
end

local function liveTracks()
    local ids, seen = {}, {}
    for _, race in pairs(Races.list) do
        if race.status ~= 'done' and not seen[race.track] then
            seen[race.track] = true
            ids[#ids + 1] = race.track
        end
    end
    GlobalState['xsr:tracks'] = ids
    local events = {}
    for _, race in pairs(Races.list) do
        if race.legit and race.status == 'lobby' then
            local t = Tracks.Get(race.track)
            local p = t and Track.Origin(Tracks.Shape(t))
            if p then events[#events + 1] = { name = race.name or race.trackName, x = p.x, y = p.y, z = p.z } end
        end
    end
    GlobalState['xsr:events'] = events
end

function Races.Of(src)
    local id = Races.bySrc[src]
    return id and Races.list[id] or nil
end

function Races.OnTrack(trackId)
    for _, race in pairs(Races.list) do
        if race.track == trackId and race.status ~= 'done' then return true end
    end
    return false
end

local CODE_CHARS = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'

local function newCode()
    for _ = 1, 50 do
        local out = {}
        for i = 1, 6 do
            local n = math.random(#CODE_CHARS)
            out[i] = CODE_CHARS:sub(n, n)
        end
        local code = table.concat(out)
        local taken = false
        for _, race in pairs(Races.list) do
            if race.code == code then taken = true break end
        end
        if not taken then return code end
    end
    return nil
end

function Races.Manages(race, src)
    if not race or not src then return false end
    if race.official then return Staff.Is(src) end
    if race.tournament then return Tournaments.CanManage(src, race.tournament) end
    if race.legit then
        return Staff.Is(src) or (race.hostCid ~= nil and race.hostCid == Framework.GetCitizenId(src))
    end
    return race.host == src
end

function Races.Sees(race, src)
    return not race.private or race.entrants[src] ~= nil or race.invited[src] == true
end

function Races.Shows(race, src)
    return Races.Sees(race, src) or Staff.Is(src)
end

function Races.Unlock(src, code)
    code = type(code) == 'string' and code:upper():gsub('[^%w]', '') or ''
    if #code < 4 then return { ok = false, error = Text('err_code') } end
    for _, race in pairs(Races.list) do
        if race.private and race.code == code and race.status ~= 'done' then
            if race.status ~= 'lobby' and not race.entrants[src] then return { ok = false, error = Text('err_code_running') } end
            race.invited[src] = true
            return { ok = true, id = race.id }
        end
    end
    return { ok = false, error = Text('err_code') }
end

local function count(race)
    local n = 0
    for _ in pairs(race.entrants) do n = n + 1 end
    return n
end

local function cleanVehicle(v)
    if type(v) ~= 'table' then return nil end
    local gta = math.floor(Util.Clamp(v.gta, -1, 30))
    return {
        model = Util.Clean(v.model, 32), label = Util.Clean(v.label, 32), class = CarClass.Of(gta), gta = gta,
        driver = v.driver == true,
    }
end

local function vehicleProblem(race, v)
    if not v or not v.driver then return Text('err_not_driving') end
    if Util.Has(Config.Race.blockedClasses, v.gta) then return Text('err_vehicle_type') end
    if not CarClass.Allowed(race.class, v.gta) then return Text('err_class', { class = CarClass.Label(race.class) }) end
    return nil
end

function Races.Public(race, viewer)
    local t = Tracks.Get(race.track)
    local entrants = {}
    for _, src in ipairs(race.order) do
        local e = race.entrants[src]
        if e then
            entrants[#entrants + 1] = {
                alias = e.alias, tag = e.tag, colour = e.colour, rank = Rating.Rank(e.rating).label, rating = e.rating,
                vehicle = e.vehicle and e.vehicle.label or nil, class = e.vehicle and e.vehicle.class or nil,
                host = race.host == src, photo = e.photo, title = e.title, accent = e.accent,
            }
        end
    end
    local n = count(race)
    local inside = viewer ~= nil and race.entrants[viewer] ~= nil
    return {
        id = race.id, status = race.status, type = race.type, laps = race.laps, buyIn = race.buyIn, max = race.max,
        class = race.class, ghost = race.ghost, ranked = race.ranked, official = race.official,
        name = race.name, sponsor = race.sponsor, host = race.hostAlias,
        startsIn = race.startsAt and math.max(0, race.startsAt - os.time()) or nil,
        age = math.max(0, os.time() - (race.created or os.time())),
        count = n, pot = race.buyIn * n + race.sponsor, entrants = entrants,
        joined = inside, isHost = viewer ~= nil and Races.Manages(race, viewer),
        legit = race.legit or nil, community = race.community or nil, tournament = race.tournament,
        restricted = race.only ~= nil or nil,
        private = race.private, code = race.private and inside and race.code or nil,
        locked = race.private and viewer ~= nil and not Races.Sees(race, viewer) or nil,
        track = t and Tracks.Public(t) or { id = race.track, name = race.trackName },
    }
end

function Races.New(t, opts, meta)
    opts = type(opts) == 'table' and opts or {}
    Races.seq = Races.seq + 1
    local id = ('%s%X%02d'):format(meta.official and 'E' or 'R', os.time() % 0xFFFFF, Races.seq % 100)
    local grid = math.max(1, #(t.data.grid or {}))
    local laps = t.type == 'circuit' and math.floor(Util.Clamp(opts.laps or t.data.laps or 3, 1, Config.Race.maxLaps)) or 1
    local max = t.type == 'drag' and 2 or math.floor(Util.Clamp(opts.max or Config.Race.maxRacers, 1, math.min(Config.Race.maxRacers, grid)))
    local class = opts.class
    if class ~= 'any' and not CarClass.Get(class) then class = CarClass.Pick(t.data.class) end
    local delay = tonumber(opts.delay) or 0
    if not Util.Has(Config.Race.delays, delay) then delay = 0 end
    local race = {
        id = id, track = t.id, trackName = t.name, type = t.type, laps = laps, max = max, class = class or 'any',
        buyIn = math.floor(Util.Clamp(opts.buyIn or 0, Config.BuyIn.min, Config.BuyIn.max)),
        ghost = GHOSTS[opts.ghost] and opts.ghost or Config.Race.ghost,
        ranked = opts.ranked == true and (not Config.Ranked.verifiedOnly or t.verified),
        official = meta.official == true, event = meta.event, name = meta.name, sponsor = math.floor(meta.sponsor or 0),
        host = meta.host, hostAlias = meta.hostAlias, status = 'lobby',
        legit = meta.legit == true or meta.official == true, community = meta.community == true or nil, hostCid = meta.hostCid,
        only = meta.only, reserved = meta.reserved, tournament = meta.tournament, match = meta.match, round = meta.round,
        startsAt = meta.startsAt or (delay > 0 and os.time() + delay * 60 or nil),
        created = os.time(), entrants = {}, order = {}, invited = {},
    }
    if opts.private == true and not race.legit then
        race.code = newCode()
        race.private = race.code ~= nil
        if race.host then race.invited[race.host] = true end
    end
    if race.type == 'drag' then race.ghost = 'off' end
    Races.list[id] = race
    liveTracks()
    return race
end

function Races.Join(src, id, vehicle)
    local race = Races.list[id]
    if not race or race.status ~= 'lobby' or not Races.Sees(race, src) then return { ok = false, error = Text('err_no_race') } end
    if Races.bySrc[src] then
        if Races.bySrc[src] == id then return { ok = true, id = id } end
        return { ok = false, error = Text('err_in_race') }
    end
    if not race.legit and Staff.IsPolice(src) then return { ok = false, error = Text('err_police') } end
    local racer, citizenid = Racers.Of(src)
    if not racer then return { ok = false, error = Text('err_no_racer') } end
    if race.only and not race.only[citizenid] then return { ok = false, error = Text('err_not_entrant') } end
    if count(race) >= race.max then return { ok = false, error = Text('err_race_full') } end
    if race.reserved and not race.reserved[citizenid] then
        local held = 0
        for cid in pairs(race.reserved) do
            local taken = false
            for _, e in pairs(race.entrants) do
                if e.cid == cid then taken = true break end
            end
            if not taken then held = held + 1 end
        end
        if count(race) + held >= race.max then return { ok = false, error = Text('err_race_reserved') } end
    end
    vehicle = cleanVehicle(vehicle)
    if vehicle and vehicle.driver then
        local problem = vehicleProblem(race, vehicle)
        if problem then return { ok = false, error = problem } end
    end
    if race.buyIn > 0 then
        local acc = account(race)
        if Framework.GetMoney(src, acc) < race.buyIn or not Framework.RemoveMoney(src, acc, race.buyIn, 'xs-racing-buyin') then
            return { ok = false, error = Text('err_money', { amount = Util.Money(race.buyIn) }) }
        end
    end
    local badge = Racers.Badge(racer)
    race.entrants[src] = {
        src = src, cid = citizenid, alias = racer.alias, crew = racer.crew, tag = badge.tag, colour = badge.colour,
        photo = badge.photo, title = badge.title, accent = badge.accent,
        rating = racer.rating, races = racer.races, paid = race.buyIn, vehicle = vehicle, joined = os.time(),
    }
    race.order[#race.order + 1] = src
    Races.bySrc[src] = id
    local t = Tracks.Get(race.track)
    local start = t and Track.Origin(Tracks.Shape(t)) or nil
    if race.host and race.host ~= src and GetPlayerName(race.host) then
        Framework.Notify(race.host, Text('race_joined', { name = racer.alias }), 'inform')
    end
    return { ok = true, id = id, start = start and { x = start.x, y = start.y, z = start.z } or nil }
end

local function refund(race, src)
    local e = race.entrants[src]
    if e and e.paid > 0 and GetPlayerName(src) then Framework.AddMoney(src, account(race), e.paid, 'xs-racing-refund') end
end

local function remove(race, src)
    race.entrants[src] = nil
    for i, s in ipairs(race.order) do
        if s == src then table.remove(race.order, i) break end
    end
    if Races.bySrc[src] == race.id then Races.bySrc[src] = nil end
end

function Races.Cancel(race, reason)
    if not race or race.status == 'done' then return end
    for src in pairs(race.entrants) do
        refund(race, src)
        if GetPlayerName(src) then
            Framework.Notify(src, Text('race_cancelled', { reason = reason or Text('reason_host') }), 'error')
            TriggerClientEvent('XS-Racing:client:stop', src, race.id)
        end
        Races.bySrc[src] = nil
    end
    race.status = 'done'
    Races.list[race.id] = nil
    liveTracks()
    if race.event then Official.Finished(race.event, 'cancelled') end
    if race.tournament then Tournaments.Cancelled(race) end
end

function Races.Close(race)
    if not race or race.status == 'done' then return end
    for src in pairs(race.entrants) do
        if GetPlayerName(src) then TriggerClientEvent('XS-Racing:client:stop', src, race.id) end
        if Races.bySrc[src] == race.id then Races.bySrc[src] = nil end
    end
    race.status = 'done'
    Races.list[race.id] = nil
    liveTracks()
end

function Races.Leave(src)
    local race = Races.Of(src)
    if not race then return { ok = false, error = Text('err_not_in_race') } end
    if race.status ~= 'lobby' then return Races.Quit(src, 'quit') end
    refund(race, src)
    remove(race, src)
    if race.host == src and not race.legit then
        local heir = race.order[1]
        if heir then
            race.host = heir
            race.hostAlias = race.entrants[heir].alias
            Framework.Notify(heir, Text('race_host_you'), 'inform')
        else
            race.status = 'done'
            Races.list[race.id] = nil
            liveTracks()
        end
    end
    return { ok = true }
end

function Races.Kick(src, id, alias)
    local race = Races.list[id]
    if not race or race.status ~= 'lobby' then return { ok = false, error = Text('err_no_race') } end
    if not Races.Manages(race, src) then return { ok = false, error = Text('err_not_host') } end
    for target, e in pairs(race.entrants) do
        if e.alias == alias and target ~= src then
            refund(race, target)
            remove(race, target)
            race.invited[target] = nil
            if GetPlayerName(target) then
                Framework.Notify(target, Text('race_kicked'), 'error')
                TriggerClientEvent('XS-Racing:client:stop', target, race.id)
            end
            return { ok = true }
        end
    end
    return { ok = false, error = Text('err_no_racer') }
end

local function ask(race)
    local answers = {}
    for src in pairs(race.entrants) do
        lib.callback('XS-Racing:client:ready', src, function(info) answers[src] = info or false end, race.id)
    end
    local deadline = GetGameTimer() + 4000
    while GetGameTimer() < deadline do
        local waiting = false
        for src in pairs(race.entrants) do
            if answers[src] == nil then waiting = true break end
        end
        if not waiting then break end
        Wait(100)
    end
    return answers
end

local function gridOrder(race, list)
    if Config.Race.gridOrder == 'rating' then
        table.sort(list, function(a, b) return race.entrants[a].rating < race.entrants[b].rating end)
    elseif Config.Race.gridOrder == 'joined' then
        local at = {}
        for i, s in ipairs(race.order) do at[s] = i end
        table.sort(list, function(a, b) return (at[a] or 99) < (at[b] or 99) end)
    else
        Util.Shuffle(list)
    end
    return list
end

function Races.Launch(race)
    local t = Tracks.Get(race.track)
    if not t then return Races.Cancel(race, Text('reason_track')) end
    local shape = Tracks.Shape(t)
    local origin = Track.Origin(shape)
    local answers = ask(race)
    if race.status ~= 'starting' then return end
    local ready = {}
    for src, e in pairs(race.entrants) do
        local info = cleanVehicle(answers[src])
        local problem = vehicleProblem(race, info)
        if not problem then
            local ped = GetPlayerPed(src)
            local c = ped ~= 0 and GetEntityCoords(ped) or nil
            if not c or Util.Dist2({ x = c.x, y = c.y }, origin) > Config.Race.startRange then problem = Text('err_too_far') end
        end
        if problem then
            refund(race, src)
            if GetPlayerName(src) then
                Framework.Notify(src, Text('race_dropped', { reason = problem }), 'error')
                TriggerClientEvent('XS-Racing:client:stop', src, race.id)
            end
        else
            e.vehicle = info
            ready[#ready + 1] = src
        end
    end
    for src in pairs(race.entrants) do
        if not Util.Has(ready, src) then remove(race, src) end
    end
    if race.tournament and race.match and #ready < 2 then
        local present = {}
        for _, src in ipairs(ready) do present[#present + 1] = race.entrants[src].cid end
        Races.Close(race)
        return Tournaments.Walkover(race, present)
    end
    local solo = #ready == 1 and race.buyIn == 0 and race.sponsor == 0
    if #ready == 0 or (#ready < Config.Race.minRacers and not solo) then
        return Races.Cancel(race, Text('reason_few'))
    end
    if #ready < Config.Ranked.minRacers then race.ranked = false end

    gridOrder(race, ready)
    race.route = Track.Route(shape, race.laps)
    race.origin = origin
    race.racers = {}
    race.finishers = {}
    race.starters = #ready
    local roster = {}
    for i, src in ipairs(ready) do
        local e = race.entrants[src]
        race.racers[src] = { slot = i, next = 1, strikes = 0, last = 0, lapStart = 0, laps = {}, finished = false, dnf = false }
        roster[#roster + 1] = { src = src, alias = e.alias, tag = e.tag, colour = e.colour }
    end

    local lead = race.type == 'drag' and Config.Drag.stage * 1000 or Config.Race.countdown * 1000
    local amber = 0
    if race.type == 'drag' then amber = Config.Drag.tree == 'pro' and 400 or 1500 end
    race.goAt = GetGameTimer() + 1500 + lead + amber
    race.status = 'countdown'
    local geo = Tracks.Geo(t)
    for i, src in ipairs(ready) do
        TriggerClientEvent('XS-Racing:client:start', src, {
            id = race.id, type = race.type, name = race.name or t.name, track = geo, laps = race.laps,
            ghost = race.ghost, ghostSeconds = Config.Race.ghostSeconds, slot = i, lead = lead, amber = amber,
            goIn = race.goAt - GetGameTimer(), roster = roster, official = race.official, ranked = race.ranked,
            outOfCar = Config.Race.outOfCar,
        })
    end
    SetTimeout(math.max(0, race.goAt - GetGameTimer()), function()
        if race.status == 'countdown' then
            race.status = 'racing'
            race.startedAt = GetGameTimer()
        end
    end)
    if race.starters >= 2 then
        t.races = t.races + 1
        Store.TrackRaced(t.id)
    end
    if not race.legit then Police.StreetStarted(race, origin) end
end

function Races.Start(id, by)
    local race = Races.list[id]
    if not race or race.status ~= 'lobby' then return { ok = false, error = Text('err_no_race') } end
    if by and not Races.Manages(race, by) then
        return { ok = false, error = Text(race.official and 'err_no_access' or 'err_not_host') }
    end
    race.status = 'starting'
    liveTracks()
    CreateThread(function() Races.Launch(race) end)
    return { ok = true }
end

local function strike(race, src, r)
    r.strikes = r.strikes + 1
    if r.strikes >= Config.AntiCheat.strikes then
        r.dnf, r.dsq = true, true
        Framework.Notify(src, Text('race_dsq'), 'error')
        TriggerClientEvent('XS-Racing:client:out', src, race.id, 'dsq')
    end
end

local function resync(race, src, r, reason)
    TriggerClientEvent('XS-Racing:client:resync', src, race.id, r.next, reason)
end

function Races.Finish(race, src, t)
    local r = race.racers[src]
    r.finished, r.t = true, t
    race.finishers[#race.finishers + 1] = src
    if #race.finishers == 1 then
        race.closeAt = GetGameTimer() + (race.type == 'drag' and Config.Drag.timeout or Config.Race.finishWindow) * 1000
    end
end

function Races.Checkpoint(src, raceId, index, t)
    local race = Races.list[raceId]
    if not race or race.status ~= 'racing' or race.type == 'drag' then return end
    local r = race.racers and race.racers[src]
    if not r or r.finished or r.dnf then return end
    index, t = tonumber(index), tonumber(t)
    if not t or index ~= r.next then return resync(race, src, r, 'order') end
    local step = race.route[index]
    if not step then return end
    local ped = GetPlayerPed(src)
    local c = ped ~= 0 and GetEntityCoords(ped) or nil
    local passed = c and Track.InsideAny(step.g, c.x, c.y, Config.AntiCheat.slack)
    if not passed then
        strike(race, src, r)
        return resync(race, src, r, 'far')
    end
    local elapsed = GetGameTimer() - race.goAt
    if t > elapsed + 1500 then t = elapsed end
    if t < elapsed - 6000 then t = elapsed - 6000 end
    local prev = index > 1 and race.route[index - 1].g or race.origin
    local gap = Util.Dist2(prev, passed)
    if prev.alt then gap = math.min(gap, Util.Dist2(prev.alt, passed)) end
    local fastest = r.last + gap / Config.AntiCheat.maxSpeed * 1000
    if t < fastest then
        strike(race, src, r)
        return resync(race, src, r, 'fast')
    end
    r.next, r.last = index + 1, t
    if step.kind == 'lap' or step.kind == 'finish' then
        local lap = t - r.lapStart
        r.laps[#r.laps + 1] = lap
        if not r.best or lap < r.best then r.best = lap end
        r.lapStart = t
    end
    if step.kind == 'finish' then Races.Finish(race, src, t) end
end

function Races.Quit(src, reason)
    local race = Races.Of(src)
    if not race then return { ok = false, error = Text('err_not_in_race') } end
    if race.status == 'lobby' then return Races.Leave(src) end
    local r = race.racers and race.racers[src]
    if r and not r.finished then
        r.dnf, r.reason = true, reason or 'quit'
    end
    if race.status == 'starting' then remove(race, src) end
    return { ok = true }
end

local function standings(race)
    local rows = {}
    for src, r in pairs(race.racers) do
        local score
        if r.finished then
            score = 1e9 - r.t - (r.foul and 1e8 or 0)
        elseif r.dnf then
            score = -1e9 + r.next
        else
            local ped = GetPlayerPed(src)
            local c = ped ~= 0 and GetEntityCoords(ped) or nil
            score = c and Track.Progress(race.route, race.origin, r.next, c.x, c.y) or (r.next - 1)
        end
        rows[#rows + 1] = { src = src, score = score }
    end
    table.sort(rows, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return a.src < b.src
    end)
    return rows
end

local function lapOf(race, r)
    local step = race.route[r.next] or race.route[#race.route]
    return step and step.lap or race.laps
end

function Races.Tick(race)
    if race.status ~= 'racing' then return end
    local now = GetGameTimer()
    local live = 0
    for src, r in pairs(race.racers) do
        if not r.finished and not r.dnf then
            if not GetPlayerName(src) then
                r.dnf, r.reason = true, 'left'
            else
                live = live + 1
            end
        end
    end
    local timedOut = race.closeAt and now >= race.closeAt
    local tooLong = now - race.goAt >= Config.Race.maxMinutes * 60000
    if race.type == 'drag' and now - race.goAt >= Config.Drag.timeout * 1000 then timedOut = true end
    if live == 0 or timedOut or tooLong then
        for _, r in pairs(race.racers) do
            if not r.finished and not r.dnf then r.dnf, r.reason = true, 'time' end
        end
        return Races.Finalize(race)
    end
    if race.type == 'drag' then return end
    local payload = {}
    for pos, row in ipairs(standings(race)) do
        local r, e = race.racers[row.src], race.entrants[row.src]
        payload[#payload + 1] = {
            s = row.src, a = e and e.alias or '?', g = e and e.tag or nil, c = e and e.colour or nil, p = pos,
            n = r.next, l = lapOf(race, r), f = r.finished and r.t or nil, d = r.dnf or nil,
        }
    end
    send(race, 'XS-Racing:client:positions', race.id, payload)
end

local function recordValue(race, r)
    if race.type == 'circuit' then return r.best end
    if race.type == 'drag' then return (not r.foul) and r.et or nil end
    return r.t
end

function Races.Finalize(race)
    if race.status == 'done' then return end
    race.status = 'done'
    local t = Tracks.Get(race.track)
    local order = standings(race)
    local finishers = 0
    for _, row in ipairs(order) do
        if race.racers[row.src].finished then finishers = finishers + 1 end
    end
    local paid = 0
    for _, e in pairs(race.entrants) do paid = paid + (e.paid or 0) end
    local pot = paid + race.sponsor
    pot = pot - math.floor(pot * Config.BuyIn.houseCut)
    local shares = Payout.Shares(pot, race.starters, finishers)
    if finishers == 0 then
        for src in pairs(race.entrants) do refund(race, src) end
    end

    local deltas = {}
    if race.ranked and race.starters >= Config.Ranked.minRacers then
        local entries = {}
        for pos, row in ipairs(order) do
            local e, r = race.entrants[row.src], race.racers[row.src]
            entries[#entries + 1] = { id = row.src, rating = e.rating, races = e.races, place = r.finished and pos or race.starters }
        end
        deltas = Rating.Deltas(entries)
    end

    local rows, mine, placed = {}, {}, {}
    local season = Seasons.Id()
    for pos, row in ipairs(order) do
        local src = row.src
        local e, r = race.entrants[src], race.racers[src]
        local racer = Racers.Load(e.cid)
        local payout = r.finished and (shares[pos] or 0) or 0
        if payout > 0 and GetPlayerName(src) then Framework.AddMoney(src, account(race), payout, 'xs-racing-prize') end
        local delta = deltas[src] or 0
        local record
        if racer then
            if race.starters >= 2 then
                racer.races = racer.races + 1
                racer.season_races = racer.season_races + 1
                if r.finished and pos == 1 then
                    racer.wins = racer.wins + 1
                    racer.season_wins = racer.season_wins + 1
                end
                if r.finished and pos <= 3 then racer.podiums = racer.podiums + 1 end
            end
            racer.earned = racer.earned + payout
            racer.rating = racer.rating + delta
            if racer.rating > racer.peak then racer.peak = racer.rating end
            Racers.Save(racer)
            if race.ranked and r.finished and racer.crew then
                Crews.Score(racer.crew, Config.Crews.points[pos] or 0, pos == 1)
            end
        end
        local value = r.finished and recordValue(race, r) or nil
        if value and t then
            record = Tracks.Record(t.id, {
                citizenid = e.cid, alias = e.alias, time = value, vehicle = e.vehicle and e.vehicle.label or nil,
                class = e.vehicle and e.vehicle.class or nil,
                extra = race.type == 'drag' and { rt = r.rt, trap = r.trap } or nil,
            })
        end
        Store.InsertResult({
            race = race.id, track = race.track, track_name = race.trackName, citizenid = e.cid, alias = e.alias,
            position = pos, starters = race.starters, time_ms = (r.finished and not r.foul) and r.t or nil, best_lap = r.best,
            dnf = not r.finished, payout = payout, rating_delta = delta, ranked = race.ranked, official = race.official,
            type = race.type, vehicle = e.vehicle and e.vehicle.label or nil, season = season, created_at = os.time(),
        })
        rows[#rows + 1] = {
            pos = pos, alias = e.alias, tag = e.tag, colour = e.colour, photo = e.photo, title = e.title,
            time = (r.finished and not r.foul) and r.t or nil, best = r.best,
            dnf = not r.finished, dsq = r.dsq, foul = r.foul, payout = payout, delta = delta,
            vehicle = e.vehicle and e.vehicle.label or nil,
            run = race.type == 'drag' and { rt = r.rt, et = r.et, splits = r.splits, trap = r.trap } or nil,
            lane = race.type == 'drag' and r.slot or nil,
        }
        placed[#placed + 1] = { cid = e.cid, alias = e.alias, finished = r.finished, time = (r.finished and not r.foul) and r.t or nil, best = r.best }
        mine[src] = {
            pos = pos, payout = payout, delta = delta, rating = racer and racer.rating or nil,
            rank = racer and Rating.Rank(racer.rating).label or nil, pb = record and record.pb or false,
            record = record and record.record or false,
        }
    end

    for src in pairs(race.entrants) do
        Races.bySrc[src] = nil
        if GetPlayerName(src) then
            TriggerClientEvent('XS-Racing:client:results', src, {
                id = race.id, track = race.trackName, type = race.type, official = race.official, ranked = race.ranked,
                name = race.name, laps = race.laps, rows = rows, me = mine[src], units = Config.Drag.units,
            })
        end
    end
    Races.list[race.id] = nil
    liveTracks()
    Ladder.Invalidate()
    if race.event then Official.Finished(race.event, 'done') end
    if race.tournament then Tournaments.Result(race, placed) end
end

RegisterNetEvent('XS-Racing:server:checkpoint', function(raceId, index, t)
    Races.Checkpoint(source, raceId, index, t)
end)

RegisterNetEvent('XS-Racing:server:quit', function(reason)
    Races.Quit(source, reason == 'car' and 'car' or 'quit')
end)

CreateThread(function()
    while true do
        Wait(500)
        local now = os.time()
        for _, race in pairs(Races.list) do
            if race.status == 'lobby' and race.startsAt and now >= race.startsAt then
                Races.Start(race.id)
            elseif race.status == 'lobby' and not race.legit and now - race.created >= Config.Race.lobbyMinutes * 60 then
                Races.Cancel(race, Text('reason_stale'))
            elseif race.status == 'racing' then
                local ok, err = pcall(Races.Tick, race)
                if not ok then
                    print(('^1[XS-Racing]^0 race %s tick failed: %s'):format(race.id, tostring(err)))
                    pcall(Races.Finalize, race)
                end
            end
        end
    end
end)
