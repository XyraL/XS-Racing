Placement = { active = false }

local cam, ghost, heading, width, resolve
local mode, label, colour, pinned, snapToGround, existing, from
local multi, placed, preview, previewModel, manual
local axis, pitch, roll, angleSnap, gridSnap, kit, kitPreview

local CONTROLS = {
    confirm = 191, cancel = 194, done = 23,
    forward = 32, back = 33, left = 34, right = 35,
    up = 22, down = 36, fast = 21, slow = 19,
    rotateL = 44, rotateR = 38, snap = 47, pin = 73, undo = 182,
    wider = 241, narrower = 242, axis = 45, angle = 20, grid = 29,
    delete = 178, duplicate = 26,
}

local AXES = { 'yaw', 'pitch', 'roll' }

local function hitOf(result)
    return result == true or result == 1
end

local function camForward()
    local rot = GetCamRot(cam, 2)
    local z, x = math.rad(rot.z), math.rad(rot.x)
    local cosX = math.abs(math.cos(x))
    return vector3(-math.sin(z) * cosX, math.cos(z) * cosX, math.sin(x))
end

local function aimPoint(distance, ignore)
    local from_ = GetCamCoord(cam)
    local to = from_ + (camForward() * distance)
    local ray = StartExpensiveSynchronousShapeTestLosProbe(from_.x, from_.y, from_.z, to.x, to.y, to.z, 1 + 16, ignore or PlayerPedId(), 4)
    local _, hit, coords = GetShapeTestResult(ray)
    if hitOf(hit) then return coords end
    return to
end

local function surfaceUnder(x, y, z)
    local ray = StartExpensiveSynchronousShapeTestLosProbe(x, y, z + 1.5, x, y, z - 8.0, 1 + 16, PlayerPedId(), 4)
    local _, hit, coords = GetShapeTestResult(ray)
    if hitOf(hit) then return coords.z end
    return nil
end

local function onOff(v)
    return v and Text('place_on') or Text('place_off')
end

local function hint(extra)
    local lines = {
        ('**%s**'):format(label),
        Text('place_hint_move'),
        Text('place_hint_aim', { snap = onOff(snapToGround), pin = pinned and Text('place_hint_unpin') or Text('place_hint_pin') }),
    }
    if mode == 'prop' or mode == 'kit' or mode == 'edit' then
        lines[#lines + 1] = Text('place_hint_rotate_axis', { axis = Text('axis_' .. AXES[axis]) })
        lines[#lines + 1] = Text('place_hint_snaps', { angle = onOff(angleSnap), grid = onOff(gridSnap) })
    else
        lines[#lines + 1] = Text('place_hint_rotate')
    end
    if mode == 'gate' then lines[#lines + 1] = Text('place_hint_width', { width = math.floor(width + 0.5) }) end
    if extra then
        for _, line in ipairs(extra) do lines[#lines + 1] = line end
    elseif multi then
        lines[#lines + 1] = Text('place_hint_multi', { count = #placed })
        lines[#lines + 1] = Text('place_hint_finish')
    else
        lines[#lines + 1] = Text('place_hint_single')
    end
    lib.showTextUI(table.concat(lines, '  \n'), { position = 'left-center' })
end

local function headingTo(a, b)
    local dx, dy = b.x - a.x, b.y - a.y
    if dx * dx + dy * dy < 1.0 then return nil end
    return math.deg(math.atan(-dx, dy)) % 360.0
end

local function drawGate(p, h, w, r, g, b, a)
    local fx, fy = Track.Forward(h)
    local rx, ry = fy, -fx
    local half = w / 2
    local lx, ly = p.x - rx * half, p.y - ry * half
    local qx, qy = p.x + rx * half, p.y + ry * half
    DrawLine(lx, ly, p.z, lx, ly, p.z + 3.0, r, g, b, a)
    DrawLine(qx, qy, p.z, qx, qy, p.z + 3.0, r, g, b, a)
    DrawLine(lx, ly, p.z + 0.15, qx, qy, p.z + 0.15, r, g, b, a)
    DrawLine(lx, ly, p.z + 3.0, qx, qy, p.z + 3.0, r, g, b, a)
    DrawLine(p.x, p.y, p.z + 0.2, p.x + fx * 4.0, p.y + fy * 4.0, p.z + 0.2, r, g, b, a)
end
Placement.DrawGate = drawGate

local function kitPoints(origin, h)
    local out = {}
    local fx, fy = Track.Forward(h)
    local rx, ry = fy, -fx
    for _, item in ipairs(kit and kit.items or {}) do
        local x = origin.x + rx * (item.x or 0.0) + fx * (item.y or 0.0)
        local y = origin.y + ry * (item.x or 0.0) + fy * (item.y or 0.0)
        out[#out + 1] = { m = item.m, x = x, y = y, z = origin.z + (item.z or 0.0), h = (h + (item.h or 0.0)) % 360.0 }
    end
    return out
end

local function draw()
    local r, g, b = colour[1], colour[2], colour[3]
    for _, c in ipairs(existing or {}) do
        if c.w and c.h then
            drawGate(vector3(c.x + 0.0, c.y + 0.0, c.z + 0.0), c.h + 0.0, c.w + 0.0, 150, 160, 170, 110)
        else
            DrawMarker(28, c.x + 0.0, c.y + 0.0, c.z + 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.3, 0.3, 0.3, 150, 160, 170, 90, false, false, 2, false, nil, nil, false)
        end
    end
    for _, c in ipairs(placed) do
        if mode == 'gate' then
            drawGate(vector3(c.x, c.y, c.z), c.h, c.w, r, g, b, 200)
        else
            DrawMarker(28, c.x, c.y, c.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.35, 0.35, 0.35, r, g, b, 170, false, false, 2, false, nil, nil, false)
        end
    end
    if not ghost then return end
    if mode == 'gate' then
        drawGate(ghost, heading, width, r, g, b, 240)
    else
        DrawMarker(28, ghost.x, ghost.y, ghost.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.3, 0.3, 0.3, r, g, b, 150, false, false, 2, false, nil, nil, false)
        local fx, fy = Track.Forward(heading)
        DrawLine(ghost.x, ghost.y, ghost.z + 0.1, ghost.x + fx * 3.0, ghost.y + fy * 3.0, ghost.z + 0.1, r, g, b, 220)
    end
end

local function spawnGhost(model, at, h)
    local hash = joaat(model)
    if not IsModelInCdimage(hash) or not Util.LoadModel(hash, 8000) then return nil end
    local ent
    if IsModelAVehicle(hash) then
        ent = CreateVehicle(hash, at.x, at.y, at.z, h, false, false)
    else
        ent = CreateObjectNoOffset(hash, at.x, at.y, at.z, false, false, false)
    end
    SetEntityAlpha(ent, 170, false)
    SetEntityCollision(ent, false, false)
    FreezeEntityPosition(ent, true)
    SetModelAsNoLongerNeeded(hash)
    return ent
end

local function startPreview()
    if mode == 'kit' then
        kitPreview = {}
        for _, p in ipairs(kitPoints(ghost, heading)) do
            kitPreview[#kitPreview + 1] = spawnGhost(p.m, p, p.h) or false
        end
        return
    end
    if previewModel and previewModel ~= '' then preview = spawnGhost(previewModel, ghost, heading) end
end

local function clearPreview()
    if preview and DoesEntityExist(preview) then DeleteEntity(preview) end
    preview = nil
    for _, ent in ipairs(kitPreview or {}) do
        if ent and DoesEntityExist(ent) then DeleteEntity(ent) end
    end
    kitPreview = nil
end

local function stopCam()
    clearPreview()
    if cam then
        RenderScriptCams(false, true, 320, true, true)
        SetCamActive(cam, false)
        DestroyCam(cam, true)
        cam = nil
    end
    ClearFocus()
    FreezeEntityPosition(PlayerPedId(), false)
    lib.hideTextUI()
    Placement.active = false
end

local function finish(result)
    stopCam()
    local cb = resolve
    resolve, ghost, existing, placed, from = nil, nil, nil, nil, nil
    if cb then cb(result) end
end

local function current()
    local p = { x = ghost.x, y = ghost.y, z = ghost.z, h = heading }
    if mode == 'gate' then p.w = width end
    if mode == 'prop' then
        if math.abs(pitch) > 0.01 then p.rx = pitch end
        if math.abs(roll) > 0.01 then p.ry = roll end
    end
    return p
end

local function result()
    if mode == 'gate' then return { gates = placed } end
    if mode == 'prop' then return { props = placed } end
    if mode == 'kit' then
        local out = {}
        for _, group in ipairs(placed) do
            for _, p in ipairs(group) do out[#out + 1] = p end
        end
        return { props = out }
    end
    return { points = placed }
end

local function openCam()
    local ped = PlayerPedId()
    local pos = GetEntityCoords(ped)
    cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    SetCamCoord(cam, pos.x, pos.y, pos.z + 6.0)
    SetCamRot(cam, -35.0, 0.0, GetEntityHeading(ped), 2)
    SetCamFov(cam, 60.0)
    RenderScriptCams(true, true, 320, true, true)
    FreezeEntityPosition(ped, true)
    return pos
end

local function fly()
    local fast = IsDisabledControlPressed(0, CONTROLS.fast)
    local slow = IsDisabledControlPressed(0, CONTROLS.slow)
    local step = 0.6 * (fast and 4.0 or (slow and 0.25 or 1.0))
    local camPos = GetCamCoord(cam)
    local fwd = camForward()
    local right = vector3(fwd.y, -fwd.x, 0.0)
    local move = vector3(0.0, 0.0, 0.0)
    if IsDisabledControlPressed(0, CONTROLS.forward) then move = move + fwd end
    if IsDisabledControlPressed(0, CONTROLS.back) then move = move - fwd end
    if IsDisabledControlPressed(0, CONTROLS.left) then move = move - right end
    if IsDisabledControlPressed(0, CONTROLS.right) then move = move + right end
    if IsDisabledControlPressed(0, CONTROLS.up) then move = move + vector3(0.0, 0.0, 1.0) end
    if IsDisabledControlPressed(0, CONTROLS.down) then move = move - vector3(0.0, 0.0, 1.0) end
    if #move > 0.0 then
        camPos = camPos + (move * step)
        SetCamCoord(cam, camPos.x, camPos.y, camPos.z)
    end
    local rot = GetCamRot(cam, 2)
    local dx = GetDisabledControlNormal(0, 1) * 8.0
    local dy = GetDisabledControlNormal(0, 2) * 8.0
    SetCamRot(cam, math.max(-89.0, math.min(89.0, rot.x - dy)), 0.0, rot.z - dx, 2)
    return fast
end

local function snapAngle(v)
    if not angleSnap then return v % 360.0 end
    local step = Config.Studio.snapAngle or 15
    return (math.floor(v / step + 0.5) * step) % 360.0
end

local function snapGrid(p)
    if not gridSnap then return p end
    local s = Config.Studio.snapGrid or 0.5
    return vector3(math.floor(p.x / s + 0.5) * s, math.floor(p.y / s + 0.5) * s, p.z)
end

local function turn(fast)
    local amount = fast and 4.0 or 1.5
    local left = IsDisabledControlPressed(0, CONTROLS.rotateL)
    local right = IsDisabledControlPressed(0, CONTROLS.rotateR)
    if angleSnap then
        amount = Config.Studio.snapAngle or 15
        left = IsDisabledControlJustPressed(0, CONTROLS.rotateL)
        right = IsDisabledControlJustPressed(0, CONTROLS.rotateR)
    end
    if not left and not right then return false end
    local delta = left and amount or -amount
    if axis == 1 then
        heading = snapAngle(heading + delta)
    elseif axis == 2 then
        pitch = Util.Clamp(pitch + delta, -89.0, 89.0)
    else
        roll = Util.Clamp(roll + delta, -89.0, 89.0)
    end
    return true
end

local function toggles()
    local changed = false
    if IsDisabledControlJustReleased(0, CONTROLS.snap) then snapToGround, changed = not snapToGround, true end
    if IsDisabledControlJustReleased(0, CONTROLS.pin) then pinned, changed = not pinned, true end
    if (mode == 'prop' or mode == 'kit' or mode == 'edit') then
        if IsDisabledControlJustReleased(0, CONTROLS.axis) and mode ~= 'kit' then axis, changed = axis % 3 + 1, true end
        if IsDisabledControlJustReleased(0, CONTROLS.angle) then angleSnap, changed = not angleSnap, true end
        if IsDisabledControlJustReleased(0, CONTROLS.grid) then gridSnap, changed = not gridSnap, true end
    end
    return changed
end

local function placeGhost(entity, at, h, rx, ry)
    if not entity or not DoesEntityExist(entity) then return end
    SetEntityCoordsNoOffset(entity, at.x, at.y, at.z, false, false, false)
    if (rx or 0.0) ~= 0.0 or (ry or 0.0) ~= 0.0 then
        SetEntityRotation(entity, rx or 0.0, ry or 0.0, h, 2, true)
    else
        SetEntityRotation(entity, 0.0, 0.0, h, 2, true)
    end
    if IsEntityAVehicle(entity) then SetVehicleOnGroundProperly(entity) end
end

function Placement.Start(opts, cb)
    if Placement.active then return end
    Placement.active = true
    resolve = cb
    mode = opts.mode or 'point'
    multi = opts.multi == true
    label = opts.label or ''
    colour = opts.colour or { 255, 186, 32 }
    existing = opts.existing
    from = opts.from
    previewModel = opts.previewModel
    kit = opts.kit
    placed = {}
    pinned, manual = false, false
    axis, pitch, roll = 1, 0.0, 0.0
    angleSnap, gridSnap = false, false
    width = opts.width or Config.Tracks.width.default
    heading = opts.heading or GetEntityHeading(PlayerPedId())
    snapToGround = Config.Builder.snapToGround

    ghost = openCam()
    hint()

    CreateThread(function()
        startPreview()
        while Placement.active do
            Wait(0)
            if not Placement.active or not ghost then break end
            DisableAllControlActions(0)
            SetFocusPosAndVel(ghost.x, ghost.y, ghost.z, 0.0, 0.0, 0.0)
            local fast = fly()

            if not pinned then ghost = snapGrid(aimPoint(Config.Builder.placementRange)) end
            local nudge = Config.Builder.nudgeStep * (fast and 10.0 or 1.0)
            if IsDisabledControlPressed(0, 174) then ghost = ghost + vector3(-nudge, 0.0, 0.0) end
            if IsDisabledControlPressed(0, 175) then ghost = ghost + vector3(nudge, 0.0, 0.0) end
            if IsDisabledControlPressed(0, 172) then ghost = ghost + vector3(0.0, nudge, 0.0) end
            if IsDisabledControlPressed(0, 173) then ghost = ghost + vector3(0.0, -nudge, 0.0) end

            if mode == 'prop' or mode == 'kit' then
                if turn(fast) then manual = true end
                if IsDisabledControlJustPressed(0, CONTROLS.wider) then heading, manual = snapAngle(heading + 15.0), true end
                if IsDisabledControlJustPressed(0, CONTROLS.narrower) then heading, manual = snapAngle(heading - 15.0), true end
            else
                local t = fast and 4.0 or 1.5
                if IsDisabledControlPressed(0, CONTROLS.rotateL) then heading, manual = (heading + t) % 360.0, true end
                if IsDisabledControlPressed(0, CONTROLS.rotateR) then heading, manual = (heading - t) % 360.0, true end
            end
            if mode == 'gate' then
                local stepW = fast and 4.0 or 1.0
                local changed = false
                if IsDisabledControlJustPressed(0, CONTROLS.wider) then width, changed = width + stepW, true end
                if IsDisabledControlJustPressed(0, CONTROLS.narrower) then width, changed = width - stepW, true end
                if changed then
                    width = Util.Clamp(width, Config.Tracks.width.min, Config.Tracks.width.max)
                    hint()
                end
                if not manual then
                    local ref = placed[#placed] or from
                    local h = ref and headingTo(ref, ghost)
                    if h then heading = h end
                end
            end

            if snapToGround then
                local z = surfaceUnder(ghost.x, ghost.y, ghost.z)
                if z then ghost = vector3(ghost.x, ghost.y, z) end
            end
            if toggles() then hint() end
            if mode == 'kit' then
                for i, p in ipairs(kitPoints(ghost, heading)) do
                    local ent = kitPreview and kitPreview[i]
                    if ent then placeGhost(ent, vector3(p.x, p.y, p.z), p.h) end
                end
            elseif preview then
                placeGhost(preview, ghost, heading, mode == 'prop' and pitch or 0.0, mode == 'prop' and roll or 0.0)
            end

            draw()

            if IsDisabledControlJustReleased(0, CONTROLS.confirm) then
                if mode == 'kit' then
                    placed[#placed + 1] = kitPoints(ghost, heading)
                    PlaySoundFrontend(-1, 'NAV_UP_DOWN', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
                    hint()
                elseif multi then
                    placed[#placed + 1] = current()
                    manual = false
                    PlaySoundFrontend(-1, 'NAV_UP_DOWN', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
                    hint()
                else
                    local p = current()
                    finish({ point = p, gate = mode == 'gate' and p or nil })
                    return
                end
            end
            if (multi or mode == 'kit') and IsDisabledControlJustReleased(0, CONTROLS.undo) and #placed > 0 then
                table.remove(placed)
                PlaySoundFrontend(-1, 'BACK', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
                hint()
            end
            if (multi or mode == 'kit') and IsDisabledControlJustReleased(0, CONTROLS.done) then
                finish(result())
                return
            end
            if IsDisabledControlJustReleased(0, CONTROLS.cancel) then
                finish((multi or mode == 'kit') and #placed > 0 and result() or nil)
                return
            end
        end
    end)
end

local function nearest(items, at, reach)
    local best, bestD
    for _, item in ipairs(items) do
        local p = item.p
        local d = math.sqrt((p.x - at.x) ^ 2 + (p.y - at.y) ^ 2 + ((p.z or at.z) - at.z) ^ 2)
        if d <= reach and (not bestD or d < bestD) then best, bestD = item, d end
    end
    return best
end

function Placement.Edit(opts, cb)
    if Placement.active then return end
    Placement.active = true
    resolve = cb
    mode, label, colour = 'edit', opts.label or '', { 255, 186, 32 }
    placed, existing, multi = {}, nil, false
    pinned, snapToGround = false, Config.Builder.snapToGround
    axis, angleSnap, gridSnap = 1, false, false
    width = Config.Tracks.width.default
    ghost = openCam()
    local grabbed, original, hover, changes = nil, nil, nil, 0
    local editHint = { Text('edit_hint_pick'), Text('edit_hint_keys') }
    local grabHint = { Text('edit_hint_drop'), Text('edit_hint_keys') }
    hint(editHint)

    local function release(keep)
        if grabbed and not keep and original then
            for k, v in pairs(original) do grabbed.item.ref[k] = v end
            opts.moved(grabbed.item, grabbed.item.ref)
        end
        if grabbed and grabbed.item.entity and DoesEntityExist(grabbed.item.entity) then
            SetEntityDrawOutline(grabbed.item.entity, false)
        end
        grabbed, original = nil, nil
        hint(editHint)
    end

    CreateThread(function()
        while Placement.active do
            Wait(0)
            DisableAllControlActions(0)
            local fast = fly()
            local camPos = GetCamCoord(cam)
            SetFocusPosAndVel(camPos.x, camPos.y, camPos.z, 0.0, 0.0, 0.0)
            local items = opts.items()
            local aim = aimPoint(Config.Builder.placementRange, grabbed and grabbed.item.entity or nil)
            if snapToGround and grabbed then
                local z = surfaceUnder(aim.x, aim.y, aim.z)
                if z then aim = vector3(aim.x, aim.y, z) end
            end
            aim = snapGrid(aim)
            for _, item in ipairs(items) do
                local p = item.p
                if item.gate then
                    drawGate(vector3(p.x + 0.0, p.y + 0.0, p.z + 0.0), (p.h or 0.0) + 0.0, (p.w or 12.0) + 0.0, 255, 186, 32, 150)
                elseif not item.entity then
                    DrawMarker(28, p.x + 0.0, p.y + 0.0, p.z + 0.5, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.4, 0.4, 0.4, 90, 170, 255, 160, false, false, 2, false, nil, nil, false)
                end
            end

            if grabbed then
                local ref = grabbed.item.ref
                ref.x, ref.y, ref.z = aim.x, aim.y, aim.z
                if turn(fast) then
                    if grabbed.item.slot then ref.w = heading else ref.h = heading end
                    if grabbed.item.prop then
                        ref.rx = math.abs(pitch) > 0.01 and pitch or nil
                        ref.ry = math.abs(roll) > 0.01 and roll or nil
                    end
                end
                if grabbed.item.gate then
                    local stepW = fast and 4.0 or 1.0
                    if IsDisabledControlJustPressed(0, CONTROLS.wider) then ref.w = Util.Clamp((ref.w or width) + stepW, Config.Tracks.width.min, Config.Tracks.width.max) end
                    if IsDisabledControlJustPressed(0, CONTROLS.narrower) then ref.w = Util.Clamp((ref.w or width) - stepW, Config.Tracks.width.min, Config.Tracks.width.max) end
                end
                if grabbed.item.entity then placeGhost(grabbed.item.entity, aim, (ref.h or 0.0) + 0.0, ref.rx, ref.ry) end
                if IsDisabledControlJustReleased(0, CONTROLS.confirm) then
                    opts.moved(grabbed.item, ref)
                    changes = changes + 1
                    PlaySoundFrontend(-1, 'NAV_UP_DOWN', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
                    release(true)
                elseif IsDisabledControlJustReleased(0, CONTROLS.cancel) then
                    release(false)
                end
            else
                local found = nearest(items, aim, 4.0)
                if hover and hover ~= found and hover.entity and DoesEntityExist(hover.entity) then SetEntityDrawOutline(hover.entity, false) end
                hover = found
                if hover then
                    local p = hover.p
                    DrawMarker(0, p.x + 0.0, p.y + 0.0, (p.z or aim.z) + 2.6, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.6, 0.6, 0.6, 255, 255, 255, 220, true, false, 2, false, nil, nil, false)
                    if hover.entity and DoesEntityExist(hover.entity) then
                        SetEntityDrawOutline(hover.entity, true)
                        SetEntityDrawOutlineColor(255, 186, 32, 255)
                    end
                    if IsDisabledControlJustReleased(0, CONTROLS.confirm) then
                        opts.before()
                        grabbed = { item = hover }
                        original = {}
                        for k, v in pairs(hover.ref) do original[k] = v end
                        heading = (hover.slot and hover.ref.w or hover.ref.h or 0.0) + 0.0
                        pitch, roll = (hover.ref.rx or 0.0) + 0.0, (hover.ref.ry or 0.0) + 0.0
                        axis = 1
                        hint(grabHint)
                    elseif IsDisabledControlJustReleased(0, CONTROLS.delete) and hover.removable then
                        opts.before()
                        opts.remove(hover)
                        changes = changes + 1
                        hover = nil
                        PlaySoundFrontend(-1, 'BACK', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
                    elseif IsDisabledControlJustReleased(0, CONTROLS.duplicate) and hover.prop then
                        opts.before()
                        local copy = opts.duplicate(hover)
                        changes = changes + 1
                        if copy then
                            grabbed = { item = copy }
                            original = nil
                            heading = (copy.ref.h or 0.0) + 0.0
                            pitch, roll = (copy.ref.rx or 0.0) + 0.0, (copy.ref.ry or 0.0) + 0.0
                            hint(grabHint)
                        end
                    end
                end
                if IsDisabledControlJustReleased(0, CONTROLS.cancel) then
                    if hover and hover.entity and DoesEntityExist(hover.entity) then SetEntityDrawOutline(hover.entity, false) end
                    finish({ changes = changes })
                    return
                end
            end
            if toggles() then hint(grabbed and grabHint or editHint) end
        end
    end)
end

function Placement.Frame(cb)
    if Placement.active then return end
    Placement.active = true
    resolve = cb
    mode, placed = 'frame', {}
    ghost = openCam()
    lib.showTextUI(table.concat({ ('**%s**'):format(Text('cover_title')), Text('place_hint_move'), Text('cover_hint') }, '  \n'), { position = 'left-center' })
    CreateThread(function()
        while Placement.active do
            Wait(0)
            DisableAllControlActions(0)
            HideHudAndRadarThisFrame()
            local camPos = GetCamCoord(cam)
            SetFocusPosAndVel(camPos.x, camPos.y, camPos.z, 0.0, 0.0, 0.0)
            fly()
            if IsDisabledControlJustReleased(0, CONTROLS.confirm) then
                lib.hideTextUI()
                local shooting = true
                CreateThread(function()
                    while shooting do
                        HideHudAndRadarThisFrame()
                        Wait(0)
                    end
                end)
                Wait(250)
                local data = Snapshot.Take()
                shooting = false
                finish({ image = data })
                return
            end
            if IsDisabledControlJustReleased(0, CONTROLS.cancel) then
                finish(nil)
                return
            end
        end
    end)
end

function Placement.Cancel()
    if Placement.active then finish(nil) end
end

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if Placement.active then stopCam() end
end)
