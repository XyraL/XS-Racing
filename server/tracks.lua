Tracks = { list = {}, records = {} }

local PROPS = {}
for _, group in ipairs(Config.Props) do
    for _, item in ipairs(group.items) do PROPS[item.model] = true end
end
for _, kit in ipairs(Config.Kits or {}) do
    for _, item in ipairs(kit.items) do PROPS[item.m] = true end
end

local TAGS = {}
for _, tag in ipairs(Config.Discover.tags or {}) do TAGS[tag] = true end

local function num(value, low, high)
    value = tonumber(value)
    if not value or value ~= value or value == math.huge or value == -math.huge then return nil end
    if value < low then return low end
    if value > high then return high end
    return value
end

local function r2(v) return math.floor(v * 100 + 0.5) / 100 end

local function point(p)
    if type(p) ~= 'table' then return nil end
    local x, y, z = num(p.x, -6000, 6000), num(p.y, -6000, 9000), num(p.z, -300, 2500)
    if not x or not y or not z then return nil end
    return { x = r2(x), y = r2(y), z = r2(z) }
end

local function gate(g, single)
    local p = point(g)
    if not p then return nil end
    p.h = r2((num(g.h, -720, 720) or 0.0) % 360)
    p.w = r2(num(g.w, Config.Tracks.width.min, Config.Tracks.width.max) or Config.Tracks.width.default)
    if not single and type(g.alt) == 'table' then p.alt = gate(g.alt, true) end
    return p
end

local function slot(s)
    local p = point(s)
    if not p then return nil end
    p.w = r2((num(s.w, -720, 720) or 0.0) % 360)
    return p
end

local function tilt(v)
    v = num(v, -180, 180)
    if not v or math.abs(v) < 0.01 then return nil end
    return r2(v)
end

local function prop(o)
    if type(o) ~= 'table' or type(o.m) ~= 'string' or not PROPS[o.m] then return nil end
    local p = point(o)
    if not p then return nil end
    p.m = o.m
    p.h = r2((num(o.h, -720, 720) or 0.0) % 360)
    p.rx, p.ry = tilt(o.rx), tilt(o.ry)
    if o.g == true or o.g == 1 then p.g = 1 end
    return p
end

local function box(b)
    local p = point(b)
    if not p then return nil end
    p.h = r2((num(b.h, -720, 720) or 0.0) % 360)
    return p
end

local function list(input, fn, max)
    local out = {}
    if type(input) ~= 'table' then return out end
    for _, v in ipairs(input) do
        if #out >= max then break end
        local clean = fn(v)
        if clean then out[#out + 1] = clean end
    end
    return out
end

local function pit(input)
    if type(input) ~= 'table' then return nil end
    local out = {
        entry = type(input.entry) == 'table' and gate(input.entry, true) or nil,
        exit = type(input.exit) == 'table' and gate(input.exit, true) or nil,
        boxes = list(input.boxes, box, 8),
        limit = math.floor(num(input.limit, 20, 160) or 60),
    }
    if not out.entry and not out.exit and #out.boxes == 0 then return nil end
    return out
end

local function tags(input)
    local out, seen = {}, {}
    if type(input) ~= 'table' then return out end
    for _, tag in ipairs(input) do
        if #out >= Config.Discover.maxTags then break end
        if TAGS[tag] and not seen[tag] then
            seen[tag] = true
            out[#out + 1] = tag
        end
    end
    return out
end

function Tracks.Clean(input)
    if type(input) ~= 'table' then return nil end
    local data = {
        type = Track.TYPES[input.type] and input.type or 'sprint',
        laps = math.floor(num(input.laps, 1, Config.Race.maxLaps) or 3),
        class = CarClass.Pick(input.class),
        description = Util.Clean(input.description, 160),
        tags = tags(input.tags),
        noRemix = input.noRemix == true or nil,
        grid = list(input.grid, slot, Config.Tracks.maxGrid),
        checkpoints = list(input.checkpoints, gate, Config.Tracks.maxCheckpoints),
        props = list(input.props, prop, Config.Tracks.maxProps),
        start = input.start and gate(input.start, true) or nil,
        finish = input.finish and gate(input.finish, true) or nil,
    }
    if data.type == 'drag' then
        data.checkpoints, data.start, data.laps = {}, nil, 1
        while #data.grid > 2 do table.remove(data.grid) end
    elseif data.type == 'circuit' then
        data.finish = nil
        data.pit = pit(input.pit)
    else
        data.laps = 1
    end
    return data, Util.Clean(input.name, 48)
end

local function derive(t)
    local shape = Tracks.Shape(t)
    t.length = Track.Length(shape)
    t.centre, t.radius = Track.Bounds(shape)
    t.ready = #Track.Problems(shape) == 0
end

function Tracks.Shape(t)
    local d = t.data
    return {
        name = t.name, type = t.type, grid = d.grid, start = d.start, finish = d.finish,
        checkpoints = d.checkpoints, props = d.props, pit = d.pit,
    }
end

function Tracks.Usable(t, src)
    if not t or not t.ready then return false end
    if t.published then return true end
    if src and Staff.Is(src) then return true end
    return src ~= nil and t.author ~= nil and t.author == Framework.GetCitizenId(src)
end

function Tracks.Load()
    Tracks.list = {}
    for _, row in ipairs(Store.Tracks()) do
        local data = Store.Decode(row.data)
        if data then
            local t = {
                id = tonumber(row.id), name = row.name, kind = row.kind, type = row.type, data = data,
                author = row.author ~= '' and row.author or nil, author_name = row.author_name ~= '' and row.author_name or nil,
                verified = tonumber(row.verified) == 1, races = tonumber(row.races) or 0,
                created_at = tonumber(row.created_at) or 0, updated_at = tonumber(row.updated_at) or 0,
                published = row.published == nil or tonumber(row.published) ~= 0, featured = tonumber(row.featured) == 1,
                rating_sum = tonumber(row.rating_sum) or 0, rating_count = tonumber(row.rating_count) or 0,
                favs = tonumber(row.favs) or 0, cover_at = tonumber(row.cover_at) or 0, remix_of = tonumber(row.remix_of),
            }
            derive(t)
            Tracks.list[t.id] = t
        end
    end
    Tracks.records = {}
    for _, row in ipairs(Store.Records()) do
        local id = tonumber(row.track)
        Tracks.records[id] = Tracks.records[id] or {}
        local board = Tracks.records[id]
        board[#board + 1] = {
            citizenid = row.citizenid, alias = row.alias, time = tonumber(row.time_ms), vehicle = row.vehicle,
            class = row.class, extra = Store.Decode(row.extra), at = tonumber(row.set_at),
        }
    end
    for _, board in pairs(Tracks.records) do
        table.sort(board, function(a, b) return a.time < b.time end)
    end
end

function Tracks.Get(id)
    return Tracks.list[tonumber(id) or -1]
end

function Tracks.CanBuild(src)
    if Framework.IsAdmin(src) or (Config.Official.canBuild and Staff.Is(src)) then return true, true end
    if not Config.Tracks.playersCanBuild then return false, false, Text('err_no_access') end
    if Config.Tracks.needLaptop and not Laptop.Allowed(src) then return false, false, Text('err_no_laptop') end
    local racer = Racers.Of(src)
    if not racer then return false, false, Text('err_no_racer') end
    if racer.races < Config.Tracks.minRaces then
        return false, false, Text('err_build_races', { count = Config.Tracks.minRaces })
    end
    return true, false
end

function Tracks.Owned(citizenid)
    local n = 0
    for _, t in pairs(Tracks.list) do
        if t.author == citizenid and t.kind ~= 'official' then n = n + 1 end
    end
    return n
end

local function segmentDist(p, a, b)
    local dx, dy = b.x - a.x, b.y - a.y
    local len = dx * dx + dy * dy
    if len < 0.01 then return Util.Dist2(p, a) end
    local t = Util.Clamp(((p.x - a.x) * dx + (p.y - a.y) * dy) / len, 0.0, 1.0)
    return Util.Dist2(p, { x = a.x + dx * t, y = a.y + dy * t })
end

function Tracks.NearRoute(data)
    local reach = Config.Tracks.propReach
    local path = Track.Path({ type = data.type, grid = data.grid, start = data.start, finish = data.finish, checkpoints = data.checkpoints })
    local anchors = {}
    for _, p in ipairs(data.grid) do anchors[#anchors + 1] = p end
    for _, g in ipairs(data.checkpoints) do
        if g.alt then anchors[#anchors + 1] = g.alt end
    end
    if data.pit then
        if data.pit.entry then anchors[#anchors + 1] = data.pit.entry end
        if data.pit.exit then anchors[#anchors + 1] = data.pit.exit end
        for _, p in ipairs(data.pit.boxes or {}) do anchors[#anchors + 1] = p end
    end
    local out = {}
    for _, o in ipairs(data.props) do
        local near = false
        for i = 2, #path do
            if segmentDist(o, path[i - 1], path[i]) <= reach then near = true break end
        end
        if not near then
            for _, a in ipairs(anchors) do
                if Util.Dist2(o, a) <= reach then near = true break end
            end
        end
        if not near and #path == 1 and Util.Dist2(o, path[1]) <= reach then near = true end
        if near then out[#out + 1] = o end
    end
    return out
end

local function save(src, payload)
    local can, staff, err = Tracks.CanBuild(src)
    if not can then return { ok = false, error = err } end
    if type(payload) ~= 'table' then return { ok = false, error = Text('err_bad_data') } end
    local data, name = Tracks.Clean(payload.data)
    if not data then return { ok = false, error = Text('err_bad_data') } end
    local existing = payload.id and Tracks.Get(payload.id) or nil
    local published = payload.published == true
    if payload.published == nil and existing then published = existing.published end
    if #name < 3 then
        if published then return { ok = false, error = Text('err_track_name') } end
        name = Text('untitled')
    end
    local shape = { name = name, type = data.type, grid = data.grid, start = data.start, finish = data.finish, checkpoints = data.checkpoints, pit = data.pit }
    local problems = Track.Problems(shape)
    if published and #problems > 0 then return { ok = false, error = Text('err_track_' .. problems[1]) } end
    local dropped = 0
    if not staff then
        local kept = Tracks.NearRoute(data)
        dropped = #data.props - #kept
        data.props = kept
    end
    local citizenid = Framework.GetCitizenId(src)
    local racer = Racers.Of(src)
    local kind = staff and payload.kind == 'official' and 'official' or 'street'
    local now = os.time()
    if existing then
        if not staff and existing.author ~= citizenid then return { ok = false, error = Text('err_not_yours') } end
        if Races.OnTrack(existing.id) then return { ok = false, error = Text('err_track_busy') } end
        local changedRoute = json.encode(Track.Path(Tracks.Shape(existing))) ~= json.encode(Track.Path(shape))
        existing.name, existing.kind, existing.type, existing.data, existing.updated_at = name, kind, data.type, data, now
        existing.published = published
        if staff and payload.verified ~= nil then existing.verified = payload.verified == true end
        if not staff then existing.verified = false end
        Store.UpdateTrack(existing)
        derive(existing)
        if changedRoute and Tracks.records[existing.id] then
            Tracks.records[existing.id] = nil
            Store.ClearRecords(existing.id)
        end
        return { ok = true, id = existing.id, dropped = dropped, published = existing.published, problems = problems }
    end
    if not staff and Tracks.Owned(citizenid) >= Config.Tracks.perPlayer then
        return { ok = false, error = Text('err_track_limit', { count = Config.Tracks.perPlayer }) }
    end
    local t = {
        name = name, kind = kind, type = data.type, data = data, author = citizenid,
        author_name = racer and racer.alias or Framework.GetName(src), verified = staff and payload.verified == true,
        races = 0, created_at = now, updated_at = now, published = published, featured = false,
        rating_sum = 0, rating_count = 0, favs = 0, cover_at = 0,
    }
    t.id = Store.InsertTrack(t)
    if not t.id then return { ok = false, error = Text('err_failed') } end
    derive(t)
    Tracks.list[t.id] = t
    return { ok = true, id = t.id, dropped = dropped, published = t.published, problems = problems }
end

function Tracks.Insert(t)
    t.id = Store.InsertTrack(t)
    if not t.id then return nil end
    derive(t)
    Tracks.list[t.id] = t
    return t
end

local saving = {}

function Tracks.Save(src, payload)
    if saving[src] then return { ok = false, error = Text('err_slow_down') } end
    saving[src] = true
    local ok, result = pcall(save, src, payload)
    saving[src] = nil
    if not ok then error(result, 0) end
    return result
end

function Tracks.Delete(src, id)
    local t = Tracks.Get(id)
    if not t then return { ok = false, error = Text('err_no_track') } end
    local can, staff, why = Tracks.CanBuild(src)
    if not can then return { ok = false, error = why } end
    if not staff and t.author ~= Framework.GetCitizenId(src) then return { ok = false, error = Text('err_not_yours') } end
    if Races.OnTrack(t.id) then return { ok = false, error = Text('err_track_busy') } end
    Store.DeleteTrack(t.id)
    Tracks.list[t.id] = nil
    Tracks.records[t.id] = nil
    Discover.Forget(t.id)
    return { ok = true }
end

function Tracks.Verify(src, id, on)
    if not Staff.Is(src) then return { ok = false, error = Text('err_no_access') } end
    local t = Tracks.Get(id)
    if not t then return { ok = false, error = Text('err_no_track') } end
    t.verified = on == true
    t.updated_at = os.time()
    Store.UpdateTrack(t)
    return { ok = true }
end

local function sketch(t)
    local out = {}
    for _, p in ipairs(Track.Path(Tracks.Shape(t))) do out[#out + 1] = { math.floor(p.x), math.floor(p.y) } end
    return out
end

function Tracks.Public(t)
    local best = Tracks.records[t.id] and Tracks.records[t.id][1] or nil
    return {
        id = t.id, name = t.name, kind = t.kind, type = t.type, verified = t.verified, author = t.author_name,
        length = math.floor(t.length + 0.5), checkpoints = #(t.data.checkpoints or {}), grid = #(t.data.grid or {}),
        laps = t.data.laps or 1, class = CarClass.Pick(t.data.class), races = t.races, props = #(t.data.props or {}),
        record = best and { alias = best.alias, time = best.time } or nil,
        sketch = sketch(t), start = Track.Origin(Tracks.Shape(t)),
        published = t.published, featured = t.featured or nil, ready = t.ready, tags = t.data.tags or {},
        rating = (t.rating_count or 0) > 0 and Util.Round(t.rating_sum / t.rating_count, 1) or nil,
        votes = t.rating_count or 0, favs = t.favs or 0, trending = Discover.Trending(t.id),
        cover = (t.cover_at or 0) > 0 and ('cover:%d:%d'):format(t.id, t.cover_at) or nil,
        pit = t.data.pit ~= nil or nil, alts = Discover.Alts(t) > 0 and Discover.Alts(t) or nil,
        updated = t.updated_at,
    }
end

function Tracks.Geo(t)
    local d = t.data
    return {
        id = t.id, name = t.name, type = t.type, grid = d.grid, start = d.start, finish = d.finish,
        checkpoints = d.checkpoints, props = d.props, pit = d.pit, centre = t.centre, radius = t.radius,
    }
end

function Tracks.Detail(src, id)
    local t = Tracks.Get(id)
    if not t then return { ok = false, error = Text('err_no_track') } end
    local citizenid = Framework.GetCitizenId(src)
    local board, mine = {}, nil
    for i, r in ipairs(Tracks.records[t.id] or {}) do
        if i <= 10 then board[#board + 1] = { alias = r.alias, time = r.time, vehicle = r.vehicle, class = r.class, extra = r.extra } end
        if r.citizenid == citizenid then mine = { place = i, time = r.time, vehicle = r.vehicle } end
    end
    local _, staff = Tracks.CanBuild(src)
    local out = Tracks.Public(t)
    out.description = t.data.description
    out.geo = Tracks.Geo(t)
    out.records = board
    out.mine = mine
    out.canEdit = staff or (t.author ~= nil and t.author == citizenid)
    out.staff = Staff.Is(src)
    out.recordKind = t.type == 'circuit' and 'lap' or (t.type == 'drag' and 'et' or 'time')
    return { ok = true, track = out }
end

function Tracks.Record(trackId, entry)
    local board = Tracks.records[trackId] or {}
    Tracks.records[trackId] = board
    local was
    for i, r in ipairs(board) do
        if r.citizenid == entry.citizenid then was = i break end
    end
    local holder = board[1]
    if was and board[was].time <= entry.time then return { pb = false, record = false } end
    if was then table.remove(board, was) end
    local row = {
        citizenid = entry.citizenid, alias = entry.alias, time = entry.time, vehicle = entry.vehicle,
        class = entry.class, extra = entry.extra, at = os.time(),
    }
    board[#board + 1] = row
    table.sort(board, function(a, b) return a.time < b.time end)
    Store.SaveRecord({
        track = trackId, citizenid = row.citizenid, alias = row.alias, time_ms = row.time, vehicle = row.vehicle,
        class = row.class, extra = row.extra, set_at = row.at,
    })
    return { pb = true, record = board[1] == row and (not holder or holder.time > row.time) }
end

function Tracks.Visible(src)
    local out = {}
    local _, staff = Tracks.CanBuild(src)
    local citizenid = Framework.GetCitizenId(src)
    for _, t in pairs(Tracks.list) do
        local mine = t.author ~= nil and t.author == citizenid
        if (t.published or mine or staff) and (t.kind == 'street' or staff or t.verified) then
            local pub = Tracks.Public(t)
            pub.mine = mine
            out[#out + 1] = pub
        end
    end
    table.sort(out, function(a, b)
        if a.verified ~= b.verified then return a.verified end
        if a.races ~= b.races then return a.races > b.races end
        return a.name < b.name
    end)
    return out
end

local laptop = Laptop.Wrap

Serve('tracks', laptop(function(src)
    local can, _, why = Tracks.CanBuild(src)
    return { ok = true, tracks = Tracks.Visible(src), canBuild = can, whyNot = not can and why or nil }
end))
Serve('track', laptop(function(src, id) return Tracks.Detail(src, id) end))
Serve('trackGeo', function(_, id)
    local t = Tracks.Get(id)
    if not t then return nil end
    return { props = t.data.props, centre = t.centre, radius = t.radius }
end)
Serve('trackCover', function(_, id, at) return Discover.Cover(id, at) end)
Serve('trackVerify', laptop(function(src, id, on) return Tracks.Verify(src, id, on) end))
Serve('trackDelete', function(src, id) return Tracks.Delete(src, id) end)
