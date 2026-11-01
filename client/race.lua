Race = { current = nil, standings = {} }

local markers, blips, ghosted = {}, {}, {}

local function shapeOf(track)
    return {
        type = track.type, start = track.start, finish = track.finish,
        checkpoints = track.checkpoints or {}, grid = track.grid or {}, pit = track.pit,
    }
end

local function clearMarkers()
    for _, cp in ipairs(markers) do DeleteCheckpoint(cp) end
    markers = {}
    for _, b in ipairs(blips) do
        if DoesBlipExist(b) then RemoveBlip(b) end
    end
    blips = {}
end

local function kindType(step)
    if step.kind == 'finish' then return Config.Checkpoints.finish end
    if step.kind == 'lap' then return Config.Checkpoints.lap end
    return Config.Checkpoints.normal
end

local function blipAt(g, cfg, scale, number, route)
    local b = AddBlipForCoord(g.x + 0.0, g.y + 0.0, g.z + 0.0)
    SetBlipSprite(b, cfg.sprite)
    SetBlipColour(b, cfg.colour)
    SetBlipScale(b, scale + 0.0)
    if number then ShowNumberOnBlip(b, number) end
    if route then
        SetBlipRoute(b, true)
        SetBlipRouteColour(b, cfg.colour)
    end
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(Text('blip_checkpoint'))
    EndTextCommandSetBlipName(b)
    blips[#blips + 1] = b
end

local function markerAt(g, step, point, colour, height)
    local w = (g.w or 12.0) + 0.0
    local cp = CreateCheckpoint(kindType(step), g.x + 0.0, g.y + 0.0, g.z + 0.0, point.x + 0.0, point.y + 0.0, point.z + 0.0,
        w, colour[1], colour[2], colour[3], colour[4], 0)
    SetCheckpointCylinderHeight(cp, height + 0.0, height + 0.0, w / 2)
    local icon = Config.Checkpoints.icon
    SetCheckpointRgba2(cp, icon[1], icon[2], icon[3], icon[4])
    markers[#markers + 1] = cp
end

local function marker(step, after, colour, height)
    local point = after and after.g or step.g
    markerAt(step.g, step, point, colour, height)
    if step.g.alt then markerAt(step.g.alt, step, point, colour, height) end
end

function Race.DrawMarkers(r)
    clearMarkers()
    local step = r.route[r.next]
    if not step then return end
    local after, later = r.route[r.next + 1], r.route[r.next + 2]
    marker(step, after, Config.Checkpoints.colour, Config.Checkpoints.height)
    if after then marker(after, later, Config.Checkpoints.nextColour, Config.Checkpoints.height * 0.6) end
    local cfg = step.kind == 'finish' and Config.Blips.finish or Config.Blips.checkpoint
    blipAt(step.g, cfg, cfg.scale, step.kind ~= 'finish' and r.next or nil, true)
    if step.g.alt then blipAt(step.g.alt, cfg, cfg.scale * 0.85, step.kind ~= 'finish' and r.next or nil, false) end
    if after then
        local cfg2 = after.kind == 'finish' and Config.Blips.finish or Config.Blips.checkpoint
        blipAt(after.g, cfg2, cfg2.scale * 0.7, after.kind ~= 'finish' and (r.next + 1) or nil, false)
    end
end

local function setGhost(r, on, mine)
    for _, entry in ipairs(r.roster or {}) do
        if entry.src ~= r.me then
            local player = GetPlayerFromServerId(entry.src)
            if player ~= -1 then
                local veh = GetVehiclePedIsIn(GetPlayerPed(player), false)
                if veh ~= 0 then
                    if on then
                        if mine ~= 0 then
                            SetEntityNoCollisionEntity(mine, veh, true)
                            SetEntityNoCollisionEntity(veh, mine, true)
                        end
                        SetEntityAlpha(veh, 150, false)
                        ghosted[veh] = true
                    elseif ghosted[veh] then
                        ResetEntityAlpha(veh)
                        ghosted[veh] = nil
                    end
                end
            end
        end
    end
    if not on then
        for veh in pairs(ghosted) do
            if DoesEntityExist(veh) then ResetEntityAlpha(veh) end
        end
        ghosted = {}
    end
end

local function ghosting(r, now)
    if r.ghost == 'off' or r.type == 'drag' then return false end
    if r.ghost == 'race' then return true end
    if r.type == 'circuit' then return r.lapsDone == 0 end
    return now - r.goAt < (r.ghostSeconds or 30) * 1000
end

local function snap(r)
    local veh = Vehicle.Current()
    local slot = r.track.grid and r.track.grid[r.slot or 1]
    if veh ~= 0 and slot and (Config.Race.snapToGrid or r.type == 'drag') then
        local pos = GetEntityCoords(veh)
        if #(pos - vector3(slot.x + 0.0, slot.y + 0.0, slot.z + 0.0)) < Config.Race.startRange + 15.0 then
            SetEntityCoords(veh, slot.x + 0.0, slot.y + 0.0, slot.z + 0.5, false, false, false, false)
            SetEntityHeading(veh, (slot.w or 0.0) + 0.0)
            SetVehicleOnGroundProperly(veh)
            SetVehicleForwardSpeed(veh, 0.0)
        end
    end
    if veh ~= 0 then FreezeEntityPosition(veh, true) end
    r.frozen = veh
end

function Race.Unfreeze(r)
    if r.frozen and r.frozen ~= 0 and DoesEntityExist(r.frozen) then FreezeEntityPosition(r.frozen, false) end
    r.frozen = nil
end

local function pitLimit(r, on)
    local veh = Vehicle.Current()
    if veh == 0 then return end
    if on then
        SetVehicleMaxSpeed(veh, ((r.shape.pit and r.shape.pit.limit) or 60) / 3.6)
    else
        SetVehicleMaxSpeed(veh, 0.0)
    end
    r.pitLimited = on and veh or nil
end

function Race.Stop()
    local r = Race.current
    Race.current = nil
    Race.standings = {}
    clearMarkers()
    if r then
        setGhost(r, false, 0)
        Race.Unfreeze(r)
        if r.pitLimited and DoesEntityExist(r.pitLimited) then SetVehicleMaxSpeed(r.pitLimited, 0.0) end
    end
    Hud.Hide()
end

function Race.Abort(r)
    if Race.current == r then Race.Stop() end
    if r.test and not r.practice then Builder.Reopen() end
end

local function repair(veh)
    SetVehicleFixed(veh)
    SetVehicleDeformationFixed(veh)
    SetVehicleEngineHealth(veh, 1000.0)
    SetVehicleBodyHealth(veh, 1000.0)
    SetVehiclePetrolTankHealth(veh, 1000.0)
    SetVehicleDirtLevel(veh, 0.0)
    for i = 0, 7 do SetVehicleTyreFixed(veh, i) end
end

local function pitLane(r, prev, pos, veh, now)
    local pit = r.shape.pit
    if not pit or not prev or veh == 0 then return end
    if not r.inPit and pit.entry and Track.Crossed(pit.entry, prev.x, prev.y, pos.x, pos.y, 1.0) then
        r.inPit, r.pitStop = true, nil
        pitLimit(r, true)
        Hud.Notice(Text('notice_pit_in', { limit = pit.limit or 60 }))
    elseif r.inPit and pit.exit and Track.Crossed(pit.exit, prev.x, prev.y, pos.x, pos.y, 1.0) then
        r.inPit, r.pitStop = false, nil
        pitLimit(r, false)
    end
    if not r.inPit then return end
    for _, b in ipairs(pit.boxes or {}) do
        DrawMarker(1, b.x + 0.0, b.y + 0.0, b.z - 0.9, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 4.0, 4.0, 0.6, 255, 186, 32, 120, false, false, 2, false, nil, nil, false)
    end
    local box
    for _, b in ipairs(pit.boxes or {}) do
        if (pos.x - b.x) ^ 2 + (pos.y - b.y) ^ 2 < 9.0 then box = b break end
    end
    if box and GetEntitySpeed(veh) < 0.5 then
        r.pitStop = r.pitStop or now
        if not r.pitDone and now - r.pitStop >= (Config.Race.pitSeconds or 3) * 1000 then
            repair(veh)
            r.pitDone = true
            PlaySoundFrontend(-1, 'PICK_UP', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
            Hud.Notice(Text('notice_pit_done'))
        end
    else
        r.pitStop = nil
        if not box then r.pitDone = false end
    end
end

function Race.Out(r, reason)
    if not r.test then TriggerServerEvent('XS-Racing:server:quit', reason) end
    Race.Abort(r)
    Framework.Notify(Text(reason == 'car' and 'race_out_car' or 'race_quit'), 'error')
end

local function perLap(r)
    if r.type == 'circuit' then return #(r.shape.checkpoints) + 1 end
    return #r.route
end

local function snapshot(r)
    local splits = {}
    for k, v in pairs(r.splits) do splits[k] = v end
    return {
        lapStart = r.lapStart, lapsDone = r.lapsDone, splits = splits, best = r.best,
        bestSplits = r.bestSplits, last = r.last, delta = r.delta,
    }
end

function Race.Pass(r, now)
    local step = r.route[r.next]
    local t = now - r.goAt
    r.history[r.next] = snapshot(r)
    if not r.test then TriggerServerEvent('XS-Racing:server:checkpoint', r.id, r.next, t) end
    PlaySoundFrontend(-1, step.kind == 'finish' and 'FIRST_PLACE' or 'CHECKPOINT_NORMAL', 'HUD_MINI_GAME_SOUNDSET', true)
    local key = r.next - (step.lap - 1) * perLap(r)
    local inLap = t - r.lapStart
    r.splits[key] = inLap
    r.delta = r.bestSplits[key] and (inLap - r.bestSplits[key]) or nil
    if step.kind == 'lap' or step.kind == 'finish' then
        r.last = inLap
        if not r.best or inLap < r.best then
            r.best = inLap
            r.bestSplits = r.splits
        end
        r.splits = {}
        r.lapStart = t
        r.lapsDone = r.lapsDone + 1
    end
    r.next = r.next + 1
    if step.kind == 'finish' then
        r.finished, r.time = true, t
        clearMarkers()
        setGhost(r, false, 0)
        Hud.Finished(r)
        if r.test then Race.TestDone(r) end
        return
    end
    Race.DrawMarkers(r)
end

local function myPosition(r)
    for _, row in ipairs(Race.standings) do
        if row.s == r.me then return row.p, #Race.standings end
    end
    return nil, #r.roster
end
Race.Position = myPosition

function Race.Loop(r)
    Hud.Countdown(r.goAt - GetGameTimer(), Config.Race.countdown)
    while Race.current == r and GetGameTimer() < r.goAt do
        DisableControlAction(0, 75, true)
        Wait(0)
    end
    if Race.current ~= r then return end
    Race.Unfreeze(r)
    Race.DrawMarkers(r)
    Race.Drive(r)
end

function Race.Drive(r)
    if r.driving then return end
    r.driving = true
    Hud.Update(r, GetGameTimer())
    local prev, outSince, ghostOn, lastHud, warned = nil, nil, false, 0, false
    while Race.current == r and not r.finished do
        local now = GetGameTimer()
        local ped = PlayerPedId()
        local veh = GetVehiclePedIsIn(ped, false)
        local pos = veh ~= 0 and GetEntityCoords(veh) or GetEntityCoords(ped)
        if veh == 0 or IsEntityDead(veh) or GetPedInVehicleSeat(veh, -1) ~= ped then
            outSince = outSince or now
            prev = nil
            if not warned then
                warned = true
                Hud.Notice(Text('notice_back_in', { seconds = r.outOfCar }))
            end
            if now - outSince > r.outOfCar * 1000 then
                r.driving = false
                return Race.Out(r, 'car')
            end
        else
            outSince, warned = nil, false
        end
        local want = ghosting(r, now)
        if want then
            setGhost(r, true, veh)
            ghostOn = true
        elseif ghostOn then
            setGhost(r, false, veh)
            ghostOn = false
        end
        local step = r.route[r.next]
        if step and prev and not outSince then
            for _, g in ipairs(step.g.alt and { step.g, step.g.alt } or { step.g }) do
                if math.abs(pos.z - g.z) < 15.0 and (Track.Crossed(g, prev.x, prev.y, pos.x, pos.y, 2.0)
                    or Track.Inside(g, pos.x, pos.y, -((g.w or 12.0) / 2) * 0.4)) then
                    Race.Pass(r, now)
                    break
                end
            end
        end
        if not outSince then pitLane(r, prev, pos, veh, now) end
        if not outSince then prev = pos end
        if now - lastHud > 200 and not r.finished then
            lastHud = now
            Hud.Update(r, now)
        end
        Wait(0)
    end
    r.driving = false
end

function Race.Begin(data, opts)
    opts = opts or {}
    local previous = Race.current
    if previous then Race.Stop() end
    if previous and previous.test and not opts.test then Builder.Halt() end
    if not opts.test then
        Laptop.StartBlip(nil)
        if Placement.active then
            Builder.Halt()
            Placement.Cancel()
        end
        if UI.open then UI.Hide() end
    elseif UI.open and UI.app ~= 'builder' then
        UI.Hide()
    end
    local track = data.track
    local shape = shapeOf(track)
    local r = {
        id = data.id, type = data.type, name = data.name or track.name, track = track, shape = shape,
        laps = data.laps or 1, route = Track.Route(shape, data.laps or 1), origin = Track.Origin(shape), next = 1,
        slot = data.slot or 1, ghost = data.ghost or 'off', ghostSeconds = data.ghostSeconds or 30,
        roster = data.roster or {}, me = GetPlayerServerId(PlayerId()), test = opts.test == true,
        outOfCar = data.outOfCar or Config.Race.outOfCar, lapStart = 0, lapsDone = 0, splits = {}, bestSplits = {}, history = {},
        official = data.official, ranked = data.ranked, lead = data.lead or 0, amber = data.amber or 0,
        practice = opts.practice == true,
    }
    r.goAt = GetGameTimer() + (data.goIn or 5000)
    Race.current = r
    Race.standings = {}
    snap(r)
    if r.type == 'drag' then
        CreateThread(function() Drag.Loop(r) end)
    else
        CreateThread(function() Race.Loop(r) end)
    end
end

function Race.TestDone(r)
    SetTimeout(4000, function()
        if Race.current == r then Race.Stop() end
        if not r.practice then Builder.Reopen() end
    end)
end

RegisterNetEvent('XS-Racing:client:start', function(data)
    if type(data) ~= 'table' or type(data.track) ~= 'table' then return end
    Race.Begin(data)
end)

RegisterNetEvent('XS-Racing:client:positions', function(id, list)
    local r = Race.current
    if not r or r.id ~= id or type(list) ~= 'table' then return end
    Race.standings = list
end)

RegisterNetEvent('XS-Racing:client:resync', function(id, nextIndex, reason)
    local r = Race.current
    nextIndex = tonumber(nextIndex)
    if not r or r.id ~= id or not nextIndex or nextIndex >= r.next then return end
    local saved = r.history[nextIndex]
    if saved then
        r.lapStart, r.lapsDone, r.splits, r.best = saved.lapStart, saved.lapsDone, saved.splits, saved.best
        r.bestSplits, r.last, r.delta = saved.bestSplits, saved.last, saved.delta
    end
    r.next = nextIndex
    r.finished, r.time = false, nil
    Race.DrawMarkers(r)
    Hud.Notice(Text(reason == 'order' and 'notice_order' or 'notice_missed'))
    if not r.driving then CreateThread(function() Race.Drive(r) end) end
end)

RegisterNetEvent('XS-Racing:client:out', function(id)
    local r = Race.current
    if r and r.id == id then Race.Stop() end
end)

RegisterNetEvent('XS-Racing:client:stop', function(id)
    Laptop.StartBlip(nil)
    local r = Race.current
    if r and r.id == id then Race.Stop() end
end)

RegisterNetEvent('XS-Racing:client:results', function(data)
    if type(data) ~= 'table' then return end
    local r = Race.current
    if r and r.id == data.id then Race.Stop() end
    Hud.Results(data)
end)

RegisterCommand('leaverace', function()
    local r = Race.current
    if r then return Race.Out(r, 'quit') end
    local result = lib.callback.await('XS-Racing:server:leave', false)
    if result and result.ok then
        Laptop.StartBlip(nil)
        Framework.Notify(Text('race_left'), 'inform')
    end
end, false)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if Race.current then
        clearMarkers()
        Race.Unfreeze(Race.current)
        setGhost(Race.current, false, 0)
    end
end)
