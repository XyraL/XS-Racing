local function editable(src)
    local _, staff = Tracks.CanBuild(src)
    local citizenid = Framework.GetCitizenId(src)
    local out = {}
    for _, t in pairs(Tracks.list) do
        if staff or (t.author ~= nil and t.author == citizenid) then
            out[#out + 1] = {
                id = t.id, name = t.name, kind = t.kind, type = t.type, verified = t.verified,
                length = math.floor(t.length + 0.5), checkpoints = #(t.data.checkpoints or {}), author = t.author_name,
                published = t.published, ready = t.ready, updated = t.updated_at, props = #(t.data.props or {}),
                cover = (t.cover_at or 0) > 0 and ('cover:%d:%d'):format(t.id, t.cover_at) or nil,
            }
        end
    end
    table.sort(out, function(a, b) return (a.updated or 0) > (b.updated or 0) end)
    return out
end

Serve('builderOpen', function(src)
    local can, staff, why = Tracks.CanBuild(src)
    if not can then return { ok = false, error = why } end
    return { ok = true, staff = staff, tracks = editable(src) }
end)

Serve('builderTrack', function(src, id)
    local can, staff, why = Tracks.CanBuild(src)
    if not can then return { ok = false, error = why } end
    local t = Tracks.Get(id)
    if not t then return { ok = false, error = Text('err_no_track') } end
    if not staff and t.author ~= Framework.GetCitizenId(src) then return { ok = false, error = Text('err_not_yours') } end
    local draft = Util.Copy(t.data)
    draft.id, draft.name, draft.kind, draft.verified = t.id, t.name, t.kind, t.verified
    draft.published = t.published
    draft.cover = (t.cover_at or 0) > 0 and ('cover:%d:%d'):format(t.id, t.cover_at) or nil
    return { ok = true, draft = draft }
end)

Serve('builderSave', function(src, payload)
    local result = Tracks.Save(src, payload)
    if result.ok then result.tracks = editable(src) end
    return result
end)

RegisterNetEvent('XS-Racing:server:testKeys', function(netId)
    local src = source
    local _, staff = Tracks.CanBuild(src)
    if not staff then return end
    local vehicle = NetworkGetEntityFromNetworkId(tonumber(netId) or 0)
    if vehicle == 0 or not DoesEntityExist(vehicle) then return end
    if GetEntityModel(vehicle) ~= joaat(Config.Builder.testVehicle) or NetworkGetEntityOwner(vehicle) ~= src then return end
    Keys.GiveServer(src, vehicle, GetVehicleNumberPlateText(vehicle))
end)

Serve('builderDelete', function(src, id)
    local result = Tracks.Delete(src, id)
    if result.ok then result.tracks = editable(src) end
    return result
end)
