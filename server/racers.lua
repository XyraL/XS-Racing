Racers = { cache = {}, online = {} }

local function fresh(row)
    if not row then return nil end
    for _, key in ipairs({ 'rating', 'peak', 'races', 'wins', 'podiums', 'earned', 'season_races', 'season_wins', 'alias_at', 'created_at' }) do
        row[key] = tonumber(row[key]) or 0
    end
    row.crew = tonumber(row.crew)
    return row
end

function Racers.Load(citizenid)
    if not citizenid then return nil end
    local cached = Racers.cache[citizenid]
    if cached ~= nil then return cached or nil end
    local row = fresh(Store.Racer(citizenid))
    if row then row.profile = Profiles.From(Store.Profile(citizenid), citizenid) end
    Racers.cache[citizenid] = row or false
    return row
end

function Racers.Of(src)
    local citizenid = Framework.GetCitizenId(src)
    if not citizenid then return nil, nil end
    Racers.online[src] = citizenid
    return Racers.Load(citizenid), citizenid
end

function Racers.SrcOf(citizenid)
    for src, cid in pairs(Racers.online) do
        if cid == citizenid and GetPlayerName(src) then return src end
    end
    return nil
end

function Racers.Save(r)
    if r then Store.UpdateRacer(r) end
end

local function validAlias(alias)
    if #alias < Config.Racer.nameMin or #alias > Config.Racer.nameMax then
        return false, Text('err_alias_length', { min = Config.Racer.nameMin, max = Config.Racer.nameMax })
    end
    if not alias:match('^[%w_%-%.]+$') then return false, Text('err_alias_chars') end
    return true
end

local function aliasTaken(alias, citizenid)
    local lower = alias:lower()
    for cid, r in pairs(Racers.cache) do
        if r and cid ~= citizenid and r.alias:lower() == lower then return true end
    end
    local row = Store.RacerByAlias(alias)
    return row ~= nil and row.citizenid ~= citizenid
end

function Racers.SetAlias(src, alias)
    local racer, citizenid = Racers.Of(src)
    if not citizenid then return { ok = false, error = Text('err_no_character') } end
    alias = Util.Clean(alias, Config.Racer.nameMax + 4)
    local ok, err = validAlias(alias)
    if not ok then return { ok = false, error = err } end
    if aliasTaken(alias, citizenid) then return { ok = false, error = Text('err_alias_taken') } end
    local now = os.time()
    if not racer then
        racer = fresh({
            citizenid = citizenid, alias = alias, rating = Config.Ranked.start, peak = Config.Ranked.start,
            alias_at = now, created_at = now,
        })
        racer.profile = Profiles.Blank(citizenid)
        Store.InsertRacer(racer)
        Racers.cache[citizenid] = racer
        return { ok = true, racer = Racers.Public(racer), new = true }
    end
    if racer.alias == alias then return { ok = true, racer = Racers.Public(racer) } end
    local wait = racer.alias_at + Config.Racer.renameDays * 86400 - now
    if wait > 0 then return { ok = false, error = Text('err_alias_wait', { days = math.ceil(wait / 86400) }) } end
    racer.alias, racer.alias_at = alias, now
    Racers.Save(racer)
    return { ok = true, racer = Racers.Public(racer) }
end

function Racers.Register(src, alias, pin)
    local racer = Racers.Of(src)
    if racer then return Racers.SetAlias(src, alias) end
    if Laptop.PinOn() and not Laptop.ValidPin(pin) then
        return { ok = false, error = Text('err_pin_format', { min = Config.Laptop.pinLength.min, max = Config.Laptop.pinLength.max }) }
    end
    local result = Racers.SetAlias(src, alias)
    if not result.ok or not Laptop.PinOn() then return result end
    racer = Racers.Of(src)
    racer.profile.pin = GetPasswordHash(Laptop.ValidPin(pin))
    Profiles.Save(racer)
    Laptop.unlocked[src] = racer.citizenid
    return result
end

function Racers.Public(r)
    if not r then return nil end
    local rank = Rating.Rank(r.rating)
    local nextRank = Rating.Next(r.rating)
    local crew = r.crew and Crews and Crews.list[r.crew] or nil
    local p = r.profile or {}
    local card = Profiles.Card(r)
    return {
        alias = r.alias, rating = r.rating, peak = r.peak, rank = rank.label, rankIndex = rank.index,
        next = nextRank and { label = nextRank.label, at = nextRank.at } or nil,
        races = r.races, wins = r.wins, podiums = r.podiums, earned = r.earned,
        seasonRaces = r.season_races, seasonWins = r.season_wins,
        provisional = r.races < Config.Ranked.provisional,
        crew = crew and { id = crew.id, name = crew.name, tag = crew.tag, colour = crew.colour } or nil,
        photo = card.photo, title = card.title, titleId = p.title, accent = p.accent, bio = p.bio,
        car = p.car and { label = p.car.label, class = p.car.class } or nil,
        hasPin = p.pin ~= nil,
    }
end

function Racers.Badge(r)
    local crew = r and r.crew and Crews and Crews.list[r.crew] or nil
    local card = Profiles.Card(r)
    return {
        alias = r and r.alias or '?', rating = r and r.rating or Config.Ranked.start,
        rank = Rating.Rank(r and r.rating or 0).label,
        tag = crew and crew.tag or nil, colour = crew and crew.colour or nil,
        photo = card.photo, title = card.title, accent = card.accent,
    }
end

function Racers.Profile(src, alias)
    local racer
    if alias and alias ~= '' then
        local row = Store.RacerByAlias(Util.Clean(alias, 32))
        racer = row and Racers.Load(row.citizenid) or nil
    else
        racer = Racers.Of(src)
    end
    if not racer then return { ok = false, error = Text('err_no_racer') } end
    local own = racer.citizenid == Framework.GetCitizenId(src)
    local recent = {}
    for _, row in ipairs(Store.RecentResults(racer.citizenid, 12)) do
        recent[#recent + 1] = {
            track = row.track_name, position = tonumber(row.position), starters = tonumber(row.starters),
            time = tonumber(row.time_ms), best = tonumber(row.best_lap), dnf = tonumber(row.dnf) == 1,
            payout = tonumber(row.payout) or 0, delta = tonumber(row.rating_delta) or 0,
            ranked = tonumber(row.ranked) == 1, official = tonumber(row.official) == 1,
            type = row.type, vehicle = row.vehicle, at = tonumber(row.created_at),
        }
    end
    local detail = Profiles.Detail(racer, own)
    local out = Racers.Public(racer)
    if not own then out.hasPin = nil end
    return {
        ok = true, racer = out, recent = recent, records = detail.stats.records, own = own,
        titles = detail.titles, car = detail.car,
        photoHosts = own and Config.Profile.photoHosts or nil,
        accents = own and Config.Profile.accents or nil,
    }
end

function Racers.Forget(src)
    Racers.online[src] = nil
    Laptop.Dropped(src)
end

Serve('register', function(src, alias, pin)
    if not Laptop.Allowed(src) then return { ok = false, error = Text('err_no_laptop') } end
    if Racers.Of(src) then
        local err = Laptop.Check(src)
        if err then return { ok = false, error = err } end
    end
    return Racers.Register(src, alias, pin)
end)

Serve('alias', function(src, alias)
    if not Racers.Of(src) then
        if not Laptop.Allowed(src) then return { ok = false, error = Text('err_no_laptop') } end
        return Racers.Register(src, alias)
    end
    local err = Laptop.Check(src)
    if err then return { ok = false, error = err } end
    return Racers.SetAlias(src, alias)
end)

Serve('profile', Laptop.Wrap(function(src, alias) return Racers.Profile(src, alias) end))
Serve('unlock', function(src, pin) return Laptop.Unlock(src, pin) end)
Serve('pin', function(src, pin, current) return Laptop.SetPin(src, pin, current) end)
