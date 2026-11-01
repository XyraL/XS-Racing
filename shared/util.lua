Util = {}

function Util.Clamp(value, low, high)
    value = tonumber(value) or low
    if value < low then return low end
    if value > high then return high end
    return value
end

function Util.Round(value, places)
    local mult = 10 ^ (places or 0)
    return math.floor((tonumber(value) or 0) * mult + 0.5) / mult
end

function Util.Money(amount)
    local whole = tostring(math.floor((tonumber(amount) or 0) + 0.5))
    local negative = whole:sub(1, 1) == '-'
    if negative then whole = whole:sub(2) end
    local grouped = whole:reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', '')
    return (negative and '-$' or '$') .. grouped
end

function Util.Time(ms)
    if not ms then return '--:--.---' end
    ms = math.max(0, math.floor(ms))
    local minutes = math.floor(ms / 60000)
    local seconds = math.floor((ms % 60000) / 1000)
    return ('%d:%02d.%03d'):format(minutes, seconds, ms % 1000)
end

function Util.Dist2(a, b)
    local dx, dy = a.x - b.x, a.y - b.y
    return math.sqrt(dx * dx + dy * dy)
end

function Util.Dist3(a, b)
    local dx, dy, dz = a.x - b.x, a.y - b.y, (a.z or 0.0) - (b.z or 0.0)
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

function Util.Copy(value)
    if type(value) ~= 'table' then return value end
    local out = {}
    for k, v in pairs(value) do out[k] = Util.Copy(v) end
    return out
end

function Util.Shuffle(list)
    for i = #list, 2, -1 do
        local j = math.random(i)
        list[i], list[j] = list[j], list[i]
    end
    return list
end

function Util.Clean(value, max)
    local text = tostring(value or ''):gsub('[%c<>]', ''):gsub('^%s+', ''):gsub('%s+$', ''):gsub('%s+', ' ')
    if not utf8.len(text) then text = text:gsub('[' .. string.char(128) .. '-' .. string.char(255) .. ']', '') end
    local cut = utf8.offset(text, (max or 64) + 1)
    if cut then text = text:sub(1, cut - 1) end
    return text
end

function Util.Has(list, value)
    for _, v in ipairs(list or {}) do
        if v == value then return true end
    end
    return false
end
