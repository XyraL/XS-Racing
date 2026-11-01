Official = { events = {} }

local function everyone(message)
    for _, id in ipairs(GetPlayers()) do Framework.Notify(tonumber(id), message, 'inform') end
end

local function tellSigned(event, message)
    for _, s in ipairs(event.signups) do
        local src = Racers.SrcOf(s.cid)
        if src then Phone.Notify(src, event.name, message) end
    end
end

local function fresh(row)
    local id = tonumber(row.id)
    return {
        id = id, name = row.name, track = tonumber(row.track), startsAt = tonumber(row.starts_at),
        settings = Store.Decode(row.settings) or {}, status = 'scheduled', announced = {},
        community = tonumber(row.community) == 1, host = row.created_by ~= '' and row.created_by or nil,
        hostName = row.host_name ~= '' and row.host_name or nil, description = row.description ~= '' and row.description or nil,
        signups = {}, signed = {},
    }
end

function Official.Load()
    Official.events = {}
    for _, row in ipairs(Store.Events()) do
        local event = fresh(row)
        Official.events[event.id] = event
    end
    for _, row in ipairs(Store.Signups()) do
        local event = Official.events[tonumber(row.event)]
        if event and not event.signed[row.citizenid] then
            event.signed[row.citizenid] = true
            event.signups[#event.signups + 1] = { cid = row.citizenid, alias = row.alias, at = tonumber(row.created_at) or 0 }
        end
    end
end

function Official.CanManage(src, event)
    if not event then return false end
    if Staff.Is(src) then return true end
    return event.community and event.host ~= nil and event.host == Framework.GetCitizenId(src)
end

local function settingsFrom(data, t, staff)
    return {
        laps = math.floor(Util.Clamp(data.laps or t.data.laps or 3, 1, Config.Race.maxLaps)),
        buyIn = math.floor(Util.Clamp(data.buyIn or 0, Config.BuyIn.min, Config.BuyIn.max)),
        sponsor = staff and math.floor(Util.Clamp(data.sponsor or 0, 0, 10000000)) or 0,
        max = math.floor(Util.Clamp(data.max or Config.Race.maxRacers, 1, Config.Race.maxRacers)),
        class = CarClass.Pick(data.class),
        ghost = (data.ghost == 'off' or data.ghost == 'lap' or data.ghost == 'race') and data.ghost or Config.Race.ghost,
        ranked = data.ranked ~= false,
    }
end

local function insert(event)
    local id = Store.InsertEvent(event)
    if not id then return nil end
    Official.events[id] = {
        id = id, name = event.name, track = event.track, startsAt = event.starts_at, settings = event.settings,
        status = 'scheduled', announced = {}, community = event.community, host = event.created_by,
        hostName = event.host_name, description = event.description, signups = {}, signed = {},
    }
    return id
end

function Official.Create(src, data)
    if not Staff.Is(src) then return { ok = false, error = Text('err_no_access') } end
    if type(data) ~= 'table' then return { ok = false, error = Text('err_bad_data') } end
    local t = Tracks.Get(data.track)
    if not t or not t.ready then return { ok = false, error = Text(t and 'err_track_unfinished' or 'err_no_track') } end
    local name = Util.Clean(data.name, 48)
    if #name < 3 then name = t.name end
    local minutes = math.floor(Util.Clamp(data.inMinutes, 1, 60 * 24 * 14))
    local id = insert({
        name = name, track = t.id, starts_at = os.time() + minutes * 60, settings = settingsFrom(data, t, true),
        status = 'scheduled', created_by = Framework.GetCitizenId(src), created_at = os.time(),
        community = false, description = Util.Clean(data.description, 200),
    })
    if not id then return { ok = false, error = Text('err_failed') } end
    return { ok = true, id = id }
end

function Official.Hosting(citizenid)
    local n = 0
    for _, event in pairs(Official.events) do
        if event.community and event.host == citizenid then n = n + 1 end
    end
    return n
end

function Official.Host(src, data)
    if not Config.Events.community then return { ok = false, error = Text('err_no_access') } end
    if type(data) ~= 'table' then return { ok = false, error = Text('err_bad_data') } end
    local racer, citizenid = Racers.Of(src)
    if not racer then return { ok = false, error = Text('err_register') } end
    local staff = Staff.Is(src)
    if not staff and Official.Hosting(citizenid) >= Config.Events.perRacer then
        return { ok = false, error = Text('err_event_limit', { count = Config.Events.perRacer }) }
    end
    local t = Tracks.Get(data.track)
    if not t or not Tracks.Usable(t, src) then return { ok = false, error = Text(t and 'err_track_unfinished' or 'err_no_track') } end
    if t.kind == 'official' and not staff then return { ok = false, error = Text('err_official_only') } end
    local name = Util.Clean(data.name, 48)
    if #name < 3 then return { ok = false, error = Text('err_event_name') } end
    local minutes = math.floor(tonumber(data.inMinutes) or 0)
    if minutes < Config.Events.minLead or minutes > Config.Events.maxDays * 1440 then
        return { ok = false, error = Text('err_event_when', { min = Config.Events.minLead, days = Config.Events.maxDays }) }
    end
    local settings = settingsFrom(data, t, staff)
    settings.max = math.min(settings.max, math.max(1, #(t.data.grid or {})))
    local id = insert({
        name = name, track = t.id, starts_at = os.time() + minutes * 60, settings = settings,
        status = 'scheduled', created_by = citizenid, created_at = os.time(),
        community = true, host_name = racer.alias, description = Util.Clean(data.description, 200),
    })
    if not id then return { ok = false, error = Text('err_failed') } end
    Official.Signup(src, id, true)
    return { ok = true, id = id }
end

function Official.Signup(src, id, on)
    local event = Official.events[tonumber(id) or -1]
    if not event then return { ok = false, error = Text('err_no_event') } end
    local racer, citizenid = Racers.Of(src)
    if not racer then return { ok = false, error = Text('err_register') } end
    on = on == true
    if on == (event.signed[citizenid] == true) then return { ok = true, signed = on, count = #event.signups } end
    if on then
        if event.status ~= 'scheduled' and event.status ~= 'open' then return { ok = false, error = Text('err_no_event') } end
        if #event.signups >= (event.settings.max or Config.Race.maxRacers) then return { ok = false, error = Text('err_event_full') } end
        event.signed[citizenid] = true
        event.signups[#event.signups + 1] = { cid = citizenid, alias = racer.alias, at = os.time() }
    else
        event.signed[citizenid] = nil
        for i, s in ipairs(event.signups) do
            if s.cid == citizenid then table.remove(event.signups, i) break end
        end
    end
    Store.SetSignup(event.id, citizenid, racer.alias, on)
    local race = event.race and Races.list[event.race]
    if race and race.reserved then race.reserved[citizenid] = on or nil end
    return { ok = true, signed = on, count = #event.signups }
end

function Official.Open(event)
    local t = Tracks.Get(event.track)
    if not t or not t.ready then
        Official.Finished(event.id, 'cancelled')
        return nil
    end
    local reserved = {}
    for _, s in ipairs(event.signups) do reserved[s.cid] = true end
    local race = Races.New(t, event.settings, {
        official = not event.community, legit = true, community = event.community, event = event.id, name = event.name,
        sponsor = event.settings.sponsor, hostAlias = event.community and event.hostName or Config.Official.name,
        hostCid = event.community and event.host or nil, startsAt = event.startsAt, reserved = reserved,
    })
    event.status, event.race = 'open', race.id
    Store.EventStatus(event.id, 'open')
    return race
end

function Official.Finished(eventId, status)
    local event = Official.events[eventId]
    if not event then return end
    Store.EventStatus(eventId, status or 'done')
    Official.events[eventId] = nil
end

function Official.Cancel(src, id)
    local event = Official.events[tonumber(id) or -1]
    if not event then return { ok = false, error = Text('err_no_event') } end
    if not Official.CanManage(src, event) then return { ok = false, error = Text('err_no_access') } end
    local race = event.race and Races.list[event.race]
    if race and race.status ~= 'lobby' then return { ok = false, error = Text('err_event_running') } end
    tellSigned(event, Text('event_cancelled_you', { name = event.name }))
    if race then
        Races.Cancel(race, Text('reason_event'))
    else
        Official.Finished(event.id, 'cancelled')
    end
    return { ok = true }
end

function Official.StartNow(src, id)
    local event = Official.events[tonumber(id) or -1]
    if not event then return { ok = false, error = Text('err_no_event') } end
    if not Official.CanManage(src, event) then return { ok = false, error = Text('err_no_access') } end
    local race = event.race and Races.list[event.race] or Official.Open(event)
    if not race then return { ok = false, error = Text('err_no_track') } end
    return Races.Start(race.id, src)
end

function Official.OpenNow(src, id)
    local event = Official.events[tonumber(id) or -1]
    if not event then return { ok = false, error = Text('err_no_event') } end
    if not Official.CanManage(src, event) then return { ok = false, error = Text('err_no_access') } end
    if event.race then return { ok = true } end
    if not Official.Open(event) then return { ok = false, error = Text('err_no_track') } end
    local t = Tracks.Get(event.track)
    tellSigned(event, Text('event_open_you', { track = t and t.name or '?' }))
    return { ok = true }
end

function Official.Tick(now)
    now = now or os.time()
    for _, event in pairs(Official.events) do
        local left = event.startsAt - now
        if event.status == 'scheduled' and left <= Config.Official.lobbyMinutes * 60 then
            local race = Official.Open(event)
            if race then
                local t = Tracks.Get(event.track)
                local minutes = math.max(1, math.ceil(left / 60))
                if not event.community then
                    everyone(Text('event_open', { name = event.name, track = t and t.name or '?', minutes = minutes }))
                end
                tellSigned(event, Text('event_open_you', { track = t and t.name or '?' }))
            end
        end
        for _, minutes in ipairs(Config.Official.announce) do
            if not event.announced[minutes] and left > 0 and left <= minutes * 60 and Official.events[event.id] then
                event.announced[minutes] = true
                if event.community then
                    tellSigned(event, Text('event_soon', { name = event.name, minutes = minutes }))
                else
                    everyone(Text('event_soon', { name = event.name, minutes = minutes }))
                end
            end
        end
    end
end

function Official.Public(event, src)
    local t = Tracks.Get(event.track)
    local race = event.race and Races.list[event.race]
    local citizenid = src and Framework.GetCitizenId(src)
    return {
        id = event.id, name = event.name, startsIn = math.max(0, event.startsAt - os.time()), startsAt = event.startsAt,
        settings = event.settings, status = event.status, race = race and race.id or nil,
        count = race and #race.order or 0, track = t and Tracks.Public(t) or nil,
        community = event.community or nil, host = event.community and event.hostName or Config.Official.name,
        description = event.description, signups = #event.signups,
        signed = citizenid ~= nil and event.signed[citizenid] == true or nil,
        joined = race ~= nil and src ~= nil and race.entrants[src] ~= nil or nil,
        canManage = src ~= nil and Official.CanManage(src, event) or nil,
    }
end

function Official.List(src)
    local out = {}
    for _, event in pairs(Official.events) do out[#out + 1] = Official.Public(event, src) end
    table.sort(out, function(a, b)
        if a.startsIn ~= b.startsIn then return a.startsIn < b.startsIn end
        return a.id < b.id
    end)
    return out
end

function Official.Detail(src, id)
    local event = Official.events[tonumber(id) or -1]
    if not event then return { ok = false, error = Text('err_no_event') } end
    local out = Official.Public(event, src)
    out.entrants = {}
    for _, s in ipairs(event.signups) do
        local racer = Racers.Load(s.cid)
        local badge = racer and Racers.Badge(racer) or {}
        out.entrants[#out.entrants + 1] = {
            alias = racer and racer.alias or s.alias, rating = racer and racer.rating or nil, rank = badge.rank,
            photo = badge.photo, accent = badge.accent, tag = badge.tag, colour = badge.colour,
        }
    end
    local race = event.race and Races.list[event.race]
    if race then out.lobby = Races.Public(race, src) end
    local t = Tracks.Get(event.track)
    if t then out.geo = Tracks.Geo(t) end
    return { ok = true, event = out }
end

Serve('events', Laptop.Wrap(function(src)
    return { ok = true, events = Official.List(src), staff = Staff.Is(src) }
end))
Serve('eventCreate', Laptop.Wrap(function(src, data) return Official.Create(src, data) end))
Serve('eventCancel', Laptop.Wrap(function(src, id) return Official.Cancel(src, id) end))
Serve('eventStart', Laptop.Wrap(function(src, id) return Official.StartNow(src, id) end))
Serve('eventOpen', Laptop.Wrap(function(src, id) return Official.OpenNow(src, id) end))

CreateThread(function()
    while not Db.ready do Wait(500) end
    while true do
        Wait(15000)
        local ok, err = pcall(Official.Tick)
        if not ok then print(('^1[XS-Racing]^0 event check failed: %s'):format(tostring(err))) end
    end
end)
