Police = {}

function Police.StreetStarted(race, origin)
    local alert = Config.Street.alert
    if not alert or (alert.chance or 0) <= 0 or not origin then return end
    if math.random() > alert.chance then return end
    SetTimeout((alert.delay or 0) * 1000, function()
        if not Races.list[race.id] or race.status == 'done' then return end
        Dispatch.Alert({
            code = alert.code, title = alert.title, coords = { x = origin.x, y = origin.y, z = origin.z },
            description = Text('police_alert', { count = race.starters or 2 }),
            sprite = alert.sprite, colour = alert.colour,
        })
    end)
end
