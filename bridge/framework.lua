if not IsDuplicityVersion() and type(RegisterNUICallback) == 'function' then
    local _registerNUI = RegisterNUICallback

    RegisterNUICallback = function(name, handler)
        return _registerNUI(name, function(data, cb)
            CreateThread(function()
                handler(data, function(payload, ...)
                    if payload == nil then payload = false end
                    cb(payload, ...)
                end)
            end)
        end)
    end
end

Framework = { name = nil, core = nil }

local function detect()
    local forced = Config.Bridges.framework
    if forced == 'qbox' or forced == 'qbcore' then return forced end
    if GetResourceState('qbx_core') == 'started' then return 'qbox' end
    if GetResourceState('qb-core') == 'started' then return 'qbcore' end
    return nil
end

Framework.name = detect()

if Framework.name == 'qbcore' then
    Framework.core = exports['qb-core']:GetCoreObject()
elseif not Framework.name then
    print('^1[XS-Racing]^0 No supported framework found. Start qbx_core or qb-core before XS-Racing.')
end

if IsDuplicityVersion() then
    function Framework.GetPlayer(src)
        if Framework.name == 'qbox' then return exports.qbx_core:GetPlayer(src) end
        if Framework.name == 'qbcore' then return Framework.core.Functions.GetPlayer(src) end
        return nil
    end

    function Framework.GetJob(src)
        local player = Framework.GetPlayer(src)
        local job = player and player.PlayerData and player.PlayerData.job
        if not job then return nil, 0, false end
        local grade = type(job.grade) == 'table' and (job.grade.level or job.grade.grade) or job.grade
        return job.name, tonumber(grade) or 0, job.onduty ~= false
    end

    function Framework.IsAdmin(src)
        if src == 0 then return true end
        if IsPlayerAceAllowed(src, Config.Admin.ace) then return true end
        for _, group in ipairs(Config.Admin.groups or {}) do
            if IsPlayerAceAllowed(src, 'group.' .. group) then return true end
            if Framework.name == 'qbcore' and Framework.core.Functions.HasPermission(src, group) then return true end
        end
        return false
    end

    function Framework.GetCitizenId(src)
        local player = Framework.GetPlayer(src)
        return player and player.PlayerData and player.PlayerData.citizenid or nil
    end

    function Framework.GetName(src)
        local player = Framework.GetPlayer(src)
        local info = player and player.PlayerData and player.PlayerData.charinfo
        if not info then return GetPlayerName(src) or 'Unknown' end
        return (('%s %s'):format(info.firstname or '', info.lastname or ''):gsub('^%s+', ''):gsub('%s+$', ''))
    end

    function Framework.AddMoney(src, account, amount, reason)
        local player = Framework.GetPlayer(src)
        if not player or amount <= 0 then return false end
        return player.Functions.AddMoney(account or 'cash', math.floor(amount), reason or 'xs-racing')
    end

    function Framework.RemoveMoney(src, account, amount, reason)
        local player = Framework.GetPlayer(src)
        if not player then return false end
        if amount <= 0 then return true end
        return player.Functions.RemoveMoney(account or 'cash', math.floor(amount), reason or 'xs-racing')
    end

    function Framework.GetMoney(src, account)
        local player = Framework.GetPlayer(src)
        if not player then return 0 end
        local money = player.PlayerData and player.PlayerData.money
        return money and money[account or 'cash'] or 0
    end

    function Framework.Notify(src, message, kind)
        TriggerClientEvent('ox_lib:notify', src, {
            title = Text('notify_title'),
            description = message,
            type = kind or 'inform',
        })
    end
else
    function Framework.GetPlayerData()
        if Framework.name == 'qbox' then return exports.qbx_core:GetPlayerData() end
        if Framework.name == 'qbcore' then return Framework.core.Functions.GetPlayerData() end
        return nil
    end

    function Framework.Notify(message, kind)
        lib.notify({ title = Text('notify_title'), description = message, type = kind or 'inform' })
    end
end
