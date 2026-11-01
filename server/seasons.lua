Seasons = { current = nil, past = {} }

local DAY = 86400

local function start(id, now)
    local season = { id = id, started_at = now, ends_at = now + Config.Seasons.days * DAY, closed = 0 }
    Store.InsertSeason(season)
    Seasons.current = season
    return season
end

function Seasons.Load()
    Seasons.past = {}
    Seasons.current = nil
    for _, row in ipairs(Store.Seasons()) do
        row.id, row.started_at, row.ends_at = tonumber(row.id), tonumber(row.started_at), tonumber(row.ends_at)
        if tonumber(row.closed) == 1 then
            row.standings = Store.Decode(row.standings)
            Seasons.past[#Seasons.past + 1] = row
        elseif not Seasons.current then
            Seasons.current = row
        end
    end
    if not Seasons.current then
        local last = Seasons.past[1]
        start(last and last.id + 1 or 1, os.time())
    end
end

function Seasons.Id()
    return Seasons.current and Seasons.current.id or 1
end

function Seasons.Roll(now)
    local season = Seasons.current
    if not season then return end
    now = now or os.time()
    local racers = {}
    local top = Store.Ladder(10)
    for i, row in ipairs(top) do
        local crew = row.crew and Crews.list[tonumber(row.crew)] or nil
        racers[i] = {
            alias = row.alias, rating = tonumber(row.rating), rank = Rating.Rank(tonumber(row.rating)).label,
            wins = tonumber(row.season_wins) or 0, races = tonumber(row.season_races) or 0, tag = crew and crew.tag or nil,
        }
    end
    local crews = {}
    for i, crew in ipairs(Crews.Standings()) do
        if i > 5 then break end
        crews[i] = { name = crew.name, tag = crew.tag, colour = crew.colour, points = crew.points, wins = crew.wins }
    end
    local standings = { racers = racers, crews = crews }
    Store.CloseSeason(season.id, standings)
    Store.SeasonReset(Config.Ranked.start, Config.Seasons.softReset)
    for _, r in pairs(Racers.cache) do
        if r then
            r.rating = math.floor(Config.Ranked.start + (r.rating - Config.Ranked.start) * Config.Seasons.softReset + 0.5)
            r.season_races, r.season_wins = 0, 0
        end
    end
    for _, crew in pairs(Crews.list) do crew.points, crew.wins = 0, 0 end
    season.closed, season.standings = 1, standings
    table.insert(Seasons.past, 1, season)
    start(season.id + 1, now)
    Ladder.Invalidate()
    local champion = racers[1]
    if top[1] then
        local ok, err = pcall(Profiles.Award, top[1].citizenid, 'season:' .. season.id)
        if not ok then print(('^1[XS-Racing]^0 could not give the season title: %s'):format(tostring(err))) end
    end
    for _, id in ipairs(GetPlayers()) do
        Framework.Notify(tonumber(id), champion
            and Text('season_over_champ', { season = season.id, name = champion.alias })
            or Text('season_over', { season = season.id }), 'inform')
    end
end

function Seasons.Check(now)
    now = now or os.time()
    if Seasons.current and now >= Seasons.current.ends_at then Seasons.Roll(now) end
end

function Seasons.Info()
    local season = Seasons.current or { id = 1, ends_at = os.time() }
    local past = {}
    for i, s in ipairs(Seasons.past) do
        if i > 3 then break end
        past[#past + 1] = { id = s.id, standings = s.standings }
    end
    return { id = season.id, endsIn = math.max(0, season.ends_at - os.time()), past = past }
end

CreateThread(function()
    while not Db.ready do Wait(500) end
    while true do
        Wait(60000)
        local ok, err = pcall(Seasons.Check)
        if not ok then print(('^1[XS-Racing]^0 season check failed: %s'):format(tostring(err))) end
    end
end)
