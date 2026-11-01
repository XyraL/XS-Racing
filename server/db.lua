Db = { ready = false }
Store = {}

local function statements()
    local file = LoadResourceFile(GetCurrentResourceName(), 'sql/install.sql') or ''
    local out = {}
    for chunk in file:gsub('%-%-[^\n]*', ''):gmatch('[^;]+') do
        local sql = chunk:gsub('^%s+', ''):gsub('%s+$', '')
        if sql ~= '' then out[#out + 1] = sql end
    end
    return out
end

local COLUMNS = {
    { 'xs_racing_tracks', 'published', 'TINYINT(1) NOT NULL DEFAULT 1' },
    { 'xs_racing_tracks', 'featured', 'TINYINT(1) NOT NULL DEFAULT 0' },
    { 'xs_racing_tracks', 'rating_sum', 'INT NOT NULL DEFAULT 0' },
    { 'xs_racing_tracks', 'rating_count', 'INT NOT NULL DEFAULT 0' },
    { 'xs_racing_tracks', 'favs', 'INT NOT NULL DEFAULT 0' },
    { 'xs_racing_tracks', 'cover_at', 'INT NOT NULL DEFAULT 0' },
    { 'xs_racing_tracks', 'remix_of', 'INT NULL' },
    { 'xs_racing_events', 'community', 'TINYINT(1) NOT NULL DEFAULT 0' },
    { 'xs_racing_events', 'host_name', 'VARCHAR(64) NULL' },
    { 'xs_racing_events', 'description', 'VARCHAR(200) NULL' },
}

local WIDER = {
    { 'xs_racing_records', 'class', 'VARCHAR(16) NULL', 16 },
}

local function addColumns()
    for _, c in ipairs(COLUMNS) do
        local has = MySQL.scalar.await('SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND COLUMN_NAME = ?', { c[1], c[2] })
        if tonumber(has) == 0 then
            MySQL.query.await(('ALTER TABLE %s ADD COLUMN %s %s'):format(c[1], c[2], c[3]))
        end
    end
    for _, c in ipairs(WIDER) do
        local size = MySQL.scalar.await('SELECT CHARACTER_MAXIMUM_LENGTH FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND COLUMN_NAME = ?', { c[1], c[2] })
        if tonumber(size) and tonumber(size) < c[4] then
            MySQL.query.await(('ALTER TABLE %s MODIFY COLUMN %s %s'):format(c[1], c[2], c[3]))
        end
    end
end

function Db.Setup()
    for _, sql in ipairs(statements()) do
        local ok, err = pcall(MySQL.query.await, sql)
        if not ok then
            print(('^1[XS-Racing]^0 could not set up a table: %s'):format(tostring(err)))
            return false
        end
    end
    local ok, err = pcall(addColumns)
    if not ok then
        print(('^1[XS-Racing]^0 could not add the new columns: %s'):format(tostring(err)))
        return false
    end
    Db.ready = true
    return true
end

function Serve(name, handler)
    lib.callback.register('XS-Racing:server:' .. name, function(src, ...)
        local ok, result = pcall(handler, src, ...)
        if not ok then
            print(('^1[XS-Racing]^0 %s failed: %s'):format(name, tostring(result)))
            return { ok = false, error = Text('err_failed') }
        end
        return result
    end)
end

local function decode(text)
    if type(text) ~= 'string' or text == '' then return nil end
    local ok, value = pcall(json.decode, text)
    return ok and value or nil
end
Store.Decode = decode

function Store.Tracks()
    return MySQL.query.await('SELECT * FROM xs_racing_tracks') or {}
end

function Store.InsertTrack(t)
    return MySQL.insert.await(
        'INSERT INTO xs_racing_tracks (name, kind, type, data, author, author_name, verified, races, created_at, updated_at, published, remix_of) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NULLIF(?, 0))',
        { t.name, t.kind, t.type, json.encode(t.data), t.author or '', t.author_name or '', t.verified and 1 or 0, t.races or 0, t.created_at, t.updated_at,
          t.published and 1 or 0, t.remix_of or 0 })
end

function Store.UpdateTrack(t)
    MySQL.update.await('UPDATE xs_racing_tracks SET name = ?, kind = ?, type = ?, data = ?, verified = ?, updated_at = ?, published = ?, featured = ? WHERE id = ?',
        { t.name, t.kind, t.type, json.encode(t.data), t.verified and 1 or 0, t.updated_at, t.published and 1 or 0, t.featured and 1 or 0, t.id })
end

function Store.TrackSocial(t)
    MySQL.update.await('UPDATE xs_racing_tracks SET rating_sum = ?, rating_count = ?, favs = ?, cover_at = ? WHERE id = ?',
        { t.rating_sum or 0, t.rating_count or 0, t.favs or 0, t.cover_at or 0, t.id })
end

function Store.Votes()
    return MySQL.query.await('SELECT track, citizenid, stars FROM xs_racing_votes') or {}
end

function Store.SaveVote(track, citizenid, stars)
    MySQL.query.await('INSERT INTO xs_racing_votes (track, citizenid, stars, created_at) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE stars = VALUES(stars), created_at = VALUES(created_at)',
        { track, citizenid, stars, os.time() })
end

function Store.Favs()
    return MySQL.query.await('SELECT track, citizenid FROM xs_racing_favs') or {}
end

function Store.SetFav(track, citizenid, on)
    if on then
        MySQL.query.await('INSERT IGNORE INTO xs_racing_favs (track, citizenid, created_at) VALUES (?, ?, ?)', { track, citizenid, os.time() })
    else
        MySQL.update.await('DELETE FROM xs_racing_favs WHERE track = ? AND citizenid = ?', { track, citizenid })
    end
end

function Store.Cover(track)
    local row = MySQL.single.await('SELECT data FROM xs_racing_covers WHERE track = ?', { track })
    return row and row.data or nil
end

function Store.SaveCover(track, data)
    MySQL.query.await('INSERT INTO xs_racing_covers (track, data, created_at) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE data = VALUES(data), created_at = VALUES(created_at)',
        { track, data, os.time() })
end

function Store.Trending(since)
    return MySQL.query.await('SELECT track, COUNT(DISTINCT race) AS n FROM xs_racing_results WHERE created_at >= ? GROUP BY track', { since }) or {}
end

function Store.HasRaced(citizenid, track)
    return (tonumber(MySQL.scalar.await('SELECT COUNT(*) FROM xs_racing_results WHERE citizenid = ? AND track = ?', { citizenid, track })) or 0) > 0
end

function Store.TrackRaced(id)
    MySQL.update.await('UPDATE xs_racing_tracks SET races = races + 1 WHERE id = ?', { id })
end

function Store.DeleteTrack(id)
    MySQL.update.await('DELETE FROM xs_racing_tracks WHERE id = ?', { id })
    MySQL.update.await('DELETE FROM xs_racing_records WHERE track = ?', { id })
    MySQL.update.await('DELETE FROM xs_racing_votes WHERE track = ?', { id })
    MySQL.update.await('DELETE FROM xs_racing_favs WHERE track = ?', { id })
    MySQL.update.await('DELETE FROM xs_racing_covers WHERE track = ?', { id })
end

function Store.Racer(citizenid)
    return MySQL.single.await('SELECT * FROM xs_racing_racers WHERE citizenid = ?', { citizenid })
end

function Store.RacerByAlias(alias)
    return MySQL.single.await('SELECT * FROM xs_racing_racers WHERE alias = ?', { alias })
end

function Store.InsertRacer(r)
    MySQL.insert.await('INSERT INTO xs_racing_racers (citizenid, alias, rating, peak, alias_at, created_at) VALUES (?, ?, ?, ?, ?, ?)',
        { r.citizenid, r.alias, r.rating, r.peak, r.alias_at, r.created_at })
end

function Store.UpdateRacer(r)
    MySQL.update.await(
        'UPDATE xs_racing_racers SET alias = ?, crew = NULLIF(?, 0), rating = ?, peak = ?, races = ?, wins = ?, podiums = ?, earned = ?, season_races = ?, season_wins = ?, alias_at = ? WHERE citizenid = ?',
        { r.alias, r.crew or 0, r.rating, r.peak, r.races, r.wins, r.podiums, r.earned, r.season_races, r.season_wins, r.alias_at, r.citizenid })
end

function Store.Ladder(limit)
    return MySQL.query.await(
        'SELECT r.citizenid, r.alias, r.crew, r.rating, r.races, r.wins, r.podiums, r.season_races, r.season_wins, p.photo, p.photo_at, p.title, p.accent FROM xs_racing_racers r LEFT JOIN xs_racing_profiles p ON p.citizenid = r.citizenid WHERE r.season_races > 0 ORDER BY r.rating DESC LIMIT ?',
        { limit }) or {}
end

function Store.Profile(citizenid)
    return MySQL.single.await('SELECT citizenid, pin, photo, photo_at, bio, accent, title, titles, car FROM xs_racing_profiles WHERE citizenid = ?', { citizenid })
end

function Store.SaveProfile(p)
    MySQL.query.await(
        "INSERT INTO xs_racing_profiles (citizenid, pin, photo, photo_at, bio, accent, title, titles, car) VALUES (?, NULLIF(?, ''), NULLIF(?, ''), ?, NULLIF(?, ''), NULLIF(?, ''), NULLIF(?, ''), NULLIF(?, ''), NULLIF(?, '')) ON DUPLICATE KEY UPDATE pin = VALUES(pin), photo = VALUES(photo), photo_at = VALUES(photo_at), bio = VALUES(bio), accent = VALUES(accent), title = VALUES(title), titles = VALUES(titles), car = VALUES(car)",
        { p.citizenid, p.pin or '', p.photo or '', p.photo_at or 0, p.bio or '', p.accent or '', p.title or '',
          next(p.titles or {}) and json.encode(p.titles) or '', p.car and json.encode(p.car) or '' })
end

function Store.PhotoData(citizenid)
    local row = MySQL.single.await('SELECT photo_data FROM xs_racing_profiles WHERE citizenid = ?', { citizenid })
    return row and row.photo_data or nil
end

function Store.SavePhotoData(citizenid, data)
    MySQL.query.await('INSERT INTO xs_racing_profiles (citizenid, photo_data) VALUES (?, ?) ON DUPLICATE KEY UPDATE photo_data = VALUES(photo_data)',
        { citizenid, data })
end

function Store.WinStats(citizenid)
    return MySQL.single.await(
        "SELECT SUM(CASE WHEN type = 'drag' AND position = 1 AND dnf = 0 THEN 1 ELSE 0 END) AS drag, SUM(CASE WHEN official = 1 AND position = 1 AND dnf = 0 THEN 1 ELSE 0 END) AS official FROM xs_racing_results WHERE citizenid = ? AND starters > 1",
        { citizenid })
end

function Store.CarStats(citizenid, vehicle)
    return MySQL.single.await(
        'SELECT COUNT(*) AS races, SUM(CASE WHEN position = 1 AND dnf = 0 THEN 1 ELSE 0 END) AS wins FROM xs_racing_results WHERE citizenid = ? AND vehicle = ?',
        { citizenid, vehicle })
end

function Store.CrewMembers(crew)
    return MySQL.query.await('SELECT citizenid, alias, rating, races, wins, season_races FROM xs_racing_racers WHERE crew = ? ORDER BY rating DESC', { crew }) or {}
end

function Store.SeasonReset(start, factor)
    MySQL.update.await('UPDATE xs_racing_racers SET rating = ROUND(? + (rating - ?) * ?), season_races = 0, season_wins = 0',
        { start, start, factor })
    MySQL.update.await('UPDATE xs_racing_crews SET points = 0, wins = 0')
end

function Store.InsertResult(r)
    MySQL.insert.await(
        'INSERT INTO xs_racing_results (race, track, track_name, citizenid, alias, position, starters, time_ms, best_lap, dnf, payout, rating_delta, ranked, official, type, vehicle, season, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, NULLIF(?, -1), NULLIF(?, -1), ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        { r.race, r.track, r.track_name or '', r.citizenid, r.alias or '', r.position, r.starters, r.time_ms or -1, r.best_lap or -1, r.dnf and 1 or 0,
          r.payout or 0, r.rating_delta or 0, r.ranked and 1 or 0, r.official and 1 or 0, r.type or '', r.vehicle or '', r.season or 1, r.created_at })
end

function Store.RecentResults(citizenid, limit)
    return MySQL.query.await(
        'SELECT race, track, track_name, position, starters, time_ms, best_lap, dnf, payout, rating_delta, ranked, official, type, vehicle, created_at FROM xs_racing_results WHERE citizenid = ? ORDER BY id DESC LIMIT ?',
        { citizenid, limit }) or {}
end

function Store.Records()
    return MySQL.query.await('SELECT * FROM xs_racing_records') or {}
end

function Store.SaveRecord(r)
    MySQL.query.await(
        'INSERT INTO xs_racing_records (track, citizenid, alias, time_ms, vehicle, class, extra, set_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE alias = VALUES(alias), time_ms = VALUES(time_ms), vehicle = VALUES(vehicle), class = VALUES(class), extra = VALUES(extra), set_at = VALUES(set_at)',
        { r.track, r.citizenid, r.alias or '', r.time_ms, r.vehicle or '', r.class or '', r.extra and json.encode(r.extra) or '', r.set_at })
end

function Store.ClearRecords(track)
    MySQL.update.await('DELETE FROM xs_racing_records WHERE track = ?', { track })
end

function Store.Crews()
    return MySQL.query.await('SELECT * FROM xs_racing_crews') or {}
end

function Store.InsertCrew(c)
    return MySQL.insert.await('INSERT INTO xs_racing_crews (name, tag, colour, leader, points, wins, created_at) VALUES (?, ?, ?, ?, 0, 0, ?)',
        { c.name, c.tag, c.colour, c.leader, c.created_at })
end

function Store.UpdateCrew(c)
    MySQL.update.await('UPDATE xs_racing_crews SET leader = ?, colour = ?, points = ?, wins = ? WHERE id = ?',
        { c.leader, c.colour, c.points, c.wins, c.id })
end

function Store.DeleteCrew(id)
    MySQL.update.await('UPDATE xs_racing_racers SET crew = NULL WHERE crew = ?', { id })
    MySQL.update.await('DELETE FROM xs_racing_crews WHERE id = ?', { id })
end

function Store.Seasons()
    return MySQL.query.await('SELECT * FROM xs_racing_seasons ORDER BY id DESC LIMIT 6') or {}
end

function Store.InsertSeason(s)
    MySQL.insert.await('INSERT INTO xs_racing_seasons (id, started_at, ends_at, closed) VALUES (?, ?, ?, 0)', { s.id, s.started_at, s.ends_at })
end

function Store.CloseSeason(id, standings)
    MySQL.update.await('UPDATE xs_racing_seasons SET closed = 1, standings = ? WHERE id = ?', { json.encode(standings), id })
end

function Store.Events()
    return MySQL.query.await("SELECT * FROM xs_racing_events WHERE status IN ('scheduled', 'open') ORDER BY starts_at") or {}
end

function Store.InsertEvent(e)
    return MySQL.insert.await(
        "INSERT INTO xs_racing_events (name, track, starts_at, settings, status, created_by, created_at, community, host_name, description) VALUES (?, ?, ?, ?, ?, ?, ?, ?, NULLIF(?, ''), NULLIF(?, ''))",
        { e.name, e.track, e.starts_at, json.encode(e.settings), e.status, e.created_by or '', e.created_at, e.community and 1 or 0, e.host_name or '', e.description or '' })
end

function Store.Signups()
    return MySQL.query.await("SELECT s.event, s.citizenid, s.alias, s.created_at FROM xs_racing_signups s JOIN xs_racing_events e ON e.id = s.event WHERE e.status IN ('scheduled', 'open') ORDER BY s.created_at") or {}
end

function Store.SetSignup(event, citizenid, alias, on)
    if on then
        MySQL.query.await('INSERT IGNORE INTO xs_racing_signups (event, citizenid, alias, created_at) VALUES (?, ?, ?, ?)', { event, citizenid, alias or '', os.time() })
    else
        MySQL.update.await('DELETE FROM xs_racing_signups WHERE event = ? AND citizenid = ?', { event, citizenid })
    end
end

function Store.Tournaments(since)
    return MySQL.query.await("SELECT * FROM xs_racing_tournaments WHERE status IN ('signup', 'running') OR starts_at >= ? ORDER BY starts_at", { since }) or {}
end

function Store.TournamentNames()
    return MySQL.query.await('SELECT id, name FROM xs_racing_tournaments') or {}
end

function Store.InsertTournament(t)
    return MySQL.insert.await(
        "INSERT INTO xs_racing_tournaments (name, kind, status, settings, state, host, host_name, official, starts_at, created_at) VALUES (?, ?, ?, ?, ?, NULLIF(?, ''), NULLIF(?, ''), ?, ?, ?)",
        { t.name, t.kind, t.status, json.encode(t.settings), json.encode(t.state), t.host or '', t.host_name or '', t.official and 1 or 0, t.starts_at, t.created_at })
end

function Store.SaveTournament(t)
    MySQL.update.await('UPDATE xs_racing_tournaments SET status = ?, state = ?, starts_at = ? WHERE id = ?',
        { t.status, json.encode(t.state), t.startsAt or t.starts_at, t.id })
end

function Store.EventStatus(id, status)
    MySQL.update.await('UPDATE xs_racing_events SET status = ? WHERE id = ?', { status, id })
end
