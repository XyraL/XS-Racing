local laptop = Laptop.Wrap

Serve('boot', function(src, opts)
    if not Laptop.Allowed(src) then return { ok = false, error = Text('err_no_laptop') } end
    if not (type(opts) == 'table' and opts.keep) then Laptop.Forget(src) end
    local racer = Racers.Of(src)
    local can = Tracks.CanBuild(src)
    local race = Races.Of(src)
    return {
        ok = true,
        lock = Laptop.State(racer, src),
        racer = Racers.Public(racer),
        staff = Staff.Is(src),
        police = Staff.IsPolice(src),
        canBuild = can,
        race = race and race.id or nil,
        season = Seasons.Info(),
        settings = {
            delays = Config.Race.delays, maxLaps = Config.Race.maxLaps, maxRacers = Config.Race.maxRacers,
            buyIn = { min = Config.BuyIn.min, max = Config.BuyIn.max }, ghost = Config.Race.ghost,
            classes = CarClass.List(),
            official = Config.Official.name, units = Config.Drag.units,
            renameDays = Config.Racer.renameDays, nameMin = Config.Racer.nameMin, nameMax = Config.Racer.nameMax,
            verifiedOnly = Config.Ranked.verifiedOnly,
            ranks = Config.Ranked.ranks, lobbyMinutes = Config.Official.lobbyMinutes,
            pin = Laptop.PinOn() and Config.Laptop.pinLength or nil, pinTries = Config.Laptop.pinTries,
            snapshots = Config.Profile.snapshots == true, snapshotSize = Config.Profile.snapshotSize, bioMax = Config.Profile.bioMax,
        },
    }
end)

Serve('races', laptop(function(src)
    local out = {}
    for _, race in pairs(Races.list) do
        if race.status ~= 'done' and Races.Shows(race, src) then out[#out + 1] = Races.Public(race, src) end
    end
    table.sort(out, function(a, b)
        if a.official ~= b.official then return a.official end
        if a.joined ~= b.joined then return a.joined end
        return a.id < b.id
    end)
    return { ok = true, races = out, events = Official.List(), mine = Races.bySrc[src] }
end))

Serve('race', laptop(function(src, id)
    local race = Races.list[id]
    if not race or not Races.Shows(race, src) then return { ok = false, error = Text('err_no_race') } end
    local t = Tracks.Get(race.track)
    local out = Races.Public(race, src)
    out.geo = t and Tracks.Geo(t) or nil
    out.staff = Staff.Is(src)
    return { ok = true, race = out }
end))

Serve('raceCode', laptop(function(src, code) return Races.Unlock(src, code) end))

Serve('host', laptop(function(src, opts)
    if Races.Of(src) then return { ok = false, error = Text('err_in_race') } end
    if Staff.IsPolice(src) then return { ok = false, error = Text('err_police') } end
    local racer = Racers.Of(src)
    if not racer then return { ok = false, error = Text('err_no_racer') } end
    opts = type(opts) == 'table' and opts or {}
    local t = Tracks.Get(opts.track)
    if not t or not Tracks.Usable(t, src) then return { ok = false, error = Text(t and 'err_track_unfinished' or 'err_no_track') } end
    if t.kind == 'official' and not Staff.Is(src) then return { ok = false, error = Text('err_official_only') } end
    local race = Races.New(t, opts, { host = src, hostAlias = racer.alias })
    local joined = Races.Join(src, race.id, opts.vehicle)
    if not joined.ok then
        Races.Cancel(race, Text('reason_host'))
        return joined
    end
    return { ok = true, id = race.id, start = joined.start, code = race.code }
end))

Serve('join', laptop(function(src, id, vehicle) return Races.Join(src, id, vehicle) end))
Serve('leave', function(src) return Races.Leave(src) end)
Serve('start', laptop(function(src, id) return Races.Start(id, src) end))
Serve('kick', laptop(function(src, id, alias) return Races.Kick(src, id, alias) end))

Serve('cancel', laptop(function(src, id)
    local race = Races.list[id]
    if not race or race.status ~= 'lobby' then return { ok = false, error = Text('err_no_race') } end
    if not Races.Manages(race, src) and not Staff.Is(src) then return { ok = false, error = Text('err_not_host') } end
    if race.event then return Official.Cancel(src, race.event) end
    Races.Cancel(race, Text('reason_host'))
    return { ok = true }
end))

local function gone(src)
    if Races.bySrc[src] then Races.Quit(src, 'left') end
    for _, race in pairs(Races.list) do
        if race.invited then race.invited[src] = nil end
    end
    Racers.Forget(src)
end

AddEventHandler('playerDropped', function()
    gone(source)
end)

AddEventHandler('QBCore:Server:OnPlayerUnload', function(src)
    gone(tonumber(src) or source)
end)

exports('IsRacing', function(src)
    local race = Races.Of(src)
    return race ~= nil and race.status ~= 'lobby'
end)

exports('GetRace', function(src)
    local race = Races.Of(src)
    return race and Races.Public(race, src) or nil
end)

exports('GetRacer', function(src)
    return Racers.Public(Racers.Of(src))
end)

if Laptop.Item() then
    Inventory.Useable(Laptop.Item(), function(src)
        TriggerClientEvent('XS-Racing:client:openLaptop', src)
    end)
end

CreateThread(function()
    if not Db.Setup() then return end
    Crews.Load()
    Tracks.Load()
    Discover.Load()
    Seasons.Load()
    Official.Load()
    Tournaments.Load()
    GlobalState['xsr:tracks'] = {}
    local tracks = 0
    for _ in pairs(Tracks.list) do tracks = tracks + 1 end
    print(('^2[XS-Racing]^0 ready: %s, %d track(s), season %d.'):format(Framework.name or 'no framework', tracks, Seasons.Id()))
    if Laptop.Needed() then
        print(('^2[XS-Racing]^0 the tablet needs the %s item. /%s only opens it for players carrying one.'):format(Laptop.Item(), Config.Laptop.command))
    else
        print(('^2[XS-Racing]^0 /%s opens the tablet for everyone, no item needed.'):format(Config.Laptop.command))
    end
    if tracks == 0 then
        print('^3[XS-Racing]^0 No tracks yet. Build one with /' .. Config.Admin.command .. ' in game.')
    end
end)
