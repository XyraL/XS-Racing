Laptop, Staff = { unlocked = {} }, {}

local fails, lastTry = {}, {}

function Laptop.Throttle(src)
    local now = GetGameTimer()
    if lastTry[src] and now - lastTry[src] < 1000 then return true end
    lastTry[src] = now
    return false
end

function Laptop.Item()
    local item = Config.Laptop.item
    if type(item) ~= 'string' or item == '' or item == 'false' or item == 'none' then return nil end
    return item
end

function Laptop.Needed()
    return Config.Laptop.requireItem ~= false and Laptop.Item() ~= nil
end

function Laptop.Allowed(src)
    if not Laptop.Needed() then return true end
    return Inventory.Has(src, Laptop.Item())
end

function Laptop.PinOn()
    return Config.Laptop.pin ~= false
end

function Laptop.ValidPin(pin)
    if type(pin) ~= 'string' and type(pin) ~= 'number' then return nil end
    pin = tostring(pin)
    local len = Config.Laptop.pinLength
    if not pin:match('^%d+$') or #pin < len.min or #pin > len.max then return nil end
    return pin
end

function Laptop.State(racer, src)
    if not Laptop.PinOn() or not racer then return nil end
    if Laptop.unlocked[src] == racer.citizenid then return nil end
    return racer.profile.pin and 'pin' or 'set'
end

function Laptop.Check(src)
    if not Laptop.Allowed(src) then return Text('err_no_laptop') end
    local racer = Racers.Of(src)
    if not racer and Laptop.PinOn() then return Text('err_no_racer') end
    if Laptop.State(racer, src) then return Text('err_locked') end
    return nil
end

function Laptop.Wrap(fn)
    return function(src, ...)
        local err = Laptop.Check(src)
        if err then return { ok = false, error = err } end
        return fn(src, ...)
    end
end

local function lockedFor(citizenid)
    local f = fails[citizenid]
    if not f or not f.until_at then return 0 end
    local left = f.until_at - os.time()
    if left <= 0 then
        fails[citizenid] = nil
        return 0
    end
    return left
end

local function lockoutText(seconds)
    return Text('err_pin_lockout', { time = ('%d:%02d'):format(math.floor(seconds / 60), seconds % 60) })
end

local function miss(citizenid)
    local f = fails[citizenid] or { n = 0 }
    f.n = f.n + 1
    fails[citizenid] = f
    if f.n >= Config.Laptop.pinTries then
        f.until_at, f.n = os.time() + Config.Laptop.pinLockout, 0
        return lockoutText(Config.Laptop.pinLockout)
    end
    return nil, Config.Laptop.pinTries - f.n
end

function Laptop.Unlock(src, pin)
    if not Laptop.Allowed(src) then return { ok = false, error = Text('err_no_laptop') } end
    local racer, citizenid = Racers.Of(src)
    if not racer then return { ok = false, error = Text('err_no_racer') } end
    if not racer.profile.pin then return { ok = false, error = Text('err_pin_none') } end
    if Laptop.unlocked[src] == citizenid then return { ok = true } end
    local wait = lockedFor(citizenid)
    if wait > 0 then return { ok = false, error = lockoutText(wait) } end
    if Laptop.Throttle(src) then return { ok = false, error = Text('err_slow_down') } end
    pin = Laptop.ValidPin(pin)
    if not pin or not VerifyPasswordHash(pin, racer.profile.pin) then
        local out, left = miss(citizenid)
        return { ok = false, error = out or Text('err_pin_wrong', { left = left }) }
    end
    fails[citizenid] = nil
    Laptop.unlocked[src] = citizenid
    return { ok = true }
end

function Laptop.SetPin(src, pin, current)
    if not Laptop.PinOn() then return { ok = false, error = Text('err_no_access') } end
    if not Laptop.Allowed(src) then return { ok = false, error = Text('err_no_laptop') } end
    local racer, citizenid = Racers.Of(src)
    if not racer then return { ok = false, error = Text('err_no_racer') } end
    if racer.profile.pin then
        if Laptop.unlocked[src] ~= citizenid then return { ok = false, error = Text('err_locked') } end
        local wait = lockedFor(citizenid)
        if wait > 0 then return { ok = false, error = lockoutText(wait) } end
        if not Laptop.ValidPin(pin) then
            return { ok = false, error = Text('err_pin_format', { min = Config.Laptop.pinLength.min, max = Config.Laptop.pinLength.max }) }
        end
        if Laptop.Throttle(src) then return { ok = false, error = Text('err_slow_down') } end
        local old = Laptop.ValidPin(current)
        if not old or not VerifyPasswordHash(old, racer.profile.pin) then
            return { ok = false, error = miss(citizenid) or Text('err_pin_current') }
        end
        fails[citizenid] = nil
    end
    pin = Laptop.ValidPin(pin)
    if not pin then return { ok = false, error = Text('err_pin_format', { min = Config.Laptop.pinLength.min, max = Config.Laptop.pinLength.max }) } end
    if not racer.profile.pin and Laptop.Throttle(src) then return { ok = false, error = Text('err_slow_down') } end
    racer.profile.pin = GetPasswordHash(pin)
    Profiles.Save(racer)
    Laptop.unlocked[src] = citizenid
    return { ok = true }
end

function Laptop.ResetPin(racer)
    racer.profile.pin = nil
    Profiles.Save(racer)
    fails[racer.citizenid] = nil
    for src, cid in pairs(Laptop.unlocked) do
        if cid == racer.citizenid then Laptop.unlocked[src] = nil end
    end
end

function Laptop.Forget(src)
    Laptop.unlocked[src] = nil
end

function Laptop.Dropped(src)
    Laptop.unlocked[src] = nil
    lastTry[src] = nil
end

function Staff.Is(src)
    if Framework.IsAdmin(src) then return true end
    local job, grade = Framework.GetJob(src)
    local need = job and Config.Official.jobs[job]
    return need ~= nil and grade >= need
end

function Staff.IsPolice(src)
    local job = Framework.GetJob(src)
    return job ~= nil and Util.Has(Config.Street.policeJobs, job)
end

if Config.Admin.pinCommand and Config.Admin.pinCommand ~= '' then
    RegisterCommand(Config.Admin.pinCommand, function(src, args)
        local function reply(text)
            if src == 0 then print('[XS-Racing] ' .. text) else Framework.Notify(src, text, 'inform') end
        end
        if src ~= 0 and not Framework.IsAdmin(src) then return reply(Text('err_no_access')) end
        local who = args[1]
        if not who or who == '' then return reply(Text('pin_reset_usage', { command = Config.Admin.pinCommand })) end
        local racer
        local target = tonumber(who)
        if target and GetPlayerName(target) then
            racer = Racers.Of(target)
        else
            local row = Store.RacerByAlias(Util.Clean(who, 32))
            racer = row and Racers.Load(row.citizenid) or nil
        end
        if not racer then return reply(Text('err_no_racer')) end
        Laptop.ResetPin(racer)
        reply(Text('pin_reset_done', { name = racer.alias }))
    end, false)
end
