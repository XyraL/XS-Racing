Rating, Payout, CarClass = {}, {}, {}

function Rating.Expected(a, b)
    return 1 / (1 + 10 ^ ((b - a) / 400))
end

function Rating.Deltas(entries)
    local n = #entries
    local out = {}
    if n < 2 then return out end
    for i, a in ipairs(entries) do
        local k = Config.Ranked.k * (((a.races or 0) < Config.Ranked.provisional) and 2 or 1)
        local sum = 0.0
        for j, b in ipairs(entries) do
            if i ~= j then
                local score = a.place < b.place and 1.0 or (a.place == b.place and 0.5 or 0.0)
                sum = sum + (score - Rating.Expected(a.rating, b.rating))
            end
        end
        out[a.id] = math.floor(k * sum / (n - 1) + 0.5)
    end
    return out
end

function Rating.Rank(rating)
    local ranks = Config.Ranked.ranks
    local index = 1
    for i, rank in ipairs(ranks) do
        if (rating or 0) >= rank.at then index = i end
    end
    return { index = index, label = ranks[index].label, at = ranks[index].at }
end

function Rating.Next(rating)
    for i, rank in ipairs(Config.Ranked.ranks) do
        if (rating or 0) < rank.at then return { index = i, label = rank.label, at = rank.at } end
    end
    return nil
end

function Payout.Split(starters)
    local chosen = { 1.0 }
    for _, row in ipairs(Config.Payout) do
        if starters >= row.racers then chosen = row.split end
    end
    return chosen
end

function Payout.Shares(pot, starters, finishers)
    local split = Payout.Split(starters)
    local shares = {}
    if finishers < 1 or pot <= 0 then return shares end
    local paid = 0
    for place = 1, math.min(#split, finishers) do
        shares[place] = math.floor(pot * split[place])
        paid = paid + shares[place]
    end
    shares[1] = shares[1] + (pot - paid)
    return shares
end

function CarClass.Get(id)
    if type(id) ~= 'string' then return nil end
    for _, class in ipairs(Config.Classes) do
        if class.id == id then return class end
    end
    return nil
end

function CarClass.Pick(id)
    return CarClass.Get(id) and id or 'any'
end

function CarClass.Label(id)
    local class = CarClass.Get(id)
    return class and class.label or nil
end

function CarClass.Of(gta)
    gta = tonumber(gta)
    for _, class in ipairs(Config.Classes) do
        if Util.Has(class.gta, gta) then return class.id end
    end
    return nil
end

function CarClass.Allowed(limit, gta)
    local class = CarClass.Get(limit)
    if not class then return true end
    return Util.Has(class.gta, tonumber(gta))
end

function CarClass.List()
    local out = {}
    for _, class in ipairs(Config.Classes) do out[#out + 1] = { id = class.id, label = class.label } end
    return out
end
