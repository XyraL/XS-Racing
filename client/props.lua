Props = { live = {}, spawned = {}, geo = {}, preview = {} }

local function spawn(list, store, aligned)
    for i, p in ipairs(list or {}) do
        if aligned then store[i] = false end
        local hash = joaat(p.m)
        if Util.LoadModel(hash, 3000) then
            local obj = CreateObjectNoOffset(hash, p.x + 0.0, p.y + 0.0, p.z + 0.0, false, false, false)
            if obj ~= 0 then
                SetEntityHeading(obj, (p.h or 0.0) + 0.0)
                if p.g then PlaceObjectOnGroundProperly(obj) end
                if p.rx or p.ry then SetEntityRotation(obj, (p.rx or 0.0) + 0.0, (p.ry or 0.0) + 0.0, (p.h or 0.0) + 0.0, 2, true) end
                FreezeEntityPosition(obj, true)
                store[aligned and i or #store + 1] = obj
            end
            SetModelAsNoLongerNeeded(hash)
        end
    end
end

local function clear(store)
    for _, obj in pairs(store or {}) do
        if obj and DoesEntityExist(obj) then DeleteEntity(obj) end
    end
end

local function setLive(value)
    local live = {}
    for _, id in ipairs(type(value) == 'table' and value or {}) do live[tonumber(id)] = true end
    Props.live = live
end

AddStateBagChangeHandler('xsr:tracks', 'global', function(_, _, value)
    setLive(value)
end)

function Props.Preview(list)
    clear(Props.preview)
    Props.preview = {}
    spawn(list, Props.preview, true)
end

function Props.PreviewEntity(index)
    local obj = Props.preview[index]
    return obj and DoesEntityExist(obj) and obj or nil
end

function Props.ClearPreview()
    clear(Props.preview)
    Props.preview = {}
end

CreateThread(function()
    setLive(GlobalState['xsr:tracks'])
    while true do
        Wait(1000)
        local pos = GetEntityCoords(PlayerPedId())
        for id in pairs(Props.live) do
            local geo = Props.geo[id]
            if geo == nil then
                Props.geo[id] = false
                geo = lib.callback.await('XS-Racing:server:trackGeo', false, id) or false
                Props.geo[id] = geo
            end
            if geo and geo.centre then
                local near = #(pos - vector3(geo.centre.x + 0.0, geo.centre.y + 0.0, geo.centre.z + 0.0)) < (geo.radius or 0.0) + Config.Tracks.propDistance
                if near and not Props.spawned[id] then
                    Props.spawned[id] = {}
                    spawn(geo.props, Props.spawned[id])
                elseif not near and Props.spawned[id] then
                    clear(Props.spawned[id])
                    Props.spawned[id] = nil
                end
            end
        end
        for id, store in pairs(Props.spawned) do
            if not Props.live[id] then
                clear(store)
                Props.spawned[id] = nil
                Props.geo[id] = nil
            end
        end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for _, store in pairs(Props.spawned) do clear(store) end
    clear(Props.preview)
end)
