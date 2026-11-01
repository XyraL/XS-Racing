Snapshot = {}

local shooting = false

function Snapshot.Take()
    local p = promise.new()
    local ok = pcall(function()
        exports['screenshot-basic']:requestScreenshot({ encoding = 'jpg', quality = 0.92 }, function(data)
            p:resolve(data)
        end)
    end)
    if not ok then return nil end
    SetTimeout(8000, function() p:resolve(nil) end)
    local data = Citizen.Await(p)
    if type(data) ~= 'string' or data:sub(1, 11) ~= 'data:image/' then return nil end
    return data
end

RegisterNUICallback('snapshot', function(_, cb)
    if not Config.Profile.snapshots then return cb({ ok = false, error = Text('err_no_access') }) end
    if GetResourceState('screenshot-basic') ~= 'started' then return cb({ ok = false, error = Text('err_snap_missing') }) end
    if shooting then return cb({ ok = false, error = Text('err_snap_failed') }) end
    shooting = true
    local ped = PlayerPedId()
    local onFoot = not IsPedInAnyVehicle(ped, false)
    if onFoot then Laptop.Hold(false) end
    local front = GetOffsetFromEntityInWorldCoords(ped, 0.0, 0.9, 0.62)
    local cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    SetCamCoord(cam, front.x + 0.0, front.y + 0.0, front.z + 0.0)
    PointCamAtPedBone(cam, ped, 31086, 0.0, 0.0, 0.04, true)
    SetCamFov(cam, 38.0)
    RenderScriptCams(true, false, 0, true, true)
    local framing = true
    CreateThread(function()
        while framing do
            HideHudAndRadarThisFrame()
            Wait(0)
        end
    end)
    Wait(700)
    local data = Snapshot.Take()
    framing = false
    RenderScriptCams(false, false, 0, true, true)
    DestroyCam(cam, false)
    if onFoot and UI.app == 'laptop' then Laptop.Hold(true) end
    shooting = false
    if not data then return cb({ ok = false, error = Text('err_snap_failed') }) end
    cb({ ok = true, image = data })
end)
