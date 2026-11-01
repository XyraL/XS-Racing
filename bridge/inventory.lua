Inventory = { name = nil }

local CANDIDATES = { 'ox_inventory', 'qb-inventory', 'qs-inventory', 'ps-inventory', 'codem-inventory', 'core_inventory' }

local function running(name)
    local state = GetResourceState(name)
    return state == 'started' or state == 'starting'
end

do
    local forced = Config.Bridges.inventory or 'auto'
    if forced ~= 'auto' then
        Inventory.name = forced
    else
        for _, res in ipairs(CANDIDATES) do
            if running(res) then Inventory.name = res break end
        end
    end
end

if IsDuplicityVersion() then
    function Inventory.Count(src, item)
        if not item or item == '' then return 0 end
        if Inventory.name == 'ox_inventory' then
            return exports.ox_inventory:Search(src, 'count', item) or 0
        end
        if Inventory.name == 'qs-inventory' then
            local ok, total = pcall(function() return exports['qs-inventory']:GetItemTotalAmount(src, item) end)
            if ok then return tonumber(total) or 0 end
        end
        local player = Framework.GetPlayer(src)
        if not player then return 0 end
        local found = player.Functions.GetItemByName(item)
        return found and (found.amount or found.count) or 0
    end

    function Inventory.Has(src, item)
        if not item then return true end
        return Inventory.Count(src, item) >= 1
    end

    function Inventory.Useable(item, handler)
        if not item or item == '' or Inventory.name == 'ox_inventory' then return end
        if Framework.name == 'qbox' then
            pcall(function() exports.qbx_core:CreateUseableItem(item, handler) end)
        elseif Framework.core then
            Framework.core.Functions.CreateUseableItem(item, handler)
        end
    end
end
