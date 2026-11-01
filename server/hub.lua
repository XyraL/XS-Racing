Hub = {}

function Hub.Wrap(fn, needRacer)
    return function(src, ...)
        if not Config.Hub.enabled then return { ok = false, error = Text('err_no_access') } end
        if not Framework.GetCitizenId(src) then return { ok = false, error = Text('err_no_character') } end
        if needRacer and not Racers.Of(src) then return { ok = false, error = Text('err_register') } end
        return fn(src, ...)
    end
end

local open, racer = Hub.Wrap, function(fn) return Hub.Wrap(fn, true) end

Serve('hubBoot', open(function(src)
    local r, citizenid = Racers.Of(src)
    local can = Tracks.CanBuild(src)
    Tournaments.Settle(src)
    return {
        ok = true,
        me = Racers.Public(r),
        staff = Staff.Is(src),
        canBuild = can,
        canHost = Config.Events.community and r ~= nil,
        canTour = Tournaments.CanCreate(src),
        hosting = citizenid and Official.Hosting(citizenid) or 0,
        race = Races.bySrc[src],
        season = Seasons.Info(),
        settings = {
            name = Config.Official.name, appName = Config.Hub.appName, tags = Config.Discover.tags, maxTags = Config.Discover.maxTags,
            classes = CarClass.List(), buyIn = { min = Config.BuyIn.min, max = Config.BuyIn.max }, maxRacers = Config.Race.maxRacers,
            maxLaps = Config.Race.maxLaps, ghost = Config.Race.ghost, minLead = Config.Events.minLead, maxDays = Config.Events.maxDays,
            perRacer = Config.Events.perRacer, tourMax = Config.Tournaments.maxEntrants, tourRounds = Config.Tournaments.maxRounds,
            points = Config.Tournaments.points, prizes = Config.Tournaments.prizes, checkIn = Config.Tournaments.checkIn,
            covers = Config.Discover.covers, remix = Config.Discover.remix, rateNeedsRace = Config.Discover.rateNeedsRace,
            nameMin = Config.Racer.nameMin, nameMax = Config.Racer.nameMax, ranks = Config.Ranked.ranks, units = Config.Drag.units,
            lobbyMinutes = Config.Official.lobbyMinutes,
        },
    }
end))

Serve('hubRegister', open(function(src, alias)
    return Racers.SetAlias(src, alias)
end))

local function liveRaces(src)
    local out = {}
    for _, race in pairs(Races.list) do
        if race.legit and race.status == 'lobby' then out[#out + 1] = Races.Public(race, src) end
    end
    table.sort(out, function(a, b) return (a.startsIn or 0) < (b.startsIn or 0) end)
    return out
end

Serve('hubHome', open(function(src)
    Discover.Refresh()
    local citizenid = Framework.GetCitizenId(src)
    local featured, pool = {}, {}
    for _, t in pairs(Tracks.list) do
        if t.published and t.ready and (t.kind == 'street' or t.verified) then pool[#pool + 1] = t end
    end
    table.sort(pool, function(a, b)
        if a.featured ~= b.featured then return a.featured == true end
        local ra = (a.rating_count or 0) > 0 and a.rating_sum / a.rating_count or 0
        local rb = (b.rating_count or 0) > 0 and b.rating_sum / b.rating_count or 0
        if ra ~= rb then return ra > rb end
        return a.races > b.races
    end)
    for i = 1, math.min(5, #pool) do featured[i] = Discover.Card(pool[i], citizenid) end
    local trending = Discover.Search(src, { sort = 'trending' }).tracks
    while #trending > 8 do table.remove(trending) end
    local events = Official.List(src)
    while #events > 6 do table.remove(events) end
    local tours = {}
    for _, t in ipairs(Tournaments.List(src)) do
        if (t.status == 'running' or t.status == 'signup') and #tours < 4 then tours[#tours + 1] = t end
    end
    return { ok = true, featured = featured, trending = trending, events = events, live = liveRaces(src), tournaments = tours }
end))

Serve('hubTracks', open(function(src, q) return Discover.Search(src, q) end))
Serve('hubTrack', open(function(src, id) return Discover.Detail(src, id) end))
Serve('hubRate', racer(function(src, id, stars) return Discover.Rate(src, id, stars) end))
Serve('hubFav', racer(function(src, id, on) return Discover.Fav(src, id, on) end))
Serve('hubFeature', open(function(src, id, on) return Discover.Feature(src, id, on) end))
Serve('hubRemix', racer(function(src, id) return Discover.Remix(src, id) end))
Serve('hubCover', open(function(src, id, data) return Discover.SetCover(src, id, data) end))

Serve('hubPractice', open(function(src, id)
    local t = Tracks.Get(id)
    if not t or not Tracks.Usable(t, src) then return { ok = false, error = Text('err_no_track') } end
    if Races.bySrc[src] then return { ok = false, error = Text('err_in_race') } end
    return { ok = true, geo = Tracks.Geo(t), laps = t.data.laps or 1, name = t.name }
end))

Serve('hubEvents', open(function(src)
    return { ok = true, events = Official.List(src), live = liveRaces(src) }
end))
Serve('hubEvent', open(function(src, id) return Official.Detail(src, id) end))
Serve('hubSignup', racer(function(src, id, on) return Official.Signup(src, id, on) end))

Serve('hubHost', racer(function(src, data)
    if type(data) == 'table' and data.official == true and Staff.Is(src) then return Official.Create(src, data) end
    return Official.Host(src, data)
end))
Serve('hubEventCancel', open(function(src, id) return Official.Cancel(src, id) end))
Serve('hubEventStart', open(function(src, id) return Official.StartNow(src, id) end))
Serve('hubEventOpen', open(function(src, id) return Official.OpenNow(src, id) end))

Serve('hubJoin', racer(function(src, raceId, vehicle)
    local race = Races.list[raceId]
    if not race or not race.legit then return { ok = false, error = Text('err_no_race') } end
    return Races.Join(src, raceId, vehicle)
end))
Serve('hubLeave', open(function(src) return Races.Leave(src) end))
Serve('hubStart', open(function(src, raceId) return Races.Start(raceId, src) end))

Serve('hubTours', open(function(src) return { ok = true, tournaments = Tournaments.List(src) } end))
Serve('hubTour', open(function(src, id) return Tournaments.Detail(src, id) end))
Serve('hubTourCreate', open(function(src, data) return Tournaments.Create(src, data) end))
Serve('hubTourJoin', racer(function(src, id, on) return Tournaments.Join(src, id, on) end))
Serve('hubTourCancel', open(function(src, id) return Tournaments.Cancel(src, id) end))
Serve('hubTourStart', open(function(src, id) return Tournaments.StartNow(src, id) end))

Serve('hubMine', open(function(src)
    local citizenid = Framework.GetCitizenId(src)
    local tracks, favs = {}, {}
    for _, t in pairs(Tracks.list) do
        if t.author ~= nil and t.author == citizenid then tracks[#tracks + 1] = Discover.Card(t, citizenid) end
        if Discover.IsFav(t.id, citizenid) and t.published then favs[#favs + 1] = Discover.Card(t, citizenid) end
    end
    table.sort(tracks, function(a, b) return (a.updated or 0) > (b.updated or 0) end)
    table.sort(favs, function(a, b) return a.name < b.name end)
    local events = {}
    for _, e in ipairs(Official.List(src)) do
        if e.signed or e.canManage then events[#events + 1] = e end
    end
    local tours = {}
    for _, t in ipairs(Tournaments.List(src)) do
        if t.joined or (t.canManage and not t.official) then tours[#tours + 1] = t end
    end
    local r = Racers.Of(src)
    local recent = r and Store.RecentResults(citizenid, 10) or {}
    return {
        ok = true, tracks = tracks, favs = favs, events = events, tournaments = tours, limit = Config.Tracks.perPlayer,
        me = Racers.Public(r), recent = recent,
    }
end))
