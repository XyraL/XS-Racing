Dispatch = { name = nil }

local CANDIDATES = {
    'XS-Dispatch',
    'ps-dispatch',
    'qs-dispatch',
    'cd_dispatch',
    'core_dispatch',
    'rcore_dispatch',
    'linden_outlawalert',
}

function Dispatch.Detect()
    local forced = Config.Bridges.dispatch or 'auto'
    if forced == 'none' then
        Dispatch.name = nil
    elseif forced ~= 'auto' then
        Dispatch.name = forced
    else
        Dispatch.name = nil
        for _, r in ipairs(CANDIDATES) do
            if GetResourceState(r) == 'started' then Dispatch.name = r break end
        end
    end
    return Dispatch.name
end

Dispatch.Detect()

AddEventHandler('onResourceStart', function(resource)
    for _, candidate in ipairs(CANDIDATES) do
        if candidate == resource then Dispatch.Detect() return end
    end
end)

local POLICE_JOBS = Config.Street.policeJobs or { 'police' }

if IsDuplicityVersion() then
    local function vec(c)
        return vector3((tonumber(c.x) or 0.0) + 0.0, (tonumber(c.y) or 0.0) + 0.0, (tonumber(c.z) or 0.0) + 0.0)
    end

    function Dispatch.PoliceSources(onDutyOnly)
        local out = {}
        for _, id in ipairs(GetPlayers()) do
            local src = tonumber(id)
            local job, _, onDuty = Framework.GetJob(src)
            if job and Util.Has(POLICE_JOBS, job) and (not onDutyOnly or onDuty) then out[#out + 1] = src end
        end
        return out
    end

    local Senders = {}

    Senders['XS-Dispatch'] = function(a)
        exports['XS-Dispatch']:CreateCall({
            type = 'custom', code = a.code, title = a.title, description = a.description, priority = 2,
            coords = a.coords, sprite = a.sprite, color = a.colour, caller = 'Concerned citizen',
            origin = GetCurrentResourceName(),
        })
    end

    Senders['ps-dispatch'] = function(a)
        local jobs = {}
        for _, j in ipairs(POLICE_JOBS) do jobs[#jobs + 1] = j end
        jobs[#jobs + 1] = 'leo'
        local alert = {
            message = a.title, codeName = 'xs_streetrace', code = a.code, icon = 'fas fa-flag-checkered',
            priority = 2, coords = vec(a.coords), information = a.description, jobs = jobs, addToList = true,
            alert = {
                radius = 0, sprite = a.sprite, color = a.colour, scale = 1.0, length = 3,
                sound = 'Lose_1st', sound2 = 'GTAO_FM_Events_Soundset', offset = false, flash = false,
            },
        }
        local sent = pcall(function()
            exports['ps-dispatch']:SendTargetedAlert(Dispatch.PoliceSources(true), alert)
        end)
        if not sent then TriggerEvent('ps-dispatch:server:notify', alert) end
    end

    Senders['qs-dispatch'] = function(a)
        TriggerEvent('qs-dispatch:server:CreateDispatchCall', {
            job = POLICE_JOBS,
            callLocation = vec(a.coords),
            callCode = { code = a.code, snippet = a.title },
            message = a.description,
            flashes = false,
            image = nil,
            blip = { sprite = a.sprite, scale = 1.0, colour = a.colour, flashes = false, text = a.title, time = 300000 },
        })
    end

    Senders['cd_dispatch'] = function(a)
        TriggerClientEvent('cd_dispatch:AddNotification', -1, {
            job_table = POLICE_JOBS,
            coords = vec(a.coords),
            title = ('%s - %s'):format(a.code, a.title),
            message = a.description,
            flash = 0,
            unique_id = tostring(math.random(1000000, 9999999)),
            sound = 1,
            blip = {
                sprite = a.sprite, scale = 1.0, colour = a.colour, flashes = false,
                text = ('%s - %s'):format(a.code, a.title), time = 5, radius = 0,
            },
        })
    end

    Senders['core_dispatch'] = function(a)
        local extra = { { icon = 'fa-circle-info', info = a.description } }
        local sent = pcall(function()
            exports['core_dispatch']:sendAlert({
                code = a.code, message = a.title, extraInfo = extra, coords = vec(a.coords),
                priority = false, job = POLICE_JOBS, time = 10000, blip = a.sprite, color = a.colour,
            })
        end)
        if sent then return end
        local c = vec(a.coords)
        for _, job in ipairs(POLICE_JOBS) do
            TriggerEvent('core_dispatch:addCall', a.code, a.title, extra, { c.x, c.y, c.z }, job, 10000, a.sprite, a.colour, false)
        end
    end

    Senders['rcore_dispatch'] = function(a)
        TriggerEvent('rcore_dispatch:server:sendAlert', {
            code = ('%s - %s'):format(a.code, a.title),
            default_priority = 'medium',
            coords = vec(a.coords),
            job = POLICE_JOBS,
            text = a.description,
            type = 'alerts',
            blip = { sprite = a.sprite, colour = a.colour, scale = 1.0, text = a.title, flashes = false, radius = 0 },
        })
    end

    Senders['linden_outlawalert'] = function(a)
        TriggerEvent('wf-alerts:svNotify', {
            dispatchData = {
                displayCode = a.code, description = a.title, isImportant = 0, recipientList = POLICE_JOBS,
                length = 10000, infoM = 'fa-info-circle', info = a.description,
                blipSprite = a.sprite, blipColour = a.colour, blipScale = 1.0,
            },
            caller = 'Concerned citizen',
            coords = vec(a.coords),
        })
    end

    local function toPolice(a)
        for _, src in ipairs(Dispatch.PoliceSources(false)) do
            TriggerClientEvent('XS-Racing:client:policeAlert', src, a)
        end
    end

    function Dispatch.Alert(a)
        local sender = Dispatch.name and Senders[Dispatch.name]
        if sender and GetResourceState(Dispatch.name) == 'started' then
            local ok, err = pcall(sender, a)
            if ok then return end
            print(('^3[XS-Racing]^0 %s refused the alert (%s). Police get a plain notification instead.'):format(Dispatch.name, tostring(err)))
        end
        toPolice(a)
    end
else
    RegisterNetEvent('XS-Racing:client:policeAlert', function(data)
        if type(data) ~= 'table' or type(data.coords) ~= 'table' then return end
        local x, y, z = (tonumber(data.coords.x) or 0.0) + 0.0, (tonumber(data.coords.y) or 0.0) + 0.0, (tonumber(data.coords.z) or 0.0) + 0.0
        Framework.Notify(('%s - %s'):format(data.code or '', data.title or ''), 'warning')
        local blip = AddBlipForCoord(x, y, z)
        SetBlipSprite(blip, data.sprite or 315)
        SetBlipColour(blip, data.colour or 1)
        SetBlipScale(blip, 1.0)
        SetBlipAsShortRange(blip, false)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentSubstringPlayerName(data.title or '')
        EndTextCommandSetBlipName(blip)
        SetTimeout(300000, function()
            if DoesBlipExist(blip) then RemoveBlip(blip) end
        end)
    end)
end
