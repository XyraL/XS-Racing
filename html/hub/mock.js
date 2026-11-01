(() => {
    const qs = new URLSearchParams(location.search);
    if (qs.get('mock') !== '1') return;

    const clone = (v) => JSON.parse(JSON.stringify(v));
    const path = (pts) => pts.map(([x, y]) => [x, y]);
    const tracks = [
        { id: 1, name: 'Downtown Night Loop', type: 'circuit', author: 'XyraL', length: 2140, rating: 4.9, votes: 301, races: 3120, favs: 88, trending: 41, featured: true, verified: true, published: true, ready: true, tags: ['City', 'Technical'], laps: 3, grid: 12, checkpoints: 6, class: 'any',
            record: { alias: 'Vincent Valentine', time: 58117 }, path: path([[160, -780], [420, -820], [480, -1010], [300, -1120], [120, -1000], [160, -780]]), start: { x: 160, y: -780, z: 30 } },
        { id: 2, name: 'Vinewood Hills Run', type: 'sprint', author: 'XyraL', length: 6200, rating: 4.8, votes: 212, races: 1840, favs: 40, trending: 22, published: true, ready: true, tags: ['Mountain', 'Technical'], laps: 1, grid: 8, checkpoints: 12, class: 'any',
            record: { alias: 'Vincent Valentine', time: 221208 }, path: path([[-410, 560], [-200, 680], [60, 760], [300, 900], [520, 1030], [710, 1150], [930, 1260]]), start: { x: -410, y: 560, z: 80 } },
        { id: 3, name: 'Del Perro Pier GP', type: 'circuit', author: 'Nyx', length: 3400, rating: 4.6, votes: 133, races: 965, favs: 22, trending: 18, published: true, ready: true, tags: ['City', 'High speed'], laps: 3, grid: 16, checkpoints: 8, class: 'sports',
            record: { alias: 'XyraL', time: 72904 }, path: path([[-1380, -900], [-1560, -960], [-1720, -1110], [-1640, -1290], [-1460, -1260], [-1330, -1080], [-1380, -900]]), start: { x: -1380, y: -900, z: 12 } },
        { id: 4, name: 'Sandy Strip', type: 'drag', author: 'Sandy Shores MC', length: 402, rating: 4.4, votes: 88, races: 2210, favs: 31, trending: 9, published: true, ready: true, tags: ['Drift'], laps: 1, grid: 2, checkpoints: 0, class: 'any',
            record: { alias: 'Raven', time: 9811 }, path: path([[1080, 3070], [1460, 3180]]), start: { x: 1080, y: 3070, z: 40 } },
        { id: 5, name: 'Paleto Coast Sprint', type: 'sprint', author: 'Vincent Valentine', length: 8900, rating: 4.7, votes: 97, races: 512, favs: 12, trending: 6, published: true, ready: true, tags: ['Coastal', 'Scenic'], laps: 1, grid: 10, checkpoints: 14, class: 'any',
            record: { alias: 'Kai Mercer', time: 298330 }, path: path([[-280, 6320], [-520, 5980], [-860, 5560], [-1260, 5200], [-1600, 4880], [-1980, 4520]]), start: { x: -280, y: 6320, z: 30 } },
        { id: 6, name: 'Untitled track', type: 'circuit', author: 'Vincent Valentine', length: 900, rating: null, votes: 0, races: 0, favs: 0, trending: 0, published: false, ready: false, tags: [], laps: 3, grid: 2, checkpoints: 1, class: 'any',
            path: path([[1100, -3000], [1180, -2950], [1240, -3040]]), start: { x: 1100, y: -3000, z: 6 } },
    ];
    const card = (t) => clone(t);
    const people = [
        { alias: 'Vincent Valentine', rank: 'Ace', rating: 1412, accent: '#2f81f7', tag: 'XS', colour: '#ff5a1f' },
        { alias: 'XyraL', rank: 'Legend', rating: 1530, accent: '#ff5a1f' },
        { alias: 'Kai Mercer', rank: 'Wheelman', rating: 1210 },
        { alias: 'Raven', rank: 'Ace', rating: 1344, tag: 'VX', colour: '#a371f7' },
        { alias: 'Nyx', rank: 'Runner', rating: 1080 },
        { alias: 'Dex', rank: 'Rookie', rating: 1002 },
    ];
    const settings = (o) => Object.assign({ laps: 3, buyIn: 1000, sponsor: 0, max: 16, class: 'any', ghost: 'lap', ranked: true }, o);
    let events = [
        { id: 11, name: 'Friday Night Cup', startsIn: 600, status: 'open', settings: settings({ sponsor: 25000, class: 'sports' }), track: card(tracks[2]), host: 'XS-Racing', signups: 11, signed: true, race: 'E1', description: 'Three laps around the pier. Sports cars only. Top three on the podium after.' },
        { id: 12, name: 'Hills Hillclimb Meet', startsIn: 86400 + 7200, status: 'scheduled', community: true, settings: settings({ buyIn: 500, max: 12 }), track: card(tracks[1]), host: 'Raven', signups: 6 },
        { id: 13, name: 'Quarter Mile Shootout', startsIn: 2 * 86400 + 3600, status: 'scheduled', settings: settings({ buyIn: 2500, sponsor: 15000, max: 16 }), track: card(tracks[3]), host: 'XS-Racing', signups: 14 },
        { id: 14, name: 'Sunday Coastal Cruise', startsIn: 3 * 86400, status: 'scheduled', community: true, settings: settings({ buyIn: 0, max: 10 }), track: card(tracks[4]), host: 'Vincent Valentine', signups: 3, canManage: true, signed: true },
    ];
    const live = [{ id: 'E1', name: 'Friday Night Cup', count: 9, max: 16, startsIn: 600, track: card(tracks[2]), joined: false, legit: true }];
    const tours = [
        { id: 21, name: 'Autumn Championship', kind: 'series', status: 'running', official: true, host: 'XS-Racing', startsIn: 0, count: 12, max: 16, entry: 2000, pool: 49000, class: 'any', joined: true, prizes: [29400, 14700, 4900],
            rounds: [{ track: card(tracks[0]), laps: 3, done: true, winner: 'Vincent Valentine' }, { track: card(tracks[2]), laps: 3, done: true, winner: 'XyraL' }, { track: card(tracks[1]), laps: 1, race: 'E2', startsIn: 400 }, { track: card(tracks[4]), laps: 1, startsIn: 7 * 86400 }, { track: card(tracks[0]), laps: 5, startsIn: 14 * 86400 }],
            standings: [{ alias: 'Vincent Valentine', pts: 68, wins: 2 }, { alias: 'XyraL', pts: 61, wins: 1 }, { alias: 'Kai Mercer', pts: 49, wins: 0 }, { alias: 'Raven', pts: 44, wins: 0 }, { alias: 'Nyx', pts: 30, wins: 0 }, { alias: 'Dex', pts: 12, wins: 0 }],
            description: 'Five rounds across the city. Points by finishing place, 25 for a win.' },
        { id: 22, name: 'Quarter Mile Knockout', kind: 'bracket', status: 'running', host: 'Sandy Shores MC', startsIn: 0, count: 6, max: 8, entry: 1000, pool: 6000, class: 'any', track: card(tracks[3]), laps: 1, joined: true, prizes: [3600, 1800, 600],
            bracket: [
                { label: 'Quarter-final', matches: [{ a: 'XyraL', b: null, winner: 'XyraL', status: 'bye' }, { a: 'Raven', b: 'Dex', winner: 'Raven', status: 'done', ta: 9811, tb: 10402 }, { a: 'Vincent Valentine', b: 'Nyx', status: 'open', race: 'E3' }, { a: 'Kai Mercer', b: null, winner: 'Kai Mercer', status: 'bye' }] },
                { label: 'Semi-final', matches: [{ a: 'XyraL', b: 'Raven', status: 'waiting' }, { a: null, b: 'Kai Mercer', status: 'waiting' }] },
                { label: 'Final', matches: [{ status: 'waiting' }] },
            ] },
        { id: 23, name: 'Winter Classic', kind: 'series', status: 'signup', host: 'XS-Racing', official: true, startsIn: 5 * 86400, count: 4, max: 16, entry: 5000, pool: 70000, class: 'super', prizes: [42000, 21000, 7000],
            rounds: [{ track: card(tracks[0]), laps: 5, startsIn: 5 * 86400 }, { track: card(tracks[2]), laps: 5, startsIn: 6 * 86400 }] },
        { id: 24, name: 'Summer Sprint Series', kind: 'series', status: 'done', host: 'XyraL', startsIn: 0, count: 10, max: 10, entry: 1000, pool: 10000, champion: 'Vincent Valentine', prizes: [6000, 3000, 1000], rounds: [] },
    ];
    let me = qs.get('nome') === '1' ? null : { alias: 'Vincent Valentine', rating: 1412, rank: 'Ace', races: 128, wins: 37, podiums: 71, earned: 412500, title: 'Street King', accent: '#2f81f7' };
    const favs = new Set([1, 3]);
    const votes = { 3: 5 };

    const handlers = {
        hubBoot: () => ({
            ok: true, me: clone(me), staff: qs.get('staff') === '1', canBuild: true, canHost: !!me, canTour: qs.get('staff') === '1', hosting: 1,
            settings: { name: 'XS-Racing', appName: 'XS-Racing', tags: ['City', 'Highway', 'Mountain', 'Offroad', 'Coastal', 'Technical', 'High speed', 'Beginner', 'Drift', 'Scenic'], maxTags: 3,
                classes: [{ id: 'compacts', label: 'Compacts' }, { id: 'sedans', label: 'Sedans' }, { id: 'suvs', label: 'SUVs' }, { id: 'coupes', label: 'Coupes' }, { id: 'muscle', label: 'Muscle' }, { id: 'classics', label: 'Sports classics' }, { id: 'sports', label: 'Sports' }, { id: 'super', label: 'Super' }, { id: 'motorcycles', label: 'Motorcycles' }, { id: 'offroad', label: 'Off-road' }, { id: 'openwheel', label: 'Open wheel' }], buyIn: { min: 0, max: 50000 }, maxRacers: 16, maxLaps: 20, ghost: 'lap', minLead: 5, maxDays: 14, perRacer: 2, tourMax: 32, tourRounds: 8,
                points: [25, 18, 15, 12, 10, 8, 6, 4, 2, 1], prizes: [0.6, 0.3, 0.1], checkIn: 3, covers: true, remix: true, rateNeedsRace: true, nameMin: 3, nameMax: 16, lobbyMinutes: 15 },
        }),
        hubRegister: (alias) => { me = { alias, rating: 1000, rank: 'Rookie', races: 0, wins: 0, podiums: 0, earned: 0 }; return { ok: true, racer: me }; },
        hubHome: () => ({ ok: true, featured: tracks.filter((t) => t.published).map(card), trending: tracks.filter((t) => t.published).sort((a, b) => b.trending - a.trending).map(card), events: clone(events), live: clone(live), tournaments: clone(tours.filter((t) => t.status !== 'done')) }),
        hubTracks: (q) => {
            q = q || {};
            let list = tracks.filter((t) => t.published);
            if (q.text) list = list.filter((t) => t.name.toLowerCase().includes(q.text.toLowerCase()) || t.author.toLowerCase().includes(q.text.toLowerCase()));
            if (q.type) list = list.filter((t) => t.type === q.type);
            if (q.tag) list = list.filter((t) => t.tags.includes(q.tag));
            if (q.favs) list = list.filter((t) => favs.has(t.id));
            const by = { top: (a, b) => b.rating - a.rating, new: (a, b) => b.id - a.id, raced: (a, b) => b.races - a.races, short: (a, b) => a.length - b.length, long: (a, b) => b.length - a.length };
            list = list.slice().sort(by[q.sort] || ((a, b) => b.trending - a.trending));
            return { ok: true, tracks: list.map((t) => Object.assign(card(t), { fav: favs.has(t.id) })), total: list.length };
        },
        hubTrack: (id) => {
            const t = tracks.find((x) => x.id === id);
            if (!t) return { ok: false, error: 'That track is gone.' };
            return { ok: true, track: Object.assign(card(t), {
                fav: favs.has(id), myVote: votes[id], canRate: true, needsRace: true, canRemix: true, mine: t.author === 'Vincent Valentine', canEdit: t.author === 'Vincent Valentine',
                description: 'Tight city blocks, two long straights and a hairpin at the bottom of the hill. Keep it off the kerbs.', recordKind: t.type === 'circuit' ? 'lap' : t.type === 'drag' ? 'et' : 'time',
                records: people.slice(0, 6).map((p, i) => ({ alias: p.alias, time: (t.record ? t.record.time : 60000) + i * 731, vehicle: ['Elegy RH8', 'Sultan RS', 'Comet S2', 'Jester', 'Banshee', 'Kuruma'][i], class: 'sports' })),
                profile: t.path.map((p, i) => [Math.round((t.length / Math.max(1, t.path.length - 1)) * i), 30 + Math.round(Math.sin(i) * 18 + i * 6)]),
                remixOf: id === 5 ? { id: 2, name: 'Vinewood Hills Run', author: 'XyraL' } : undefined,
            }) };
        },
        hubRate: (id, n) => { votes[id] = n; return { ok: true, rating: 4.7, votes: 90, mine: n }; },
        hubFav: (id, on) => { if (on) favs.add(id); else favs.delete(id); return { ok: true, fav: on, favs: 10 }; },
        hubFeature: () => ({ ok: true }),
        hubRemix: () => ({ ok: true, id: 99 }),
        hubEvents: () => ({ ok: true, events: clone(events), live: clone(live) }),
        hubEvent: (id) => {
            const e = events.find((x) => x.id === id);
            if (!e) return { ok: false, error: 'That event is gone.' };
            const out = Object.assign(clone(e), { entrants: people.slice(0, Math.min(6, e.signups)) });
            if (e.status === 'open') out.lobby = { id: 'E1', count: 4, joined: false, entrants: people.slice(0, 4) };
            return { ok: true, event: out };
        },
        hubSignup: (id, on) => { const e = events.find((x) => x.id === id); e.signed = on; e.signups += on ? 1 : -1; return { ok: true, signed: on, count: e.signups }; },
        hubHost: (p) => { const id = 50 + events.length; events.push({ id, name: p.name, startsIn: (p.inMinutes || 60) * 60, status: 'scheduled', community: true, settings: settings({ buyIn: p.buyIn, max: p.max }), track: card(tracks.find((t) => t.id === p.track) || tracks[0]), host: me.alias, signups: 1, signed: true, canManage: true }); return { ok: true, id }; },
        hubEventCancel: () => ({ ok: true }),
        hubEventStart: () => ({ ok: true }),
        hubEventOpen: () => ({ ok: true }),
        hubJoin: () => { live[0].joined = true; return { ok: true }; },
        hubLeave: () => { live[0].joined = false; return { ok: true }; },
        hubStart: () => ({ ok: true }),
        hubTours: () => ({ ok: true, tournaments: clone(tours) }),
        hubTour: (id) => {
            const t = tours.find((x) => x.id === id);
            if (!t) return { ok: false, error: 'That championship is gone.' };
            const out = Object.assign(clone(t), { entrants: people.slice(0, Math.min(6, t.count)), canManage: qs.get('staff') === '1' });
            if (t.status === 'done') out.results = [{ alias: 'Vincent Valentine', place: 1, prize: 6000 }, { alias: 'XyraL', place: 2, prize: 3000 }, { alias: 'Raven', place: 3, prize: 1000 }];
            return { ok: true, tournament: out };
        },
        hubTourCreate: () => ({ ok: true, id: 23 }),
        hubTourJoin: (id, on) => { const t = tours.find((x) => x.id === id); t.joined = on; t.count += on ? 1 : -1; return { ok: true }; },
        hubTourCancel: () => ({ ok: true }),
        hubTourStart: () => ({ ok: true }),
        hubMine: () => ({
            ok: true, me: clone(me), limit: 10, tracks: tracks.filter((t) => t.author === 'Vincent Valentine').map(card), favs: tracks.filter((t) => favs.has(t.id)).map(card),
            events: clone(events.filter((e) => e.signed || e.canManage)), tournaments: clone(tours.filter((t) => t.joined)),
            recent: [{ track_name: 'Downtown Night Loop', position: 1, starters: 8, time_ms: 181402, official: 1 }, { track_name: 'Del Perro Pier GP', position: 3, starters: 12, time_ms: 222911 }, { track_name: 'Sandy Strip', position: 2, starters: 2, time_ms: 9904 }, { track_name: 'Vinewood Hills Run', position: 0, dnf: 1, starters: 6 }],
        }),
        trackCover: () => ({ ok: false }),
        photo: () => ({ ok: false }),
    };

    window.__hubPosts = [];
    window.HUB_POST = (name, data) => {
        window.__hubPosts.push([name, clone(data || {})]);
        let result = { ok: true };
        if (name === 'hubCall') {
            const fn = handlers[data.name];
            result = fn ? fn(...(data.args || [])) : { ok: false, error: `mock has no ${data.name}` };
        } else if (name === 'hubPractice') {
            result = { ok: false, error: 'Drive to the start, then press Practice again. GPS set.', gps: true };
        }
        return new Promise((resolve) => setTimeout(() => resolve(clone(result)), 30));
    };
})();
