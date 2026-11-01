(() => {
    const params = new URLSearchParams(location.search);
    const scenario = params.get('scenario');
    if (!scenario) return;

    const send = (action, data) => window.dispatchEvent(new MessageEvent('message', { data: { action, data } }));
    const clone = (v) => JSON.parse(JSON.stringify(v));
    const g = (x, y, h, w) => ({ x, y, z: 6, h, w: w || 16 });

    const loop = {
        id: 1, name: 'Terminal Loop', type: 'circuit', kind: 'street', verified: true, author: 'Vinny', races: 41,
        start: g(980, -2980, 270, 18),
        checkpoints: [g(1200, -2985, 270), g(1245, -3190, 180), g(990, -3245, 90), g(770, -3150, 0), g(785, -3005, 270)],
        grid: [{ x: 960, y: -2976, z: 6, w: 270 }, { x: 960, y: -2984, z: 6, w: 270 }, { x: 948, y: -2976, z: 6, w: 270 }, { x: 948, y: -2984, z: 6, w: 270 },
            { x: 936, y: -2976, z: 6, w: 270 }, { x: 936, y: -2984, z: 6, w: 270 }],
        props: [{ m: 'prop_mp_cone_01', x: 1000, y: -2970, z: 6, h: 0 }, { m: 'stt_prop_race_start_line_01', x: 982, y: -2980, z: 6, h: 270 }],
    };
    const hills = {
        id: 2, name: 'Vinewood Hills Run', type: 'sprint', kind: 'street', verified: false, author: 'Rosa_D', races: 7,
        start: g(190, 770, 315), finish: g(1300, 1240, 290),
        checkpoints: [g(360, 900, 300), g(620, 1050, 290), g(880, 1100, 280), g(1100, 1150, 285)],
        grid: [{ x: 180, y: 760, z: 210, w: 315 }, { x: 186, y: 756, z: 210, w: 315 }, { x: 172, y: 752, z: 210, w: 315 }, { x: 178, y: 748, z: 210, w: 315 }],
        props: [],
    };
    const strip = {
        id: 3, name: 'Sandy Strip', type: 'drag', kind: 'street', verified: true, author: 'Marshal', races: 23,
        finish: g(1502, 3552, 0, 20), checkpoints: [],
        grid: [{ x: 1500, y: 3150, z: 40, w: 0 }, { x: 1505, y: 3150, z: 40, w: 0 }], props: [],
    };
    const cup = {
        id: 4, name: 'Port of LS GP', type: 'circuit', kind: 'official', verified: true, author: 'Marshal', races: 3,
        start: g(-260, -2480, 0, 20),
        checkpoints: [g(-250, -2280, 0), g(-60, -2200, 270), g(120, -2380, 180), g(20, -2600, 90), g(-200, -2620, 0)],
        grid: Array.from({ length: 12 }, (_, i) => ({ x: -262 + (i % 2) * 8, y: -2490 - Math.floor(i / 2) * 10, z: 6, w: 0 })), props: [],
    };
    const all = [loop, hills, strip, cup];
    const pathOf = (t) => {
        if (t.type === 'drag') return [t.grid[0], t.finish];
        return [t.start || t.grid[0]].concat(t.checkpoints, [t.type === 'circuit' ? t.start : t.finish]).filter(Boolean);
    };
    const length = (t) => {
        if (t.type === 'drag') return Math.abs(t.finish.y - t.grid[0].y);
        const p = pathOf(t);
        let d = 0;
        for (let i = 1; i < p.length; i++) d += Math.hypot(p[i].x - p[i - 1].x, p[i].y - p[i - 1].y);
        return d;
    };
    const RECORDS = {
        1: [['Izzy', 61234, 'Elegy RH8', 'sports'], ['Vinny', 61890, 'Sultan RS', 'sports'], ['T-Obi', 62411, 'Futo GTX', 'sports'], ['Kato', 63050, 'Jester', 'sports'], ['Nines', 64777, 'Kuruma', 'sports']],
        2: [['Rosa_D', 98411, 'Comet S2', 'sports']],
        3: [['Vinny', 9102, 'Dominator GTX', 'muscle'], ['Kato', 9344, 'Gauntlet', 'muscle']],
        4: [],
    };
    const pub = (t) => ({
        id: t.id, name: t.name, kind: t.kind, type: t.type, verified: t.verified, author: t.author, length: Math.round(length(t)),
        checkpoints: t.checkpoints.length, grid: t.grid.length, laps: 3, class: 'any', races: t.races, props: t.props.length,
        record: RECORDS[t.id][0] ? { alias: RECORDS[t.id][0][0], time: RECORDS[t.id][0][1] } : null,
        sketch: pathOf(t).map((p) => [p.x, p.y]), start: t.start || t.grid[0], mine: t.author === 'Vinny',
    });
    const geo = (t) => ({ id: t.id, name: t.name, type: t.type, grid: t.grid, start: t.start, finish: t.finish, checkpoints: t.checkpoints, props: t.props });

    const ranks = [{ at: 0, label: 'Rookie' }, { at: 1050, label: 'Runner' }, { at: 1150, label: 'Wheelman' }, { at: 1300, label: 'Ace' }, { at: 1500, label: 'Legend' }];
    const FACES = { Vinny: ['#2b3a1f', '#b6ff3b'], Izzy: ['#2a1f3a', '#a371f7'], Rosa_D: ['#3a1f24', '#f778ba'], Kato: ['#1f2c3a', '#39c5cf'], 'T-Obi': ['#3a321f', '#f2b630'] };
    const face = (alias) => {
        const [bg, fg] = FACES[alias] || ['#222', '#aaa'];
        const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="120" height="120"><defs><radialGradient id="g" cx="50%" cy="38%" r="70%"><stop offset="0" stop-color="${fg}" stop-opacity="0.55"/><stop offset="1" stop-color="${bg}"/></radialGradient></defs><rect width="120" height="120" fill="url(#g)"/><circle cx="60" cy="48" r="22" fill="#0d0f0b" opacity="0.8"/><path d="M18 120c6-30 24-42 42-42s36 12 42 42z" fill="#0d0f0b" opacity="0.8"/></svg>`;
        return 'data:image/svg+xml;base64,' + btoa(svg);
    };
    const snap = (alias) => (FACES[alias] ? `snap:${alias}:1700000000` : null);
    const titles = [
        { id: 'fresh', label: 'Fresh Plates', earned: true }, { id: 'first_blood', label: 'First Blood', earned: true, have: 1, need: 1 },
        { id: 'regular', label: 'Night Regular', earned: true, have: 25, need: 25 }, { id: 'podium', label: 'Podium Regular', earned: true, have: 10, need: 10 },
        { id: 'veteran', label: 'Veteran', earned: false, have: 64, need: 100, hint: 'Run 100 races' },
        { id: 'street_king', label: 'Street King', earned: false, have: 19, need: 50, hint: 'Win 50 race(s)' },
        { id: 'drag_king', label: 'Drag King', earned: false, have: 4, need: 10, hint: 'Win 10 drag races' },
        { id: 'record', label: 'Record Holder', earned: true, have: 1, need: 1 }, { id: 'track_boss', label: 'Track Boss', earned: false, have: 3, need: 5, hint: 'Hold the record on 5 route(s)' },
        { id: 'pro', label: 'Pro Circuit', earned: false, have: 0, need: 1, hint: 'Win 1 official event(s)' },
        { id: 'season:2', label: 'Season 2 Champ', earned: true, special: true },
    ];
    const racer = {
        alias: 'Vinny', rating: 1342, peak: 1388, rank: 'Ace', rankIndex: 4, next: { label: 'Legend', at: 1500 },
        races: 64, wins: 19, podiums: 37, earned: 48250, seasonRaces: 22, seasonWins: 7, provisional: false,
        crew: { id: 1, name: 'Night Owls', tag: 'OWL', colour: '#ffb020' },
        photo: scenario === 'me-bare' ? null : snap('Vinny'), title: 'Season 2 Champ', titleId: 'season:2', accent: '#b6ff3b',
        bio: 'Never lifted at the docks hairpin. Never will.', car: { label: 'Sultan RS', class: 'sports' }, hasPin: true,
    };
    const boot = {
        ok: true, racer: scenario === 'gate' ? null : racer, staff: true, police: false, canBuild: true, race: 'R1A',
        lock: scenario === 'lock' ? 'pin' : scenario === 'setpin' ? 'set' : null,
        season: { id: 3, endsIn: 9 * 86400 + 4 * 3600, past: [] },
        settings: {
            delays: [0, 2, 5, 10], maxLaps: 20, maxRacers: 16, buyIn: { min: 0, max: 50000 }, ghost: 'lap',
            classes: [{ id: 'compacts', label: 'Compacts' }, { id: 'sedans', label: 'Sedans' }, { id: 'suvs', label: 'SUVs' }, { id: 'coupes', label: 'Coupes' }, { id: 'muscle', label: 'Muscle' }, { id: 'classics', label: 'Sports classics' }, { id: 'sports', label: 'Sports' }, { id: 'super', label: 'Super' }, { id: 'motorcycles', label: 'Motorcycles' }, { id: 'offroad', label: 'Off-road' }, { id: 'openwheel', label: 'Open wheel' }], official: 'XS-Racing', units: 'mph', renameDays: 7,
            nameMin: 3, nameMax: 16, verifiedOnly: true, ranks, lobbyMinutes: 15,
            pin: { min: 4, max: 6 }, pinTries: 5, snapshots: true, bioMax: 80, snapshotSize: 60000,
        },
    };

    const TITLES = { Vinny: 'Season 2 Champ', Izzy: 'Track Boss', Rosa_D: 'Street King', Kato: 'Drag King' };
    const entrant = (alias, tagName, colour, rank, rating, vehicle, cls, host) => ({
        alias, tag: tagName, colour, rank, rating, vehicle, class: cls, host: !!host, photo: snap(alias), title: TITLES[alias] || null, accent: (FACES[alias] || [])[1] || null,
    });
    const races = [
        {
            id: 'R1A', status: 'lobby', type: 'circuit', laps: 3, buyIn: 2500, max: 6, class: 'sports', ghost: 'lap', ranked: true, official: false,
            host: 'Vinny', startsIn: 287, age: 720, count: 4, pot: 10000, joined: true, isHost: true, track: pub(loop),
            entrants: [entrant('Vinny', 'OWL', '#ffb020', 'Ace', 1342, 'Sultan RS', 'sports', true), entrant('Izzy', 'VX', '#a371f7', 'Legend', 1544, 'Elegy RH8', 'sports'),
                entrant('T-Obi', 'OWL', '#ffb020', 'Wheelman', 1201, 'Futo GTX', 'sports'), entrant('Kato', null, null, 'Runner', 1088, 'Jester', 'sports')],
        },
        {
            id: 'R2B', status: 'racing', type: 'sprint', laps: 1, buyIn: 500, max: 4, class: 'any', ghost: 'off', ranked: false, official: false,
            host: 'Rosa_D', startsIn: null, count: 3, pot: 1500, joined: false, isHost: false, track: pub(hills),
            entrants: [entrant('Rosa_D', null, null, 'Wheelman', 1188, 'Comet S2', 'sports', true), entrant('Nines', null, null, 'Rookie', 1004, 'Kuruma', 'sports'), entrant('Dex', null, null, 'Runner', 1067, 'Banshee', 'sports')],
        },
        {
            id: 'R3C', status: 'lobby', type: 'drag', laps: 1, buyIn: 1000, max: 2, class: 'any', ghost: 'off', ranked: true, official: false,
            host: 'Kato', startsIn: null, age: 180, count: 1, pot: 1000, joined: false, isHost: false, track: pub(strip),
            entrants: [entrant('Kato', null, null, 'Runner', 1088, 'Gauntlet', 'muscle', true)],
        },
        {
            id: 'E9D', status: 'lobby', type: 'circuit', laps: 5, buyIn: 0, max: 12, class: 'muscle', ghost: 'lap', ranked: true, official: true, name: 'Friday Night Cup',
            sponsor: 25000, host: 'XS-Racing', startsIn: 640, count: 7, pot: 25000, joined: false, isHost: false, track: pub(cup),
            entrants: [entrant('Izzy', 'VX', '#a371f7', 'Legend', 1544, 'Elegy RH8', 'sports')],
        },
    ];
    const hidden = {
        id: 'R5P', status: 'lobby', type: 'sprint', laps: 1, buyIn: 5000, max: 4, class: 'sports', ghost: 'lap', ranked: false, official: false, private: true,
        host: 'Rosa_D', startsIn: 420, age: 300, count: 2, pot: 10000, joined: false, isHost: false, track: pub(hills),
        entrants: [entrant('Rosa_D', null, null, 'Ace', 1388, 'Comet S2', 'sports', true), entrant('Izzy', 'VX', '#a371f7', 'Legend', 1544, 'Banshee', 'sports')],
    };
    const mine = { id: 'R6Q', code: 'K7Q2MX' };
    let opened = scenario === 'private' || scenario === 'private-staff';
    if (scenario === 'private-staff') hidden.locked = true;
    if (scenario === 'private-host') {
        Object.assign(races[0], { private: true, code: mine.code });
    }
    const events = [{ id: 5, name: 'Sunday Sprint Series', startsIn: 2 * 86400 + 3600 * 5, settings: { sponsor: 10000, buyIn: 500, laps: 1, class: 'any', max: 10 }, status: 'scheduled', count: 0, track: pub(hills) }];

    const crewData = {
        ok: true, cost: 5000, max: 8, colours: ['#e8452c', '#ffb020', '#3fb950', '#2f81f7', '#a371f7', '#f778ba', '#e6edf3', '#39c5cf'],
        crew: { id: 1, name: 'Night Owls', tag: 'OWL', colour: '#ffb020', points: 212, wins: 6 }, leader: true, place: 2,
        members: [{ alias: 'Vinny', rating: 1342, rank: 'Ace', races: 64, wins: 19, leader: true }, { alias: 'T-Obi', rating: 1201, rank: 'Wheelman', races: 40, wins: 6 }, { alias: 'Moth', rating: 1060, rank: 'Runner', races: 12, wins: 1 }],
    };
    const crewNone = { ok: true, cost: 5000, max: 8, colours: crewData.colours, invite: { crew: { id: 2, name: 'Vortex', tag: 'VX', colour: '#a371f7' }, from: 'Izzy' } };

    const handlers = {
        boot: () => Object.assign(clone(boot), { lock: null }),
        races: () => ({ ok: true, races: clone(races.concat(opened ? [hidden] : [])), events: clone(events), mine: 'R1A' }),
        race: (id) => {
            const race = races.concat(opened ? [hidden] : []).find((r) => r.id === id);
            if (!race) return { ok: false, error: 'That race is not open any more.' };
            const t = all.find((x) => x.id === race.track.id);
            return { ok: true, race: Object.assign(clone(race), { geo: geo(t), staff: true }) };
        },
        tracks: () => ({ ok: true, tracks: all.map(pub), canBuild: true }),
        track: (id) => {
            const t = all.find((x) => x.id === Number(id));
            const out = pub(t);
            out.geo = geo(t);
            out.records = (RECORDS[t.id] || []).map(([alias, time, vehicle, cls]) => ({ alias, time, vehicle, class: cls }));
            out.mine = t.id === 1 ? { place: 2, time: 61890 } : null;
            out.canEdit = true;
            out.staff = true;
            out.description = t.id === 1 ? 'Container yard loop. Tight hairpin at 3, keep it off the stacks.' : '';
            out.recordKind = t.type === 'circuit' ? 'lap' : t.type === 'drag' ? 'et' : 'time';
            return { ok: true, track: out };
        },
        ladder: () => ({
            ok: true, me: 4, ranks, season: { id: 3, endsIn: 9 * 86400 + 4 * 3600, past: [{ id: 2, standings: { racers: [{ alias: 'Izzy', rating: 1488, rank: 'Ace', wins: 14 }, { alias: 'Vinny', rating: 1402, rank: 'Ace', wins: 11 }, { alias: 'Kato', rating: 1260, rank: 'Wheelman', wins: 6 }], crews: [{ name: 'Vortex', points: 640 }] } }] },
            racers: [['Izzy', 1544, 'Legend', 5, 'VX', '#a371f7', 11, 25], ['Rosa_D', 1388, 'Ace', 4, null, null, 8, 20], ['Kato', 1356, 'Ace', 4, null, null, 7, 26], ['Vinny', 1342, 'Ace', 4, 'OWL', '#ffb020', 7, 22],
                ['T-Obi', 1201, 'Wheelman', 3, 'OWL', '#ffb020', 3, 18], ['Dex', 1067, 'Runner', 2, null, null, 1, 9], ['Nines', 1004, 'Rookie', 1, null, null, 0, 6]]
                .map(([alias, rating, rank, rankIndex, tag, colour, wins, racesN]) => ({
                    alias, rating, rank, rankIndex, tag, colour, wins, races: racesN, photo: snap(alias), title: TITLES[alias] || null, accent: (FACES[alias] || [])[1] || null,
                })),
            crews: [{ id: 2, name: 'Vortex', tag: 'VX', colour: '#a371f7', points: 288, wins: 9 }, { id: 1, name: 'Night Owls', tag: 'OWL', colour: '#ffb020', points: 212, wins: 6 }, { id: 3, name: 'Low Club', tag: 'LOW', colour: '#39c5cf', points: 96, wins: 2 }],
        }),
        crew: () => (scenario === 'crew-none' ? crewNone : crewData),
        profile: () => ({
            ok: true, racer, records: 3, own: true, titles, photoHosts: ['i.imgur.com', 'r2.fivemanage.com', 'api.fivemanage.com', 'media.fivemerr.com'],
            accents: ['#b6ff3b', '#e8452c', '#f2b630', '#3fb950', '#2f81f7', '#a371f7', '#f778ba', '#39c5cf', '#e6edf3'],
            car: { label: 'Sultan RS', model: 'sultanrs', class: 'sports', races: 31, wins: 11, best: { place: 2, time: 61890, track: 'Terminal Loop', kind: 'lap' } },
            recent: [['Terminal Loop', 1, 6, 184301, 12500, 14], ['Sandy Strip', 1, 2, 9102, 1000, 9], ['Port of LS GP', 3, 11, 402114, 2500, 4], ['Vinewood Hills Run', 0, 5, null, 0, -12], ['Terminal Loop', 2, 4, 186004, 1500, 6], ['Terminal Loop', 4, 6, 190200, 0, -8]]
                .map(([track, position, starters, time, payout, delta], i) => ({ track, position: position || starters, starters, time, dnf: !position, payout, delta, ranked: true, official: track === 'Port of LS GP', at: 1761700000 - i * 86000 })),
        }),
        events: () => ({ ok: true, staff: true, events: [{ id: 9, name: 'Friday Night Cup', startsIn: 640, status: 'open', count: 7, race: 'E9D', track: pub(cup), settings: {} }].concat(clone(events)) }),
        alias: (name) => (name && name.length >= 3 ? { ok: true, racer: Object.assign({}, racer, { alias: name }) } : { ok: false, error: 'Racer names are 3 to 16 characters.' }),
        register: (name, pin) => {
            if (!name || name.length < 3) return { ok: false, error: 'Racer names are 3 to 16 characters.' };
            if (name.toLowerCase() === 'izzy') return { ok: false, error: 'That name is taken.' };
            if (!/^[0-9]{4,6}$/.test(pin || '')) return { ok: false, error: 'PINs are 4 to 6 digits.' };
            boot.racer = Object.assign({}, racer, { alias: name, photo: null, title: null, titleId: null, bio: null, car: null });
            return { ok: true, racer: boot.racer, new: true };
        },
        unlock: (pin) => (pin === '1234' ? { ok: true } : { ok: false, error: 'Wrong PIN. 4 tries left.' }),
        pin: (pin, current) => (racer.hasPin && boot.lock !== 'set' && current !== '1234' ? { ok: false, error: 'Your current PIN is wrong.' } : { ok: true }),
        raceCode: (code) => {
            const c = String(code || '').toUpperCase().replace(/[^A-Z0-9]/g, '');
            if (c !== 'K7Q2MX') return { ok: false, error: 'No private run with that code.' };
            opened = true;
            return { ok: true, id: 'R5P' };
        },
        photo: (alias) => (alias === 'Vinny' && window.__snapData ? { ok: true, data: window.__snapData } : FACES[alias] ? { ok: true, data: face(alias), at: 1700000000 } : { ok: false }),
        photoLink: (url) => {
            if (!url) { racer.photo = null; return { ok: true, racer }; }
            if (!/^https:\/\/(i\.imgur\.com|r2\.fivemanage\.com|api\.fivemanage\.com|media\.fivemerr\.com)\//.test(url)) return { ok: false, error: 'Photo links have to come from i.imgur.com, r2.fivemanage.com, api.fivemanage.com, media.fivemerr.com.' };
            racer.photo = url;
            return { ok: true, racer };
        },
        photoSnap: (data) => {
            if (!/^data:image\/jpeg;base64,/.test(data || '')) return { ok: false, error: 'Something about that was wrong.' };
            FACES.Vinny = FACES.Vinny || ['#2b3a1f', '#b6ff3b'];
            racer.photo = 'snap:Vinny:' + Date.now();
            window.__snapData = data;
            return { ok: true, racer };
        },
        look: (d) => {
            if (d.title !== undefined) {
                const t = titles.find((x) => x.id === d.title);
                if (d.title && (!t || !t.earned)) return { ok: false, error: 'You have not earned that title yet.' };
                racer.titleId = d.title || null;
                racer.title = t ? t.label : null;
            }
            if (d.bio !== undefined) racer.bio = d.bio || null;
            if (d.accent !== undefined) racer.accent = d.accent || null;
            return { ok: true, racer };
        },
        car: (clear) => {
            racer.car = clear ? null : { label: 'Sultan RS', class: 'sports' };
            return { ok: true, racer };
        },
        host: (opts) => ({ ok: true, id: 'R1A', code: opts && opts.private ? mine.code : undefined }),
        join: () => ({ ok: true }),
        leave: () => ({ ok: true }),
        start: () => ({ ok: true }),
        cancel: () => ({ ok: true }),
        kick: () => ({ ok: true }),
        crewInvite: () => ({ ok: true }),
        crewCreate: () => ({ ok: true }),
        crewAnswer: () => ({ ok: true }),
        crewLeave: () => ({ ok: true }),
        crewKick: () => ({ ok: true }),
        crewPromote: () => ({ ok: true }),
        crewDisband: () => ({ ok: true }),
        crewColour: () => ({ ok: true }),
        eventCreate: () => ({ ok: true, id: 10 }),
        eventCancel: () => ({ ok: true }),
        eventStart: () => ({ ok: true }),
        eventOpen: () => ({ ok: true }),
        trackVerify: () => ({ ok: true }),
        trackDelete: () => ({ ok: true }),
        trackCover: () => ({ ok: true, data: (() => { const c = document.createElement('canvas'); c.width = 640; c.height = 360; const g = c.getContext('2d'); const gr = g.createLinearGradient(0, 0, 640, 360); gr.addColorStop(0, '#1f3b5c'); gr.addColorStop(1, '#ff7a3c'); g.fillStyle = gr; g.fillRect(0, 0, 640, 360); return c.toDataURL('image/jpeg', 0.8); })() }),
    };

    let draft = scenario === 'builder-drag'
        ? Object.assign(clone(strip), { kind: 'street', laps: 1, class: 'any', description: '', tags: [], published: false })
        : Object.assign(clone(loop), { kind: 'street', laps: 3, class: 'sports', description: 'Container yard loop.', tags: ['City', 'Technical'], published: true });
    if (scenario === 'builder-pit' || scenario === 'builder-sel') {
        draft.checkpoints[1].alt = { x: draft.checkpoints[1].x + 40, y: draft.checkpoints[1].y + 10, z: draft.checkpoints[1].z, h: draft.checkpoints[1].h, w: 12 };
        const s0 = draft.start || draft.grid[0];
        draft.pit = { entry: { x: s0.x - 60, y: s0.y - 30, z: s0.z, h: s0.h || 0, w: 8 }, exit: { x: s0.x + 20, y: s0.y - 30, z: s0.z, h: s0.h || 0, w: 8 },
            boxes: [{ x: s0.x - 30, y: s0.y - 32, z: s0.z, h: 90 }, { x: s0.x - 20, y: s0.y - 32, z: s0.z, h: 90 }], limit: 60 };
    }
    if (scenario === 'builder-new') draft = null;
    const builderTracks = all.map((t, i) => ({ id: t.id, name: t.name, kind: t.kind, type: t.type, verified: t.verified, length: Math.round(length(t)), checkpoints: t.checkpoints.length, author: t.author, published: i !== 1, ready: true, props: (t.props || []).length }));
    const builderMeta = {
        staff: scenario !== 'builder-racer', classes: [{ id: 'compacts', label: 'Compacts' }, { id: 'sedans', label: 'Sedans' }, { id: 'suvs', label: 'SUVs' }, { id: 'coupes', label: 'Coupes' }, { id: 'muscle', label: 'Muscle' }, { id: 'classics', label: 'Sports classics' }, { id: 'sports', label: 'Sports' }, { id: 'super', label: 'Super' }, { id: 'motorcycles', label: 'Motorcycles' }, { id: 'offroad', label: 'Off-road' }, { id: 'openwheel', label: 'Open wheel' }], width: { min: 6, max: 40, default: 14 }, limits: { checkpoints: 80, grid: 16, props: 250, mine: 10 }, maxLaps: 20,
        tags: ['City', 'Highway', 'Mountain', 'Offroad', 'Coastal', 'Technical', 'High speed', 'Beginner', 'Drift', 'Scenic'], maxTags: 3, covers: true, remix: true,
        lay: { spacing: 6, offset: 1.5, turn: 90 }, reach: 40,
        kits: [{ id: 'start', label: 'Start area', count: 5 }, { id: 'finish', label: 'Finish line', count: 5 }, { id: 'chicane', label: 'Cone chicane', count: 6 }, { id: 'pitbox', label: 'Pit box', count: 5 }],
        props: [
            { group: 'Cones', items: [{ model: 'prop_roadcone02a', label: 'Traffic cone' }, { model: 'prop_mp_cone_01', label: 'Race cone' }, { model: 'prop_trafficdiv_01', label: 'Lane divider' }] },
            { group: 'Barriers', items: [{ model: 'prop_mp_barrier_02b', label: 'Crowd barrier' }, { model: 'prop_barier_conc_01a', label: 'Jersey barrier' }, { model: 'prop_barrier_wat_03a', label: 'Water barrier' }] },
            { group: 'Tyres', items: [{ model: 'prop_tyre_wall_01', label: 'Tyre wall' }, { model: 'prop_offroad_tyres01', label: 'Tyre stack' }] },
            { group: 'Start and finish', items: [{ model: 'stt_prop_race_start_line_01', label: 'Start line' }, { model: 'stt_prop_startline_gantry', label: 'Start gantry' }, { model: 'prop_inflatearch_01', label: 'Inflatable arch' }] },
            { group: 'Ramps and jumps', items: [{ model: 'stt_prop_ramp_jump_m', label: 'Jump' }, { model: 'stt_prop_stunt_jump30', label: 'Kicker 30°' }] },
            { group: 'Lights', items: [{ model: 'prop_air_lights_02a', label: 'Light tower' }, { model: 'prop_worklight_03b', label: 'Work light' }] },
        ],
    };
    let history = [];
    let future = [];
    const reply = (extra) => Object.assign({ draft: draft || false, undo: history.length, redo: future.length }, extra || {});
    const push = () => { history.push(JSON.stringify(draft)); future = []; };
    const ref = (d) => {
        if (!draft) return null;
        if (d.group === 'start' || d.group === 'finish') return draft[d.group];
        if (d.group === 'alt') return draft.checkpoints[d.index - 1] && draft.checkpoints[d.index - 1].alt;
        if (d.group === 'pitEntry') return draft.pit && draft.pit.entry;
        if (d.group === 'pitExit') return draft.pit && draft.pit.exit;
        if (d.group === 'pitBoxes') return draft.pit && draft.pit.boxes[d.index - 1];
        return (draft[d.group] || [])[d.index - 1];
    };
    const builder = {
        builderNew: (d) => { draft = { name: '', kind: 'street', type: d.type || 'sprint', laps: 3, class: 'any', description: '', tags: [], grid: [], checkpoints: [], props: [], published: false }; history = []; future = []; return reply(); },
        builderLoad: (d) => { const t = all.find((x) => x.id === d.id); draft = Object.assign(clone(t), { laps: 3, class: 'any', tags: [], published: true }); history = []; future = []; return reply(); },
        builderField: (d) => { push(); if (d.key === 'limit') draft.pit.limit = Number(d.value); else if (d.key === 'noRemix') draft.noRemix = d.value || undefined; else draft[d.key] = d.key === 'laps' ? Number(d.value) : d.value; return reply(); },
        builderHere: () => { push(); return reply(); },
        builderRemove: (d) => {
            push();
            if (d.group === 'start' || d.group === 'finish') delete draft[d.group];
            else if (d.group === 'alt') delete draft.checkpoints[d.index - 1].alt;
            else if (d.group === 'pit') delete draft.pit;
            else if (d.group === 'pitEntry') delete draft.pit.entry;
            else if (d.group === 'pitExit') delete draft.pit.exit;
            else if (d.group === 'pitBoxes') draft.pit.boxes.splice(d.index - 1, 1);
            else draft[d.group].splice(d.index - 1, 1);
            return reply();
        },
        builderMove: (d) => { push(); const l = draft[d.group]; const i = d.index - 1; const j = d.dir === 'up' ? i - 1 : i + 1; if (l[j]) [l[i], l[j]] = [l[j], l[i]]; return reply(); },
        builderWidth: (d) => { push(); const g = ref(d); if (g) g.w += d.delta; return reply(); },
        builderSet: (d) => { push(); const g = ref(d); if (g) { if (d.key === 'h' && d.group === 'grid') g.w = d.value; else if (d.key === 'g') g.g = d.value ? 1 : undefined; else g[d.key] = d.value; } return reply(); },
        builderNudge: (d) => { push(); (d.refs || []).forEach((r) => { const g = ref(r); if (g) { g.x += d.dx; g.y += d.dy; g.z += d.dz; if (d.dh) { if (r.group === 'grid') g.w = (g.w + d.dh + 360) % 360; else g.h = ((g.h || 0) + d.dh + 360) % 360; } } }); return reply(); },
        builderDuplicate: (d) => { push(); const fresh = []; (d.indexes || []).forEach((i) => { const p = clone(draft.props[i - 1]); p.x += 3; draft.props.push(p); fresh.push(draft.props.length); }); return reply({ select: fresh }); },
        builderMirror: (d) => { push(); const fresh = []; (d.indexes || []).forEach((i) => { const p = clone(draft.props[i - 1]); p.x -= 20; draft.props.push(p); fresh.push(draft.props.length); }); return reply({ select: fresh }); },
        builderRotate: () => { push(); return reply(); },
        builderDeleteMany: (d) => { push(); (d.indexes || []).slice().sort((x, y) => y - x).forEach((i) => draft.props.splice(i - 1, 1)); return reply(); },
        builderReverse: () => { push(); draft.checkpoints.reverse(); return reply({ note: 'Route reversed.' }); },
        builderAutoGrid: (d) => {
            push();
            const s0 = draft.start || draft.grid[0];
            draft.grid = Array.from({ length: d.count || 8 }, (_, k) => ({ x: s0.x + (k % 2 ? 2.5 : -2.5), y: s0.y - 6 - k * 4, z: s0.z, w: s0.h || s0.w || 0 }));
            return reply();
        },
        builderAutoLay: (d) => {
            push();
            const fresh = [];
            const pts = SatMap.pathOf(draft);
            for (let i = 0; i < pts.length - 1; i++) {
                for (let k = 0; k < 4; k++) {
                    const t = k / 4;
                    draft.props.push({ m: d.model, x: pts[i].x + (pts[i + 1].x - pts[i].x) * t + 9, y: pts[i].y + (pts[i + 1].y - pts[i].y) * t, z: pts[i].z, h: 0, g: 1 });
                    fresh.push(draft.props.length);
                }
            }
            return reply({ select: fresh, added: fresh.length });
        },
        builderSnapRoad: () => { push(); return reply({ snapped: (draft.checkpoints || []).length, missed: 0 }); },
        builderUndo: () => { if (history.length) { future.push(JSON.stringify(draft)); draft = JSON.parse(history.pop()); } return reply(); },
        builderRedo: () => { if (future.length) { history.push(JSON.stringify(draft)); draft = JSON.parse(future.pop()); } return reply(); },
        builderSave: (d) => { if (d && d.published !== undefined) draft.published = d.published; draft.id = draft.id || 9; return { ok: true, id: draft.id, tracks: builderTracks, published: draft.published }; },
        builderDelete: () => ({ ok: true, tracks: builderTracks }),
        builderDiscard: () => true,
        builderPlace: () => true,
        builderGoto: () => true,
        builderTest: () => ({ ok: true }),
        builderEdit: () => true,
        builderCover: () => ({ ok: true }),
        builderCoverSave: () => { draft.cover = 'cover:9:1'; return { ok: true, cover: 'cover:9:1' }; },
    };

    const fakeShot = () => {
        const c = document.createElement('canvas');
        c.width = 1280;
        c.height = 720;
        const g = c.getContext('2d');
        const grad = g.createLinearGradient(0, 0, 0, 720);
        grad.addColorStop(0, '#41506a');
        grad.addColorStop(1, '#1b1d22');
        g.fillStyle = grad;
        g.fillRect(0, 0, 1280, 720);
        g.fillStyle = '#c99d7a';
        g.beginPath();
        g.ellipse(640, 330, 120, 150, 0, 0, Math.PI * 2);
        g.fill();
        g.fillStyle = '#20232a';
        g.fillRect(470, 520, 340, 200);
        return c.toDataURL('image/jpeg', 0.9);
    };

    window.__mock = { send, races, all };
    window.__posts = [];
    window.post = (name, data = {}) => {
        window.__posts.push([name, data]);
        let result;
        if (name === 'rpc') {
            const fn = handlers[data.name];
            result = fn ? fn(...(data.args || [])) : { ok: false, error: `mock has no ${data.name}` };
        } else if (name === 'snapshot') {
            result = { ok: true, image: fakeShot() };
        } else if (builder[name]) {
            result = builder[name](data || {});
        } else {
            result = true;
        }
        return new Promise((resolve) => setTimeout(() => resolve(clone(result)), 25));
    };

    const laptopPages = {
        board: 'races', event: 'races', host: 'host', tracks: 'tracks', ladder: 'ladder', crew: 'crew', 'crew-none': 'crew', me: 'me', 'me-bare': 'me', staff: 'staff', gate: 'races',
        lock: 'races', setpin: 'races', private: 'races', 'private-host': 'races', 'private-staff': 'races',
    };
    document.addEventListener('DOMContentLoaded', () => {
        document.body.style.background = 'radial-gradient(ellipse at 40% 35%, #3a3f48, #121418 70%)';
        setTimeout(() => {
            if (laptopPages[scenario]) {
                send('laptop:open', { boot: clone(boot), page: laptopPages[scenario] });
                if (scenario === 'event') setTimeout(() => { const el = document.querySelector('[data-event]'); if (el) el.click(); }, 400);
            } else if (scenario === 'hub') {
                send('hub:open', {});
            } else if (scenario.startsWith('builder')) {
                send('builder:open', { tracks: builderTracks, draft: clone(draft), meta: builderMeta, undo: 0, redo: 0, me: scenario === 'builder-drag' ? { x: 1490, y: 3120 } : { x: 930, y: -2992 } });
                if (scenario === 'builder-cover') setTimeout(() => send('builder:cover', { image: fakeShot() }), 300);
            } else if (scenario === 'hud' || scenario === 'finished') {
                send('hud:race', {
                    name: 'Terminal Loop', type: 'circuit', pos: 2, of: 6, lap: 2, laps: 3, elapsed: 74210, lapElapsed: 12880, best: 61004, last: 61890, delta: -320,
                    next: 9, total: 18, standings: [{ p: 1, a: 'Izzy', g: 'VX', c: '#a371f7' }, { p: 2, a: 'Vinny', g: 'OWL', c: '#ffb020', me: true }, { p: 3, a: 'T-Obi', g: 'OWL', c: '#ffb020' },
                        { p: 4, a: 'Kato' }, { p: 5, a: 'Nines' }, { p: 6, a: 'Dex', d: true }],
                });
                if (scenario === 'finished') send('hud:finished', { time: 184301, best: 60812 });
            } else if (scenario === 'countdown') {
                send('hud:countdown', { ms: 3200, lights: 5 });
            } else if (scenario === 'notice') {
                send('hud:race', { name: 'Vinewood Hills Run', type: 'sprint', pos: 1, of: 3, lap: 1, laps: 1, elapsed: 32110, lapElapsed: 32110, next: 3, total: 5, standings: [] });
                send('hud:notice', { text: 'Missed checkpoint. Go back for it.' });
            } else if (scenario === 'results') {
                send('hud:results', {
                    id: 'R1A', track: 'Terminal Loop', type: 'circuit', ranked: true, official: false, laps: 3,
                    rows: [{ pos: 1, alias: 'Vinny', tag: 'OWL', colour: '#ffb020', time: 184301, payout: 7500, photo: snap('Vinny') }, { pos: 2, alias: 'Izzy', tag: 'VX', colour: '#a371f7', time: 185090, payout: 2500, photo: snap('Izzy') },
                        { pos: 3, alias: 'T-Obi', tag: 'OWL', colour: '#ffb020', time: 188760, payout: 0 }, { pos: 4, alias: 'Kato', dnf: true, payout: 0 }],
                    me: { pos: 1, payout: 7500, delta: 21, rating: 1363, rank: 'Ace', pb: true, record: false },
                });
            } else if (scenario === 'tree') {
                send('hud:tree', { phase: 'stage', lane: 1, opponent: 'Kato', length: 402, units: 'mph' });
                setTimeout(() => send('hud:tree', { phase: 'tree', greenIn: 1200, pro: false }), 100);
            } else if (scenario === 'slip') {
                send('hud:results', {
                    id: 'R3C', track: 'Sandy Strip', type: 'drag', units: 'mph', ranked: true,
                    rows: [{ pos: 1, alias: 'Vinny', lane: 1, payout: 2000, run: { rt: 212, et: 9102, trap: 66.4, splits: [{ d: 18.288, t: 1712, v: 14.2 }, { d: 100.584, t: 4410, v: 41.5 }, { d: 201.168, t: 6120, v: 53.8 }, { d: 304.8, t: 7720, v: 61.2 }, { d: 402.336, t: 9102, v: 66.4 }] } },
                        { pos: 2, alias: 'Kato', lane: 2, foul: true, run: { rt: -48, et: 9344, trap: 64.1, splits: [{ d: 18.288, t: 1780, v: 13.9 }, { d: 201.168, t: 6302, v: 52.1 }] } }],
                    me: { pos: 1, payout: 2000, delta: 16 },
                });
            }
        }, 80);
    });
})();
