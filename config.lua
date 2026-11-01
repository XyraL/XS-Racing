Config = {}

Config.Debug = false
Config.Locale = 'en'

Config.Bridges = {
    framework = 'auto', -- 'auto', 'qbox' or 'qbcore'
    inventory = 'auto', -- 'auto', 'ox_inventory', 'qb-inventory', 'qs-inventory', 'ps-inventory' ...
    keys = 'auto',      -- keys for the builder's test car: 'auto', 'none' or a keys resource name
    dispatch = 'auto',  -- police alerts for street races: 'auto', 'none', 'ps-dispatch', 'qs-dispatch', 'cd_dispatch', 'core_dispatch', 'rcore_dispatch', 'linden_outlawalert'
    phone = 'auto',     -- the racing app and its notifications: 'auto', 'none', 'XS-Phone', 'lb-phone', 'qs-smartphone-pro', 'qs-smartphone', 'gksphone', 'okokPhone', 'yseries' ...
}

-- The legal side. A racing app anyone can use to find tracks, sign up for events, run tournaments and build tracks.
-- It goes on the phone, and /racing opens it full screen. No tablet and no PIN.
Config.Hub = {
    enabled = true,
    command = 'racing', -- '' for no command
    key = '',           -- a default key for it, like 'F6'. '' for none
    phoneApp = true,    -- put the app on the phone
    appName = 'XS-Racing',
}

-- Who can build any track and run the staff tools.
Config.Admin = {
    command = 'racebuilder',
    ace = 'xs.racing.admin',     -- add_ace group.admin xs.racing.admin allow
    groups = { 'admin', 'god' }, -- framework permission groups that count as admin too
    pinCommand = 'racepin',      -- /racepin [server id or racer name] wipes a tablet PIN so they can set a new one
}

-- The racing tablet (item racing_laptop). Set requireItem to false and /race opens it without the item.
Config.Laptop = {
    requireItem = true,
    item = 'racing_laptop', -- using this item opens the laptop either way
    command = 'race',
    key = '', -- a default key for the tablet, like 'F7'. '' for none
    -- What the player holds while it's open on foot. Tune offset and rotation if a prop sits wrong.
    prop = 'prop_cs_tablet', bone = 60309, offset = vec3(0.03, 0.002, -0.0), rotation = vec3(10.0, 160.0, 0.0),
    dict = 'amb@code_human_in_bus_passenger_idles@female@tablet@base', clip = 'base',
    -- Racers set a PIN with their handle and the tablet asks for it every time it opens. false to turn it off.
    pin = true,
    pinLength = { min = 4, max = 6 },
    pinTries = 5,     -- wrong PINs in a row before the tablet locks them out
    pinLockout = 300, -- seconds they stay locked out
}

-- Racer names are what everyone sees on flyers, the ladder and results.
Config.Racer = {
    nameMin = 3,
    nameMax = 16,
    renameDays = 7, -- days between name changes
}

-- What racers can put on their identity card. It shows on the board, the ladder and results too.
Config.Profile = {
    bioMax = 80,
    accents = { '#b6ff3b', '#e8452c', '#f2b630', '#3fb950', '#2f81f7', '#a371f7', '#f778ba', '#39c5cf', '#e6edf3' },
    -- Photo links are only taken from these hosts. Keep it short: a random host can log your players' IPs.
    photoHosts = { 'i.imgur.com', 'r2.fivemanage.com', 'api.fivemanage.com', 'media.fivemerr.com' },
    snapshots = true,     -- racers can take their photo in game. Needs screenshot-basic. The script keeps the photo itself, no upload site
    snapshotSize = 60000, -- biggest snapshot the server keeps, in characters
    -- Titles racers earn and pick from. stat is one of: races, wins, podiums, earned, peak, records, drag, official, built.
    -- drag and official count wins, built counts races run on routes they made. A title with no stat is everyone's.
    -- Season champions get a 'Season N Champ' title on top of these.
    titles = {
        { id = 'fresh', label = 'Fresh Plates' },
        { id = 'first_blood', label = 'First Blood', stat = 'wins', count = 1 },
        { id = 'regular', label = 'Night Regular', stat = 'races', count = 25 },
        { id = 'podium', label = 'Podium Regular', stat = 'podiums', count = 10 },
        { id = 'veteran', label = 'Veteran', stat = 'races', count = 100 },
        { id = 'street_king', label = 'Street King', stat = 'wins', count = 50 },
        { id = 'drag_king', label = 'Drag King', stat = 'drag', count = 10 },
        { id = 'record', label = 'Record Holder', stat = 'records', count = 1 },
        { id = 'track_boss', label = 'Track Boss', stat = 'records', count = 5 },
        { id = 'pro', label = 'Pro Circuit', stat = 'official', count = 1 },
        { id = 'high_roller', label = 'High Roller', stat = 'earned', count = 100000 },
        { id = 'legend', label = 'Living Legend', stat = 'peak', count = 1500 },
        { id = 'architect', label = 'Architect', stat = 'built', count = 25 },
    },
}

-- Official events: scheduled by admins and by these jobs (job name = lowest grade that can run events).
Config.Official = {
    jobs = { raceorg = 0 },
    name = 'XS-Racing', -- who official events are run by, on the posters and entry lists
    lobbyMinutes = 15,  -- the entry list opens this long before the start
    announce = { 10, 2 }, -- minutes before the start that every player is told
    account = 'bank',   -- where official buy-ins come from and prizes go
    canBuild = true,    -- event staff can build and verify tracks
    blip = { sprite = 315, colour = 5, scale = 0.9 },
}

-- Community events: any racer can book a race on a published track in the app, and others sign up for it.
Config.Events = {
    community = true,
    perRacer = 2,     -- upcoming events one racer can host at once
    minLead = 5,      -- minutes ahead an event has to be booked
    maxDays = 14,     -- how far ahead
    account = 'bank', -- where community buy-ins come from and prizes go
}

-- Championships score points over several rounds. Brackets are head to head and the winner goes through.
Config.Tournaments = {
    create = 'staff', -- who can set one up: 'staff' (admins and event staff) or 'anyone'
    maxEntrants = 32,
    maxRounds = 8,
    points = { 25, 18, 15, 12, 10, 8, 6, 4, 2, 1 }, -- championship points by finishing place
    prizes = { 0.6, 0.3, 0.1 }, -- how the prize pool splits between 1st, 2nd and 3rd
    account = 'bank',
    checkIn = 3,      -- minutes both racers get to join a bracket match
    gap = 1,          -- minutes between bracket matches
}

-- Street races: anyone with a tablet can host one.
Config.Street = {
    account = 'cash',
    policeJobs = { 'police', 'sheriff', 'bcso', 'sasp', 'lspd' }, -- these jobs can't host or join street races
    alert = {
        chance = 0.4,  -- chance a street race tips off the police when it starts. 0 to turn off
        delay = 20,    -- seconds after the start
        code = '10-94',
        title = 'Street race in progress',
        sprite = 315, colour = 1,
    },
}

Config.Tracks = {
    playersCanBuild = true, -- racers can build their own tracks
    needLaptop = false,     -- true and only racers carrying the tablet can build
    minRaces = 0,           -- races a racer needs before they can build. 0 = any racer
    perPlayer = 10,         -- tracks each racer can own, drafts included
    maxCheckpoints = 80,
    maxGrid = 16,
    maxProps = 250,
    width = { min = 6.0, max = 40.0, default = 14.0 },
    propDistance = 300.0, -- props show for players this close while a race runs on the track
    propReach = 40.0,     -- props a racer places must be this close to their route. Staff can place them anywhere
}

-- Sharing tracks. Racers publish what they build, and everyone can find, rate, favourite and remix it in the app.
Config.Discover = {
    tags = { 'City', 'Highway', 'Mountain', 'Offroad', 'Coastal', 'Technical', 'High speed', 'Beginner', 'Drift', 'Scenic' },
    maxTags = 3,
    rateNeedsRace = true, -- only racers who have raced a track can rate it
    remix = true,         -- racers can copy a published track into their own drafts
    trendingDays = 7,     -- trending counts races from this many days
    covers = true,        -- authors can take a cover photo for their track in game. Needs screenshot-basic
    coverSize = 90000,    -- biggest cover the server keeps, in characters
}

Config.Race = {
    minRacers = 2,
    maxRacers = 16,
    maxLaps = 20,
    delays = { 0, 2, 5, 10 }, -- start delays a host can pick, in minutes. 0 = the host starts it
    startRange = 75.0,  -- racers further than this from the grid at the start are dropped and refunded
    snapToGrid = true,  -- put racers in their grid slot for the countdown
    gridOrder = 'random', -- 'random', 'rating' (best at the back) or 'joined'
    countdown = 5,      -- seconds of start lights
    finishWindow = 60,  -- seconds everyone else gets after the winner crosses the line
    outOfCar = 20,      -- seconds out of the car before you're out of the race
    pitSeconds = 3,     -- seconds stopped in a pit box to fix the car, on circuits that have a pit lane
    ghost = 'lap',      -- default ghosting: 'off', 'lap' (until the first lap is done) or 'race'
    ghostSeconds = 30,  -- how long 'lap' ghosting lasts in a sprint
    maxMinutes = 30,    -- a race still running after this long is called
    lobbyMinutes = 30,  -- a street run nobody starts is called off and refunded after this long
    blockedClasses = { 13, 14, 15, 16, 21 }, -- GTA vehicle classes that can't race (cycles, boats, helis, planes, trains)
}

Config.BuyIn = {
    min = 0,
    max = 50000,
    houseCut = 0.0, -- share of every pot that disappears, 0.0 to 1.0
}

-- How the pot is split, by the number of racers who started.
Config.Payout = {
    { racers = 2, split = { 1.0 } },
    { racers = 3, split = { 0.7, 0.3 } },
    { racers = 5, split = { 0.6, 0.3, 0.1 } },
    { racers = 8, split = { 0.5, 0.25, 0.15, 0.1 } },
}

Config.Ranked = {
    start = 1000,
    k = 32,
    provisional = 5,     -- a racer's first races move their rating twice as far
    minRacers = 2,
    verifiedOnly = true, -- ranked races only on tracks staff have verified
    ranks = {
        { at = 0, label = 'Rookie' },
        { at = 1050, label = 'Runner' },
        { at = 1150, label = 'Wheelman' },
        { at = 1300, label = 'Ace' },
        { at = 1500, label = 'Legend' },
    },
}

Config.Seasons = {
    days = 28,
    softReset = 0.5, -- ratings move this far back toward the start rating when a season ends
}

Config.Crews = {
    max = 8,
    cost = 5000,
    account = 'bank',
    points = { 25, 18, 15, 12, 10, 8, 6, 4, 2, 1 }, -- season points by finishing place in ranked races
    colours = { '#e8452c', '#f2b630', '#3fb950', '#2f81f7', '#a371f7', '#f778ba', '#e6edf3', '#39c5cf' },
}

-- Car classes a race can be locked to, taken from GTA's own vehicle classes.
-- gta is the list of GTA class numbers that count. Put several in one entry to group them.
-- 0 Compacts, 1 Sedans, 2 SUVs, 3 Coupes, 4 Muscle, 5 Sports Classics, 6 Sports, 7 Super, 8 Motorcycles, 9 Off-road,
-- 10 Industrial, 11 Utility, 12 Vans, 17 Service, 18 Emergency, 19 Military, 20 Commercial, 22 Open Wheel
-- Boats, aircraft, bicycles and trains can never race (Config.Race.blockedClasses).
Config.Classes = {
    { id = 'compacts', label = 'Compacts', gta = { 0 } },
    { id = 'sedans', label = 'Sedans', gta = { 1 } },
    { id = 'suvs', label = 'SUVs', gta = { 2 } },
    { id = 'coupes', label = 'Coupes', gta = { 3 } },
    { id = 'muscle', label = 'Muscle', gta = { 4 } },
    { id = 'classics', label = 'Sports classics', gta = { 5 } },
    { id = 'sports', label = 'Sports', gta = { 6 } },
    { id = 'super', label = 'Super', gta = { 7 } },
    { id = 'motorcycles', label = 'Motorcycles', gta = { 8 } },
    { id = 'offroad', label = 'Off-road', gta = { 9 } },
    { id = 'openwheel', label = 'Open wheel', gta = { 22 } },
}

Config.Drag = {
    tree = 'sportsman', -- 'sportsman': ambers one after another, 0.5 s apart. 'pro': all ambers together, 0.4 s
    stage = 4,          -- seconds staged before the tree drops
    timeout = 40,       -- seconds after the green before the run is called
    units = 'mph',      -- 'mph' or 'kmh' on the timeslip
}

Config.AntiCheat = {
    slack = 35.0,    -- metres the server allows between a racer and a checkpoint they say they passed
    maxSpeed = 160.0, -- metres a second no car can beat between two checkpoints
    strikes = 3,     -- bad checkpoints before a racer is disqualified
}

Config.Checkpoints = {
    normal = 0, lap = 3, finish = 4, -- native checkpoint types: arrow, lap arrow, chequered flag
    colour = { 255, 186, 32, 130 },
    icon = { 255, 255, 255, 220 },
    nextColour = { 255, 255, 255, 70 },
    height = 6.0,
}

-- The prop library in the track studio. Add any object model you like to a group, or make a new group.
Config.Props = {
    { group = 'Cones', items = {
        { model = 'prop_roadcone02a', label = 'Traffic cone' },
        { model = 'prop_roadcone02b', label = 'Traffic cone, worn' },
        { model = 'prop_roadcone01a', label = 'Tall cone' },
        { model = 'prop_roadcone01b', label = 'Tall cone, worn' },
        { model = 'prop_mp_cone_01', label = 'Race cone' },
        { model = 'prop_mp_cone_02', label = 'Race cone 2' },
        { model = 'prop_mp_cone_03', label = 'Race cone 3' },
        { model = 'prop_mp_cone_04', label = 'Race cone 4' },
        { model = 'prop_trafficdiv_01', label = 'Lane divider' },
        { model = 'prop_trafficdiv_02', label = 'Lane divider, long' },
    } },
    { group = 'Barriers', items = {
        { model = 'prop_mp_barrier_02b', label = 'Crowd barrier' },
        { model = 'prop_mp_barrier_02', label = 'Crowd barrier 2' },
        { model = 'prop_mp_barrier_01', label = 'Race barrier' },
        { model = 'prop_mp_barrier_01b', label = 'Race barrier 2' },
        { model = 'prop_mp_arrow_barrier_01', label = 'Arrow barrier' },
        { model = 'prop_barrier_work05', label = 'Road works barrier' },
        { model = 'prop_barrier_work01a', label = 'Road works barrier 2' },
        { model = 'prop_barrier_work06a', label = 'Road works barrier 3' },
        { model = 'prop_mp_conc_barrier_01', label = 'Concrete barrier' },
        { model = 'prop_barier_conc_01a', label = 'Jersey barrier' },
        { model = 'prop_barier_conc_02a', label = 'Jersey barrier 2' },
        { model = 'prop_barier_conc_03a', label = 'Jersey barrier 3' },
        { model = 'prop_barier_conc_05a', label = 'Jersey barrier, long' },
        { model = 'prop_barrier_wat_03a', label = 'Water barrier' },
        { model = 'prop_barrier_wat_04a', label = 'Water barrier 2' },
        { model = 'prop_sec_barier_01a', label = 'Security barrier' },
        { model = 'prop_fnclink_03a', label = 'Chain fence' },
        { model = 'prop_fnclink_03b', label = 'Chain fence 2' },
    } },
    { group = 'Tyres', items = {
        { model = 'prop_tyre_wall_01', label = 'Tyre wall' },
        { model = 'prop_tyre_wall_01b', label = 'Tyre wall 2' },
        { model = 'prop_tyre_wall_02', label = 'Tyre wall, long' },
        { model = 'prop_tyre_wall_02b', label = 'Tyre wall, long 2' },
        { model = 'prop_tyre_wall_03', label = 'Tyre wall, curved' },
        { model = 'prop_tyre_wall_03b', label = 'Tyre wall, curved 2' },
        { model = 'prop_tyre_wall_04', label = 'Tyre wall, tall' },
        { model = 'prop_tyre_wall_05', label = 'Tyre wall, low' },
        { model = 'prop_offroad_tyres01', label = 'Tyre stack' },
        { model = 'prop_offroad_tyres02', label = 'Tyre stack 2' },
        { model = 'prop_rub_tyre_01', label = 'Loose tyre' },
        { model = 'stt_prop_tyre_wall_01', label = 'Track tyre wall 1' },
        { model = 'stt_prop_tyre_wall_02', label = 'Track tyre wall 2' },
        { model = 'stt_prop_tyre_wall_03', label = 'Track tyre wall 3' },
        { model = 'stt_prop_tyre_wall_04', label = 'Track tyre wall 4' },
        { model = 'stt_prop_tyre_wall_05', label = 'Track tyre wall 5' },
        { model = 'stt_prop_tyre_wall_06', label = 'Track tyre wall 6' },
        { model = 'stt_prop_tyre_wall_07', label = 'Track tyre wall 7' },
        { model = 'stt_prop_tyre_wall_08', label = 'Track tyre wall 8' },
        { model = 'stt_prop_tyre_wall_09', label = 'Track tyre wall 9' },
    } },
    { group = 'Start and finish', items = {
        { model = 'stt_prop_race_start_line_01', label = 'Start line' },
        { model = 'stt_prop_race_start_line_01b', label = 'Start line 2' },
        { model = 'stt_prop_race_start_line_02', label = 'Start line, wide' },
        { model = 'stt_prop_race_start_line_02b', label = 'Start line, wide 2' },
        { model = 'stt_prop_race_start_line_03', label = 'Start line, chequered' },
        { model = 'stt_prop_race_start_line_03b', label = 'Start line, chequered 2' },
        { model = 'prop_start_finish_line_01', label = 'Finish line strip' },
        { model = 'stt_prop_startline_gantry', label = 'Start gantry' },
        { model = 'stt_prop_race_gantry_01', label = 'Finish gantry' },
        { model = 'stt_prop_track_start', label = 'Track start arch' },
        { model = 'stt_prop_track_start_02', label = 'Track start arch 2' },
        { model = 'prop_tri_start_banner', label = 'Start banner' },
        { model = 'prop_tri_finish_banner', label = 'Finish banner' },
        { model = 'prop_inflatearch_01', label = 'Inflatable arch' },
        { model = 'prop_inflategate_01', label = 'Inflatable gate' },
    } },
    { group = 'Flags and signs', items = {
        { model = 'stt_prop_flagpole_1a', label = 'Flag pole 1' },
        { model = 'stt_prop_flagpole_1b', label = 'Flag pole 2' },
        { model = 'stt_prop_flagpole_1c', label = 'Flag pole 3' },
        { model = 'stt_prop_flagpole_1d', label = 'Flag pole 4' },
        { model = 'stt_prop_flagpole_1e', label = 'Flag pole 5' },
        { model = 'stt_prop_flagpole_1f', label = 'Flag pole 6' },
        { model = 'stt_prop_flagpole_2a', label = 'Flag pole 7' },
        { model = 'stt_prop_flagpole_2b', label = 'Flag pole 8' },
        { model = 'stt_prop_flagpole_2c', label = 'Flag pole 9' },
        { model = 'prop_beachflag_01', label = 'Feather flag' },
        { model = 'prop_beachflag_02', label = 'Feather flag 2' },
        { model = 'prop_flag_ls', label = 'Los Santos flag' },
        { model = 'prop_flag_sa', label = 'San Andreas flag' },
        { model = 'stt_prop_corner_sign_01', label = 'Corner sign 1' },
        { model = 'stt_prop_corner_sign_02', label = 'Corner sign 2' },
        { model = 'stt_prop_corner_sign_03', label = 'Corner sign 3' },
        { model = 'stt_prop_corner_sign_04', label = 'Corner sign 4' },
        { model = 'stt_prop_corner_sign_05', label = 'Corner sign 5' },
        { model = 'stt_prop_corner_sign_06', label = 'Corner sign 6' },
        { model = 'stt_prop_corner_sign_07', label = 'Corner sign 7' },
        { model = 'stt_prop_corner_sign_08', label = 'Corner sign 8' },
        { model = 'stt_prop_sign_circuit_01', label = 'Circuit sign 1' },
        { model = 'stt_prop_sign_circuit_02', label = 'Circuit sign 2' },
        { model = 'stt_prop_sign_circuit_03', label = 'Circuit sign 3' },
        { model = 'stt_prop_sign_circuit_04', label = 'Circuit sign 4' },
        { model = 'stt_prop_sign_circuit_05', label = 'Circuit sign 5' },
        { model = 'stt_prop_sign_circuit_06', label = 'Circuit sign 6' },
        { model = 'ar_prop_ar_arrow_thin_m', label = 'Arrow sign' },
        { model = 'ar_prop_ar_arrow_thin_l', label = 'Arrow sign, large' },
        { model = 'ar_prop_ar_arrow_wide_m', label = 'Wide arrow sign' },
        { model = 'ar_prop_ar_arrow_wide_l', label = 'Wide arrow sign, large' },
    } },
    { group = 'Ramps and jumps', items = {
        { model = 'prop_mp_ramp_01', label = 'Ramp, small' },
        { model = 'prop_mp_ramp_02', label = 'Ramp' },
        { model = 'prop_mp_ramp_03', label = 'Ramp, big' },
        { model = 'stt_prop_ramp_jump_xs', label = 'Jump, extra small' },
        { model = 'stt_prop_ramp_jump_s', label = 'Jump, small' },
        { model = 'stt_prop_ramp_jump_m', label = 'Jump' },
        { model = 'stt_prop_ramp_jump_l', label = 'Jump, large' },
        { model = 'stt_prop_ramp_jump_xl', label = 'Jump, extra large' },
        { model = 'stt_prop_ramp_jump_xxl', label = 'Jump, huge' },
        { model = 'stt_prop_stunt_jump15', label = 'Kicker 15°' },
        { model = 'stt_prop_stunt_jump30', label = 'Kicker 30°' },
        { model = 'stt_prop_stunt_jump45', label = 'Kicker 45°' },
        { model = 'stt_prop_track_jump_01a', label = 'Track jump' },
        { model = 'stt_prop_ramp_adj_flip_s', label = 'Flip ramp, small' },
        { model = 'stt_prop_ramp_adj_flip_m', label = 'Flip ramp' },
        { model = 'stt_prop_stunt_landing_zone_01', label = 'Landing zone' },
    } },
    { group = 'Stunt track', items = {
        { model = 'stt_prop_track_straight_s', label = 'Straight, short' },
        { model = 'stt_prop_track_straight_m', label = 'Straight' },
        { model = 'stt_prop_track_straight_l', label = 'Straight, long' },
        { model = 'stt_prop_track_bend_5d', label = 'Bend 5°' },
        { model = 'stt_prop_track_bend_15d', label = 'Bend 15°' },
        { model = 'stt_prop_track_bend_30d', label = 'Bend 30°' },
        { model = 'stt_prop_track_bend_m', label = 'Bend 45°' },
        { model = 'stt_prop_track_bend_l', label = 'Bend 90°' },
        { model = 'stt_prop_track_bend_180d', label = 'Hairpin' },
        { model = 'stt_prop_track_chicane_l', label = 'Chicane left' },
        { model = 'stt_prop_track_chicane_r', label = 'Chicane right' },
        { model = 'stt_prop_track_cross', label = 'Crossroads' },
        { model = 'stt_prop_track_fork', label = 'Fork' },
        { model = 'stt_prop_wallride_01', label = 'Wall ride' },
        { model = 'stt_prop_wallride_45l', label = 'Wall ride 45° left' },
        { model = 'stt_prop_wallride_45r', label = 'Wall ride 45° right' },
        { model = 'stt_prop_wallride_90l', label = 'Wall ride 90° left' },
        { model = 'stt_prop_wallride_90r', label = 'Wall ride 90° right' },
        { model = 'stt_prop_ramp_adj_loop', label = 'Loop' },
        { model = 'stt_prop_ramp_spiral_s', label = 'Spiral, small' },
        { model = 'stt_prop_ramp_spiral_m', label = 'Spiral' },
        { model = 'stt_prop_stunt_bblock_sml1', label = 'Block, small' },
        { model = 'stt_prop_stunt_bblock_mdm1', label = 'Block' },
        { model = 'stt_prop_stunt_bblock_lrg1', label = 'Block, large' },
        { model = 'stt_prop_stunt_bblock_huge_01', label = 'Block, huge' },
        { model = 'stt_prop_track_block_01', label = 'Track block' },
    } },
    { group = 'Gates and hoops', items = {
        { model = 'ar_prop_ar_neon_gate_01a', label = 'Neon gate' },
        { model = 'ar_prop_ar_neon_gate_02a', label = 'Neon gate 2' },
        { model = 'ar_prop_ar_neon_gate_03a', label = 'Neon gate 3' },
        { model = 'ar_prop_ar_neon_gate_04a', label = 'Neon gate 4' },
        { model = 'ar_prop_ar_neon_gate_05a', label = 'Neon gate 5' },
        { model = 'ar_prop_ar_neon_gate4x_01a', label = 'Neon gate, wide' },
        { model = 'ar_prop_ar_checkpoint_s', label = 'Checkpoint arch, small' },
        { model = 'ar_prop_ar_checkpoint_m', label = 'Checkpoint arch' },
        { model = 'ar_prop_ar_checkpoint_l', label = 'Checkpoint arch, large' },
        { model = 'stt_prop_hoop_small_01', label = 'Hoop' },
        { model = 'stt_prop_hoop_tyre_01a', label = 'Tyre hoop' },
        { model = 'stt_prop_hoop_constraction_01a', label = 'Construction hoop' },
    } },
    { group = 'Lights', items = {
        { model = 'prop_worklight_03b', label = 'Work light' },
        { model = 'prop_worklight_01a', label = 'Work light 2' },
        { model = 'prop_worklight_02a', label = 'Work light 3' },
        { model = 'prop_worklight_04a', label = 'Work light 4' },
        { model = 'prop_air_lights_02a', label = 'Light tower' },
        { model = 'prop_air_lights_02b', label = 'Light tower 2' },
        { model = 'prop_air_lights_01a', label = 'Runway light' },
        { model = 'prop_ind_light_01a', label = 'Flood light' },
        { model = 'prop_ind_light_02a', label = 'Flood light 2' },
        { model = 'prop_spot_01', label = 'Spotlight' },
        { model = 'prop_streetlight_01', label = 'Street light' },
        { model = 'prop_flare_01', label = 'Road flare' },
    } },
    { group = 'Crowd and paddock', items = {
        { model = 'prop_bleachers_01', label = 'Bleachers' },
        { model = 'prop_bleachers_02', label = 'Bleachers 2' },
        { model = 'prop_bleachers_03', label = 'Bleachers 3' },
        { model = 'prop_bleachers_04', label = 'Bleachers 4' },
        { model = 'prop_bleachers_05', label = 'Bleachers 5' },
        { model = 'prop_gazebo_01', label = 'Gazebo' },
        { model = 'prop_gazebo_02', label = 'Gazebo 2' },
        { model = 'prop_gazebo_03', label = 'Gazebo 3' },
        { model = 'prop_parasol_01', label = 'Parasol' },
        { model = 'prop_parasol_02', label = 'Parasol 2' },
        { model = 'prop_table_03', label = 'Table' },
        { model = 'prop_table_05', label = 'Table 2' },
        { model = 'prop_chair_04a', label = 'Chair' },
        { model = 'prop_chair_08', label = 'Chair 2' },
        { model = 'prop_portaloo_01a', label = 'Portaloo' },
        { model = 'stt_prop_speakerstack_01a', label = 'Speaker stack' },
        { model = 'stt_prop_race_tannoy', label = 'Tannoy' },
    } },
    { group = 'Pit lane', items = {
        { model = 'prop_toolchest_01', label = 'Tool chest' },
        { model = 'prop_toolchest_02', label = 'Tool chest 2' },
        { model = 'prop_toolchest_04', label = 'Tool chest 3' },
        { model = 'prop_toolchest_05', label = 'Tool chest 4' },
        { model = 'prop_tool_bench02', label = 'Work bench' },
        { model = 'prop_compressor_01', label = 'Compressor' },
        { model = 'prop_compressor_03', label = 'Compressor 2' },
        { model = 'prop_carjack', label = 'Car jack' },
        { model = 'prop_tyre_rack_01', label = 'Tyre rack' },
        { model = 'prop_jerrycan_01a', label = 'Jerry can' },
        { model = 'prop_gascyl_01a', label = 'Gas bottle' },
        { model = 'prop_generator_03b', label = 'Generator' },
        { model = 'prop_generator_04', label = 'Generator 2' },
    } },
    { group = 'Scenery', items = {
        { model = 'prop_haybale_01', label = 'Hay bale' },
        { model = 'prop_haybale_02', label = 'Hay bale 2' },
        { model = 'prop_haybale_03', label = 'Hay bale 3' },
        { model = 'prop_haybale_stack_01', label = 'Hay stack' },
        { model = 'prop_offroad_bale01', label = 'Round bale' },
        { model = 'prop_offroad_bale02', label = 'Round bale 2' },
        { model = 'prop_offroad_barrel01', label = 'Barrel' },
        { model = 'prop_offroad_barrel02', label = 'Barrel 2' },
        { model = 'prop_container_01a', label = 'Container' },
        { model = 'prop_container_01b', label = 'Container 2' },
        { model = 'prop_container_01c', label = 'Container 3' },
        { model = 'prop_crate_01a', label = 'Crate' },
        { model = 'prop_crate_03a', label = 'Crate 2' },
    } },
}

-- Ready-made groups of props placed in one go. x is metres to the right, y metres ahead, h the turn on top of yours.
Config.Kits = {
    { id = 'start', label = 'Start area', items = {
        { m = 'stt_prop_startline_gantry', x = 0.0, y = 0.0 },
        { m = 'stt_prop_flagpole_1a', x = -11.0, y = 1.0 }, { m = 'stt_prop_flagpole_1a', x = 11.0, y = 1.0 },
        { m = 'prop_air_lights_02a', x = -15.0, y = -6.0, h = 90.0 }, { m = 'prop_air_lights_02a', x = 15.0, y = -6.0, h = -90.0 },
    } },
    { id = 'finish', label = 'Finish line', items = {
        { m = 'stt_prop_race_gantry_01', x = 0.0, y = 0.0 },
        { m = 'prop_beachflag_01', x = -10.0, y = 2.0 }, { m = 'prop_beachflag_01', x = 10.0, y = 2.0 },
        { m = 'stt_prop_speakerstack_01a', x = -13.0, y = -2.0, h = 90.0 }, { m = 'stt_prop_speakerstack_01a', x = 13.0, y = -2.0, h = -90.0 },
    } },
    { id = 'chicane', label = 'Cone chicane', items = {
        { m = 'prop_mp_cone_01', x = -4.0, y = 0.0 }, { m = 'prop_mp_cone_01', x = -2.0, y = 6.0 }, { m = 'prop_mp_cone_01', x = 0.0, y = 12.0 },
        { m = 'prop_mp_cone_01', x = 4.0, y = 18.0 }, { m = 'prop_mp_cone_01', x = 2.0, y = 24.0 }, { m = 'prop_mp_cone_01', x = 0.0, y = 30.0 },
    } },
    { id = 'corner', label = 'Tyre corner', items = {
        { m = 'prop_tyre_wall_03', x = 0.0, y = 0.0 }, { m = 'prop_tyre_wall_02', x = -4.5, y = -1.0, h = 20.0 }, { m = 'prop_tyre_wall_02', x = 4.5, y = -1.0, h = -20.0 },
    } },
    { id = 'grandstand', label = 'Grandstand', items = {
        { m = 'prop_bleachers_05', x = -9.0, y = 0.0 }, { m = 'prop_bleachers_05', x = 0.0, y = 0.0 }, { m = 'prop_bleachers_05', x = 9.0, y = 0.0 },
        { m = 'stt_prop_speakerstack_01a', x = 15.0, y = 2.0 }, { m = 'prop_ind_light_02a', x = -15.0, y = 2.0 },
    } },
    { id = 'pitbox', label = 'Pit box', items = {
        { m = 'prop_toolchest_05', x = -3.0, y = 0.0, h = 90.0 }, { m = 'prop_tyre_rack_01', x = -3.0, y = 3.0, h = 90.0 },
        { m = 'prop_carjack', x = 0.0, y = 1.5 }, { m = 'prop_compressor_03', x = 3.0, y = 0.0, h = -90.0 }, { m = 'prop_gazebo_02', x = 0.0, y = 0.0 },
    } },
    { id = 'drag', label = 'Drag strip start', items = {
        { m = 'prop_air_lights_02a', x = -9.0, y = 0.0, h = 90.0 }, { m = 'prop_air_lights_02a', x = 9.0, y = 0.0, h = -90.0 },
        { m = 'stt_prop_flagpole_2a', x = -7.0, y = 4.0 }, { m = 'stt_prop_flagpole_2a', x = 7.0, y = 4.0 },
    } },
}

-- The track studio.
Config.Studio = {
    undo = 60,           -- steps you can undo
    snapGrid = 0.5,      -- metres props snap to with grid snap on (B)
    snapAngle = 15,      -- degrees turns snap to with angle snap on (Z)
    layDefaults = { spacing = 6.0, offset = 1.5, turn = 90 }, -- barriers along the route: gap between props, metres outside the gate edge, turn on each prop
    roadSnap = 30.0,     -- furthest a checkpoint moves when you snap it to the road
}

Config.Builder = {
    placementRange = 60.0,
    nudgeStep = 0.05,
    snapToGround = true,
    testVehicle = 'sultan', -- the car a test drive spawns for staff on foot. Racers test in their own car
}

Config.Blips = {
    start = { sprite = 315, colour = 46, scale = 0.9 },
    checkpoint = { sprite = 1, colour = 5, scale = 0.8 },
    finish = { sprite = 38, colour = 0, scale = 0.9 },
}
