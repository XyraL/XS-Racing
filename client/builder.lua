Builder = { draft = nil, tracks = {}, staff = false, busy = false, halted = false, testCar = nil, history = {}, future = {} }

local COLOURS = {
    grid = { 90, 170, 255 }, start = { 255, 255, 255 }, finish = { 235, 235, 235 },
    checkpoint = { 255, 186, 32 }, alt = { 120, 220, 255 }, prop = { 200, 130, 255 }, pit = { 255, 120, 60 },
}
local PALETTE = {}
for _, group in ipairs(Config.Props) do
    for _, item in ipairs(group.items) do PALETTE[item.model] = true end
end
local KITS = {}
for _, kit in ipairs(Config.Kits or {}) do
    KITS[kit.id] = kit
    for _, item in ipairs(kit.items) do PALETTE[item.m] = true end
end

local function r2(v) return math.floor((tonumber(v) or 0.0) * 100 + 0.5) / 100 end

local function gate(p, w)
    return { x = r2(p.x), y = r2(p.y), z = r2(p.z), h = r2((p.h or 0.0) % 360), w = r2(w or p.w or Config.Tracks.width.default) }
end

local function slot(p)
    return { x = r2(p.x), y = r2(p.y), z = r2(p.z), w = r2((p.h or p.w or 0.0) % 360) }
end

local function blank(kind)
    return {
        name = '', kind = 'street', type = Track.TYPES[kind] and kind or 'sprint', laps = 3, class = 'any',
        description = '', tags = {}, grid = {}, checkpoints = {}, props = {}, published = false,
    }
end

local function normalize(d)
    d.grid, d.checkpoints, d.props, d.tags = d.grid or {}, d.checkpoints or {}, d.props or {}, d.tags or {}
    if d.pit then d.pit.boxes = d.pit.boxes or {} end
    return d
end

local function shape(d)
    return { name = #(d.name or '') >= 3 and d.name or 'Draft', type = d.type, grid = d.grid, start = d.start, finish = d.finish, checkpoints = d.checkpoints, pit = d.pit }
end

local function push()
    if not Builder.draft then return end
    local h = Builder.history
    h[#h + 1] = json.encode(Builder.draft)
    while #h > (Config.Studio.undo or 60) do table.remove(h, 1) end
    Builder.future = {}
end

local function restore(text)
    local d = normalize(json.decode(text))
    Builder.draft = d
    Props.Preview(d.props)
end

local function existing(d)
    local out = {}
    for _, s in ipairs(d.grid or {}) do out[#out + 1] = { x = s.x, y = s.y, z = s.z } end
    for _, key in ipairs({ 'start', 'finish' }) do
        if d[key] then out[#out + 1] = d[key] end
    end
    for _, g in ipairs(d.checkpoints or {}) do
        out[#out + 1] = g
        if g.alt then out[#out + 1] = g.alt end
    end
    if d.pit then
        if d.pit.entry then out[#out + 1] = d.pit.entry end
        if d.pit.exit then out[#out + 1] = d.pit.exit end
    end
    return out
end

local function meta()
    local kits = {}
    for _, kit in ipairs(Config.Kits or {}) do kits[#kits + 1] = { id = kit.id, label = kit.label, count = #kit.items } end
    return {
        staff = Builder.staff, props = Config.Props, kits = kits, classes = CarClass.List(), width = Config.Tracks.width,
        limits = { checkpoints = Config.Tracks.maxCheckpoints, grid = Config.Tracks.maxGrid, props = Config.Tracks.maxProps, mine = Config.Tracks.perPlayer },
        maxLaps = Config.Race.maxLaps, tags = Config.Discover.tags, maxTags = Config.Discover.maxTags,
        covers = Config.Discover.covers and GetResourceState('screenshot-basic') == 'started', remix = Config.Discover.remix,
        lay = Config.Studio.layDefaults, reach = Config.Tracks.propReach,
    }
end

local function state(message)
    local c = GetEntityCoords(PlayerPedId())
    return {
        tracks = Builder.tracks, draft = Builder.draft, meta = meta(), message = message, me = { x = c.x, y = c.y },
        undo = #Builder.history, redo = #Builder.future,
    }
end

local function show(message)
    UI.Show('builder', state(message))
    Props.Preview(Builder.draft and Builder.draft.props or {})
end

local function reply(cb, extra)
    local out = { draft = Builder.draft or false, undo = #Builder.history, redo = #Builder.future }
    for k, v in pairs(extra or {}) do out[k] = v end
    cb(out)
end

function Builder.Open(id)
    if UI.open and UI.app ~= 'hub' then return end
    if Placement.active or Race.current then return end
    if UI.open then UI.Hide() end
    Builder.halted = false
    local result = lib.callback.await('XS-Racing:server:builderOpen', false)
    if not result or not result.ok then
        return Framework.Notify(result and result.error or Text('err_no_server'), 'error')
    end
    Builder.staff, Builder.tracks = result.staff, result.tracks or {}
    if id then
        local loaded = lib.callback.await('XS-Racing:server:builderTrack', false, id)
        if loaded and loaded.ok then
            Builder.draft = normalize(loaded.draft)
            Builder.history, Builder.future = {}, {}
        end
    end
    show()
end

local function dropTestCar()
    local car = Builder.testCar
    Builder.testCar = nil
    if not car or not DoesEntityExist(car) then return end
    if GetVehiclePedIsIn(PlayerPedId(), false) == car then return end
    DeleteEntity(car)
end

function Builder.Reopen()
    Builder.busy = false
    local car = Builder.testCar
    Builder.testCar = nil
    if car and DoesEntityExist(car) then DeleteEntity(car) end
    if Builder.draft and not Builder.halted and not Race.current then show() end
end

function Builder.Halt()
    Builder.halted = true
    Builder.busy = false
    dropTestCar()
    Props.ClearPreview()
end

UI.hooks.builder = function()
    if not Builder.busy then Props.ClearPreview() end
end

RegisterCommand(Config.Admin.command, function()
    if UI.app == 'builder' then UI.Hide() else Builder.Open() end
end, false)

local function ground(x, y, z)
    local ray = StartExpensiveSynchronousShapeTestLosProbe(x + 0.0, y + 0.0, z + 2.0, x + 0.0, y + 0.0, z - 8.0, 1 + 16, PlayerPedId(), 4)
    local _, hit, coords = GetShapeTestResult(ray)
    if hit == true or hit == 1 then return coords.z end
    return z - 1.0
end

local function groundNear(x, y, z)
    local pos = GetEntityCoords(PlayerPedId())
    if (pos.x - x) ^ 2 + (pos.y - y) ^ 2 > 250.0 * 250.0 then return z end
    local ray = StartExpensiveSynchronousShapeTestLosProbe(x + 0.0, y + 0.0, z + 6.0, x + 0.0, y + 0.0, z - 12.0, 1 + 16, PlayerPedId(), 4)
    local _, hit, coords = GetShapeTestResult(ray)
    if hit == true or hit == 1 then return coords.z end
    return z
end

local function resolve(ref)
    local d = Builder.draft
    if not d or type(ref) ~= 'table' then return nil end
    local i = tonumber(ref.index)
    local group = ref.group
    if group == 'start' or group == 'finish' then return d[group], 'gate' end
    if group == 'checkpoints' then return i and d.checkpoints[i], 'gate' end
    if group == 'grid' then return i and d.grid[i], 'slot' end
    if group == 'props' then return i and d.props[i], 'prop' end
    if group == 'alt' then
        local g = i and d.checkpoints[i]
        return g and g.alt, 'gate'
    end
    if group == 'pitEntry' then return d.pit and d.pit.entry, 'gate' end
    if group == 'pitExit' then return d.pit and d.pit.exit, 'gate' end
    if group == 'pitBoxes' then return d.pit and i and d.pit.boxes[i], 'box' end
    return nil
end

local function removeRef(ref)
    local d = Builder.draft
    local i = tonumber(ref.index)
    local group = ref.group
    if group == 'start' or group == 'finish' then
        d[group] = nil
    elseif (group == 'grid' or group == 'checkpoints' or group == 'props') and i and d[group][i] then
        table.remove(d[group], i)
    elseif group == 'alt' and i and d.checkpoints[i] then
        d.checkpoints[i].alt = nil
    elseif group == 'pitEntry' and d.pit then
        d.pit.entry = nil
    elseif group == 'pitExit' and d.pit then
        d.pit.exit = nil
    elseif group == 'pitBoxes' and d.pit and i then
        table.remove(d.pit.boxes, i)
    elseif group == 'pit' then
        d.pit = nil
    end
    if d.pit and not d.pit.entry and not d.pit.exit and #d.pit.boxes == 0 then d.pit = nil end
end

local function ensurePit(d)
    d.pit = d.pit or { boxes = {}, limit = 60 }
    d.pit.boxes = d.pit.boxes or {}
    return d.pit
end

local function place(what, extra)
    local d = Builder.draft
    if not d then return end
    extra = type(extra) == 'table' and extra or {}
    local opts = { label = Text('place_' .. what), colour = COLOURS[what] or COLOURS.checkpoint, existing = existing(d) }
    if what == 'grid' then
        local max = d.type == 'drag' and 2 or Config.Tracks.maxGrid
        if #d.grid >= max then return show(Text('builder_full')) end
        opts.mode, opts.multi, opts.previewModel = 'slot', true, Config.Builder.testVehicle
    elseif what == 'start' or what == 'finish' then
        opts.mode = 'gate'
        opts.width = d[what] and d[what].w or Config.Tracks.width.default
        opts.from = what == 'finish' and (d.checkpoints[#d.checkpoints] or d.grid[1]) or d.grid[1]
    elseif what == 'checkpoint' then
        if #d.checkpoints >= Config.Tracks.maxCheckpoints then return show(Text('builder_full')) end
        local after = tonumber(extra.after)
        opts.mode, opts.multi = 'gate', true
        opts.from = (after and d.checkpoints[after]) or d.checkpoints[#d.checkpoints] or d.start or d.grid[1]
        opts.width = (opts.from and opts.from.w) or Config.Tracks.width.default
    elseif what == 'alt' then
        local g = d.checkpoints[tonumber(extra.index) or 0]
        if not g then return show(Text('err_bad_data')) end
        opts.mode, opts.colour = 'gate', COLOURS.alt
        opts.width, opts.heading = g.w, g.h
        opts.from = d.checkpoints[(tonumber(extra.index) or 1) - 1] or d.start or d.grid[1]
    elseif what == 'pitEntry' or what == 'pitExit' then
        if d.type ~= 'circuit' then return show(Text('err_pit_circuit')) end
        opts.mode, opts.colour, opts.width = 'gate', COLOURS.pit, 8.0
    elseif what == 'pitBox' then
        if d.type ~= 'circuit' then return show(Text('err_pit_circuit')) end
        if d.pit and #d.pit.boxes >= 8 then return show(Text('builder_full')) end
        opts.mode, opts.multi, opts.colour, opts.previewModel = 'slot', true, COLOURS.pit, Config.Builder.testVehicle
    elseif what == 'prop' then
        if not PALETTE[extra.model] then return show(Text('err_bad_data')) end
        if #d.props >= Config.Tracks.maxProps then return show(Text('builder_full')) end
        opts.mode, opts.multi, opts.previewModel = 'prop', true, extra.model
    elseif what == 'kit' then
        local kit = KITS[extra.id]
        if not kit then return show(Text('err_bad_data')) end
        if #d.props + #kit.items > Config.Tracks.maxProps then return show(Text('builder_full')) end
        opts.mode, opts.kit, opts.label = 'kit', kit, kit.label
    else
        return
    end
    push()
    Builder.busy = true
    UI.Hide()
    Placement.Start(opts, function(result)
        CreateThread(function()
            local added = 0
            if result then
                if what == 'grid' then
                    local max = d.type == 'drag' and 2 or Config.Tracks.maxGrid
                    for _, p in ipairs(result.points or {}) do
                        if #d.grid < max then d.grid[#d.grid + 1] = slot(p) added = added + 1 end
                    end
                elseif what == 'start' or what == 'finish' then
                    if result.gate then d[what] = gate(result.gate) added = 1 end
                elseif what == 'checkpoint' then
                    local at = tonumber(extra.after)
                    for _, g in ipairs(result.gates or {}) do
                        if #d.checkpoints >= Config.Tracks.maxCheckpoints then break end
                        if at and at < #d.checkpoints then
                            at = at + 1
                            table.insert(d.checkpoints, at, gate(g))
                        else
                            d.checkpoints[#d.checkpoints + 1] = gate(g)
                        end
                        added = added + 1
                    end
                elseif what == 'alt' then
                    local g = d.checkpoints[tonumber(extra.index) or 0]
                    if g and result.gate then g.alt = gate(result.gate) added = 1 end
                elseif what == 'pitEntry' or what == 'pitExit' then
                    if result.gate then
                        ensurePit(d)[what == 'pitEntry' and 'entry' or 'exit'] = gate(result.gate)
                        added = 1
                    end
                elseif what == 'pitBox' then
                    local pit = ensurePit(d)
                    for _, p in ipairs(result.points or {}) do
                        if #pit.boxes < 8 then
                            pit.boxes[#pit.boxes + 1] = { x = r2(p.x), y = r2(p.y), z = r2(p.z), h = r2((p.h or 0.0) % 360) }
                            added = added + 1
                        end
                    end
                elseif what == 'prop' or what == 'kit' then
                    for _, p in ipairs(result.props or {}) do
                        if #d.props < Config.Tracks.maxProps then
                            d.props[#d.props + 1] = {
                                m = p.m or extra.model, x = r2(p.x), y = r2(p.y), z = r2(p.z), h = r2((p.h or 0.0) % 360),
                                rx = p.rx and r2(p.rx) or nil, ry = p.ry and r2(p.ry) or nil,
                            }
                            added = added + 1
                        end
                    end
                end
            end
            if added == 0 then
                local h = Builder.history
                if #h > 0 then table.remove(h) end
            end
            Builder.busy = false
            if Builder.halted or (Race.current and not Race.current.test) then return end
            show()
        end)
    end)
end

local function here(what)
    local d = Builder.draft
    if not d then return end
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    local entity = veh ~= 0 and veh or ped
    local c = GetEntityCoords(entity)
    local p = { x = c.x, y = c.y, z = ground(c.x, c.y, c.z), h = GetEntityHeading(entity) }
    push()
    if what == 'grid' then
        local max = d.type == 'drag' and 2 or Config.Tracks.maxGrid
        if #d.grid < max then d.grid[#d.grid + 1] = slot(p) end
    elseif what == 'start' or what == 'finish' then
        d[what] = gate(p, d[what] and d[what].w)
    elseif what == 'checkpoint' then
        if #d.checkpoints < Config.Tracks.maxCheckpoints then
            local last = d.checkpoints[#d.checkpoints]
            d.checkpoints[#d.checkpoints + 1] = gate(p, last and last.w)
        end
    elseif what == 'pitBox' and d.type == 'circuit' then
        local pit = ensurePit(d)
        if #pit.boxes < 8 then pit.boxes[#pit.boxes + 1] = { x = r2(p.x), y = r2(p.y), z = r2(p.z), h = r2(p.h % 360) } end
    end
end

local function headingOf(ax, ay, bx, by)
    return math.deg(math.atan(-(bx - ax), by - ay)) % 360.0
end

local function rightOf(h)
    local fx, fy = Track.Forward(h)
    return fy, -fx
end

local function indexList(list, max)
    local out, seen = {}, {}
    for _, v in ipairs(type(list) == 'table' and list or {}) do
        local i = tonumber(v)
        if i and i >= 1 and i <= max and not seen[i] then
            seen[i] = true
            out[#out + 1] = math.floor(i)
        end
    end
    table.sort(out)
    return out
end

RegisterNUICallback('builderNew', function(data, cb)
    Builder.draft = blank(data and data.type)
    Builder.history, Builder.future = {}, {}
    Props.ClearPreview()
    reply(cb)
end)

RegisterNUICallback('builderLoad', function(data, cb)
    local result = lib.callback.await('XS-Racing:server:builderTrack', false, data and data.id)
    if not result or not result.ok then return cb({ ok = false, error = result and result.error or Text('err_failed') }) end
    Builder.draft = normalize(result.draft)
    Builder.history, Builder.future = {}, {}
    Props.Preview(Builder.draft.props)
    reply(cb)
end)

RegisterNUICallback('builderField', function(data, cb)
    local d = Builder.draft
    if not d or type(data) ~= 'table' then return cb(false) end
    local key, value = data.key, data.value
    push()
    if key == 'name' then
        d.name = Util.Clean(value, 48)
    elseif key == 'description' then
        d.description = Util.Clean(value, 160)
    elseif key == 'type' and Track.TYPES[value] then
        d.type = value
        if value == 'drag' then
            while #d.grid > 2 do table.remove(d.grid) end
            d.checkpoints, d.start, d.pit = {}, nil, nil
        elseif value == 'circuit' then
            d.finish = nil
        else
            d.pit = nil
        end
    elseif key == 'laps' then
        d.laps = math.floor(Util.Clamp(value, 1, Config.Race.maxLaps))
    elseif key == 'class' then
        d.class = CarClass.Pick(value)
    elseif key == 'tags' and type(value) == 'table' then
        local out = {}
        for _, tag in ipairs(value) do
            if #out < Config.Discover.maxTags and Util.Has(Config.Discover.tags, tag) and not Util.Has(out, tag) then out[#out + 1] = tag end
        end
        d.tags = out
    elseif key == 'noRemix' then
        d.noRemix = value == true or nil
    elseif key == 'limit' and d.pit then
        d.pit.limit = math.floor(Util.Clamp(value, 20, 160))
    elseif key == 'kind' and Builder.staff then
        d.kind = value == 'official' and 'official' or 'street'
    elseif key == 'verified' and Builder.staff then
        d.verified = value == true
    end
    reply(cb)
end)

RegisterNUICallback('builderPlace', function(data, cb)
    cb(true)
    if data and data.what then place(data.what, data) end
end)

RegisterNUICallback('builderHere', function(data, cb)
    if data and data.what then here(data.what) end
    reply(cb)
end)

RegisterNUICallback('builderRemove', function(data, cb)
    local d = Builder.draft
    if d and type(data) == 'table' then
        push()
        removeRef(data)
        if data.group == 'props' then Props.Preview(d.props) end
    end
    reply(cb)
end)

RegisterNUICallback('builderMove', function(data, cb)
    local d = Builder.draft
    if d and data and (data.group == 'checkpoints' or data.group == 'grid') then
        local list, i = d[data.group], tonumber(data.index)
        local j = i and i + (data.dir == 'up' and -1 or 1)
        if i and list[i] and list[j] then
            push()
            list[i], list[j] = list[j], list[i]
        end
    end
    reply(cb)
end)

RegisterNUICallback('builderWidth', function(data, cb)
    local g, kind = resolve(data)
    if g and kind == 'gate' then
        push()
        g.w = r2(Util.Clamp((g.w or Config.Tracks.width.default) + (tonumber(data.delta) or 0), Config.Tracks.width.min, Config.Tracks.width.max))
    end
    reply(cb)
end)

RegisterNUICallback('builderSet', function(data, cb)
    local item, kind = resolve(data)
    if not item or type(data) ~= 'table' then return reply(cb) end
    local key, value = data.key, tonumber(data.value)
    if key == 'g' then
        if kind ~= 'prop' then return reply(cb) end
        push()
        item.g = data.value == true and 1 or nil
        Props.Preview(Builder.draft.props)
        return reply(cb)
    end
    if not value then return reply(cb) end
    push()
    if key == 'x' then item.x = r2(Util.Clamp(value, -6000, 6000))
    elseif key == 'y' then item.y = r2(Util.Clamp(value, -6000, 9000))
    elseif key == 'z' then item.z = r2(Util.Clamp(value, -300, 2500))
    elseif key == 'h' then
        if kind == 'slot' then item.w = r2(value % 360) else item.h = r2(value % 360) end
    elseif key == 'w' and kind == 'gate' then item.w = r2(Util.Clamp(value, Config.Tracks.width.min, Config.Tracks.width.max))
    elseif (key == 'rx' or key == 'ry') and kind == 'prop' then
        value = Util.Clamp(value, -89, 89)
        item[key] = math.abs(value) > 0.01 and r2(value) or nil
    end
    if kind == 'prop' then Props.Preview(Builder.draft.props) end
    reply(cb)
end)

RegisterNUICallback('builderNudge', function(data, cb)
    local d = Builder.draft
    if not d or type(data) ~= 'table' or type(data.refs) ~= 'table' then return reply(cb) end
    local dx, dy, dz, dh = tonumber(data.dx) or 0.0, tonumber(data.dy) or 0.0, tonumber(data.dz) or 0.0, tonumber(data.dh) or 0.0
    push()
    local props = false
    for _, ref in ipairs(data.refs) do
        local item, kind = resolve(ref)
        if item then
            item.x, item.y, item.z = r2(item.x + dx), r2(item.y + dy), r2(item.z + dz)
            if dh ~= 0.0 then
                if kind == 'slot' then item.w = r2(((item.w or 0.0) + dh) % 360) else item.h = r2(((item.h or 0.0) + dh) % 360) end
            end
            if kind == 'prop' then props = true end
        end
    end
    if props then Props.Preview(d.props) end
    reply(cb)
end)

RegisterNUICallback('builderDuplicate', function(data, cb)
    local d = Builder.draft
    if not d then return reply(cb) end
    local list = indexList(data and data.indexes, #d.props)
    if #d.props + #list > Config.Tracks.maxProps then return reply(cb, { error = Text('builder_full') }) end
    push()
    local fresh = {}
    for _, i in ipairs(list) do
        local p = Util.Copy(d.props[i])
        local rx, ry = rightOf(p.h or 0.0)
        p.x, p.y = r2(p.x + rx * 3.0), r2(p.y + ry * 3.0)
        d.props[#d.props + 1] = p
        fresh[#fresh + 1] = #d.props
    end
    Props.Preview(d.props)
    reply(cb, { select = fresh })
end)

local function nearestSegment(path, p)
    local best, bestD
    for i = 2, #path do
        local a, b = path[i - 1], path[i]
        local dx, dy = b.x - a.x, b.y - a.y
        local len = dx * dx + dy * dy
        if len > 0.01 then
            local t = Util.Clamp(((p.x - a.x) * dx + (p.y - a.y) * dy) / len, 0.0, 1.0)
            local cx, cy = a.x + dx * t, a.y + dy * t
            local dist = (p.x - cx) ^ 2 + (p.y - cy) ^ 2
            if not bestD or dist < bestD then best, bestD = { a = a, b = b }, dist end
        end
    end
    return best
end

RegisterNUICallback('builderMirror', function(data, cb)
    local d = Builder.draft
    if not d then return reply(cb) end
    local list = indexList(data and data.indexes, #d.props)
    local path = Track.Path(shape(d))
    if #path < 2 then return reply(cb, { error = Text('err_mirror_route') }) end
    if #d.props + #list > Config.Tracks.maxProps then return reply(cb, { error = Text('builder_full') }) end
    push()
    local fresh = {}
    for _, i in ipairs(list) do
        local p = Util.Copy(d.props[i])
        local seg = nearestSegment(path, p)
        if seg then
            local dx, dy = seg.b.x - seg.a.x, seg.b.y - seg.a.y
            local len = math.sqrt(dx * dx + dy * dy)
            local ux, uy = dx / len, dy / len
            local vx, vy = p.x - seg.a.x, p.y - seg.a.y
            local along = vx * ux + vy * uy
            local px, py = seg.a.x + ux * along, seg.a.y + uy * along
            p.x, p.y = r2(2 * px - p.x), r2(2 * py - p.y)
            local theta = headingOf(seg.a.x, seg.a.y, seg.b.x, seg.b.y)
            p.h = r2((2 * theta - (p.h or 0.0)) % 360)
            if p.ry then p.ry = -p.ry end
            d.props[#d.props + 1] = p
            fresh[#fresh + 1] = #d.props
        end
    end
    Props.Preview(d.props)
    reply(cb, { select = fresh })
end)

RegisterNUICallback('builderRotate', function(data, cb)
    local d = Builder.draft
    if not d then return reply(cb) end
    local list = indexList(data and data.indexes, #d.props)
    local deg = tonumber(data and data.degrees) or 0.0
    if #list == 0 or deg == 0.0 then return reply(cb) end
    push()
    local cx, cy = 0.0, 0.0
    for _, i in ipairs(list) do cx, cy = cx + d.props[i].x, cy + d.props[i].y end
    cx, cy = cx / #list, cy / #list
    local r = math.rad(deg)
    local cs, sn = math.cos(r), math.sin(r)
    for _, i in ipairs(list) do
        local p = d.props[i]
        local x, y = p.x - cx, p.y - cy
        p.x, p.y = r2(cx + x * cs - y * sn), r2(cy + x * sn + y * cs)
        p.h = r2(((p.h or 0.0) + deg) % 360)
    end
    Props.Preview(d.props)
    reply(cb)
end)

RegisterNUICallback('builderDeleteMany', function(data, cb)
    local d = Builder.draft
    if not d then return reply(cb) end
    local list = indexList(data and data.indexes, #d.props)
    if #list == 0 then return reply(cb) end
    push()
    for k = #list, 1, -1 do table.remove(d.props, list[k]) end
    Props.Preview(d.props)
    reply(cb)
end)

RegisterNUICallback('builderReverse', function(_, cb)
    local d = Builder.draft
    if not d or d.type == 'drag' or #d.checkpoints < 2 then return reply(cb) end
    push()
    local flipped = {}
    for i = #d.checkpoints, 1, -1 do
        local g = d.checkpoints[i]
        g.h = r2((g.h + 180) % 360)
        if g.alt then g.alt.h = r2((g.alt.h + 180) % 360) end
        flipped[#flipped + 1] = g
    end
    d.checkpoints = flipped
    local note
    if d.type == 'circuit' and d.start then
        local s = d.start
        local fx, fy = Track.Forward(s.h)
        for _, slotted in ipairs(d.grid) do
            local along = (slotted.x - s.x) * fx + (slotted.y - s.y) * fy
            slotted.x, slotted.y = r2(slotted.x - 2 * along * fx), r2(slotted.y - 2 * along * fy)
            slotted.w = r2(((slotted.w or 0.0) + 180) % 360)
        end
        s.h = r2((s.h + 180) % 360)
        if d.pit then d.pit = nil note = Text('builder_reverse_pit') end
    else
        if d.start and d.finish then
            d.start, d.finish = d.finish, d.start
            d.start.h, d.finish.h = r2((d.start.h + 180) % 360), r2((d.finish.h + 180) % 360)
        end
        note = Text('builder_reverse_grid')
    end
    reply(cb, { note = note })
end)

RegisterNUICallback('builderAutoGrid', function(data, cb)
    local d = Builder.draft
    if not d then return reply(cb) end
    local anchor = d.start
    if not anchor and d.grid[1] then anchor = { x = d.grid[1].x, y = d.grid[1].y, z = d.grid[1].z, h = d.grid[1].w or 0.0 } end
    if not anchor then return reply(cb, { error = Text('err_grid_anchor') }) end
    local max = d.type == 'drag' and 2 or Config.Tracks.maxGrid
    local count = math.floor(Util.Clamp(data and data.count or 8, 1, max))
    local spacing = Util.Clamp(data and data.spacing or 8.0, 5.0, 20.0)
    local gap = Util.Clamp(data and data.gap or 5.0, 3.0, 12.0)
    push()
    local fx, fy = Track.Forward(anchor.h)
    local rx, ry = fy, -fx
    local slots = {}
    for k = 0, count - 1 do
        local side = (k % 2 == 0) and -1 or 1
        local back = (d.start and 6.0 or 0.0) + k * (spacing / 2)
        if d.type == 'drag' then back = d.start and 6.0 or 0.0 end
        local x = anchor.x - fx * back + rx * side * gap / 2
        local y = anchor.y - fy * back + ry * side * gap / 2
        slots[#slots + 1] = { x = r2(x), y = r2(y), z = r2(groundNear(x, y, anchor.z)), w = r2(anchor.h % 360) }
    end
    d.grid = slots
    reply(cb)
end)

RegisterNUICallback('builderAutoLay', function(data, cb)
    local d = Builder.draft
    if not d or type(data) ~= 'table' or not PALETTE[data.model] then return reply(cb, { error = Text('err_bad_data') }) end
    local path = Track.Path(shape(d))
    if #path < 2 then return reply(cb, { error = Text('err_mirror_route') }) end
    local spacing = Util.Clamp(data.spacing or Config.Studio.layDefaults.spacing, 1.0, 50.0)
    local offset = Util.Clamp(data.offset or Config.Studio.layDefaults.offset, -10.0, 30.0)
    local turnBy = tonumber(data.turn) or Config.Studio.layDefaults.turn
    local from = math.floor(Util.Clamp(data.from or 1, 1, #path - 1))
    local to = math.floor(Util.Clamp(data.to or (#path - 1), from, #path - 1))
    local sides = data.side == 'left' and { -1 } or (data.side == 'right' and { 1 } or { -1, 1 })
    local function widthOf(p) return p.h and (p.w or Config.Tracks.width.default) or Config.Tracks.width.default end
    push()
    local fresh, full = {}, false
    for i = from, to do
        local a, b = path[i], path[i + 1]
        local h = headingOf(a.x, a.y, b.x, b.y)
        local rx, ry = rightOf(h)
        local oa, ob = widthOf(a) / 2 + offset, widthOf(b) / 2 + offset
        for _, side in ipairs(sides) do
            local ax, ay = a.x + rx * side * oa, a.y + ry * side * oa
            local bx, by = b.x + rx * side * ob, b.y + ry * side * ob
            local len = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
            local n = math.max(1, math.floor(len / spacing))
            for k = 0, n - 1 do
                if #d.props >= Config.Tracks.maxProps then full = true break end
                local t = k / n
                d.props[#d.props + 1] = {
                    m = data.model, x = r2(ax + (bx - ax) * t), y = r2(ay + (by - ay) * t), z = r2((a.z or 0.0) + ((b.z or 0.0) - (a.z or 0.0)) * t),
                    h = r2((h + turnBy + (side < 0 and 180 or 0)) % 360), g = 1,
                }
                fresh[#fresh + 1] = #d.props
            end
        end
    end
    Props.Preview(d.props)
    reply(cb, { select = fresh, added = #fresh, full = full or nil })
end)

RegisterNUICallback('builderSnapRoad', function(data, cb)
    local d = Builder.draft
    if not d then return reply(cb) end
    local targets = {}
    if data and data.all then
        for i in ipairs(d.checkpoints) do targets[#targets + 1] = d.checkpoints[i] end
        if d.start then targets[#targets + 1] = d.start end
        if d.finish then targets[#targets + 1] = d.finish end
    else
        for _, ref in ipairs(type(data and data.refs) == 'table' and data.refs or {}) do
            local g, kind = resolve(ref)
            if g and kind == 'gate' then targets[#targets + 1] = g end
        end
    end
    push()
    local snapped, missed = 0, 0
    for _, g in ipairs(targets) do
        local found, pos, roadHeading = GetClosestVehicleNodeWithHeading(g.x + 0.0, g.y + 0.0, g.z + 0.0, 1, 3.0, 0)
        if (found == true or found == 1) and pos and #(vector3(pos.x, pos.y, pos.z) - vector3(g.x + 0.0, g.y + 0.0, g.z + 0.0)) <= Config.Studio.roadSnap then
            local h1, h2 = roadHeading % 360, (roadHeading + 180) % 360
            local diff = function(a) return math.abs(((a - g.h + 540) % 360) - 180) end
            g.x, g.y, g.z = r2(pos.x), r2(pos.y), r2(pos.z)
            g.h = r2(diff(h1) <= diff(h2) and h1 or h2)
            snapped = snapped + 1
        else
            missed = missed + 1
        end
    end
    if snapped == 0 then
        local h = Builder.history
        if #h > 0 then table.remove(h) end
    end
    reply(cb, { snapped = snapped, missed = missed })
end)

RegisterNUICallback('builderUndo', function(_, cb)
    local h = Builder.history
    if #h > 0 and Builder.draft then
        Builder.future[#Builder.future + 1] = json.encode(Builder.draft)
        restore(table.remove(h))
    end
    reply(cb)
end)

RegisterNUICallback('builderRedo', function(_, cb)
    local f = Builder.future
    if #f > 0 and Builder.draft then
        Builder.history[#Builder.history + 1] = json.encode(Builder.draft)
        restore(table.remove(f))
    end
    reply(cb)
end)

RegisterNUICallback('builderSave', function(data, cb)
    local d = Builder.draft
    if not d then return cb({ ok = false, error = Text('err_bad_data') }) end
    local published = d.published == true
    if type(data) == 'table' and data.published ~= nil then published = data.published == true end
    local result = lib.callback.await('XS-Racing:server:builderSave', false, { id = d.id, kind = d.kind, verified = d.verified, published = published, data = d })
    if result and result.ok then
        d.id = result.id
        d.published = result.published
        Builder.tracks = result.tracks or Builder.tracks
        if (result.dropped or 0) > 0 then
            Framework.Notify(Text('builder_props_far', { count = result.dropped, reach = math.floor(Config.Tracks.propReach) }), 'inform')
        end
    end
    cb(result or { ok = false, error = Text('err_failed') })
end)

RegisterNUICallback('builderDelete', function(_, cb)
    local d = Builder.draft
    if not d or not d.id then
        Builder.draft = nil
        Props.ClearPreview()
        return cb({ ok = true, tracks = Builder.tracks })
    end
    local result = lib.callback.await('XS-Racing:server:builderDelete', false, d.id)
    if result and result.ok then
        Builder.draft = nil
        Builder.tracks = result.tracks or Builder.tracks
        Props.ClearPreview()
    end
    cb(result or { ok = false, error = Text('err_failed') })
end)

RegisterNUICallback('builderDiscard', function(_, cb)
    Builder.draft = nil
    Builder.history, Builder.future = {}, {}
    Props.ClearPreview()
    cb(true)
end)

RegisterNUICallback('builderGoto', function(data, cb)
    if data and tonumber(data.x) and tonumber(data.y) and tonumber(data.z) then
        if Builder.staff then
            local ped = PlayerPedId()
            local veh = GetVehiclePedIsIn(ped, false)
            SetEntityCoords(veh ~= 0 and veh or ped, tonumber(data.x) + 0.0, tonumber(data.y) + 0.0, tonumber(data.z) + 1.0, false, false, false, false)
        else
            SetNewWaypoint(tonumber(data.x) + 0.0, tonumber(data.y) + 0.0)
            Framework.Notify(Text('gps_set'), 'inform')
        end
    end
    cb(true)
end)

local editCache

local function editItems()
    if editCache then return editCache end
    local d = Builder.draft
    local items = {}
    for i, p in ipairs(d.props) do
        items[#items + 1] = { p = p, ref = p, prop = true, removable = true, group = 'props', index = i, entity = Props.PreviewEntity(i) }
    end
    for i, s in ipairs(d.grid) do items[#items + 1] = { p = s, ref = s, slot = true, removable = true, group = 'grid', index = i } end
    for i, g in ipairs(d.checkpoints) do
        items[#items + 1] = { p = g, ref = g, gate = true, removable = true, group = 'checkpoints', index = i }
        if g.alt then items[#items + 1] = { p = g.alt, ref = g.alt, gate = true, removable = true, group = 'alt', index = i } end
    end
    for _, key in ipairs({ 'start', 'finish' }) do
        if d[key] then items[#items + 1] = { p = d[key], ref = d[key], gate = true, removable = true, group = key } end
    end
    if d.pit then
        if d.pit.entry then items[#items + 1] = { p = d.pit.entry, ref = d.pit.entry, gate = true, removable = true, group = 'pitEntry' } end
        if d.pit.exit then items[#items + 1] = { p = d.pit.exit, ref = d.pit.exit, gate = true, removable = true, group = 'pitExit' } end
        for i, b in ipairs(d.pit.boxes) do items[#items + 1] = { p = b, ref = b, removable = true, group = 'pitBoxes', index = i } end
    end
    editCache = items
    return items
end

RegisterNUICallback('builderEdit', function(_, cb)
    local d = Builder.draft
    if not d then return cb(false) end
    cb(true)
    Builder.busy = true
    UI.Hide()
    Props.Preview(d.props)
    editCache = nil
    Placement.Edit({
        label = Text('edit_title'),
        items = editItems,
        before = push,
        moved = function(item, ref)
            for _, key in ipairs({ 'x', 'y', 'z', 'h', 'w', 'rx', 'ry' }) do
                if ref[key] then ref[key] = r2(ref[key]) end
            end
            if item.slot and ref.w then ref.w = r2(ref.w % 360) end
            if ref.h then ref.h = r2(ref.h % 360) end
        end,
        remove = function(item)
            removeRef({ group = item.group, index = item.index })
            if item.prop then Props.Preview(d.props) end
            editCache = nil
        end,
        duplicate = function(item)
            if #d.props >= Config.Tracks.maxProps then return nil end
            local p = Util.Copy(item.ref)
            d.props[#d.props + 1] = p
            Props.Preview(d.props)
            editCache = nil
            local index = #d.props
            return { p = p, ref = p, prop = true, removable = true, group = 'props', index = index, entity = Props.PreviewEntity(index) }
        end,
    }, function()
        CreateThread(function()
            editCache = nil
            Builder.busy = false
            if Builder.halted or (Race.current and not Race.current.test) then return end
            show()
        end)
    end)
end)

RegisterNUICallback('builderCover', function(_, cb)
    local d = Builder.draft
    if not d or not d.id then return cb({ ok = false, error = Text('err_cover_save') }) end
    if not Config.Discover.covers then return cb({ ok = false, error = Text('err_no_access') }) end
    if GetResourceState('screenshot-basic') ~= 'started' then return cb({ ok = false, error = Text('err_snap_missing') }) end
    cb({ ok = true })
    Builder.busy = true
    UI.Hide()
    Placement.Frame(function(result)
        CreateThread(function()
            Builder.busy = false
            if Builder.halted then return end
            show()
            if result and result.image then UI.Send('builder:cover', { image = result.image }) end
        end)
    end)
end)

RegisterNUICallback('builderCoverSave', function(data, cb)
    local d = Builder.draft
    if not d or not d.id or type(data) ~= 'table' then return cb({ ok = false, error = Text('err_bad_data') }) end
    local result = lib.callback.await('XS-Racing:server:hubCover', false, d.id, data.image)
    if result and result.ok then d.cover = result.cover end
    cb(result or { ok = false, error = Text('err_failed') })
end)

RegisterNUICallback('builderTest', function(_, cb)
    local d = Builder.draft
    if not d then return cb({ ok = false, error = Text('err_bad_data') }) end
    if Race.current then return cb({ ok = false, error = Text('err_in_race') }) end
    local problems = Track.Problems(shape(d))
    if #problems > 0 then return cb({ ok = false, error = Text('err_track_' .. problems[1]) }) end
    if not Builder.staff and Vehicle.Current() == 0 then return cb({ ok = false, error = Text('err_test_car') }) end
    cb({ ok = true })
    Builder.busy = true
    UI.Hide()
    local s = d.grid[1]
    local ped = PlayerPedId()
    local veh = Vehicle.Current()
    if veh == 0 then
        local hash = joaat(Config.Builder.testVehicle)
        if Util.LoadModel(hash, 8000) then
            veh = CreateVehicle(hash, s.x + 0.0, s.y + 0.0, s.z + 0.5, (s.w or 0.0) + 0.0, true, true)
            SetPedIntoVehicle(ped, veh, -1)
            SetModelAsNoLongerNeeded(hash)
            Builder.testCar = veh
            local timeout = GetGameTimer() + 2000
            while not NetworkGetEntityIsNetworked(veh) and GetGameTimer() < timeout do Wait(0) end
            Keys.Give(veh)
            TriggerServerEvent('XS-Racing:server:testKeys', NetworkGetNetworkIdFromEntity(veh))
        end
    end
    local drag = d.type == 'drag'
    Race.Begin({
        id = 'test', type = d.type, name = #d.name > 0 and d.name or Text('test_run'),
        track = { type = d.type, start = d.start, finish = d.finish, checkpoints = d.checkpoints, grid = d.grid, pit = d.pit },
        laps = 1, slot = 1, ghost = 'off', roster = {}, goIn = drag and (Config.Drag.stage * 1000 + 1500 + 1500) or 3500,
        lead = drag and Config.Drag.stage * 1000 or 3000, amber = drag and 1500 or 0,
    }, { test = true })
end)

CreateThread(function()
    while true do
        local d = Builder.draft
        if d and (UI.app == 'builder' or Placement.active) then
            local pos = GetEntityCoords(PlayerPedId())
            local path = Track.Path(shape(d))
            for i = 2, #path do
                local a, b = path[i - 1], path[i]
                if #(pos - vector3(a.x + 0.0, a.y + 0.0, a.z + 0.0)) < 400.0 then
                    DrawLine(a.x + 0.0, a.y + 0.0, a.z + 0.4, b.x + 0.0, b.y + 0.0, b.z + 0.4, 255, 186, 32, 160)
                end
            end
            for _, g in ipairs(d.checkpoints) do
                if #(pos - vector3(g.x + 0.0, g.y + 0.0, g.z + 0.0)) < 300.0 then
                    Placement.DrawGate(vector3(g.x + 0.0, g.y + 0.0, g.z + 0.0), g.h + 0.0, g.w + 0.0, 255, 186, 32, 200)
                    if g.alt then Placement.DrawGate(vector3(g.alt.x + 0.0, g.alt.y + 0.0, g.alt.z + 0.0), g.alt.h + 0.0, g.alt.w + 0.0, 120, 220, 255, 200) end
                end
            end
            for _, key in ipairs({ 'start', 'finish' }) do
                local g = d[key]
                if g then Placement.DrawGate(vector3(g.x + 0.0, g.y + 0.0, g.z + 0.0), g.h + 0.0, g.w + 0.0, 255, 255, 255, 220) end
            end
            if d.pit then
                for _, key in ipairs({ 'entry', 'exit' }) do
                    local g = d.pit[key]
                    if g then Placement.DrawGate(vector3(g.x + 0.0, g.y + 0.0, g.z + 0.0), g.h + 0.0, g.w + 0.0, 255, 120, 60, 220) end
                end
                for _, b in ipairs(d.pit.boxes or {}) do
                    DrawMarker(1, b.x + 0.0, b.y + 0.0, b.z - 0.9, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 4.0, 4.0, 0.6, 255, 120, 60, 110, false, false, 2, false, nil, nil, false)
                end
            end
            for _, s in ipairs(d.grid) do
                DrawMarker(36, s.x + 0.0, s.y + 0.0, s.z + 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, (s.w or 0.0) + 0.0, 1.2, 1.2, 1.2, 90, 170, 255, 170, false, false, 2, false, nil, nil, false)
            end
            Wait(0)
        else
            Wait(500)
        end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if Builder.testCar and DoesEntityExist(Builder.testCar) then DeleteEntity(Builder.testCar) end
end)
