Profiles = { photos = {} }

local SNAP_TYPES = { ['data:image/jpeg;base64,'] = true, ['data:image/webp;base64,'] = true }

function Profiles.Blank(citizenid)
    return { citizenid = citizenid, photo_at = 0, titles = {} }
end

function Profiles.From(row, citizenid)
    if not row then return Profiles.Blank(citizenid) end
    local function text(v) return type(v) == 'string' and v ~= '' and v or nil end
    local titles = Store.Decode(row.titles)
    local car = Store.Decode(row.car)
    return {
        citizenid = citizenid, pin = text(row.pin), photo = text(row.photo), photo_at = tonumber(row.photo_at) or 0,
        bio = text(row.bio), accent = text(row.accent), title = text(row.title),
        titles = type(titles) == 'table' and titles or {}, car = type(car) == 'table' and car or nil,
    }
end

function Profiles.Save(racer)
    if racer and racer.profile then Store.SaveProfile(racer.profile) end
end

function Profiles.PhotoKey(alias, photo, at)
    if photo == 'snap' then return ('snap:%s:%d'):format(alias, tonumber(at) or 0) end
    if type(photo) == 'string' and photo:sub(1, 8) == 'https://' then return photo end
    return nil
end

function Profiles.TitleLabel(id)
    if type(id) ~= 'string' then return nil end
    local season = id:match('^season:(%d+)$')
    if season then return Text('title_season', { season = season }) end
    local cup = id:match('^cup:(%d+)$')
    if cup then
        local name = Tournaments and Tournaments.TitleName(cup)
        return name and Text('title_cup', { name = name }) or nil
    end
    for _, t in ipairs(Config.Profile.titles) do
        if t.id == id then return t.label end
    end
    return nil
end

function Profiles.Card(racer)
    local p = racer and racer.profile or {}
    return {
        photo = racer and Profiles.PhotoKey(racer.alias, p.photo, p.photo_at) or nil,
        title = Profiles.TitleLabel(p.title), accent = p.accent,
    }
end

function Profiles.Stats(racer)
    local wins = Store.WinStats(racer.citizenid) or {}
    local records, built = 0, 0
    for _, board in pairs(Tracks.records) do
        if #board >= 2 and board[1].citizenid == racer.citizenid then records = records + 1 end
    end
    for _, t in pairs(Tracks.list) do
        if t.author == racer.citizenid then built = built + (t.races or 0) end
    end
    return {
        races = racer.races, wins = racer.wins, podiums = racer.podiums, earned = racer.earned, peak = racer.peak,
        records = records, drag = tonumber(wins.drag) or 0, official = tonumber(wins.official) or 0, built = built,
    }
end

local function hint(stat, count)
    return Text('need_' .. stat, { count = stat == 'earned' and Util.Money(count) or count })
end

function Profiles.Titles(racer, stats)
    stats = stats or Profiles.Stats(racer)
    local out = {}
    for _, t in ipairs(Config.Profile.titles) do
        local entry = { id = t.id, label = t.label, earned = true }
        if t.stat then
            local have, need = tonumber(stats[t.stat]) or 0, tonumber(t.count) or 1
            entry.earned = have >= need
            entry.have, entry.need, entry.hint = math.min(have, need), need, hint(t.stat, need)
        end
        out[#out + 1] = entry
    end
    for _, id in ipairs(racer.profile.titles or {}) do
        local label = Profiles.TitleLabel(id)
        if label then out[#out + 1] = { id = id, label = label, earned = true, special = true } end
    end
    return out
end

function Profiles.Award(citizenid, id)
    local racer = Racers.Load(citizenid)
    if not racer then return end
    if Util.Has(racer.profile.titles, id) then return end
    table.insert(racer.profile.titles, id)
    Profiles.Save(racer)
end

function Profiles.CarDetail(racer)
    local car = racer.profile.car
    if not car then return nil end
    local best
    for trackId, board in pairs(Tracks.records) do
        for i, r in ipairs(board) do
            if r.citizenid == racer.citizenid and r.vehicle == car.label then
                local t = Tracks.Get(trackId)
                if t and (not best or i < best.place or (i == best.place and r.time < best.time)) then
                    best = { place = i, time = r.time, track = t.name, kind = t.type == 'drag' and 'et' or (t.type == 'circuit' and 'lap' or 'time') }
                end
            end
        end
    end
    local stats = Store.CarStats(racer.citizenid, car.label) or {}
    return {
        label = car.label, model = car.model, class = car.class, best = best,
        races = tonumber(stats.races) or 0, wins = tonumber(stats.wins) or 0,
    }
end

local function save(src, change)
    local racer = Racers.Of(src)
    if not racer then return { ok = false, error = Text('err_no_racer') } end
    local err = change(racer, racer.profile)
    if err then return { ok = false, error = err } end
    Profiles.Save(racer)
    return { ok = true, racer = Racers.Public(racer) }
end

local function hostOf(url)
    return url:match('^https://([%w%.%-]+)/')
end

function Profiles.SetPhotoLink(src, url)
    return save(src, function(racer, p)
        url = type(url) == 'string' and url:gsub('^%s+', ''):gsub('%s+$', '') or ''
        if url == '' then
            p.photo, p.photo_at = nil, 0
            return nil
        end
        if #url > 255 or url:find('[%s"\'\\<>`%(%)]') then return Text('err_photo_link') end
        local host = hostOf(url)
        if not host or not Util.Has(Config.Profile.photoHosts, host:lower()) then
            return Text('err_photo_host', { hosts = table.concat(Config.Profile.photoHosts, ', ') })
        end
        p.photo, p.photo_at = url, os.time()
        return nil
    end)
end

function Profiles.SetSnapshot(src, data)
    if not Config.Profile.snapshots then return { ok = false, error = Text('err_no_access') } end
    if type(data) ~= 'string' or #data > Config.Profile.snapshotSize then return { ok = false, error = Text('err_photo_big') } end
    local head = data:match('^(data:image/%a+;base64,)')
    if not head or not SNAP_TYPES[head] or not data:sub(#head + 1):match('^[%w%+/]+=*$') then
        return { ok = false, error = Text('err_bad_data') }
    end
    return save(src, function(racer, p)
        Store.SavePhotoData(racer.citizenid, data)
        p.photo, p.photo_at = 'snap', os.time()
        Profiles.photos[racer.citizenid] = nil
        return nil
    end)
end

local cached = 0

function Profiles.Photo(alias, at)
    local row = Store.RacerByAlias(Util.Clean(alias, 32))
    local racer = row and Racers.Load(row.citizenid) or nil
    if not racer or racer.profile.photo ~= 'snap' then return { ok = false } end
    if tonumber(at) and tonumber(at) ~= racer.profile.photo_at then return { ok = false } end
    local entry = Profiles.photos[racer.citizenid]
    if not entry or entry.at ~= racer.profile.photo_at then
        if not entry then cached = cached + 1 end
        if cached > 64 then
            Profiles.photos, cached = {}, 1
        end
        entry = { at = racer.profile.photo_at, data = Store.PhotoData(racer.citizenid) }
        Profiles.photos[racer.citizenid] = entry
    end
    if not entry.data then return { ok = false } end
    return { ok = true, data = entry.data, at = entry.at }
end

function Profiles.SetLook(src, data)
    data = type(data) == 'table' and data or {}
    return save(src, function(racer, p)
        if data.bio ~= nil then
            local bio = Util.Clean(data.bio, Config.Profile.bioMax)
            p.bio = bio ~= '' and bio or nil
        end
        if data.accent ~= nil then
            if data.accent ~= '' and not Util.Has(Config.Profile.accents, data.accent) then return Text('err_bad_data') end
            p.accent = data.accent ~= '' and data.accent or nil
        end
        if data.title ~= nil then
            if data.title == '' then
                p.title = nil
            else
                local ok = false
                for _, t in ipairs(Profiles.Titles(racer)) do
                    if t.id == data.title and t.earned then ok = true break end
                end
                if not ok then return Text('err_title') end
                p.title = data.title
            end
        end
        return nil
    end)
end

function Profiles.SetCar(src, clear, vehicle)
    return save(src, function(_, p)
        if clear then
            p.car = nil
            return nil
        end
        local v = type(vehicle) == 'table' and vehicle or {}
        if v.driver ~= true then return Text('err_not_driving') end
        local label = Util.Clean(v.label, 32)
        if label == '' then return Text('err_bad_data') end
        p.car = {
            model = Util.Clean(v.model, 32), label = label,
            class = CarClass.Of(v.gta),
        }
        return nil
    end)
end

function Profiles.Detail(racer, own)
    local stats = Profiles.Stats(racer)
    local titles = Profiles.Titles(racer, stats)
    if not own then
        local earned = {}
        for _, t in ipairs(titles) do
            if t.earned then earned[#earned + 1] = { id = t.id, label = t.label, special = t.special } end
        end
        titles = earned
    end
    return { titles = titles, car = Profiles.CarDetail(racer), stats = stats }
end

Serve('photo', function(_, alias, at) return Profiles.Photo(alias, at) end)
Serve('photoLink', Laptop.Wrap(function(src, url) return Profiles.SetPhotoLink(src, url) end))
Serve('photoSnap', Laptop.Wrap(function(src, data) return Profiles.SetSnapshot(src, data) end))
Serve('look', Laptop.Wrap(function(src, data) return Profiles.SetLook(src, data) end))
Serve('car', Laptop.Wrap(function(src, clear, vehicle) return Profiles.SetCar(src, clear == true, vehicle) end))
