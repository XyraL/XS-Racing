Tournaments = { list = {}, names = {} }

local KINDS = { series = true, bracket = true }

local function save(t)
    Store.SaveTournament(t)
end

local function tell(cid, title, message)
    local src = Racers.SrcOf(cid)
    if src then Phone.Notify(src, title, message) end
end

local function tellAll(t, message)
    for _, e in ipairs(t.state.entrants) do tell(e.cid, t.name, message) end
end

local function fresh(row)
    local t = {
        id = tonumber(row.id), name = row.name, kind = row.kind, status = row.status,
        settings = Store.Decode(row.settings) or {}, state = Store.Decode(row.state) or {},
        host = row.host ~= '' and row.host or nil, hostName = row.host_name ~= '' and row.host_name or nil,
        official = tonumber(row.official) == 1, startsAt = tonumber(row.starts_at) or 0, created = tonumber(row.created_at) or 0,
    }
    t.state.entrants = t.state.entrants or {}
    t.state.unpaid = t.state.unpaid or {}
    return t
end

function Tournaments.Load()
    Tournaments.list, Tournaments.names = {}, {}
    for _, row in ipairs(Store.TournamentNames()) do Tournaments.names[tonumber(row.id)] = row.name end
    local now = os.time()
    for _, row in ipairs(Store.Tournaments(now - 14 * 86400)) do
        local t = fresh(row)
        if t.status == 'running' then
            if t.kind == 'series' then
                for _, r in ipairs(t.state.rounds or {}) do
                    if r.race and not r.done then
                        r.race = nil
                        r.at = math.max(r.at or 0, now + 120)
                    end
                end
            else
                for _, round in ipairs(t.state.bracket or {}) do
                    for _, m in ipairs(round) do
                        if m.status == 'open' then
                            m.status, m.race = 'waiting', nil
                        end
                    end
                end
            end
        end
        Tournaments.list[t.id] = t
    end
end

function Tournaments.Get(id)
    return Tournaments.list[tonumber(id) or -1]
end

function Tournaments.CanCreate(src)
    if Staff.Is(src) then return true end
    return Config.Tournaments.create == 'anyone' and Racers.Of(src) ~= nil
end

function Tournaments.CanManage(src, t)
    if type(t) ~= 'table' then t = Tournaments.Get(t) end
    if not t or not src then return false end
    if Staff.Is(src) then return true end
    return t.host ~= nil and t.host == Framework.GetCitizenId(src)
end

local function entrant(t, cid)
    for i, e in ipairs(t.state.entrants) do
        if e.cid == cid then return e, i end
    end
    return nil
end

local function aliasOf(t, cid)
    local e = cid and entrant(t, cid)
    if e then return e.alias end
    local racer = cid and Racers.Load(cid)
    return racer and racer.alias or nil
end

local function pay(t, cid, amount, reason)
    if amount <= 0 then return end
    local src = Racers.SrcOf(cid)
    if src and Framework.AddMoney(src, Config.Tournaments.account, amount, reason) ~= false then return end
    t.state.unpaid[cid] = (t.state.unpaid[cid] or 0) + amount
end

function Tournaments.Settle(src)
    local citizenid = Framework.GetCitizenId(src)
    if not citizenid then return end
    for _, t in pairs(Tournaments.list) do
        local owed = t.state.unpaid and t.state.unpaid[citizenid]
        if owed and owed > 0 then
            t.state.unpaid[citizenid] = nil
            if Framework.AddMoney(src, Config.Tournaments.account, owed, 'xs-racing-tournament') == false then
                t.state.unpaid[citizenid] = owed
            else
                save(t)
                Phone.Notify(src, t.name, Text('tour_paid_late', { amount = Util.Money(owed) }))
            end
        end
    end
end

local function trackFor(t, round)
    if t.kind == 'series' then
        local r = t.state.rounds and t.state.rounds[round]
        return r and Tracks.Get(r.track), r and r.laps
    end
    return Tracks.Get(t.settings.track), t.settings.laps
end

function Tournaments.Create(src, data)
    if not Tournaments.CanCreate(src) then return { ok = false, error = Text('err_no_access') } end
    if type(data) ~= 'table' or not KINDS[data.kind] then return { ok = false, error = Text('err_bad_data') } end
    local racer, citizenid = Racers.Of(src)
    local staff = Staff.Is(src)
    if not staff and not racer then return { ok = false, error = Text('err_register') } end
    local name = Util.Clean(data.name, 48)
    if #name < 3 then return { ok = false, error = Text('err_event_name') } end
    local minutes = math.floor(tonumber(data.inMinutes) or 0)
    if minutes < Config.Events.minLead or minutes > Config.Events.maxDays * 1440 then
        return { ok = false, error = Text('err_event_when', { min = Config.Events.minLead, days = Config.Events.maxDays }) }
    end
    local settings = {
        class = CarClass.Pick(data.class),
        entry = math.floor(Util.Clamp(data.entry or 0, 0, Config.BuyIn.max)),
        sponsor = staff and math.floor(Util.Clamp(data.sponsor or 0, 0, 10000000)) or 0,
        max = math.floor(Util.Clamp(data.max or 8, 2, Config.Tournaments.maxEntrants)),
        ghost = (data.ghost == 'off' or data.ghost == 'lap' or data.ghost == 'race') and data.ghost or Config.Race.ghost,
        description = Util.Clean(data.description, 200),
    }
    local state = { entrants = {}, unpaid = {}, standings = {} }
    local startsAt = os.time() + minutes * 60
    if data.kind == 'series' then
        local rounds = type(data.rounds) == 'table' and data.rounds or {}
        if #rounds < 2 or #rounds > Config.Tournaments.maxRounds then
            return { ok = false, error = Text('err_tour_rounds', { max = Config.Tournaments.maxRounds }) }
        end
        local every = math.floor(Util.Clamp(data.every or 30, 10, 7 * 1440))
        settings.every = every
        state.rounds = {}
        local grid = Config.Race.maxRacers
        for i, r in ipairs(rounds) do
            local t = Tracks.Get(type(r) == 'table' and r.track or r)
            if not t or not Tracks.Usable(t, src) then return { ok = false, error = Text('err_track_unfinished') } end
            if t.type == 'drag' then return { ok = false, error = Text('err_tour_drag') } end
            if t.kind == 'official' and not staff then return { ok = false, error = Text('err_official_only') } end
            grid = math.min(grid, #(t.data.grid or {}))
            state.rounds[i] = {
                track = t.id, name = t.name, laps = math.floor(Util.Clamp(type(r) == 'table' and r.laps or t.data.laps or 3, 1, Config.Race.maxLaps)),
                at = startsAt + (i - 1) * every * 60, done = false,
            }
        end
        if grid < 2 then return { ok = false, error = Text('err_tour_grid') } end
        settings.max = math.min(settings.max, grid)
    else
        local t = Tracks.Get(data.track)
        if not t or not Tracks.Usable(t, src) then return { ok = false, error = Text('err_track_unfinished') } end
        if t.kind == 'official' and not staff then return { ok = false, error = Text('err_official_only') } end
        if #(t.data.grid or {}) < 2 then return { ok = false, error = Text('err_tour_grid') } end
        settings.track = t.id
        settings.laps = math.floor(Util.Clamp(data.laps or t.data.laps or 3, 1, Config.Race.maxLaps))
    end
    local row = {
        name = name, kind = data.kind, status = 'signup', settings = settings, state = state,
        host = citizenid, host_name = staff and Config.Official.name or (racer and racer.alias), official = staff,
        starts_at = startsAt, created_at = os.time(),
    }
    local id = Store.InsertTournament(row)
    if not id then return { ok = false, error = Text('err_failed') } end
    Tournaments.list[id] = {
        id = id, name = name, kind = data.kind, status = 'signup', settings = settings, state = state,
        host = citizenid, hostName = row.host_name, official = staff, startsAt = startsAt, created = row.created_at,
    }
    Tournaments.names[id] = name
    return { ok = true, id = id }
end

function Tournaments.Join(src, id, on)
    local t = Tournaments.Get(id)
    if not t then return { ok = false, error = Text('err_no_tour') } end
    local racer, citizenid = Racers.Of(src)
    if not racer then return { ok = false, error = Text('err_register') } end
    on = on == true
    local e, index = entrant(t, citizenid)
    if on == (e ~= nil) then return { ok = true, joined = on, count = #t.state.entrants } end
    if t.status ~= 'signup' then return { ok = false, error = Text('err_tour_started') } end
    if on then
        if #t.state.entrants >= t.settings.max then return { ok = false, error = Text('err_event_full') } end
        local fee = t.settings.entry or 0
        if fee > 0 then
            local acc = Config.Tournaments.account
            if Framework.GetMoney(src, acc) < fee or not Framework.RemoveMoney(src, acc, fee, 'xs-racing-tournament') then
                return { ok = false, error = Text('err_money', { amount = Util.Money(fee) }) }
            end
        end
        t.state.entrants[#t.state.entrants + 1] = { cid = citizenid, alias = racer.alias, paid = fee, at = os.time() }
    else
        table.remove(t.state.entrants, index)
        if (e.paid or 0) > 0 then Framework.AddMoney(src, Config.Tournaments.account, e.paid, 'xs-racing-tournament-refund') end
    end
    save(t)
    return { ok = true, joined = on, count = #t.state.entrants }
end

local function refundAll(t)
    for _, e in ipairs(t.state.entrants) do
        pay(t, e.cid, e.paid or 0, 'xs-racing-tournament-refund')
        e.paid = 0
    end
end

function Tournaments.Cancel(src, id, reason)
    local t = Tournaments.Get(id)
    if not t then return { ok = false, error = Text('err_no_tour') } end
    if src and not Tournaments.CanManage(src, t) then return { ok = false, error = Text('err_no_access') } end
    if t.status ~= 'signup' and t.status ~= 'running' then return { ok = false, error = Text('err_no_tour') } end
    t.status = 'cancelled'
    for _, race in pairs(Races.list) do
        if race.tournament == t.id then Races.Close(race) end
    end
    if not t.state.paidOut then refundAll(t) end
    tellAll(t, reason or Text('tour_cancelled'))
    save(t)
    return { ok = true }
end

local function seedOrder(size)
    local order = { 1 }
    local n = 1
    while n < size do
        n = n * 2
        local nxt = {}
        for _, s in ipairs(order) do
            nxt[#nxt + 1] = s
            nxt[#nxt + 1] = n + 1 - s
        end
        order = nxt
    end
    return order
end

local function advance(t)
    local bracket = t.state.bracket
    for r = 1, #bracket - 1 do
        for i, m in ipairs(bracket[r]) do
            if m.winner then
                local nxt = bracket[r + 1][math.ceil(i / 2)]
                nxt[i % 2 == 1 and 'a' or 'b'] = m.winner
            end
        end
    end
end

local function buildBracket(t)
    local seeded = {}
    for _, e in ipairs(t.state.entrants) do
        local racer = Racers.Load(e.cid)
        seeded[#seeded + 1] = { cid = e.cid, rating = racer and racer.rating or Config.Ranked.start, at = e.at or 0 }
    end
    table.sort(seeded, function(a, b)
        if a.rating ~= b.rating then return a.rating > b.rating end
        return a.at < b.at
    end)
    local size = 2
    while size < #seeded do size = size * 2 end
    local order = seedOrder(size)
    local bracket, first = {}, {}
    for i = 1, size, 2 do
        local a, b = seeded[order[i]], seeded[order[i + 1]]
        local m = { a = a and a.cid or nil, b = b and b.cid or nil, status = 'waiting' }
        if m.a and not m.b then m.winner, m.status = m.a, 'bye' end
        if m.b and not m.a then m.winner, m.status = m.b, 'bye' end
        first[#first + 1] = m
    end
    bracket[1] = first
    local count = #first
    while count > 1 do
        count = count / 2
        local round = {}
        for i = 1, count do round[i] = { status = 'waiting' } end
        bracket[#bracket + 1] = round
    end
    t.state.bracket = bracket
    advance(t)
end

function Tournaments.Begin(t)
    if t.status ~= 'signup' then return end
    if #t.state.entrants < 2 then
        Tournaments.Cancel(nil, t.id, Text('tour_too_few'))
        return
    end
    t.status = 'running'
    local pool = t.settings.sponsor or 0
    for _, e in ipairs(t.state.entrants) do pool = pool + (e.paid or 0) end
    t.state.pool = pool
    local now = os.time()
    if t.kind == 'series' then
        local shift = math.max(0, (t.state.rounds[1].at or now) - now)
        if shift > 0 and now < t.startsAt then
            for _, r in ipairs(t.state.rounds) do r.at = r.at - shift end
        end
        t.state.standings = {}
        for _, e in ipairs(t.state.entrants) do
            t.state.standings[#t.state.standings + 1] = { cid = e.cid, alias = e.alias, pts = 0, wins = 0, best = 99, at = e.at or 0 }
        end
    else
        buildBracket(t)
        t.state.nextAt = now
    end
    t.startsAt = math.min(t.startsAt, now)
    tellAll(t, Text('tour_started'))
    save(t)
end

function Tournaments.StartNow(src, id)
    local t = Tournaments.Get(id)
    if not t then return { ok = false, error = Text('err_no_tour') } end
    if not Tournaments.CanManage(src, t) then return { ok = false, error = Text('err_no_access') } end
    if t.status ~= 'signup' then return { ok = false, error = Text('err_tour_started') } end
    if #t.state.entrants < 2 then return { ok = false, error = Text('tour_too_few') } end
    Tournaments.Begin(t)
    return { ok = true }
end

local function roundLabel(r, total)
    local left = total - r
    if left == 0 then return Text('tour_final') end
    if left == 1 then return Text('tour_semi') end
    if left == 2 then return Text('tour_quarter') end
    return Text('tour_round', { round = r })
end

local function openRace(t, track, laps, max, only, startsAt, label, meta)
    local race = Races.New(track, { laps = laps, class = t.settings.class, max = max, ghost = t.settings.ghost, ranked = false }, {
        official = t.official, legit = true, tournament = t.id, match = meta.match, round = meta.round, only = only,
        name = ('%s · %s'):format(t.name, label), hostAlias = t.official and Config.Official.name or t.hostName,
        hostCid = t.host, startsAt = startsAt,
    })
    return race
end

local function finish(t)
    t.status = 'done'
    local places = {}
    if t.kind == 'series' then
        local rows = {}
        for _, s in ipairs(t.state.standings) do rows[#rows + 1] = s end
        table.sort(rows, function(a, b)
            if a.pts ~= b.pts then return a.pts > b.pts end
            if a.wins ~= b.wins then return a.wins > b.wins end
            if a.best ~= b.best then return a.best < b.best end
            if (a.last or 99) ~= (b.last or 99) then return (a.last or 99) < (b.last or 99) end
            return a.at < b.at
        end)
        for i, s in ipairs(rows) do places[#places + 1] = { cid = s.cid, place = i } end
    else
        local bracket = t.state.bracket
        local final = bracket[#bracket][1]
        if final.winner then
            places[#places + 1] = { cid = final.winner, place = 1 }
            local loser = final.a == final.winner and final.b or final.a
            if loser then places[#places + 1] = { cid = loser, place = 2 } end
        end
        local semis = bracket[#bracket - 1]
        if semis and #bracket > 1 then
            for _, m in ipairs(semis) do
                local loser = m.winner and (m.a == m.winner and m.b or m.a) or nil
                if loser then places[#places + 1] = { cid = loser, place = 3 } end
            end
        end
    end
    local pool = t.state.pool or 0
    local splits = Config.Tournaments.prizes
    local results = {}
    for _, p in ipairs(places) do
        local share = splits[p.place] or 0
        local same = 0
        for _, q in ipairs(places) do
            if q.place == p.place then same = same + 1 end
        end
        local amount = math.floor(pool * share / math.max(1, same))
        pay(t, p.cid, amount, 'xs-racing-tournament-prize')
        if amount > 0 then
            local racer = Racers.Load(p.cid)
            if racer then
                racer.earned = racer.earned + amount
                Racers.Save(racer)
            end
        end
        results[#results + 1] = { cid = p.cid, alias = aliasOf(t, p.cid), place = p.place, prize = amount }
    end
    t.state.results = results
    t.state.paidOut = true
    local champ = places[1]
    if champ then
        Profiles.Award(champ.cid, 'cup:' .. t.id)
        t.state.champion = champ.cid
        local message = Text('tour_won', { name = aliasOf(t, champ.cid) or '?', tour = t.name })
        if t.official then
            for _, id in ipairs(GetPlayers()) do Framework.Notify(tonumber(id), message, 'inform') end
        else
            tellAll(t, message)
        end
    end
    save(t)
end

function Tournaments.Result(race, placed)
    local t = Tournaments.Get(race.tournament)
    if not t or t.status ~= 'running' then return end
    if t.kind == 'series' then
        local r = t.state.rounds[race.round]
        if not r or r.done then return end
        r.done, r.race, r.results = true, nil, {}
        for _, s in ipairs(t.state.standings) do s.last = 99 end
        for pos, p in ipairs(placed) do
            local pts = p.finished and (Config.Tournaments.points[pos] or 0) or 0
            r.results[#r.results + 1] = { cid = p.cid, alias = p.alias, pos = pos, pts = pts, dnf = not p.finished or nil, time = p.time }
            for _, s in ipairs(t.state.standings) do
                if s.cid == p.cid then
                    s.pts = s.pts + pts
                    if p.finished and pos == 1 then s.wins = s.wins + 1 end
                    if p.finished and pos < s.best then s.best = pos end
                    if p.finished then s.last = pos end
                end
            end
        end
        local left = false
        for _, round in ipairs(t.state.rounds) do
            if not round.done then left = true break end
        end
        if left then save(t) else finish(t) end
        return
    end
    local m = race.match and t.state.bracket[race.match[1]] and t.state.bracket[race.match[1]][race.match[2]]
    if not m or m.status == 'done' then return end
    m.status, m.race = 'done', nil
    m.winner = placed[1] and placed[1].cid or m.a
    m.times = {}
    for _, p in ipairs(placed) do m.times[p.cid] = p.finished and p.time or false end
    t.state.nextAt = os.time() + Config.Tournaments.gap * 60
    advance(t)
    local final = t.state.bracket[#t.state.bracket][1]
    if final.winner and final.status == 'done' then finish(t) else save(t) end
end

function Tournaments.Walkover(race, present)
    local t = Tournaments.Get(race.tournament)
    if not t or t.status ~= 'running' or not race.match then return end
    local m = t.state.bracket[race.match[1]] and t.state.bracket[race.match[1]][race.match[2]]
    if not m or m.status == 'done' then return end
    m.status, m.race, m.walkover = 'done', nil, true
    m.winner = present[1] or m.a or m.b
    local loser = m.a == m.winner and m.b or m.a
    tell(m.winner, t.name, Text('tour_walkover_win'))
    if loser then tell(loser, t.name, Text('tour_walkover_lose')) end
    t.state.nextAt = os.time() + Config.Tournaments.gap * 60
    advance(t)
    local final = t.state.bracket[#t.state.bracket][1]
    if final.winner and final.status == 'done' then finish(t) else save(t) end
end

function Tournaments.Cancelled(race)
    local t = Tournaments.Get(race.tournament)
    if not t or t.status ~= 'running' then return end
    local track = Tracks.Get(race.track)
    if not track then
        Tournaments.Cancel(nil, t.id, Text('tour_cancelled'))
        return
    end
    if t.kind == 'series' then
        local r = t.state.rounds[race.round]
        if r and not r.done then
            r.done, r.void, r.race = true, true, nil
            local left = false
            for _, round in ipairs(t.state.rounds) do
                if not round.done then left = true break end
            end
            if left then save(t) else finish(t) end
        end
        return
    end
    local m = race.match and t.state.bracket[race.match[1]] and t.state.bracket[race.match[1]][race.match[2]]
    if m and m.status == 'open' then
        m.status, m.race = 'waiting', nil
        t.state.nextAt = os.time() + Config.Tournaments.gap * 60
        save(t)
    end
end

local function only(list)
    local out = {}
    for _, cid in ipairs(list) do out[cid] = true end
    return out
end

function Tournaments.Tick(now)
    now = now or os.time()
    for _, t in pairs(Tournaments.list) do
        if t.status == 'signup' and now >= t.startsAt then
            Tournaments.Begin(t)
        elseif t.status == 'running' and t.kind == 'series' then
            for i, r in ipairs(t.state.rounds) do
                if not r.done and not r.race and now >= r.at - Config.Official.lobbyMinutes * 60 then
                    local track = Tracks.Get(r.track)
                    if not track then
                        r.done, r.void = true, true
                    else
                        local cids = {}
                        for _, e in ipairs(t.state.entrants) do cids[#cids + 1] = e.cid end
                        local race = openRace(t, track, r.laps, #cids, only(cids), math.max(r.at, now + 60),
                            Text('tour_round_of', { round = i, rounds = #t.state.rounds }), { round = i })
                        r.race = race.id
                        tellAll(t, Text('tour_round_open', { round = i, track = track.name }))
                    end
                    save(t)
                end
            end
        elseif t.status == 'running' and t.kind == 'bracket' and now >= (t.state.nextAt or 0) then
            local busy = false
            for _, race in pairs(Races.list) do
                if race.tournament == t.id then busy = true break end
            end
            if not busy then
                local bracket = t.state.bracket
                for r, round in ipairs(bracket) do
                    local opened = false
                    for i, m in ipairs(round) do
                        if m.status == 'waiting' and m.a and m.b and not m.winner then
                            local track = Tracks.Get(t.settings.track)
                            if not track then
                                Tournaments.Cancel(nil, t.id, Text('tour_cancelled'))
                                return
                            end
                            local race = openRace(t, track, t.settings.laps, 2, only({ m.a, m.b }), now + Config.Tournaments.checkIn * 60,
                                roundLabel(r, #bracket), { match = { r, i } })
                            m.status, m.race, m.at = 'open', race.id, now + Config.Tournaments.checkIn * 60
                            local message = Text('tour_match_open', { minutes = Config.Tournaments.checkIn, track = track.name })
                            tell(m.a, t.name, message)
                            tell(m.b, t.name, message)
                            save(t)
                            opened = true
                            break
                        end
                    end
                    if opened then break end
                end
            end
        end
    end
end

local function bracketView(t)
    local out = {}
    for r, round in ipairs(t.state.bracket or {}) do
        local rows = {}
        for i, m in ipairs(round) do
            rows[i] = {
                a = aliasOf(t, m.a), b = aliasOf(t, m.b), winner = aliasOf(t, m.winner), status = m.status,
                race = m.race, walkover = m.walkover or nil,
                ta = m.times and m.a and m.times[m.a] or nil, tb = m.times and m.b and m.times[m.b] or nil,
            }
        end
        out[r] = { label = roundLabel(r, #t.state.bracket), matches = rows }
    end
    return out
end

function Tournaments.Public(t, src)
    local citizenid = src and Framework.GetCitizenId(src)
    local track = t.kind == 'bracket' and Tracks.Get(t.settings.track) or nil
    local pool = t.state.pool
    if not pool then
        pool = t.settings.sponsor or 0
        for _, e in ipairs(t.state.entrants) do pool = pool + (e.paid or 0) end
    end
    local out = {
        id = t.id, name = t.name, kind = t.kind, status = t.status, official = t.official or nil,
        host = t.official and Config.Official.name or t.hostName, startsIn = math.max(0, t.startsAt - os.time()), startsAt = t.startsAt,
        count = #t.state.entrants, max = t.settings.max, entry = t.settings.entry or 0, sponsor = t.settings.sponsor or 0,
        pool = pool, class = t.settings.class, description = t.settings.description,
        joined = citizenid ~= nil and entrant(t, citizenid) ~= nil or nil,
        canManage = src ~= nil and Tournaments.CanManage(src, t) or nil,
        track = track and Tracks.Public(track) or nil, laps = t.settings.laps,
        champion = aliasOf(t, t.state.champion),
    }
    if t.kind == 'series' then
        out.rounds = {}
        for i, r in ipairs(t.state.rounds or {}) do
            local track = Tracks.Get(r.track)
            local winner = r.results and r.results[1] and not r.results[1].dnf and r.results[1].alias or nil
            out.rounds[i] = {
                track = track and Tracks.Public(track) or { id = r.track, name = r.name }, laps = r.laps,
                startsIn = math.max(0, (r.at or 0) - os.time()), done = r.done or nil, void = r.void or nil,
                race = r.race, winner = winner,
            }
        end
    end
    local prizes = {}
    for i, share in ipairs(Config.Tournaments.prizes) do prizes[i] = math.floor(pool * share) end
    out.prizes = prizes
    return out
end

function Tournaments.List(src)
    local out = {}
    for _, t in pairs(Tournaments.list) do out[#out + 1] = Tournaments.Public(t, src) end
    local rank = { running = 1, signup = 2, done = 3, cancelled = 4 }
    table.sort(out, function(a, b)
        if a.status ~= b.status then return (rank[a.status] or 9) < (rank[b.status] or 9) end
        if a.status == 'done' or a.status == 'cancelled' then return a.startsAt > b.startsAt end
        return a.startsAt < b.startsAt
    end)
    return out
end

function Tournaments.Detail(src, id)
    local t = Tournaments.Get(id)
    if not t then return { ok = false, error = Text('err_no_tour') } end
    local out = Tournaments.Public(t, src)
    out.entrants = {}
    for _, e in ipairs(t.state.entrants) do
        local racer = Racers.Load(e.cid)
        local badge = racer and Racers.Badge(racer) or {}
        out.entrants[#out.entrants + 1] = {
            alias = racer and racer.alias or e.alias, rating = racer and racer.rating or nil, rank = badge.rank,
            photo = badge.photo, accent = badge.accent, tag = badge.tag, colour = badge.colour,
        }
    end
    if t.kind == 'series' and t.state.standings then
        local rows = {}
        for _, s in ipairs(t.state.standings) do rows[#rows + 1] = { alias = aliasOf(t, s.cid), pts = s.pts, wins = s.wins, best = s.best < 99 and s.best or nil, at = s.at } end
        table.sort(rows, function(a, b)
            if a.pts ~= b.pts then return a.pts > b.pts end
            if a.wins ~= b.wins then return a.wins > b.wins end
            return (a.best or 99) < (b.best or 99)
        end)
        for _, row in ipairs(rows) do row.at = nil end
        out.standings = rows
        for i, r in ipairs(t.state.rounds or {}) do
            if r.results then
                out.rounds[i].results = {}
                for _, res in ipairs(r.results) do
                    out.rounds[i].results[#out.rounds[i].results + 1] = { alias = aliasOf(t, res.cid), pos = res.pos, pts = res.pts, dnf = res.dnf, time = res.time }
                end
            end
        end
    elseif t.kind == 'bracket' then
        out.bracket = bracketView(t)
    end
    if t.state.results then
        out.results = {}
        for _, r in ipairs(t.state.results) do out.results[#out.results + 1] = { alias = r.alias, place = r.place, prize = r.prize } end
    end
    return { ok = true, tournament = out }
end

function Tournaments.TitleName(id)
    return Tournaments.names[tonumber(id) or -1]
end

CreateThread(function()
    while not Db.ready do Wait(500) end
    while true do
        Wait(5000)
        local ok, err = pcall(Tournaments.Tick)
        if not ok then print(('^1[XS-Racing]^0 tournament check failed: %s'):format(tostring(err))) end
    end
end)
