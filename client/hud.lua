Hud = {}

function Hud.Countdown(ms, lights)
    UI.Send('hud:countdown', { ms = ms, lights = lights })
end

function Hud.Update(r, now)
    local pos, of = Race.Position(r)
    local step = r.route[r.next] or r.route[#r.route]
    local rows = {}
    for i, row in ipairs(Race.standings) do
        if i > 8 then break end
        rows[#rows + 1] = { p = row.p, a = row.a, g = row.g, c = row.c, f = row.f, d = row.d, me = row.s == r.me }
    end
    UI.Send('hud:race', {
        name = r.name, type = r.type, pos = pos, of = of, lap = step and step.lap or r.laps, laps = r.laps,
        elapsed = now - r.goAt, lapElapsed = now - r.goAt - r.lapStart, best = r.best, last = r.last, delta = r.delta,
        next = math.min(r.next, #r.route), total = #r.route, standings = rows, test = r.test,
    })
end

function Hud.Notice(text)
    UI.Send('hud:notice', { text = text })
end

function Hud.Finished(r)
    UI.Send('hud:finished', { time = r.time, best = r.best, test = r.test })
end

function Hud.Results(data)
    UI.Send('hud:results', data)
end

function Hud.Tree(data)
    UI.Send('hud:tree', data)
end

function Hud.Hide()
    UI.Send('hud:hide', {})
end
