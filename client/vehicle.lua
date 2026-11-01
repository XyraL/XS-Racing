Vehicle = {}

local function label(model)
    local name = GetDisplayNameFromVehicleModel(model)
    local text = GetLabelText(name)
    if not text or text == '' or text == 'NULL' then text = name end
    return (text:lower():gsub('^%l', string.upper))
end

function Vehicle.Current()
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    if veh == 0 or GetPedInVehicleSeat(veh, -1) ~= ped then return 0 end
    return veh
end

function Vehicle.Info()
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    if veh == 0 then return { driver = false } end
    local model = GetEntityModel(veh)
    local gta = GetVehicleClass(veh)
    return {
        driver = GetPedInVehicleSeat(veh, -1) == ped,
        model = GetDisplayNameFromVehicleModel(model):lower(),
        label = label(model),
        class = CarClass.Of(gta),
        gta = gta,
    }
end

lib.callback.register('XS-Racing:client:ready', function()
    return Vehicle.Info()
end)
