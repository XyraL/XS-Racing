Laptop = { prop = nil }

function Util.LoadModel(hash, timeout)
    if not IsModelInCdimage(hash) then return false end
    return pcall(lib.requestModel, hash, timeout) and HasModelLoaded(hash)
end

function Util.LoadAnim(dict, timeout)
    if not DoesAnimDictExist(dict) then return false end
    return pcall(lib.requestAnimDict, dict, timeout) and HasAnimDictLoaded(dict)
end

local function holdStart()
    local ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, false) then return end
    local cfg = Config.Laptop
    if cfg.dict and Util.LoadAnim(cfg.dict, 3000) then
        TaskPlayAnim(ped, cfg.dict, cfg.clip, 3.0, 3.0, -1, 49, 0.0, false, false, false)
    end
    local hash = cfg.prop and joaat(cfg.prop)
    if hash and Util.LoadModel(hash, 3000) then
        local c = GetEntityCoords(ped)
        local obj = CreateObject(hash, c.x, c.y, c.z + 0.2, true, true, false)
        AttachEntityToEntity(obj, ped, GetPedBoneIndex(ped, cfg.bone), cfg.offset.x + 0.0, cfg.offset.y + 0.0, cfg.offset.z + 0.0,
            cfg.rotation.x + 0.0, cfg.rotation.y + 0.0, cfg.rotation.z + 0.0, true, true, false, true, 1, true)
        SetModelAsNoLongerNeeded(hash)
        Laptop.prop = obj
    end
end

local function holdStop()
    local ped = PlayerPedId()
    local cfg = Config.Laptop
    if cfg.dict then StopAnimTask(ped, cfg.dict, cfg.clip, 2.0) end
    if Laptop.prop and DoesEntityExist(Laptop.prop) then DeleteEntity(Laptop.prop) end
    Laptop.prop = nil
end

UI.hooks.laptop = holdStop

function Laptop.Hold(on)
    if on then holdStart() else holdStop() end
end

local startBlip, eventBlips = nil, {}

local function blip(p, cfg, label, route)
    local b = AddBlipForCoord(p.x + 0.0, p.y + 0.0, p.z + 0.0)
    SetBlipSprite(b, cfg.sprite)
    SetBlipColour(b, cfg.colour)
    SetBlipScale(b, cfg.scale + 0.0)
    SetBlipAsShortRange(b, false)
    if route then
        SetBlipRoute(b, true)
        SetBlipRouteColour(b, cfg.colour)
    end
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(label)
    EndTextCommandSetBlipName(b)
    return b
end

function Laptop.StartBlip(p)
    if startBlip and DoesBlipExist(startBlip) then RemoveBlip(startBlip) end
    startBlip = nil
    if type(p) == 'table' and p.x then startBlip = blip(p, Config.Blips.start, Text('blip_start'), true) end
end

local function eventsChanged(list)
    for _, b in ipairs(eventBlips) do
        if DoesBlipExist(b) then RemoveBlip(b) end
    end
    eventBlips = {}
    for _, e in ipairs(type(list) == 'table' and list or {}) do
        eventBlips[#eventBlips + 1] = blip(e, Config.Official.blip, e.name or Text('blip_event'), false)
    end
end

AddStateBagChangeHandler('xsr:events', 'global', function(_, _, value)
    eventsChanged(value)
end)

CreateThread(function()
    Wait(1000)
    eventsChanged(GlobalState['xsr:events'])
end)

function Laptop.Open(page)
    if UI.open or Placement.active then return end
    local boot = lib.callback.await('XS-Racing:server:boot', false)
    if not boot then return Framework.Notify(Text('err_no_server'), 'error') end
    if not boot.ok then return Framework.Notify(boot.error or Text('err_no_laptop'), 'error') end
    holdStart()
    local c = GetEntityCoords(PlayerPedId())
    UI.Show('laptop', { boot = boot, page = page, me = { x = c.x, y = c.y } })
end

RegisterNetEvent('XS-Racing:client:openLaptop', function()
    Laptop.Open()
end)

exports('useLaptop', function()
    Laptop.Open()
end)

RegisterCommand(Config.Laptop.command, function()
    if UI.app == 'laptop' then UI.Hide() else Laptop.Open() end
end, false)

if Config.Laptop.key and Config.Laptop.key ~= '' then
    RegisterKeyMapping(Config.Laptop.command, Text('keybind_laptop'), 'keyboard', Config.Laptop.key)
end

local RPC = {
    boot = true, races = true, race = true, host = true, join = true, leave = true, start = true, cancel = true, kick = true,
    tracks = true, track = true, ladder = true, profile = true, alias = true, events = true,
    register = true, unlock = true, pin = true, raceCode = true,
    photo = true, photoLink = true, photoSnap = true, look = true, car = true,
    crew = true, crewCreate = true, crewInvite = true, crewAnswer = true, crewLeave = true, crewKick = true,
    crewPromote = true, crewDisband = true, crewColour = true,
    eventCreate = true, eventCancel = true, eventStart = true, eventOpen = true, trackVerify = true, trackDelete = true,
    trackCover = true,
}

RegisterNUICallback('rpc', function(data, cb)
    local name = type(data) == 'table' and data.name or nil
    if not RPC[name] then return cb({ ok = false, error = Text('err_failed') }) end
    local args = type(data.args) == 'table' and data.args or {}
    if name == 'host' then
        args[1] = type(args[1]) == 'table' and args[1] or {}
        args[1].vehicle = Vehicle.Info()
    elseif name == 'join' or name == 'car' then
        args[2] = Vehicle.Info()
    end
    local result = lib.callback.await('XS-Racing:server:' .. name, false, args[1], args[2], args[3])
    if (name == 'host' or name == 'join') and result and result.ok then Laptop.StartBlip(result.start) end
    if name == 'leave' and result and result.ok then
        Laptop.StartBlip(nil)
        if Race.current then Race.Stop() end
    end
    cb(result == nil and { ok = false, error = Text('err_no_server') } or result)
end)

RegisterNUICallback('gps', function(data, cb)
    if data and tonumber(data.x) and tonumber(data.y) then
        SetNewWaypoint(tonumber(data.x) + 0.0, tonumber(data.y) + 0.0)
        Framework.Notify(Text('gps_set'), 'inform')
    end
    cb(true)
end)

RegisterNUICallback('build', function(data, cb)
    cb(true)
    UI.Hide()
    Builder.Open(data and tonumber(data.id))
end)

RegisterNetEvent('QBCore:Client:OnPlayerUnload', function()
    if Race.current then Race.Stop() end
    if Placement.active then
        Builder.Halt()
        Placement.Cancel()
    end
    UI.Hide()
    Laptop.StartBlip(nil)
    Builder.draft = nil
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    holdStop()
    Laptop.StartBlip(nil)
    eventsChanged({})
end)
