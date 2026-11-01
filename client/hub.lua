Hub = {}

local CALLS = {
    hubBoot = true, hubRegister = true, hubHome = true, hubTracks = true, hubTrack = true, hubRate = true, hubFav = true,
    hubFeature = true, hubRemix = true, hubEvents = true, hubEvent = true, hubSignup = true, hubHost = true,
    hubEventCancel = true, hubEventStart = true, hubEventOpen = true, hubJoin = true, hubLeave = true, hubStart = true,
    hubTours = true, hubTour = true, hubTourCreate = true, hubTourJoin = true, hubTourCancel = true, hubTourStart = true,
    hubMine = true, trackCover = true, photo = true,
}

function Hub.Open()
    if not Config.Hub.enabled then return end
    if UI.open or Placement.active then return end
    UI.Show('hub', {})
end

local function closeAll()
    if UI.app == 'hub' then UI.Hide() end
    PhoneApp.Close()
end

RegisterNUICallback('hubCall', function(data, cb)
    local name = type(data) == 'table' and data.name or nil
    if not CALLS[name] then return cb({ ok = false, error = Text('err_failed') }) end
    local args = type(data.args) == 'table' and data.args or {}
    if name == 'hubJoin' then args[2] = Vehicle.Info() end
    local result = lib.callback.await('XS-Racing:server:' .. name, false, args[1], args[2], args[3])
    if name == 'hubJoin' and result and result.ok then Laptop.StartBlip(result.start) end
    if name == 'hubLeave' and result and result.ok then
        Laptop.StartBlip(nil)
        if Race.current and not Race.current.test then Race.Stop() end
    end
    cb(result == nil and { ok = false, error = Text('err_no_server') } or result)
end)

RegisterNUICallback('hubGps', function(data, cb)
    if type(data) == 'table' and tonumber(data.x) and tonumber(data.y) then
        SetNewWaypoint(tonumber(data.x) + 0.0, tonumber(data.y) + 0.0)
        Framework.Notify(Text('gps_set'), 'inform')
    end
    cb(true)
end)

RegisterNUICallback('hubBuild', function(data, cb)
    cb(true)
    closeAll()
    CreateThread(function()
        Wait(150)
        Builder.Open(type(data) == 'table' and tonumber(data.id) or nil)
    end)
end)

RegisterNUICallback('hubClose', function(_, cb)
    if UI.app == 'hub' then UI.Hide() end
    cb(true)
end)

RegisterNUICallback('hubPractice', function(data, cb)
    local id = type(data) == 'table' and tonumber(data.id) or nil
    if Race.current then return cb({ ok = false, error = Text('err_in_race') }) end
    local result = lib.callback.await('XS-Racing:server:hubPractice', false, id)
    if not result or not result.ok then return cb(result or { ok = false, error = Text('err_no_server') }) end
    local geo = result.geo
    local origin = Track.Origin(geo)
    local veh = Vehicle.Current()
    local pos = GetEntityCoords(PlayerPedId())
    if not origin then return cb({ ok = false, error = Text('err_no_track') }) end
    local far = #(vector3(pos.x, pos.y, 0.0) - vector3(origin.x + 0.0, origin.y + 0.0, 0.0)) > Config.Race.startRange
    if veh == 0 or far then
        SetNewWaypoint(origin.x + 0.0, origin.y + 0.0)
        return cb({ ok = false, error = Text(veh == 0 and 'practice_car' or 'practice_drive'), gps = true })
    end
    cb({ ok = true })
    closeAll()
    local drag = geo.type == 'drag'
    Race.Begin({
        id = 'practice', type = geo.type, name = Text('practice_name', { name = result.name }),
        track = geo, laps = geo.type == 'circuit' and (result.laps or 1) or 1, slot = 1, ghost = 'off', roster = {},
        goIn = drag and (Config.Drag.stage * 1000 + 1500 + 1500) or 3500,
        lead = drag and Config.Drag.stage * 1000 or 3000, amber = drag and 1500 or 0,
    }, { test = true, practice = true })
end)

if Config.Hub.enabled and Config.Hub.command and Config.Hub.command ~= '' then
    RegisterCommand(Config.Hub.command, function()
        if UI.app == 'hub' then UI.Hide() else Hub.Open() end
    end, false)
    if Config.Hub.key and Config.Hub.key ~= '' then
        RegisterKeyMapping(Config.Hub.command, Text('keybind_hub'), 'keyboard', Config.Hub.key)
    end
end

exports('openHub', Hub.Open)
