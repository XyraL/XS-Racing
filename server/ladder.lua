Ladder = { cache = nil, at = 0 }

function Ladder.Invalidate()
    Ladder.cache = nil
end

function Ladder.Get()
    if Ladder.cache and os.time() - Ladder.at < 30 then return Ladder.cache end
    local racers = {}
    for i, row in ipairs(Store.Ladder(50)) do
        local crew = row.crew and Crews.list[tonumber(row.crew)] or nil
        local rating = tonumber(row.rating)
        racers[i] = {
            citizenid = row.citizenid, alias = row.alias, rating = rating, rank = Rating.Rank(rating).label,
            rankIndex = Rating.Rank(rating).index, wins = tonumber(row.season_wins) or 0,
            races = tonumber(row.season_races) or 0, tag = crew and crew.tag or nil, colour = crew and crew.colour or nil,
            photo = Profiles.PhotoKey(row.alias, row.photo, row.photo_at), title = Profiles.TitleLabel(row.title),
            accent = type(row.accent) == 'string' and row.accent ~= '' and row.accent or nil,
        }
    end
    local crews = {}
    for i, crew in ipairs(Crews.Standings()) do
        if i > 20 then break end
        crews[i] = crew
    end
    Ladder.cache, Ladder.at = { racers = racers, crews = crews }, os.time()
    return Ladder.cache
end

Serve('ladder', Laptop.Wrap(function(src)
    local data = Ladder.Get()
    local citizenid = Framework.GetCitizenId(src)
    local racers, me = {}, nil
    for i, r in ipairs(data.racers) do
        racers[i] = {
            alias = r.alias, rating = r.rating, rank = r.rank, rankIndex = r.rankIndex, wins = r.wins, races = r.races, tag = r.tag, colour = r.colour,
            photo = r.photo, title = r.title, accent = r.accent,
        }
        if r.citizenid == citizenid then me = i end
    end
    return { ok = true, racers = racers, crews = data.crews, me = me, season = Seasons.Info(), ranks = Config.Ranked.ranks }
end))
