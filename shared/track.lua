Track = {}

Track.TYPES = { sprint = true, circuit = true, drag = true }

function Track.Forward(heading)
    local r = math.rad(heading or 0.0)
    return -math.sin(r), math.cos(r)
end

function Track.Local(gate, x, y)
    local fx, fy = Track.Forward(gate.h)
    local dx, dy = x - gate.x, y - gate.y
    return dx * fx + dy * fy, dx * fy - dy * fx
end

function Track.Crossed(gate, ax, ay, bx, by, margin)
    local along1, side1 = Track.Local(gate, ax, ay)
    local along2, side2 = Track.Local(gate, bx, by)
    if along1 >= 0.0 or along2 < 0.0 then return false end
    local t = -along1 / (along2 - along1)
    local side = side1 + (side2 - side1) * t
    return math.abs(side) <= (gate.w or 12.0) / 2 + (margin or 0.0)
end

function Track.Inside(gate, x, y, extra)
    local dx, dy = x - gate.x, y - gate.y
    local r = (gate.w or 12.0) / 2 + (extra or 0.0)
    return dx * dx + dy * dy <= r * r
end

function Track.InsideAny(gate, x, y, extra)
    if Track.Inside(gate, x, y, extra) then return gate end
    if gate.alt and Track.Inside(gate.alt, x, y, extra) then return gate.alt end
    return nil
end

function Track.CrossedAny(gate, ax, ay, bx, by, margin)
    if Track.Crossed(gate, ax, ay, bx, by, margin) then return gate end
    if gate.alt and Track.Crossed(gate.alt, ax, ay, bx, by, margin) then return gate.alt end
    return nil
end

function Track.Origin(track)
    if track.type == 'drag' then return track.grid and track.grid[1] or track.finish end
    return track.start or (track.grid and track.grid[1]) or (track.checkpoints and track.checkpoints[1])
end

function Track.Route(track, laps)
    local route = {}
    if track.type == 'drag' then
        if track.finish then route[1] = { g = track.finish, kind = 'finish', lap = 1 } end
        return route
    end
    local cps = track.checkpoints or {}
    if track.type == 'circuit' then
        laps = math.max(1, math.floor(tonumber(laps) or 1))
        for lap = 1, laps do
            for _, g in ipairs(cps) do route[#route + 1] = { g = g, kind = 'cp', lap = lap } end
            if track.start then route[#route + 1] = { g = track.start, kind = lap == laps and 'finish' or 'lap', lap = lap } end
        end
        return route
    end
    for _, g in ipairs(cps) do route[#route + 1] = { g = g, kind = 'cp', lap = 1 } end
    if track.finish then route[#route + 1] = { g = track.finish, kind = 'finish', lap = 1 } end
    return route
end

function Track.Path(track)
    local path = {}
    local function add(p) if p then path[#path + 1] = p end end
    if track.type == 'drag' then
        add(track.grid and track.grid[1])
        add(track.finish)
        return path
    end
    add(track.start or (track.grid and track.grid[1]))
    for _, g in ipairs(track.checkpoints or {}) do add(g) end
    if track.type == 'circuit' then add(track.start) else add(track.finish) end
    return path
end

function Track.Length(track)
    if track.type == 'drag' then
        local lane, finish = track.grid and track.grid[1], track.finish
        if not lane or not finish then return 0.0 end
        local along = Track.Local(finish, lane.x, lane.y)
        return math.abs(along)
    end
    local path, total = Track.Path(track), 0.0
    for i = 2, #path do total = total + Util.Dist2(path[i - 1], path[i]) end
    return total
end

function Track.Progress(route, origin, nextIndex, x, y)
    local target = route[nextIndex]
    if not target then return #route + 0.0 end
    local prev = nextIndex > 1 and route[nextIndex - 1].g or origin or target.g
    local seg = Util.Dist2(prev, target.g)
    local dx, dy = x - target.g.x, y - target.g.y
    local d = math.sqrt(dx * dx + dy * dy)
    local frac = seg > 0.5 and Util.Clamp(1.0 - d / seg, 0.0, 1.0) or 0.0
    return (nextIndex - 1) + frac
end

function Track.Bounds(track)
    local points = {}
    for _, p in ipairs(Track.Path(track)) do points[#points + 1] = p end
    for _, p in ipairs(track.grid or {}) do points[#points + 1] = p end
    for _, p in ipairs(track.props or {}) do points[#points + 1] = p end
    for _, g in ipairs(track.checkpoints or {}) do
        if g.alt then points[#points + 1] = g.alt end
    end
    if track.pit then
        for _, key in ipairs({ 'entry', 'exit' }) do
            if track.pit[key] then points[#points + 1] = track.pit[key] end
        end
        for _, p in ipairs(track.pit.boxes or {}) do points[#points + 1] = p end
    end
    if #points == 0 then return { x = 0.0, y = 0.0, z = 0.0 }, 0.0 end
    local cx, cy, cz = 0.0, 0.0, 0.0
    for _, p in ipairs(points) do cx, cy, cz = cx + p.x, cy + p.y, cz + (p.z or 0.0) end
    local centre = { x = cx / #points, y = cy / #points, z = cz / #points }
    local radius = 0.0
    for _, p in ipairs(points) do radius = math.max(radius, Util.Dist2(centre, p)) end
    return centre, radius
end

function Track.Problems(track)
    local problems = {}
    if not Track.TYPES[track.type] then problems[#problems + 1] = 'type' end
    if not track.name or #track.name < 3 then problems[#problems + 1] = 'name' end
    local grid = #(track.grid or {})
    if track.type == 'drag' then
        if grid < 2 then problems[#problems + 1] = 'lanes' end
        if not track.finish then problems[#problems + 1] = 'finish' end
        if grid >= 1 and track.finish and Track.Length(track) < 50.0 then problems[#problems + 1] = 'short' end
        return problems
    end
    if grid < 1 then problems[#problems + 1] = 'grid' end
    if track.type == 'circuit' then
        if not track.start then problems[#problems + 1] = 'start' end
        if #(track.checkpoints or {}) < 2 then problems[#problems + 1] = 'checkpoints' end
        local pit = track.pit
        if pit and (not pit.entry or not pit.exit) then problems[#problems + 1] = 'pit' end
    else
        if not track.finish then problems[#problems + 1] = 'finish' end
    end
    return problems
end
