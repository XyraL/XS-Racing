Discover = { votes = {}, favs = {}, trending = {}, trendingAt = 0, covers = {}, coverCount = 0 }

local COVER_TYPES = { ['data:image/jpeg;base64,'] = true, ['data:image/webp;base64,'] = true }

function Discover.Load()
    Discover.votes, Discover.favs = {}, {}
    for _, row in ipairs(Store.Votes()) do
        local id = tonumber(row.track)
        if id then
            Discover.votes[id] = Discover.votes[id] or {}
            Discover.votes[id][row.citizenid] = tonumber(row.stars)
        end
    end
    for _, row in ipairs(Store.Favs()) do
        local id = tonumber(row.track)
        if id then
            Discover.favs[id] = Discover.favs[id] or {}
            Discover.favs[id][row.citizenid] = true
        end
    end
    Discover.Refresh(true)
end

function Discover.Refresh(force)
    local now = os.time()
    if not force and now - Discover.trendingAt < 300 then return end
    Discover.trendingAt = now
    local out = {}
    for _, row in ipairs(Store.Trending(now - Config.Discover.trendingDays * 86400)) do
        local id = tonumber(row.track)
        if id then out[id] = tonumber(row.n) or 0 end
    end
    Discover.trending = out
end

function Discover.Trending(id)
    return Discover.trending[id] or 0
end

function Discover.Alts(t)
    local n = 0
    for _, g in ipairs(t.data.checkpoints or {}) do
        if g.alt then n = n + 1 end
    end
    return n
end

function Discover.Forget(id)
    Discover.votes[id], Discover.favs[id] = nil, nil
    if Discover.covers[id] then
        Discover.covers[id] = nil
        Discover.coverCount = Discover.coverCount - 1
    end
end

function Discover.Vote(id, citizenid)
    return citizenid and Discover.votes[id] and Discover.votes[id][citizenid] or nil
end

function Discover.IsFav(id, citizenid)
    return citizenid ~= nil and Discover.favs[id] ~= nil and Discover.favs[id][citizenid] == true
end

local function average(t)
    if (t.rating_count or 0) == 0 then return nil end
    return Util.Round(t.rating_sum / t.rating_count, 1)
end

local function score(t)
    local m = 3
    return ((t.rating_sum or 0) + m * 3.5) / ((t.rating_count or 0) + m)
end

local function racerOf(src)
    local racer, citizenid = Racers.Of(src)
    if not racer then return nil, citizenid, Text('err_register') end
    return racer, citizenid
end

function Discover.Rate(src, id, stars)
    local racer, citizenid, err = racerOf(src)
    if not racer then return { ok = false, error = err } end
    local t = Tracks.Get(id)
    if not t or not t.published then return { ok = false, error = Text('err_no_track') } end
    if t.author == citizenid then return { ok = false, error = Text('err_rate_own') } end
    stars = math.floor(tonumber(stars) or 0)
    if stars < 1 or stars > 5 then return { ok = false, error = Text('err_bad_data') } end
    if Config.Discover.rateNeedsRace and not Store.HasRaced(citizenid, t.id) then
        return { ok = false, error = Text('err_rate_race') }
    end
    local votes = Discover.votes[t.id] or {}
    Discover.votes[t.id] = votes
    local old = votes[citizenid]
    if old then
        t.rating_sum = t.rating_sum - old
    else
        t.rating_count = t.rating_count + 1
    end
    votes[citizenid] = stars
    t.rating_sum = t.rating_sum + stars
    Store.SaveVote(t.id, citizenid, stars)
    Store.TrackSocial(t)
    return { ok = true, rating = average(t), votes = t.rating_count, mine = stars }
end

function Discover.Fav(src, id, on)
    local racer, citizenid, err = racerOf(src)
    if not racer then return { ok = false, error = err } end
    local t = Tracks.Get(id)
    if not t then return { ok = false, error = Text('err_no_track') } end
    on = on == true
    local favs = Discover.favs[t.id] or {}
    Discover.favs[t.id] = favs
    if on and not favs[citizenid] then
        favs[citizenid] = true
        t.favs = (t.favs or 0) + 1
    elseif not on and favs[citizenid] then
        favs[citizenid] = nil
        t.favs = math.max(0, (t.favs or 0) - 1)
    else
        return { ok = true, fav = on, favs = t.favs or 0 }
    end
    Store.SetFav(t.id, citizenid, on)
    Store.TrackSocial(t)
    return { ok = true, fav = on, favs = t.favs }
end

function Discover.Feature(src, id, on)
    if not Staff.Is(src) then return { ok = false, error = Text('err_no_access') } end
    local t = Tracks.Get(id)
    if not t then return { ok = false, error = Text('err_no_track') } end
    t.featured = on == true
    Store.UpdateTrack(t)
    return { ok = true, featured = t.featured }
end

function Discover.SetCover(src, id, data)
    if not Config.Discover.covers then return { ok = false, error = Text('err_no_access') } end
    local t = Tracks.Get(id)
    if not t then return { ok = false, error = Text('err_no_track') } end
    if not Staff.Is(src) and t.author ~= Framework.GetCitizenId(src) then return { ok = false, error = Text('err_not_yours') } end
    if type(data) ~= 'string' or not COVER_TYPES[data:sub(1, 23)] then return { ok = false, error = Text('err_bad_data') } end
    if #data > Config.Discover.coverSize then return { ok = false, error = Text('err_photo_big') } end
    if Laptop.Throttle(src) then return { ok = false, error = Text('err_slow_down') } end
    t.cover_at = os.time()
    Store.SaveCover(t.id, data)
    Store.TrackSocial(t)
    if not Discover.covers[t.id] then Discover.coverCount = Discover.coverCount + 1 end
    Discover.covers[t.id] = { at = t.cover_at, data = data }
    return { ok = true, cover = ('cover:%d:%d'):format(t.id, t.cover_at) }
end

function Discover.Cover(id, at)
    id = tonumber(id)
    local t = id and Tracks.Get(id)
    if not t or (t.cover_at or 0) == 0 then return nil end
    local cached = Discover.covers[id]
    if not cached or cached.at ~= t.cover_at then
        local data = Store.Cover(id)
        if not data then return nil end
        if Discover.coverCount >= 48 then
            Discover.covers, Discover.coverCount = {}, 0
        end
        if not Discover.covers[id] then Discover.coverCount = Discover.coverCount + 1 end
        cached = { at = t.cover_at, data = data }
        Discover.covers[id] = cached
    end
    return { ok = true, data = cached.data }
end

function Discover.Remix(src, id)
    if not Config.Discover.remix then return { ok = false, error = Text('err_no_access') } end
    local can, staff, why = Tracks.CanBuild(src)
    if not can then return { ok = false, error = why } end
    local t = Tracks.Get(id)
    if not t or not t.published then return { ok = false, error = Text('err_no_track') } end
    local racer, citizenid = Racers.Of(src)
    if t.data.noRemix and not staff and t.author ~= citizenid then return { ok = false, error = Text('err_no_remix') } end
    if not staff and Tracks.Owned(citizenid) >= Config.Tracks.perPlayer then
        return { ok = false, error = Text('err_track_limit', { count = Config.Tracks.perPlayer }) }
    end
    local data = Util.Copy(t.data)
    data.noRemix = nil
    if not staff then data.props = Tracks.NearRoute(data) end
    local now = os.time()
    local copy = Tracks.Insert({
        name = Util.Clean(Text('remix_name', { name = t.name }), 48), kind = 'street', type = t.type, data = data,
        author = citizenid, author_name = racer and racer.alias or Framework.GetName(src), verified = false,
        races = 0, created_at = now, updated_at = now, published = false, featured = false,
        rating_sum = 0, rating_count = 0, favs = 0, cover_at = 0, remix_of = t.id,
    })
    if not copy then return { ok = false, error = Text('err_failed') } end
    return { ok = true, id = copy.id }
end

local function card(t, citizenid)
    local out = Tracks.Public(t)
    out.mine = t.author ~= nil and t.author == citizenid
    out.fav = Discover.IsFav(t.id, citizenid)
    out.sketch = nil
    out.path = Track.Path(Tracks.Shape(t))
    for i, p in ipairs(out.path) do out.path[i] = { math.floor(p.x), math.floor(p.y) } end
    out.loop = t.type == 'circuit'
    return out
end
Discover.Card = card

local SORTS = {
    trending = function(a, b)
        if a.trend ~= b.trend then return a.trend > b.trend end
        return a.t.races > b.t.races
    end,
    top = function(a, b) return a.score > b.score end,
    new = function(a, b) return (a.t.created_at or 0) > (b.t.created_at or 0) end,
    raced = function(a, b) return a.t.races > b.t.races end,
    short = function(a, b) return a.t.length < b.t.length end,
    long = function(a, b) return a.t.length > b.t.length end,
}

function Discover.Search(src, q)
    q = type(q) == 'table' and q or {}
    Discover.Refresh()
    local citizenid = Framework.GetCitizenId(src)
    local staff = Staff.Is(src)
    local text = Util.Clean(q.text, 40):lower()
    local rows = {}
    for _, t in pairs(Tracks.list) do
        local mine = t.author ~= nil and t.author == citizenid
        local visible = (t.published and (t.kind == 'street' or t.verified or staff)) or (mine and q.mine)
        if visible
            and (not q.mine or mine)
            and (not q.favs or Discover.IsFav(t.id, citizenid))
            and (not Track.TYPES[q.type] or t.type == q.type)
            and (not q.tag or q.tag == '' or Util.Has(t.data.tags, q.tag))
            and (not q.verified or t.verified)
            and (text == '' or t.name:lower():find(text, 1, true) or (t.author_name or ''):lower():find(text, 1, true)) then
            rows[#rows + 1] = { t = t, trend = Discover.Trending(t.id), score = score(t) }
        end
    end
    table.sort(rows, function(a, b)
        local sort = SORTS[q.sort] or SORTS.trending
        if a.t.featured ~= b.t.featured and (q.sort == nil or q.sort == 'trending') then return a.t.featured == true end
        if sort(a, b) ~= sort(b, a) then return sort(a, b) end
        return a.t.id < b.t.id
    end)
    local out = {}
    for i, row in ipairs(rows) do
        if i > 60 then break end
        out[#out + 1] = card(row.t, citizenid)
    end
    return { ok = true, tracks = out, total = #rows }
end

local function profile(t)
    local path = Track.Path(Tracks.Shape(t))
    local out, along = {}, 0.0
    for i, p in ipairs(path) do
        if i > 1 then along = along + Util.Dist2(path[i - 1], p) end
        out[#out + 1] = { math.floor(along + 0.5), Util.Round(p.z or 0.0, 1) }
    end
    return out
end

function Discover.Detail(src, id)
    local result = Tracks.Detail(src, id)
    if not result.ok then return result end
    local t = Tracks.Get(id)
    local citizenid = Framework.GetCitizenId(src)
    local mine = t.author ~= nil and t.author == citizenid
    if not t.published and not mine and not Staff.Is(src) then return { ok = false, error = Text('err_no_track') } end
    local out = result.track
    out.fav = Discover.IsFav(t.id, citizenid)
    out.myVote = Discover.Vote(t.id, citizenid)
    out.canRate = t.published and not mine and Racers.Of(src) ~= nil
    out.needsRace = Config.Discover.rateNeedsRace
    out.canRemix = Config.Discover.remix and t.published and (not t.data.noRemix or mine or Staff.Is(src))
    out.mine = mine
    out.profile = profile(t)
    out.created = t.created_at
    if t.remix_of then
        local from = Tracks.Get(t.remix_of)
        out.remixOf = from and { id = from.id, name = from.name, author = from.author_name } or nil
    end
    out.path = Track.Path(Tracks.Shape(t))
    return { ok = true, track = out }
end
