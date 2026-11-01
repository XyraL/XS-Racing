UI = { open = false, app = nil, hooks = {} }

function UI.Send(action, data)
    SendNUIMessage({ action = action, data = data })
end

function UI.Show(app, data)
    UI.open, UI.app = true, app
    UI.Send(app .. ':open', data)
    SetNuiFocus(true, true)
end

function UI.Hide()
    if not UI.open then return end
    local app = UI.app
    UI.open, UI.app = false, nil
    UI.Send(app .. ':close', {})
    SetNuiFocus(false, false)
    if UI.hooks[app] then UI.hooks[app]() end
end

RegisterNUICallback('close', function(_, cb)
    UI.Hide()
    cb(true)
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if UI.open then SetNuiFocus(false, false) end
end)
