Crews = { list = {}, invites = {} }

local INVITE_SECONDS = 600

local function fresh(row)
    row.id = tonumber(row.id)
    row.points = tonumber(row.points) or 0
    row.wins = tonumber(row.wins) or 0
    return row
end

function Crews.Load()
    Crews.list = {}
    for _, row in ipairs(Store.Crews()) do
        local crew = fresh(row)
        Crews.list[crew.id] = crew
    end
end

function Crews.Members(id)
    return Store.CrewMembers(id)
end

function Crews.Public(crew)
    if not crew then return nil end
    return { id = crew.id, name = crew.name, tag = crew.tag, colour = crew.colour, points = crew.points, wins = crew.wins }
end

local function mine(src)
    local racer = Racers.Of(src)
    if not racer then return nil, nil, Text('err_no_racer') end
    local crew = racer.crew and Crews.list[racer.crew] or nil
    return racer, crew
end

local function taken(field, value)
    local lower = value:lower()
    for _, crew in pairs(Crews.list) do
        if crew[field]:lower() == lower then return true end
    end
    return false
end

function Crews.Create(src, data)
    local racer, crew, err = mine(src)
    if not racer then return { ok = false, error = err } end
    if crew then return { ok = false, error = Text('err_in_crew') } end
    data = type(data) == 'table' and data or {}
    local name = Util.Clean(data.name, 24)
    local tag = Util.Clean(data.tag, 4):upper()
    if #name < 3 then return { ok = false, error = Text('err_crew_name') } end
    if #tag < 2 or not tag:match('^[%w]+$') then return { ok = false, error = Text('err_crew_tag') } end
    if taken('name', name) or taken('tag', tag) then return { ok = false, error = Text('err_crew_taken') } end
    local colour = Util.Has(Config.Crews.colours, data.colour) and data.colour or Config.Crews.colours[1]
    if Config.Crews.cost > 0 then
        if Framework.GetMoney(src, Config.Crews.account) < Config.Crews.cost then
            return { ok = false, error = Text('err_money', { amount = Util.Money(Config.Crews.cost) }) }
        end
        if not Framework.RemoveMoney(src, Config.Crews.account, Config.Crews.cost, 'xs-racing-crew') then
            return { ok = false, error = Text('err_money', { amount = Util.Money(Config.Crews.cost) }) }
        end
    end
    local row = { name = name, tag = tag, colour = colour, leader = racer.citizenid, points = 0, wins = 0, created_at = os.time() }
    row.id = Store.InsertCrew(row)
    if not row.id then
        Framework.AddMoney(src, Config.Crews.account, Config.Crews.cost, 'xs-racing-crew-refund')
        return { ok = false, error = Text('err_failed') }
    end
    Crews.list[row.id] = fresh(row)
    racer.crew = row.id
    Racers.Save(racer)
    return { ok = true, crew = Crews.Public(Crews.list[row.id]) }
end

function Crews.Detail(src)
    local racer, crew = mine(src)
    if not racer then return { ok = false, error = Text('err_no_racer') } end
    local invite = Crews.invites[racer.citizenid]
    if invite and invite.expires < os.time() then
        Crews.invites[racer.citizenid] = nil
        invite = nil
    end
    local out = {
        ok = true, cost = Config.Crews.cost, max = Config.Crews.max, colours = Config.Crews.colours,
        invite = invite and Crews.list[invite.crew] and { crew = Crews.Public(Crews.list[invite.crew]), from = invite.from } or nil,
    }
    if crew then
        out.crew = Crews.Public(crew)
        out.leader = crew.leader == racer.citizenid
        out.members = {}
        for _, m in ipairs(Crews.Members(crew.id)) do
            out.members[#out.members + 1] = {
                alias = m.alias, rating = tonumber(m.rating), rank = Rating.Rank(tonumber(m.rating)).label,
                races = tonumber(m.races), wins = tonumber(m.wins), leader = m.citizenid == crew.leader,
            }
        end
        local place = 0
        for i, c in ipairs(Crews.Standings()) do if c.id == crew.id then place = i end end
        out.place = place
    end
    return out
end

function Crews.Invite(src, alias)
    local racer, crew = mine(src)
    if not crew then return { ok = false, error = Text('err_no_crew') } end
    if crew.leader ~= racer.citizenid then return { ok = false, error = Text('err_crew_leader') } end
    local row = Store.RacerByAlias(Util.Clean(alias, 32))
    local target = row and Racers.Load(row.citizenid) or nil
    if not target then return { ok = false, error = Text('err_no_racer') } end
    if target.crew then return { ok = false, error = Text('err_they_in_crew') } end
    if #Crews.Members(crew.id) >= Config.Crews.max then return { ok = false, error = Text('err_crew_full') } end
    Crews.invites[target.citizenid] = { crew = crew.id, from = racer.alias, expires = os.time() + INVITE_SECONDS }
    local targetSrc = Racers.SrcOf(target.citizenid)
    if targetSrc then Framework.Notify(targetSrc, Text('crew_invited_you', { name = crew.name, from = racer.alias }), 'inform') end
    return { ok = true }
end

function Crews.Answer(src, accept)
    local racer = Racers.Of(src)
    if not racer then return { ok = false, error = Text('err_no_racer') } end
    local invite = Crews.invites[racer.citizenid]
    Crews.invites[racer.citizenid] = nil
    if not invite or invite.expires < os.time() then return { ok = false, error = Text('err_no_invite') } end
    if not accept then return { ok = true } end
    local crew = Crews.list[invite.crew]
    if not crew then return { ok = false, error = Text('err_no_invite') } end
    if racer.crew then return { ok = false, error = Text('err_in_crew') } end
    if #Crews.Members(crew.id) >= Config.Crews.max then return { ok = false, error = Text('err_crew_full') } end
    racer.crew = crew.id
    Racers.Save(racer)
    return { ok = true, crew = Crews.Public(crew) }
end

local function disband(crew)
    for _, r in pairs(Racers.cache) do
        if r and r.crew == crew.id then r.crew = nil end
    end
    for cid, invite in pairs(Crews.invites) do
        if invite.crew == crew.id then Crews.invites[cid] = nil end
    end
    Store.DeleteCrew(crew.id)
    Crews.list[crew.id] = nil
end

function Crews.Leave(src)
    local racer, crew = mine(src)
    if not crew then return { ok = false, error = Text('err_no_crew') } end
    racer.crew = nil
    Racers.Save(racer)
    if crew.leader == racer.citizenid then
        local heir = Crews.Members(crew.id)[1]
        if heir then
            crew.leader = heir.citizenid
            Store.UpdateCrew(crew)
        else
            disband(crew)
        end
    end
    return { ok = true }
end

local function memberByAlias(crew, alias)
    local row = Store.RacerByAlias(Util.Clean(alias, 32))
    local target = row and Racers.Load(row.citizenid) or nil
    if not target or target.crew ~= crew.id then return nil end
    return target
end

function Crews.Kick(src, alias)
    local racer, crew = mine(src)
    if not crew then return { ok = false, error = Text('err_no_crew') } end
    if crew.leader ~= racer.citizenid then return { ok = false, error = Text('err_crew_leader') } end
    local target = memberByAlias(crew, alias)
    if not target or target.citizenid == racer.citizenid then return { ok = false, error = Text('err_no_racer') } end
    target.crew = nil
    Racers.Save(target)
    local targetSrc = Racers.SrcOf(target.citizenid)
    if targetSrc then Framework.Notify(targetSrc, Text('crew_kicked_you', { name = crew.name }), 'error') end
    return { ok = true }
end

function Crews.Promote(src, alias)
    local racer, crew = mine(src)
    if not crew then return { ok = false, error = Text('err_no_crew') } end
    if crew.leader ~= racer.citizenid then return { ok = false, error = Text('err_crew_leader') } end
    local target = memberByAlias(crew, alias)
    if not target then return { ok = false, error = Text('err_no_racer') } end
    crew.leader = target.citizenid
    Store.UpdateCrew(crew)
    return { ok = true }
end

function Crews.Disband(src)
    local racer, crew = mine(src)
    if not crew then return { ok = false, error = Text('err_no_crew') } end
    if crew.leader ~= racer.citizenid then return { ok = false, error = Text('err_crew_leader') } end
    disband(crew)
    return { ok = true }
end

function Crews.Colour(src, colour)
    local racer, crew = mine(src)
    if not crew then return { ok = false, error = Text('err_no_crew') } end
    if crew.leader ~= racer.citizenid then return { ok = false, error = Text('err_crew_leader') } end
    if not Util.Has(Config.Crews.colours, colour) then return { ok = false, error = Text('err_bad_data') } end
    crew.colour = colour
    Store.UpdateCrew(crew)
    return { ok = true }
end

function Crews.Score(crewId, points, won)
    local crew = Crews.list[crewId]
    if not crew then return end
    crew.points = crew.points + (points or 0)
    if won then crew.wins = crew.wins + 1 end
    Store.UpdateCrew(crew)
end

function Crews.Standings()
    local out = {}
    for _, crew in pairs(Crews.list) do out[#out + 1] = Crews.Public(crew) end
    table.sort(out, function(a, b)
        if a.points ~= b.points then return a.points > b.points end
        if a.wins ~= b.wins then return a.wins > b.wins end
        return a.id < b.id
    end)
    return out
end

local laptop = Laptop.Wrap

Serve('crew', laptop(function(src) return Crews.Detail(src) end))
Serve('crewCreate', laptop(function(src, data) return Crews.Create(src, data) end))
Serve('crewInvite', laptop(function(src, alias) return Crews.Invite(src, alias) end))
Serve('crewAnswer', laptop(function(src, accept) return Crews.Answer(src, accept == true) end))
Serve('crewLeave', laptop(function(src) return Crews.Leave(src) end))
Serve('crewKick', laptop(function(src, alias) return Crews.Kick(src, alias) end))
Serve('crewPromote', laptop(function(src, alias) return Crews.Promote(src, alias) end))
Serve('crewDisband', laptop(function(src) return Crews.Disband(src) end))
Serve('crewColour', laptop(function(src, colour) return Crews.Colour(src, colour) end))
