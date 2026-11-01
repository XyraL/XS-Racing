(() => {
    const qs = new URLSearchParams(location.search);
    const host = location.hostname || '';
    const res = (typeof GetParentResourceName === 'function' && GetParentResourceName())
        || qs.get('res')
        || (host.startsWith('cfx-nui-') ? host.slice(8) : 'XS-Racing');
    const full = qs.get('full') === '1';
    document.documentElement.classList.add(full ? 'is-full' : 'is-phone');
    window.SATMAP_BASE = '../';

    const post = window.HUB_POST || ((name, data) => fetch(`https://${res}/${name}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify(data || {}),
    }).then((r) => r.json()).catch(() => null));
    const call = (name, ...args) => post('hubCall', { name, args });

    const app = document.getElementById('app');
    const main = document.getElementById('main');
    const nav = document.getElementById('nav');
    const toasts = document.getElementById('toasts');
    const sheet = document.getElementById('sheet');

    const esc = (v) => String(v == null ? '' : v).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
    const money = (v) => '$' + Math.round(Number(v) || 0).toString().replace(/\B(?=(\d{3})+(?!\d))/g, ',');
    const short = (v) => { const n = Number(v) || 0; return n >= 1000000 ? `$${(n / 1000000).toFixed(1).replace(/\.0$/, '')}m` : n >= 10000 ? `$${Math.round(n / 1000)}k` : money(n); };
    const pad = (n, w) => String(n).padStart(w, '0');
    const time = (ms) => { if (ms == null) return '-'; ms = Math.max(0, Math.floor(ms)); return `${Math.floor(ms / 60000)}:${pad(Math.floor((ms % 60000) / 1000), 2)}.${pad(ms % 1000, 3)}`; };
    const metres = (m) => (m >= 1000 ? `${(m / 1000).toFixed(1)} km` : `${Math.round(m || 0)} m`);
    const until = (s) => {
        s = Math.max(0, Math.floor(s || 0));
        const d = Math.floor(s / 86400), h = Math.floor((s % 86400) / 3600), m = Math.floor((s % 3600) / 60);
        if (d > 0) return `${d}d ${h}h`;
        if (h > 0) return `${h}h ${pad(m, 2)}m`;
        if (m > 0) return `${m} min`;
        return 'now';
    };
    const plural = (n, one, many) => `${n} ${n === 1 ? one : (many || one + 's')}`;
    const DAYS = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    const MONTHS = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];
    const when = (startsIn) => {
        const at = new Date(Date.now() + (startsIn || 0) * 1000);
        const today = new Date();
        const tomorrow = new Date(Date.now() + 86400000);
        const clock = `${pad(at.getHours(), 2)}:${pad(at.getMinutes(), 2)}`;
        const sameDay = (a, b) => a.toDateString() === b.toDateString();
        const day = sameDay(at, today) ? 'Today' : sameDay(at, tomorrow) ? 'Tomorrow' : `${DAYS[at.getDay()]} ${at.getDate()}`;
        return { at, clock, day, date: pad(at.getDate(), 2), month: MONTHS[at.getMonth()], label: `${day} · ${clock}` };
    };
    const TYPE = { sprint: 'Sprint', circuit: 'Circuit', drag: 'Drag' };
    const KIND = { series: 'Championship', bracket: 'Bracket' };
    const STATUS = { signup: 'Sign-ups open', running: 'Live', done: 'Finished', cancelled: 'Called off' };
    const ICON = {
        home: '<path d="M4 11l8-7 8 7v9h-5v-6H9v6H4z"/>',
        tracks: '<path d="M5 19c3-6 11-2 14-8"/><circle cx="5" cy="19" r="2"/><circle cx="19" cy="7" r="2"/>',
        events: '<rect x="4" y="5" width="16" height="15" rx="2"/><path d="M4 10h16M9 3v4M15 3v4"/>',
        cups: '<path d="M8 4h8v5a4 4 0 0 1-8 0zM8 6H5a3 3 0 0 0 3 4M16 6h3a3 3 0 0 1-3 4M12 13v4M9 20h6"/>',
        me: '<circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/>',
        back: '<path d="M15 5l-7 7 7 7"/>',
        close: '<path d="M6 6l12 12M18 6L6 18"/>',
        star: '<path d="M12 3l2.7 5.6 6.1.9-4.4 4.3 1 6.1L12 17l-5.4 2.9 1-6.1-4.4-4.3 6.1-.9z"/>',
        heart: '<path d="M12 20s-7-4.4-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.6-7 10-7 10z"/>',
        pin: '<path d="M12 21s7-6.2 7-12a7 7 0 0 0-14 0c0 5.8 7 12 7 12z"/><circle cx="12" cy="9" r="2.5"/>',
        flag: '<path d="M5 21V4h12l-2 4 2 4H5"/>',
        plus: '<path d="M12 5v14M5 12h14"/>',
        build: '<path d="M14 7l3-3 3 3-3 3M17 4l-9 9-4 1 1-4 9-9"/>',
        search: '<circle cx="11" cy="11" r="6"/><path d="M20 20l-4-4"/>',
        play: '<path d="M7 4l12 8-12 8z"/>',
        copy: '<rect x="8" y="8" width="12" height="12" rx="2"/><path d="M16 8V5a1 1 0 0 0-1-1H5a1 1 0 0 0-1 1v10a1 1 0 0 0 1 1h3"/>',
    };
    const svg = (name) => `<svg viewBox="0 0 24 24" aria-hidden="true">${ICON[name] || ''}</svg>`;

    let boot = null;
    let stack = [{ page: 'home' }];
    const classOf = (id) => ((boot && boot.settings && boot.settings.classes) || []).find((c) => c.id === id);
    const classOptions = () => `<option value="any">Any car</option>${((boot && boot.settings.classes) || []).map((c) => `<option value="${esc(c.id)}">${esc(c.label)} only</option>`).join('')}`;
    let data = {};
    let poll = null;
    let busy = false;
    const covers = new Map();
    const photos = new Map();
    const filters = { text: '', sort: 'trending', type: '', tag: '', favs: false };

    function toast(text, kind) {
        if (!text) return;
        const el = document.createElement('div');
        el.className = `toast ${kind || ''}`;
        el.textContent = text;
        toasts.appendChild(el);
        setTimeout(() => el.classList.add('out'), 3000);
        setTimeout(() => el.remove(), 3500);
    }

    async function act(name, okText, ...args) {
        if (busy) return null;
        busy = true;
        const result = await call(name, ...args);
        busy = false;
        if (!result) { toast('The server is not answering.', 'bad'); return null; }
        if (result.ok === false) { toast(result.error || 'That did not work.', 'bad'); return null; }
        if (okText) toast(okText, 'good');
        return result;
    }

    const route = () => stack[stack.length - 1];

    function go(page, params, replace) {
        const next = Object.assign({ page }, params || {});
        if (replace) stack[stack.length - 1] = next;
        else stack.push(next);
        main.scrollTop = 0;
        load();
    }

    function back() {
        if (stack.length > 1) stack.pop();
        main.scrollTop = 0;
        load();
    }

    function tab(page) {
        stack = [{ page }];
        main.scrollTop = 0;
        load();
    }

    function coverOf(key, el) {
        if (!key || !el) return;
        const apply = (src) => { if (src) { el.style.backgroundImage = `url("${src}")`; el.classList.add('has-cover'); } };
        if (covers.has(key)) return covers.get(key).then(apply);
        const parts = key.split(':');
        const p = call('trackCover', Number(parts[1]), Number(parts[2])).then((r) => (r && r.ok && r.data) || null);
        covers.set(key, p);
        return p.then(apply);
    }

    function photoOf(key, el) {
        if (!key || !el) return;
        const apply = (src) => { if (src) { el.style.backgroundImage = `url("${src}")`; el.classList.add('has'); } };
        if (key.startsWith('https://')) return apply(key);
        if (!key.startsWith('snap:')) return;
        if (!photos.has(key)) {
            const cut = key.lastIndexOf(':');
            photos.set(key, call('photo', key.slice(5, cut), Number(key.slice(cut + 1))).then((r) => (r && r.ok && r.data) || null));
        }
        photos.get(key).then(apply);
    }

    function paint(scope) {
        (scope || main).querySelectorAll('[data-thumb]').forEach((el) => {
            try {
                const pts = JSON.parse(el.dataset.thumb);
                if (pts.length) SatMap.thumb(el, pts, { ink: getComputedStyle(document.documentElement).getPropertyValue('--route').trim() || '#ffffff', loop: el.dataset.loop === '1' });
            } catch (e) { /* bad path data */ }
            if (el.dataset.cover) coverOf(el.dataset.cover, el);
        });
        (scope || main).querySelectorAll('[data-photo]').forEach((el) => photoOf(el.dataset.photo, el));
    }

    const thumb = (t, cls) => `<div class="thumb ${cls || ''}" data-thumb="${esc(JSON.stringify(t.path || t.sketch || []))}" data-loop="${t.type === 'circuit' ? 1 : 0}" ${t.cover ? `data-cover="${esc(t.cover)}"` : ''}></div>`;
    const initials = (a) => {
        const words = String(a || '').split(/[\s_.-]+/).filter(Boolean);
        const out = words.length > 1 ? words[0][0] + words[1][0] : String(a || '').replace(/[^A-Za-z0-9]/g, '').slice(0, 2);
        return out.toUpperCase() || '?';
    };
    const avatar = (p, size) => `<span class="avatar ${size || ''}" ${p.photo ? `data-photo="${esc(p.photo)}"` : ''} ${p.accent ? `style="--av:${esc(p.accent)}"` : ''}><b>${esc(initials(p.alias))}</b></span>`;
    const stars = (rating) => (rating ? `<span class="stars">${svg('star')}${rating.toFixed(1)}</span>` : '<span class="stars none">New</span>');
    const badge = (text, kind) => `<span class="badge ${kind || ''}">${esc(text)}</span>`;

    function trackCard(t, cls) {
        return `<button type="button" class="tcard ${cls || ''}" data-track="${t.id}">
            ${thumb(t)}
            <div class="tcard-body">
                <div class="tcard-top">${t.featured ? badge('Featured', 'hot') : ''}${!t.published ? badge('Draft', 'draft') : ''}${t.verified ? badge('Verified', 'ok') : ''}</div>
                <b>${esc(t.name)}</b>
                <div class="tcard-meta"><span>${esc(TYPE[t.type] || t.type)} · ${metres(t.length)}</span>${stars(t.rating)}</div>
                <div class="tcard-sub"><span>by ${esc(t.author || 'unknown')}</span><span>${plural(t.races || 0, 'run')}</span></div>
            </div>
        </button>`;
    }

    function eventRow(e) {
        const w = when(e.startsIn);
        const pot = (e.settings.buyIn || 0) * (e.settings.max || 0) + (e.settings.sponsor || 0);
        const fill = Math.min(100, Math.round(((e.signups || 0) / Math.max(1, e.settings.max || 1)) * 100));
        return `<button type="button" class="ticket ${e.community ? 'community' : 'official'} ${e.status === 'open' ? 'is-open' : ''}" data-event="${e.id}">
            <div class="stub"><b>${w.date}</b><small>${w.month}</small></div>
            <div class="ticket-body">
                <div class="ticket-top"><b>${esc(e.name)}</b>${e.signed ? badge('Signed up', 'ok') : ''}${e.status === 'open' ? badge('Entries open', 'live') : badge(e.community ? 'Community' : 'Official', e.community ? '' : 'off')}</div>
                <div class="ticket-meta"><span>${esc(w.label)}</span><span>${esc(e.track ? e.track.name : '?')}</span>${classOf(e.settings.class) ? `<span>${esc(classOf(e.settings.class).label)} only</span>` : ''}${pot > 0 ? `<span class="money">${short(pot)}</span>` : ''}</div>
                <div class="fill"><i style="width:${fill}%"></i></div>
                <div class="ticket-foot"><span>${e.signups || 0} / ${e.settings.max} signed up</span><span>${e.status === 'open' ? 'Starts in ' + until(e.startsIn) : 'in ' + until(e.startsIn)}</span></div>
            </div>
        </button>`;
    }

    function tourCard(t) {
        const champ = t.status === 'done' && t.champion ? `<div class="tour-champ">${svg('cups')} ${esc(t.champion)}</div>` : '';
        const progress = t.kind === 'series' && t.rounds ? `${t.rounds.filter((r) => r.done).length} of ${t.rounds.length} rounds` : (t.track ? esc(t.track.name) : '');
        return `<button type="button" class="tour kind-${t.kind} status-${t.status}" data-tour="${t.id}">
            <div class="tour-top">${badge(KIND[t.kind], t.kind)}${badge(STATUS[t.status], t.status === 'running' ? 'live' : t.status === 'signup' ? 'ok' : '')}${t.joined ? badge('Entered', 'ok') : ''}</div>
            <b>${esc(t.name)}</b>
            <div class="tour-meta"><span>${progress}</span><span>${t.count} / ${t.max} racers</span></div>
            <div class="tour-prize"><span>Prize pool</span><b>${money(t.pool)}</b></div>
            ${t.status === 'signup' ? `<div class="tour-when">Starts in ${until(t.startsIn)}${t.entry ? ` · entry ${money(t.entry)}` : ' · free entry'}</div>` : ''}
            ${champ}
        </button>`;
    }

    function liveCard(r) {
        return `<div class="live-card">
            <div><b>${esc(r.name || r.track.name)}</b><span>${esc(r.track.name)} · ${r.count}/${r.max} · ${r.startsIn != null ? 'starts in ' + until(r.startsIn) : 'waiting for the host'}</span></div>
            <div class="live-actions">
                <button type="button" class="btn ghost sm" data-gps="${r.track.start ? `${r.track.start.x},${r.track.start.y}` : ''}">${svg('pin')}GPS</button>
                ${r.joined ? '<button type="button" class="btn sm" data-leave>Leave</button>' : r.restricted ? '' : `<button type="button" class="btn sm go" data-join="${esc(r.id)}">Join</button>`}
            </div>
        </div>`;
    }

    const section = (title, body, link) => `<section class="sec"><div class="sec-head"><h2>${esc(title)}</h2>${link || ''}</div>${body}</section>`;
    const empty = (text) => `<div class="empty">${esc(text)}</div>`;

    function viewHome(d) {
        const hero = d.featured && d.featured[0];
        const me = boot.me;
        const heroHtml = hero ? `<button type="button" class="hero" data-track="${hero.id}">
                ${thumb(hero, 'hero-map')}
                <div class="hero-shade"></div>
                <div class="hero-text">
                    <span class="kicker">${hero.featured ? 'Track of the week' : 'Top rated'}</span>
                    <h1>${esc(hero.name)}</h1>
                    <div class="chips"><span>${esc(TYPE[hero.type])}</span><span>${metres(hero.length)}</span>${hero.rating ? `<span class="hl">${svg('star')}${hero.rating.toFixed(1)}</span>` : ''}<span>${plural(hero.races || 0, 'run')}</span></div>
                </div>
                ${hero.record ? `<div class="hero-record"><small>Record</small><b>${time(hero.record.time)}</b><span>${esc(hero.record.alias)}</span></div>` : ''}
            </button>` : `<div class="hero empty-hero"><div class="hero-text"><span class="kicker">${esc(boot.settings.name)}</span><h1>No tracks yet</h1><div class="chips"><span>Build the first one in the studio</span></div></div></div>`;
        const stats = me ? `<div class="mystats">
                <div><b>${me.rating}</b><span>${esc(me.rank)}</span></div>
                <div><b>${me.races}</b><span>Races</span></div>
                <div><b>${me.wins}</b><span>Wins</span></div>
                <div><b>${me.podiums}</b><span>Podiums</span></div>
            </div>` : `<button type="button" class="join-banner" data-go="me"><b>Get your racing name</b><span>Sign up to enter events, rate tracks and build your own.</span></button>`;
        return `${heroHtml}${stats}
            ${(d.live || []).length ? section('Entries open now', (d.live || []).map(liveCard).join('')) : ''}
            ${section('Coming up', (d.events || []).length ? `<div class="tickets">${d.events.map(eventRow).join('')}</div>` : empty('Nothing booked yet. Host the first one.'), '<button type="button" class="link" data-go="events">Calendar</button>')}
            ${(d.tournaments || []).length ? section('Championships', `<div class="tours">${d.tournaments.map(tourCard).join('')}</div>`, '<button type="button" class="link" data-go="cups">All</button>') : ''}
            ${section('Trending tracks', (d.trending || []).length ? `<div class="rail">${d.trending.map((t) => trackCard(t, 'mini')).join('')}</div>` : empty('No races run this week yet.'), '<button type="button" class="link" data-go="tracks">Discover</button>')}`;
    }

    const SORTS = [['trending', 'Trending'], ['top', 'Top rated'], ['new', 'Newest'], ['raced', 'Most raced'], ['short', 'Shortest'], ['long', 'Longest']];

    function viewTracks(d) {
        const tags = boot.settings.tags || [];
        return `<div class="page-head"><h1>Tracks</h1>${boot.canBuild ? `<button type="button" class="btn go" data-build>${svg('build')}Build one</button>` : ''}</div>
            <div class="search">${svg('search')}<input type="search" data-search placeholder="Search tracks or builders" value="${esc(filters.text)}"></div>
            <div class="chips scroll">${SORTS.map(([k, l]) => `<button type="button" class="chip ${filters.sort === k ? 'on' : ''}" data-sort="${k}">${l}</button>`).join('')}</div>
            <div class="chips scroll">
                <button type="button" class="chip ${!filters.type ? 'on' : ''}" data-type="">All</button>
                ${Object.keys(TYPE).map((k) => `<button type="button" class="chip ${filters.type === k ? 'on' : ''}" data-type="${k}">${TYPE[k]}</button>`).join('')}
                <button type="button" class="chip ${filters.favs ? 'on' : ''}" data-favs>${svg('heart')}Favourites</button>
                ${tags.map((t) => `<button type="button" class="chip tag ${filters.tag === t ? 'on' : ''}" data-tag="${esc(t)}">${esc(t)}</button>`).join('')}
            </div>
            <div class="count">${plural(d.total || 0, 'track')}</div>
            <div class="grid">${(d.tracks || []).map((t) => trackCard(t)).join('') || empty('Nothing matches that.')}</div>`;
    }

    function profileChart(profile) {
        if (!profile || profile.length < 2) return '';
        const W = 600, H = 80;
        const total = profile[profile.length - 1][0] || 1;
        const zs = profile.map((p) => p[1]);
        const lo = Math.min(...zs), hi = Math.max(...zs), range = Math.max(hi - lo, 4);
        const pts = profile.map((p) => `${((p[0] / total) * W).toFixed(1)},${(H - 6 - ((p[1] - lo) / range) * (H - 18)).toFixed(1)}`).join(' ');
        return `<div class="elev"><div class="elev-head"><span>Elevation</span><span>${Math.round(lo)} – ${Math.round(hi)} m</span></div>
            <svg viewBox="0 0 ${W} ${H}" preserveAspectRatio="none"><polygon points="0,${H} ${pts} ${W},${H}" class="elev-fill"/><polyline points="${pts}" class="elev-line" vector-effect="non-scaling-stroke"/></svg></div>`;
    }

    function rateBox(t) {
        if (!boot.me) return '';
        if (t.mine) return '';
        const mine = t.myVote || 0;
        return `<div class="rate"><span>${mine ? 'Your rating' : 'Rate it'}</span><div class="rate-stars">${[1, 2, 3, 4, 5].map((n) => `<button type="button" data-rate="${n}" class="${n <= mine ? 'on' : ''}" aria-label="${n} stars">${svg('star')}</button>`).join('')}</div>${t.needsRace && !mine ? '<small>Race it first</small>' : ''}</div>`;
    }

    function viewTrack(d) {
        const t = d.track;
        if (!t) return empty('That track is gone.');
        const recLabel = t.recordKind === 'lap' ? 'Best lap' : t.recordKind === 'et' ? 'Best ET' : 'Best time';
        const board = (t.records || []).map((r, i) => `<div class="lb-row ${i === 0 ? 'top' : ''}"><span class="pos">${i + 1}</span><span class="who">${esc(r.alias)}</span><span class="car">${esc(r.vehicle || '')}${classOf(r.class) ? ` · ${esc(classOf(r.class).label)}` : ''}</span><span class="t">${time(r.time)}</span></div>`).join('');
        const start = t.start ? `${t.start.x},${t.start.y}` : '';
        return `<div class="detail-hero">
                ${thumb(t, 'detail-map')}
                <div class="hero-shade"></div>
                <div class="hero-text">
                    <div class="chips">${t.featured ? '<span class="hl">Featured</span>' : ''}${(t.tags || []).map((x) => `<span>${esc(x)}</span>`).join('')}</div>
                    <h1>${esc(t.name)}</h1>
                    <span class="by">by ${esc(t.author || 'unknown')}${t.remixOf ? ` · remix of <button type="button" class="link inline" data-track="${t.remixOf.id}">${esc(t.remixOf.name)}</button>` : ''}</span>
                </div>
            </div>
            <div class="facts">
                <div><b>${metres(t.length)}</b><span>${t.type === 'circuit' ? 'Lap' : 'Length'}</span></div>
                <div><b>${esc(TYPE[t.type])}</b><span>${t.type === 'circuit' ? plural(t.laps || 1, 'lap') : 'Type'}</span></div>
                <div><b>${t.rating ? t.rating.toFixed(1) : '-'}</b><span>${plural(t.votes || 0, 'rating')}</span></div>
                <div><b>${t.races || 0}</b><span>Races</span></div>
            </div>
            ${t.description ? `<p class="desc">${esc(t.description)}</p>` : ''}
            <div class="actions">
                <button type="button" class="btn ${t.fav ? 'on' : 'ghost'}" data-fav>${svg('heart')}${t.fav ? 'Saved' : 'Save'}</button>
                <button type="button" class="btn ghost" data-gps="${start}">${svg('pin')}GPS to start</button>
                ${t.ready ? `<button type="button" class="btn ghost" data-practice="${t.id}">${svg('play')}Practice</button>` : ''}
                ${boot.canHost && t.ready && t.published ? `<button type="button" class="btn go" data-host-here="${t.id}">${svg('events')}Host an event</button>` : ''}
                ${t.canRemix && !t.mine && boot.canBuild ? `<button type="button" class="btn ghost" data-remix>${svg('copy')}Remix</button>` : ''}
                ${t.canEdit ? `<button type="button" class="btn ghost" data-build="${t.id}">${svg('build')}Edit in studio</button>` : ''}
                ${boot.staff ? `<button type="button" class="btn ghost" data-feature="${t.featured ? 0 : 1}">${t.featured ? 'Unfeature' : 'Feature'}</button>` : ''}
            </div>
            ${rateBox(t)}
            ${profileChart(t.profile)}
            ${section(recLabel, board ? `<div class="lb">${board}</div>${t.mine && t.mine.place ? `<div class="lb-mine">You: ${t.mine.place}${['st', 'nd', 'rd'][t.mine.place - 1] || 'th'} · ${time(t.mine.time)}</div>` : ''}` : empty('Nobody has set a time yet.'))}`;
    }

    function viewEvents(d) {
        const list = d.events || [];
        const groups = {};
        list.forEach((e) => { const w = when(e.startsIn); (groups[w.day] = groups[w.day] || []).push(e); });
        return `<div class="page-head"><h1>Events</h1>${boot.canHost ? `<button type="button" class="btn go" data-go="host">${svg('plus')}Host one</button>` : ''}</div>
            ${(d.live || []).length ? section('Entries open now', d.live.map(liveCard).join('')) : ''}
            ${Object.keys(groups).length ? Object.keys(groups).map((day) => section(day, `<div class="tickets">${groups[day].map(eventRow).join('')}</div>`)).join('') : empty('Nothing on the calendar. Book the first race.')}`;
    }

    function entrantList(list) {
        if (!list || !list.length) return empty('Nobody yet.');
        return `<div class="people">${list.map((p) => `<div class="person">${avatar(p)}<div><b>${esc(p.alias)}</b><span>${esc(p.rank || '')}${p.rating ? ` · ${p.rating}` : ''}</span></div>${p.tag ? `<span class="crew" style="--crew:${esc(p.colour || '#888')}">${esc(p.tag)}</span>` : ''}</div>`).join('')}</div>`;
    }

    function viewEvent(d) {
        const e = d.event;
        if (!e) return empty('That event is gone.');
        const w = when(e.startsIn);
        const s = e.settings;
        const lobby = e.lobby;
        const start = e.track && e.track.start ? `${e.track.start.x},${e.track.start.y}` : '';
        let cta = '';
        if (lobby) {
            cta = lobby.joined
                ? '<button type="button" class="btn big" data-leave>Leave the race</button>'
                : `<button type="button" class="btn big go" data-join="${esc(lobby.id)}">Check in now</button>`;
        } else if (boot.me) {
            cta = e.signed
                ? '<button type="button" class="btn big" data-signup="0">Withdraw</button>'
                : `<button type="button" class="btn big go" data-signup="1" ${e.signups >= s.max ? 'disabled' : ''}>${e.signups >= s.max ? 'Full' : 'Sign up'}</button>`;
        } else {
            cta = '<button type="button" class="btn big go" data-go="me">Get a racing name to enter</button>';
        }
        return `<div class="detail-hero">
                ${e.track ? thumb(e.track, 'detail-map') : ''}
                <div class="hero-shade"></div>
                <div class="hero-text">
                    <div class="chips">${e.community ? '<span>Community</span>' : '<span class="hl">Official</span>'}${e.status === 'open' ? '<span class="live">Entries open</span>' : ''}</div>
                    <h1>${esc(e.name)}</h1>
                    <span class="by">${esc(w.label)} · hosted by ${esc(e.host)}</span>
                </div>
            </div>
            <div class="countdown"><span>${e.status === 'open' ? 'Starts in' : 'Entries open'}</span><b>${e.status === 'open' ? until(e.startsIn) : until(Math.max(0, e.startsIn - (boot.settings.lobbyMinutes || 15) * 60))}</b></div>
            <div class="cta">${cta}<button type="button" class="btn ghost big" data-gps="${start}">${svg('pin')}GPS</button></div>
            ${e.description ? `<p class="desc">${esc(e.description)}</p>` : ''}
            <div class="facts">
                <div><b>${e.track ? esc(e.track.name) : '?'}</b><span>${e.track ? `${esc(TYPE[e.track.type])} · ${metres(e.track.length)}` : ''}</span></div>
                <div><b>${s.buyIn ? money(s.buyIn) : 'Free'}</b><span>Entry</span></div>
                <div><b>${s.sponsor ? money(s.sponsor) : '-'}</b><span>Sponsor</span></div>
                <div><b>${classOf(s.class) ? esc(classOf(s.class).label) : 'Any car'}</b><span>Class</span></div>
                ${e.track && e.track.type === 'circuit' ? `<div><b>${s.laps}</b><span>Laps</span></div>` : ''}
                <div><b>${s.ghost === 'off' ? 'Off' : s.ghost === 'lap' ? 'Lap 1' : 'All race'}</b><span>Ghosting</span></div>
            </div>
            ${e.track ? `<button type="button" class="row-link" data-track="${e.track.id}">${svg('tracks')}<span>See the track</span>${stars(e.track.rating)}</button>` : ''}
            ${section(`Signed up · ${e.signups} / ${s.max}`, entrantList(e.entrants))}
            ${lobby ? section(`Checked in · ${lobby.count}`, entrantList(lobby.entrants)) : ''}
            ${e.canManage ? `<div class="manage"><h3>Run it</h3><div class="actions">
                ${!lobby ? '<button type="button" class="btn ghost" data-ev="open">Open entries now</button>' : ''}
                <button type="button" class="btn ghost" data-ev="start">Start now</button>
                <button type="button" class="btn danger" data-ev="cancel">Cancel event</button>
            </div></div>` : ''}`;
    }

    const LEADS = [[10, '10 min'], [30, '30 min'], [60, '1 hour'], [180, '3 hours'], [1440, 'Tomorrow'], [10080, 'Next week']];

    function formField(label, input, hint) {
        return `<label class="field"><span>${esc(label)}</span>${input}${hint ? `<small>${esc(hint)}</small>` : ''}</label>`;
    }

    function trackPicker(list, value, name) {
        return `<select class="input" name="${name || 'track'}">${list.map((t) => `<option value="${t.id}" ${Number(value) === t.id ? 'selected' : ''}>${esc(t.name)} · ${esc(TYPE[t.type])} · ${metres(t.length)}</option>`).join('')}</select>`;
    }

    function leadPicker(value) {
        return `<div class="chips">${LEADS.filter(([m]) => m >= (boot.settings.minLead || 5) && m <= (boot.settings.maxDays || 14) * 1440).map(([m, l]) => `<button type="button" class="chip ${Number(value) === m ? 'on' : ''}" data-lead="${m}">${l}</button>`).join('')}</div>
            <div class="split"><input class="input" type="date" name="day"><input class="input" type="time" name="clock"></div>`;
    }

    function readLead(form, chosen) {
        const day = form.querySelector('[name="day"]').value;
        const clock = form.querySelector('[name="clock"]').value;
        if (day || clock) {
            const base = day ? new Date(`${day}T${clock || '20:00'}`) : (() => { const d = new Date(); const [h, m] = clock.split(':'); d.setHours(Number(h), Number(m), 0, 0); if (d < new Date()) d.setDate(d.getDate() + 1); return d; })();
            return Math.round((base.getTime() - Date.now()) / 60000);
        }
        return chosen;
    }

    function viewHost(d) {
        const list = d.tracks || [];
        if (!list.length) return `<div class="page-head"><h1>Host an event</h1></div>${empty('There are no published tracks to race on yet.')}`;
        const pick = list.find((t) => t.id === Number(route().track)) || list[0];
        return `<div class="page-head"><h1>Host an event</h1></div>
            <form class="form" data-form="host">
                ${formField('Name', '<input class="input" name="name" maxlength="48" placeholder="Friday Night Cup" required>')}
                ${formField('Track', trackPicker(list, pick.id))}
                ${formField('When', leadPicker(route().lead || 60), 'Pick one, or set a day and time.')}
                <div class="split">
                    ${formField('Racers', `<input class="input" type="number" name="max" min="2" max="${boot.settings.maxRacers}" value="${Math.min(8, pick.grid || 8)}">`)}
                    ${formField('Laps', `<input class="input" type="number" name="laps" min="1" max="${boot.settings.maxLaps}" value="${pick.laps || 3}">`, 'Circuits only')}
                </div>
                <div class="split">
                    ${formField('Entry fee', `<input class="input" type="number" name="buyIn" min="0" max="${boot.settings.buyIn.max}" step="100" value="0">`)}
                    ${formField('Car class', `<select class="input" name="class">${classOptions()}</select>`)}
                </div>
                ${formField('Ghosting', '<select class="input" name="ghost"><option value="lap">First lap</option><option value="off">Off</option><option value="race">Whole race</option></select>')}
                ${formField('Description', '<textarea class="input area" name="description" maxlength="200" placeholder="Rules, prizes, meet-up spot"></textarea>')}
                ${boot.staff ? `<div class="split">${formField('Sponsor money', '<input class="input" type="number" name="sponsor" min="0" step="1000" value="0">')}<label class="toggle"><input type="checkbox" name="official"><span>Official event</span></label></div>` : ''}
                <button type="submit" class="btn go big">Book it</button>
                <p class="fine">The entry list opens ${boot.settings.lobbyMinutes} minutes before the start. You can run ${boot.settings.perRacer} events at a time.</p>
            </form>`;
    }

    function viewCups(d) {
        const list = d.tournaments || [];
        const live = list.filter((t) => t.status === 'running' || t.status === 'signup');
        const past = list.filter((t) => t.status === 'done' || t.status === 'cancelled');
        return `<div class="page-head"><h1>Championships</h1>${boot.canTour ? `<button type="button" class="btn go" data-go="tourNew">${svg('plus')}Create</button>` : ''}</div>
            ${live.length ? `<div class="tours">${live.map(tourCard).join('')}</div>` : empty('No championships running. Check back soon.')}
            ${past.length ? section('Finished', `<div class="tours">${past.map(tourCard).join('')}</div>`) : ''}`;
    }

    function bracketView(rounds) {
        return `<div class="bracket">${rounds.map((round) => `<div class="b-round"><h4>${esc(round.label)}</h4>${round.matches.map((m) => `
            <div class="b-match status-${m.status} ${m.race ? 'is-live' : ''}">
                <div class="b-side ${m.winner && m.winner === m.a ? 'win' : ''}"><span>${esc(m.a || (m.status === 'bye' ? 'Bye' : 'TBC'))}</span>${m.ta ? `<i>${time(m.ta)}</i>` : ''}</div>
                <div class="b-side ${m.winner && m.winner === m.b ? 'win' : ''}"><span>${esc(m.b || (m.status === 'bye' ? 'Bye' : 'TBC'))}</span>${m.tb ? `<i>${time(m.tb)}</i>` : ''}</div>
                ${m.walkover ? '<small>Walkover</small>' : m.status === 'open' ? '<small class="live">Checking in</small>' : ''}
            </div>`).join('')}</div>`).join('')}</div>`;
    }

    function myOpenRace(t) {
        if (!boot.me || !t.joined) return null;
        if (t.kind === 'series') {
            const r = (t.rounds || []).find((x) => x.race && !x.done);
            return r ? r.race : null;
        }
        for (const round of t.bracket || []) {
            for (const m of round.matches) {
                if (m.race && m.status === 'open' && (m.a === boot.me.alias || m.b === boot.me.alias)) return m.race;
            }
        }
        return null;
    }

    function viewTour(d) {
        const t = d.tournament;
        if (!t) return empty('That championship is gone.');
        const openRace = myOpenRace(t);
        const prizes = (t.prizes || []).map((p, i) => `<div class="prize p${i + 1}"><span>${['1st', '2nd', '3rd'][i] || `${i + 1}th`}</span><b>${money(p)}</b></div>`).join('');
        let cta = '';
        if (openRace) cta = `<button type="button" class="btn big go" data-join="${esc(openRace)}">Your race is open. Check in</button>`;
        else if (t.status === 'signup' && boot.me) cta = t.joined ? '<button type="button" class="btn big" data-tjoin="0">Withdraw</button>' : `<button type="button" class="btn big go" data-tjoin="1" ${t.count >= t.max ? 'disabled' : ''}>${t.count >= t.max ? 'Full' : `Enter${t.entry ? ` · ${money(t.entry)}` : ''}`}</button>`;
        else if (t.status === 'signup' && !boot.me) cta = '<button type="button" class="btn big go" data-go="me">Get a racing name to enter</button>';
        const standings = (t.standings || []).map((s, i) => `<div class="st-row ${i < 3 ? 'p' + (i + 1) : ''}"><span class="pos">${i + 1}</span><span class="who">${esc(s.alias)}</span><span class="wins">${plural(s.wins, 'win')}</span><b>${s.pts}</b></div>`).join('');
        const rounds = (t.rounds || []).map((r, i) => `<div class="round ${r.done ? 'done' : ''} ${r.race ? 'is-live' : ''}">
                <span class="n">R${i + 1}</span>
                <div><b>${esc(r.track.name)}</b><span>${r.done ? (r.void ? 'Called off' : `Won by ${esc(r.winner || '?')}`) : r.race ? 'Entries open' : `in ${until(r.startsIn)}`}${r.laps && r.track.type === 'circuit' ? ` · ${plural(r.laps, 'lap')}` : ''}</span></div>
                <button type="button" class="link" data-track="${r.track.id}">Track</button>
            </div>`).join('');
        const results = (t.results || []).map((r) => `<div class="podium-step p${r.place}"><span>${['1st', '2nd', '3rd'][r.place - 1] || ''}</span><b>${esc(r.alias)}</b>${r.prize ? `<i>${money(r.prize)}</i>` : ''}</div>`).join('');
        return `<div class="tour-hero kind-${t.kind}">
                <div class="chips">${badge(KIND[t.kind], t.kind)}${badge(STATUS[t.status], t.status === 'running' ? 'live' : '')}${t.official ? badge('Official', 'off') : ''}</div>
                <h1>${esc(t.name)}</h1>
                <span class="by">Run by ${esc(t.host)} · ${t.count} / ${t.max} racers${classOf(t.class) ? ` · ${esc(classOf(t.class).label)} only` : ''}</span>
                <div class="prizes">${prizes}</div>
            </div>
            ${t.status === 'signup' ? `<div class="countdown"><span>Starts in</span><b>${until(t.startsIn)}</b></div>` : ''}
            ${cta ? `<div class="cta">${cta}</div>` : ''}
            ${t.description ? `<p class="desc">${esc(t.description)}</p>` : ''}
            ${results ? section('Podium', `<div class="podium">${results}</div>`) : ''}
            ${t.kind === 'series' ? section('Rounds', `<div class="rounds">${rounds}</div>`) : ''}
            ${t.kind === 'series' && standings ? section('Standings', `<div class="standings">${standings}</div>`) : ''}
            ${t.kind === 'bracket' && t.bracket ? section('Bracket', bracketView(t.bracket)) : ''}
            ${t.kind === 'bracket' && t.track ? `<button type="button" class="row-link" data-track="${t.track.id}">${svg('tracks')}<span>${esc(t.track.name)}</span>${stars(t.track.rating)}</button>` : ''}
            ${section(`Entrants · ${t.count}`, entrantList(t.entrants))}
            ${t.canManage && (t.status === 'signup' || t.status === 'running') ? `<div class="manage"><h3>Run it</h3><div class="actions">
                ${t.status === 'signup' ? '<button type="button" class="btn ghost" data-tour-act="start">Start now</button>' : ''}
                <button type="button" class="btn danger" data-tour-act="cancel">Cancel and refund</button>
            </div></div>` : ''}`;
    }

    function viewTourNew(d) {
        const list = (d.tracks || []).filter((t) => t.ready !== false);
        const kind = route().kind || 'series';
        const rounds = route().rounds || [];
        const circuits = list.filter((t) => t.type !== 'drag');
        if (!list.length) return `<div class="page-head"><h1>New championship</h1></div>${empty('There are no published tracks yet.')}`;
        return `<div class="page-head"><h1>New championship</h1></div>
            <form class="form" data-form="tour">
                <div class="seg">${Object.keys(KIND).map((k) => `<button type="button" data-kind="${k}" class="${kind === k ? 'on' : ''}">${KIND[k]}</button>`).join('')}</div>
                <p class="fine">${kind === 'series' ? 'Everyone races every round. Points by finishing place decide it.' : 'Head to head, one race at a time. Win and you go through. Seeded by rating.'}</p>
                ${formField('Name', '<input class="input" name="name" maxlength="48" placeholder="Autumn Championship" required>')}
                ${kind === 'series' ? `<div class="field"><span>Rounds</span>
                    <div class="round-list">${rounds.map((r, i) => `<div class="round-pick"><b>R${i + 1}</b><span>${esc((circuits.find((t) => t.id === r.track) || {}).name || '?')}</span><button type="button" class="link" data-round-del="${i}">Remove</button></div>`).join('') || '<small>Add at least two rounds.</small>'}</div>
                    <div class="split">${trackPicker(circuits, null, 'roundTrack')}<button type="button" class="btn ghost" data-round-add>${svg('plus')}Add round</button></div></div>
                    ${formField('Between rounds', `<select class="input" name="every">${[[30, '30 minutes'], [60, '1 hour'], [120, '2 hours'], [1440, '1 day'], [10080, '1 week']].map(([m, l]) => `<option value="${m}">${l}</option>`).join('')}</select>`)}` : formField('Track', trackPicker(list, null))}
                ${formField('First race', leadPicker(route().lead || 60))}
                <div class="split">
                    ${formField('Racers', `<input class="input" type="number" name="max" min="2" max="${boot.settings.tourMax}" value="8">`)}
                    ${formField('Laps', `<input class="input" type="number" name="laps" min="1" max="${boot.settings.maxLaps}" value="3">`, 'Circuits only')}
                </div>
                <div class="split">
                    ${formField('Entry fee', `<input class="input" type="number" name="entry" min="0" max="${boot.settings.buyIn.max}" step="100" value="0">`)}
                    ${formField('Car class', `<select class="input" name="class">${classOptions()}</select>`)}
                </div>
                ${boot.staff ? formField('Sponsor money', '<input class="input" type="number" name="sponsor" min="0" step="1000" value="0">', 'Added to the prize pool') : ''}
                ${formField('Description', '<textarea class="input area" name="description" maxlength="200"></textarea>')}
                <button type="submit" class="btn go big">Open sign-ups</button>
                <p class="fine">Prizes split ${(boot.settings.prizes || []).map((p) => Math.round(p * 100) + '%').join(' / ')} between the top ${(boot.settings.prizes || []).length}. The winner gets a champion title.</p>
            </form>`;
    }

    function viewMe(d) {
        if (!boot.me) {
            return `<div class="onboard">
                <div class="onboard-mark">${svg('flag')}</div>
                <h1>Get your racing name</h1>
                <p>It goes on the entry lists, leaderboards and every track you build. ${boot.settings.nameMin} to ${boot.settings.nameMax} letters or numbers.</p>
                <form class="form" data-form="register">
                    <input class="input big" name="alias" maxlength="${boot.settings.nameMax}" placeholder="Your racing name" autocomplete="off" required>
                    <button type="submit" class="btn go big">Sign me up</button>
                </form>
            </div>`;
        }
        const me = d.me || boot.me;
        const mine = d.tracks || [];
        const recent = (d.recent || []).map((r) => `<div class="result ${r.position === 1 && !r.dnf ? 'win' : ''}"><span class="pos">${r.dnf ? 'DNF' : r.position + (['st', 'nd', 'rd'][r.position - 1] || 'th')}</span><div><b>${esc(r.track_name || '?')}</b><span>${r.starters} racers${r.official ? ' · official' : ''}</span></div><span class="t">${r.time_ms ? time(r.time_ms) : '-'}</span></div>`).join('');
        return `<div class="me-card">
                ${avatar(me, 'xl')}
                <div><h1>${esc(me.alias)}</h1><span>${esc(me.rank)} · ${me.rating}${me.title ? ` · ${esc(me.title)}` : ''}</span></div>
            </div>
            <div class="mystats">
                <div><b>${me.races}</b><span>Races</span></div>
                <div><b>${me.wins}</b><span>Wins</span></div>
                <div><b>${me.podiums}</b><span>Podiums</span></div>
                <div><b>${short(me.earned)}</b><span>Won</span></div>
            </div>
            ${section(`Your tracks · ${mine.length} / ${d.limit || 10}`, `${boot.canBuild ? `<button type="button" class="btn go wide" data-build>${svg('build')}Open the track studio</button>` : ''}<div class="grid">${mine.map((t) => trackCard(t)).join('')}</div>`)}
            ${(d.events || []).length ? section('Your events', `<div class="tickets">${d.events.map(eventRow).join('')}</div>`) : ''}
            ${(d.tournaments || []).length ? section('Your championships', `<div class="tours">${d.tournaments.map(tourCard).join('')}</div>`) : ''}
            ${(d.favs || []).length ? section('Saved tracks', `<div class="rail">${d.favs.map((t) => trackCard(t, 'mini')).join('')}</div>`) : ''}
            ${recent ? section('Recent races', `<div class="results">${recent}</div>`) : ''}`;
    }

    const VIEWS = {
        home: { fetch: () => call('hubHome'), draw: viewHome, tab: 'home', poll: true },
        tracks: { fetch: () => call('hubTracks', Object.assign({}, filters)), draw: viewTracks, tab: 'tracks' },
        track: { fetch: (r) => call('hubTrack', r.id), draw: viewTrack, tab: 'tracks' },
        events: { fetch: () => call('hubEvents'), draw: viewEvents, tab: 'events', poll: true },
        event: { fetch: (r) => call('hubEvent', r.id), draw: viewEvent, tab: 'events', poll: true },
        host: { fetch: () => call('hubTracks', { sort: 'top' }), draw: viewHost, tab: 'events' },
        cups: { fetch: () => call('hubTours'), draw: viewCups, tab: 'cups', poll: true },
        tour: { fetch: (r) => call('hubTour', r.id), draw: viewTour, tab: 'cups', poll: true },
        tourNew: { fetch: () => call('hubTracks', { sort: 'top' }), draw: viewTourNew, tab: 'cups' },
        me: { fetch: () => (boot.me ? call('hubMine') : Promise.resolve({ ok: true })), draw: viewMe, tab: 'me' },
    };

    function drawNav() {
        const current = VIEWS[route().page].tab;
        const tabs = [['home', 'Home'], ['tracks', 'Tracks'], ['events', 'Events'], ['cups', 'Cups'], ['me', boot && boot.me ? 'Me' : 'Sign up']];
        nav.innerHTML = tabs.map(([id, label]) => `<button type="button" data-tab="${id}" class="${current === id ? 'on' : ''}">${svg(id)}<span>${label}</span></button>`).join('');
        nav.querySelectorAll('[data-tab]').forEach((b) => { b.onclick = () => tab(b.dataset.tab); });
        const header = document.getElementById('header');
        header.innerHTML = `${stack.length > 1 ? `<button type="button" class="icon-btn" data-back aria-label="Back">${svg('back')}</button>` : '<div class="brand"><b class="xs">XS</b><b class="rc">Racing</b></div>'}
            <div class="head-tabs">${tabs.map(([id, label]) => `<button type="button" data-tab="${id}" class="${current === id ? 'on' : ''}">${label}</button>`).join('')}</div>
            <div class="head-me">${boot && boot.me ? `${avatar(boot.me)}<span>${esc(boot.me.alias)}<small>${boot.me.rating}</small></span>` : ''}${full ? `<button type="button" class="icon-btn" data-close aria-label="Close">${svg('close')}</button>` : ''}</div>`;
        header.querySelectorAll('[data-tab]').forEach((b) => { b.onclick = () => tab(b.dataset.tab); });
        const backBtn = header.querySelector('[data-back]');
        if (backBtn) backBtn.onclick = back;
        const closeBtn = header.querySelector('[data-close]');
        if (closeBtn) closeBtn.onclick = () => post('hubClose');
        paint(header);
    }

    async function load(quiet) {
        const r = route();
        const view = VIEWS[r.page];
        if (!quiet) {
            main.classList.add('loading');
            drawNav();
        }
        const result = await view.fetch(r);
        if (r !== route()) return;
        main.classList.remove('loading');
        if (!result || result.ok === false) {
            if (!quiet) main.innerHTML = empty((result && result.error) || 'The server is not answering.');
            return;
        }
        data = result;
        const top = main.scrollTop;
        main.innerHTML = view.draw(result);
        if (quiet) main.scrollTop = top;
        bind();
        paint();
        clearInterval(poll);
        if (view.poll) poll = setInterval(() => { if (!document.hidden && !sheet.classList.contains('open')) load(true); }, 8000);
    }

    async function refreshBoot() {
        const b = await call('hubBoot');
        if (b && b.ok) boot = b;
        return boot;
    }

    function confirmSheet(title, text, yes, onYes) {
        sheet.innerHTML = `<div class="sheet-box"><h3>${esc(title)}</h3><p>${esc(text)}</p><div class="actions"><button type="button" class="btn ghost" data-no>Keep it</button><button type="button" class="btn danger" data-yes>${esc(yes)}</button></div></div>`;
        sheet.classList.add('open');
        sheet.querySelector('[data-no]').onclick = () => sheet.classList.remove('open');
        sheet.querySelector('[data-yes]').onclick = () => { sheet.classList.remove('open'); onYes(); };
    }

    function gps(value) {
        if (!value) return toast('That has no start yet.', 'bad');
        const [x, y] = value.split(',').map(Number);
        post('hubGps', { x, y });
        toast('GPS set to the start.', 'good');
        return null;
    }

    function bind() {
        main.querySelectorAll('[data-track]').forEach((b) => { b.onclick = (e) => { e.stopPropagation(); go('track', { id: Number(b.dataset.track) }); }; });
        main.querySelectorAll('[data-event]').forEach((b) => { b.onclick = () => go('event', { id: Number(b.dataset.event) }); });
        main.querySelectorAll('[data-tour]').forEach((b) => { b.onclick = () => go('tour', { id: Number(b.dataset.tour) }); });
        main.querySelectorAll('[data-go]').forEach((b) => { b.onclick = () => (b.dataset.go === 'host' || b.dataset.go === 'tourNew' ? go(b.dataset.go) : tab(b.dataset.go)); });
        main.querySelectorAll('[data-gps]').forEach((b) => { b.onclick = (e) => { e.stopPropagation(); gps(b.dataset.gps); }; });
        main.querySelectorAll('[data-build]').forEach((b) => { b.onclick = () => post('hubBuild', { id: b.dataset.build ? Number(b.dataset.build) : null }); });
        main.querySelectorAll('[data-join]').forEach((b) => {
            b.onclick = async () => {
                const result = await act('hubJoin', 'You are in. Head to the start, GPS is set.', b.dataset.join);
                if (result) load(true);
            };
        });
        main.querySelectorAll('[data-leave]').forEach((b) => { b.onclick = async () => { if (await act('hubLeave', 'You left the race.')) load(true); }; });

        const search = main.querySelector('[data-search]');
        if (search) {
            let t = null;
            search.oninput = () => { clearTimeout(t); t = setTimeout(() => { filters.text = search.value; load(true); }, 250); };
        }
        main.querySelectorAll('[data-sort]').forEach((b) => { b.onclick = () => { filters.sort = b.dataset.sort; load(true); }; });
        main.querySelectorAll('[data-type]').forEach((b) => { b.onclick = () => { filters.type = b.dataset.type; load(true); }; });
        main.querySelectorAll('[data-tag]').forEach((b) => { b.onclick = () => { filters.tag = filters.tag === b.dataset.tag ? '' : b.dataset.tag; load(true); }; });
        const favs = main.querySelector('[data-favs]');
        if (favs) favs.onclick = () => { filters.favs = !filters.favs; load(true); };

        const t = data.track;
        main.querySelectorAll('[data-rate]').forEach((b) => {
            b.onclick = async () => {
                const result = await act('hubRate', 'Thanks for rating it.', t.id, Number(b.dataset.rate));
                if (result) load(true);
            };
        });
        const fav = main.querySelector('[data-fav]');
        if (fav) fav.onclick = async () => { if (await act('hubFav', null, t.id, !t.fav)) load(true); };
        const remix = main.querySelector('[data-remix]');
        if (remix) remix.onclick = async () => {
            const result = await act('hubRemix', 'Copied to your drafts. Opening the studio.', t.id);
            if (result) post('hubBuild', { id: result.id });
        };
        const feature = main.querySelector('[data-feature]');
        if (feature) feature.onclick = async () => { if (await act('hubFeature', null, t.id, feature.dataset.feature === '1')) load(true); };
        main.querySelectorAll('[data-practice]').forEach((b) => {
            b.onclick = async () => {
                const result = await post('hubPractice', { id: Number(b.dataset.practice) });
                if (!result || result.ok === false) toast((result && result.error) || 'That did not work.', result && result.gps ? '' : 'bad');
            };
        });
        main.querySelectorAll('[data-host-here]').forEach((b) => { b.onclick = () => go('host', { track: Number(b.dataset.hostHere) }); });

        const ev = data.event;
        main.querySelectorAll('[data-signup]').forEach((b) => {
            b.onclick = async () => {
                const on = b.dataset.signup === '1';
                if (await act('hubSignup', on ? 'Signed up. You get a heads-up when entries open.' : 'Withdrawn.', ev.id, on)) load(true);
            };
        });
        main.querySelectorAll('[data-ev]').forEach((b) => {
            b.onclick = async () => {
                const kind = b.dataset.ev;
                if (kind === 'cancel') return confirmSheet('Cancel this event?', 'Everyone who signed up is told and any entry fees go back.', 'Cancel event', async () => { if (await act('hubEventCancel', 'Cancelled.', ev.id)) back(); });
                const result = await act(kind === 'open' ? 'hubEventOpen' : 'hubEventStart', kind === 'open' ? 'Entries are open.' : 'Starting.', ev.id);
                if (result) load(true);
                return result;
            };
        });

        const tour = data.tournament;
        main.querySelectorAll('[data-tjoin]').forEach((b) => {
            b.onclick = async () => {
                const on = b.dataset.tjoin === '1';
                if (await act('hubTourJoin', on ? 'You are in. Watch the app for your races.' : 'Withdrawn and refunded.', tour.id, on)) load(true);
            };
        });
        main.querySelectorAll('[data-tour-act]').forEach((b) => {
            b.onclick = async () => {
                if (b.dataset.tourAct === 'cancel') return confirmSheet('Cancel this championship?', 'Entry fees go back to everyone and no prizes are paid.', 'Cancel it', async () => { if (await act('hubTourCancel', 'Cancelled.', tour.id)) load(true); });
                if (await act('hubTourStart', 'Started.', tour.id)) load(true);
                return null;
            };
        });

        bindForms();
    }

    function bindForms() {
        const form = main.querySelector('[data-form]');
        if (!form) return;
        const kind = form.dataset.form;
        let lead = route().lead || 60;
        form.querySelectorAll('[data-lead]').forEach((b) => {
            b.onclick = () => {
                lead = Number(b.dataset.lead);
                route().lead = lead;
                form.querySelectorAll('[data-lead]').forEach((x) => x.classList.toggle('on', x === b));
                form.querySelector('[name="day"]').value = '';
                form.querySelector('[name="clock"]').value = '';
            };
        });
        form.querySelectorAll('[data-kind]').forEach((b) => { b.onclick = () => { route().kind = b.dataset.kind; load(); }; });
        const add = form.querySelector('[data-round-add]');
        if (add) add.onclick = () => {
            const rounds = route().rounds || [];
            if (rounds.length >= (boot.settings.tourRounds || 8)) return toast(`Up to ${boot.settings.tourRounds} rounds.`, 'bad');
            rounds.push({ track: Number(form.querySelector('[name="roundTrack"]').value) });
            route().rounds = rounds;
            load();
            return null;
        };
        form.querySelectorAll('[data-round-del]').forEach((b) => { b.onclick = () => { route().rounds.splice(Number(b.dataset.roundDel), 1); load(); }; });
        form.onsubmit = async (e) => {
            e.preventDefault();
            const f = Object.fromEntries(new FormData(form).entries());
            if (kind === 'register') {
                const result = await act('hubRegister', 'Welcome to the grid.', f.alias);
                if (result) { await refreshBoot(); tab('home'); }
                return;
            }
            const minutes = readLead(form, lead);
            if (kind === 'host') {
                const payload = {
                    name: f.name, track: Number(f.track), inMinutes: minutes, max: Number(f.max), laps: Number(f.laps), buyIn: Number(f.buyIn),
                    class: f.class, ghost: f.ghost, description: f.description, sponsor: Number(f.sponsor || 0), official: f.official === 'on',
                };
                const result = await act('hubHost', 'Booked. It is on the calendar.', payload);
                if (result) go('event', { id: result.id }, true);
                return;
            }
            if (kind === 'tour') {
                const k = route().kind || 'series';
                const payload = {
                    kind: k, name: f.name, inMinutes: minutes, max: Number(f.max), laps: Number(f.laps), entry: Number(f.entry), class: f.class,
                    sponsor: Number(f.sponsor || 0), description: f.description, every: Number(f.every || 60),
                    rounds: k === 'series' ? (route().rounds || []).map((r) => ({ track: r.track, laps: Number(f.laps) })) : undefined,
                    track: k === 'bracket' ? Number(f.track) : undefined,
                };
                const result = await act('hubTourCreate', 'Sign-ups are open.', payload);
                if (result) go('tour', { id: result.id }, true);
            }
        };
    }

    document.addEventListener('keydown', (e) => {
        if (e.key !== 'Escape') return;
        if (sheet.classList.contains('open')) { sheet.classList.remove('open'); return; }
        if (full) post('hubClose');
        else if (window.parent !== window) window.parent.postMessage('xs-phone:escape', '*');
    });
    sheet.onclick = (e) => { if (e.target === sheet) sheet.classList.remove('open'); };

    (async () => {
        await refreshBoot();
        if (!boot) {
            main.innerHTML = empty('The racing app could not reach the server.');
            return;
        }
        app.classList.remove('booting');
        const first = qs.get('view');
        if (first && VIEWS[first] && first !== 'home') {
            const page = Object.assign({ page: first }, qs.get('id') ? { id: Number(qs.get('id')) } : {});
            stack = VIEWS[first].tab === first ? [page] : [{ page: VIEWS[first].tab }, page];
        }
        load();
    })();
})();
