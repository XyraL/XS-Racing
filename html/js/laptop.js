(() => {
    const root = document.getElementById('laptop');
    const nav = document.getElementById('nl-nav');
    const meBox = document.getElementById('nl-me');
    const main = document.getElementById('nl-main');
    const gate = document.getElementById('nl-gate');
    const toasts = document.getElementById('nl-toasts');
    const seasonBox = document.getElementById('tb-season');
    const clock = document.getElementById('tb-clock');
    const { esc, money, time, until, metres, rpc, rank, tag, place, plural, avatar, photos } = XR;

    const TYPES = { sprint: 'Sprint', circuit: 'Circuit', drag: 'Drag' };
    const GHOSTS = [['off', 'Off'], ['lap', 'Lap 1'], ['race', 'Whole race']];
    const ICON = {
        board: '<path d="M5 21V4h12l-2 4 2 4H5"/>',
        post: '<path d="M12 5v14M5 12h14"/>',
        tracks: '<path d="M5 19c3-6 11-2 14-8"/><circle cx="5" cy="19" r="2"/><circle cx="19" cy="7" r="2"/>',
        ladder: '<path d="M8 4h8v5a4 4 0 0 1-8 0zM8 6H5a3 3 0 0 0 3 4M16 6h3a3 3 0 0 1-3 4M12 13v4M9 20h6"/>',
        crew: '<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20a6.5 6.5 0 0 1 13 0M16 4.5a3.5 3.5 0 0 1 0 7M18 14a6.5 6.5 0 0 1 3.5 6"/>',
        me: '<circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/>',
        admin: '<path d="M12 3l8 3v6c0 4.5-3.4 8.3-8 9-4.6-.7-8-4.5-8-9V6z"/><path d="M9 12l2 2 4-4"/>',
        key: '<circle cx="8" cy="15" r="4"/><path d="M11 12l9-9M17 6l3 3M14 9l2 2"/>',
        build: '<path d="M14 7l3-3 3 3-3 3M17 4l-9 9-4 1 1-4 9-9"/>',
        del: '<path d="M9 5h11v14H9l-6-7z"/><path d="M13 9l4 6M17 9l-4 6"/>',
    };
    const svg = (name) => `<svg viewBox="0 0 24 24" aria-hidden="true">${ICON[name] || ''}</svg>`;

    let boot = null;
    let page = 'races';
    const classOf = (id) => ((boot && boot.settings && boot.settings.classes) || []).find((c) => c.id === id);
    const cls = (id) => { const c = classOf(id); return c ? `<span class="cls">${esc(c.label)}</span>` : ''; };
    const classOnly = (id, none) => { const c = classOf(id); return c ? esc(c.label) + ' only' : none; };
    const classChips = () => [['any', 'any']].concat(((boot && boot.settings.classes) || []).map((c) => [c.id, c.label.toLowerCase()]));
    let busy = false;
    let poll = null;
    let tick = null;
    let mapRef = null;
    let mapKey = null;
    let board = null;
    let selected = null;
    let tracks = null;
    let trackSel = null;
    let trackFilter = 'all';
    let host = { track: null, laps: 3, buyIn: 0, max: 8, class: 'any', ghost: 'lap', delay: 0, ranked: false, private: false };
    let armed = null;
    let padKeys = null;
    let clockTimer = null;
    let shut = null;

    const toast = (text, kind) => XR.toast(toasts, text, kind);

    function clockText() {
        const d = new Date();
        return `${d.getHours() % 12 || 12}:${String(d.getMinutes()).padStart(2, '0')}`;
    }

    function tickClock() {
        clock.textContent = clockText();
        const big = document.getElementById('gate-clock');
        if (big) big.textContent = clockText();
    }

    function head(title, sub, actions) {
        return `<header class="pg-head"><div><h1>${title}</h1>${sub ? `<p>${sub}</p>` : ''}</div>${actions ? `<div class="pg-act">${actions}</div>` : ''}</header>`;
    }

    const skeleton = '<div class="skel"><i></i><i></i><i></i></div>';
    const loading = (title) => `<div class="pg">${head(title)}${skeleton}</div>`;

    function setHtml(el, html) {
        if (el.innerHTML !== html) el.innerHTML = html;
    }

    function ago(seconds) {
        const s = Math.max(0, Math.floor(seconds || 0));
        if (s < 60) return 'just now';
        if (s < 3600) return `${Math.floor(s / 60)}m ago`;
        return `${Math.floor(s / 3600)}h ago`;
    }

    async function act(name, ok, ...args) {
        if (busy) return null;
        busy = true;
        const result = await rpc(name, ...args);
        busy = false;
        if (!result || result.ok === false) {
            toast((result && result.error) || 'That did not work.', 'error');
            return null;
        }
        if (ok) toast(ok, 'ok');
        return result;
    }

    async function load(name, ...args) {
        const result = await rpc(name, ...args);
        if (!result || result.ok === false) {
            if (result && result.error) toast(result.error, 'error');
            return null;
        }
        return result;
    }

    function stopTimers() {
        clearInterval(poll);
        clearInterval(tick);
        poll = tick = null;
    }

    function dropMap() {
        if (mapRef) mapRef.remove();
        mapRef = null;
        mapKey = null;
    }

    function mountMap(el, geo, key) {
        if (!el) return;
        if (mapRef && mapKey === key && el.contains(mapRef.map.getContainer())) return;
        dropMap();
        mapRef = SatMap.create(el, { ink: '#2ea8ff' });
        mapKey = key;
        if (mapRef) mapRef.route(geo);
    }

    function thumbs(scope) {
        scope.querySelectorAll('[data-thumb]').forEach((el) => {
            let pts = [];
            try { pts = JSON.parse(el.dataset.thumb); } catch (e) { pts = []; }
            SatMap.thumb(el, pts, { loop: el.dataset.loop === '1', ink: el.dataset.ink || '#2ea8ff' });
        });
    }

    function rankIndexOf(label) {
        const ranks = (boot && (boot.ranks || (boot.settings && boot.settings.ranks))) || [];
        const i = ranks.findIndex((r) => r.label === label);
        return i >= 0 ? i + 1 : 1;
    }

    function pages() {
        const list = [['races', 'Board', 'board'], ['host', 'Post a run', 'post'], ['tracks', 'Tracks', 'tracks'], ['ladder', 'Ladder', 'ladder'], ['crew', 'Crew', 'crew'], ['me', 'Me', 'me']];
        if (boot && boot.staff) list.push(['staff', 'Admin', 'admin']);
        return list;
    }

    function drawSeason() {
        const street = ((board && board.races) || []).filter((r) => !r.official);
        const live = street.filter((r) => r.status !== 'lobby').length;
        const season = boot && boot.season;
        setHtml(seasonBox, boot && boot.racer && !boot.lock ? `<b>Season ${season ? season.id : 1}</b>
            ${season ? `<span>Ends in <em>${until(season.endsIn)}</em></span>` : ''}
            <span><em>${street.length}</em> street runs up · <em>${live}</em> racing now</span>` : '');
    }

    function drawChrome() {
        const locked = !boot || !boot.racer || boot.lock;
        setHtml(nav, locked ? '' : pages().map(([id, label, icon], i) => `<button type="button" class="${page === id ? 'on' : ''}" data-page="${id}" style="--i:${i}">${svg(icon)}<span>${esc(label)}</span>${id === 'races' && boot && boot.race ? '<span class="dot"></span>' : ''}</button>`).join(''));
        nav.querySelectorAll('[data-page]').forEach((b) => { b.onclick = () => go(b.dataset.page); });
        const r = boot && boot.racer;
        setHtml(meBox, r && !boot.lock ? `${avatar(r.photo, r.alias, 'md', r.accent)}<div><div class="alias">${esc(r.alias)}</div><div class="rating"><b>${r.rating}</b>${rank(r.rank, r.rankIndex)}${r.crew ? tag(r.crew.tag, r.crew.colour) : ''}</div></div>` : '');
        photos(meBox);
        drawSeason();
    }

    function go(next, opts) {
        page = next;
        armed = null;
        stopTimers();
        dropMap();
        if (opts && opts.track) {
            host.track = opts.track;
            trackSel = opts.track;
        }
        if (opts && opts.race) selected = opts.race;
        drawChrome();
        render();
    }

    function render() {
        if (!boot) return;
        padKeys = null;
        if (!boot.racer) return drawGate();
        if (boot.lock === 'pin') return drawLock();
        if (boot.lock === 'set') return drawSetPin();
        leaveGate();
        if (page === 'races') pageRaces();
        else if (page === 'host') pageHost();
        else if (page === 'tracks') pageTracks();
        else if (page === 'ladder') pageLadder();
        else if (page === 'crew') pageCrew();
        else if (page === 'me') pageMe();
        else if (page === 'staff') pageStaff();
    }

    function leaveGate() {
        if (gate.classList.contains('hidden') || gate.classList.contains('leaving')) return;
        gate.classList.add('leaving');
        setTimeout(() => {
            gate.classList.add('hidden');
            gate.classList.remove('leaving');
            gate.innerHTML = '';
        }, 450);
    }

    function gateShell(box) {
        gate.classList.remove('hidden', 'leaving');
        main.innerHTML = '';
        const d = new Date();
        gate.innerHTML = `<div class="gate-hero">
                <div class="tb-brand"><b class="xs">XS</b><b class="rc">RACING</b></div>
                <div><div class="gate-clock" id="gate-clock">${clockText()}</div><div class="gate-date">${esc(d.toLocaleDateString([], { weekday: 'long', month: 'long', day: 'numeric' }))}</div></div>
                <div class="gate-tag">Street runs · Buy-ins · Crews</div>
            </div>${box}`;
        photos(gate);
    }

    const STEPS_ONE = '<div class="steps"><i class="on"></i><i></i></div>';
    const STEPS_TWO = '<div class="steps"><i class="on"></i><i class="on"></i></div>';

    function pinLen() {
        return (boot.settings && boot.settings.pin) || { min: 4, max: 6 };
    }

    function whoBlock(r) {
        return `<div class="lock-who" style="--ac:${esc(r.accent || '#2ea8ff')}">${avatar(r.photo, r.alias, 'lg', r.accent)}<div>
            <div class="alias">${esc(r.alias)}</div>
            ${r.title ? `<div class="ttl">${esc(r.title)}</div>` : ''}
        </div></div>`;
    }

    function shake() {
        const box = gate.querySelector('.gate-box');
        if (!box) return;
        box.classList.remove('shake');
        void box.offsetWidth;
        box.classList.add('shake');
    }

    function pinPad({ steps, who, head: title, sub, onDone }) {
        const len = pinLen();
        let value = '';
        let sending = false;
        gateShell(`<div class="gate-box lock">
            ${steps || ''}
            ${who || ''}
            <h2>${esc(title)}</h2>
            <div class="sub">${sub}</div>
            <div class="pin-slots" id="pin-slots"></div>
            <div class="pin-pad">${[1, 2, 3, 4, 5, 6, 7, 8, 9].map((n) => `<button type="button" data-k="${n}">${n}</button>`).join('')}<button type="button" class="fn" data-k="del" aria-label="Delete">${svg('del')}</button><button type="button" data-k="0">0</button><button type="button" class="fn go" data-k="ok">ENTER</button></div>
        </div>`);
        const slots = document.getElementById('pin-slots');
        const draw = () => {
            slots.innerHTML = Array.from({ length: len.max }, (_, i) => `<i class="${i < value.length ? 'on' : ''}${i >= len.min ? ' opt' : ''}"></i>`).join('');
        };
        const flash = (kind) => {
            slots.classList.remove('ok', 'err');
            if (kind) slots.classList.add(kind);
        };
        const submit = async () => {
            if (sending) return;
            if (value.length < len.min) return shake();
            sending = true;
            const ok = await onDone(value);
            sending = false;
            if (!ok) {
                flash('err');
                setTimeout(() => flash(null), 500);
                value = '';
                draw();
                shake();
            }
        };
        const press = (k) => {
            if (k === 'ok') return submit();
            flash(null);
            if (k === 'del') value = value.slice(0, -1);
            else if (value.length < len.max) value += k;
            draw();
        };
        gate.querySelectorAll('[data-k]').forEach((b) => { b.onclick = () => press(b.dataset.k); });
        padKeys = (e) => {
            if (/^[0-9]$/.test(e.key)) press(e.key);
            else if (e.key === 'Backspace') press('del');
            else if (e.key === 'Enter') press('ok');
        };
        draw();
    }

    async function unlocked() {
        const slots = document.getElementById('pin-slots');
        if (slots) slots.classList.add('ok');
        boot.lock = null;
        await rebootSilently();
        boot.lock = null;
        drawChrome();
        render();
    }

    function drawLock() {
        const r = boot.racer;
        pinPad({
            who: whoBlock(r),
            head: 'ENTER PIN',
            sub: 'Welcome back. Enter your PIN to open the board.',
            onDone: async (pin) => {
                const result = await act('unlock', null, pin);
                if (!result) return false;
                await unlocked();
                return true;
            },
        });
    }

    function choosePin(intro, finish) {
        const len = pinLen();
        let first = null;
        const stage = () => pinPad({
            steps: intro.steps,
            who: intro.who,
            head: first ? 'CONFIRM PIN' : 'SET A PIN',
            sub: first ? 'Same digits again.' : `${intro.note ? esc(intro.note) + ' ' : ''}${len.min} to ${len.max} digits. Your tablet asks for it every time it opens.`,
            onDone: async (pin) => {
                if (!first) {
                    first = pin;
                    stage();
                    return true;
                }
                if (pin !== first) {
                    toast('Those did not match. Start again.', 'error');
                    first = null;
                    stage();
                    return true;
                }
                const ok = await finish(pin);
                if (!ok) {
                    first = null;
                    stage();
                }
                return true;
            },
        });
        stage();
    }

    function drawSetPin() {
        const r = boot.racer;
        choosePin({ who: whoBlock(r), note: 'No PIN on this racer yet.' }, async (pin) => {
            const result = await act('pin', 'PIN set.', pin);
            if (!result) return false;
            await unlocked();
            return true;
        });
    }

    function drawGate(name) {
        const s = boot.settings || {};
        gateShell(`<div class="gate-box">
            ${s.pin ? STEPS_ONE : ''}
            <h2>CREATE YOUR RACER</h2>
            <div class="sub">Pick a handle. ${s.nameMin || 3} to ${s.nameMax || 16} characters, no real names. You can change it every ${s.renameDays || 7} days.</div>
            <div class="gate-input"><span>@</span><input id="gate-name" maxlength="${s.nameMax || 16}" autocomplete="off" spellcheck="false" placeholder="handle" value="${esc(name || '')}"></div>
            <button type="button" class="nl-btn" id="gate-go">${s.pin ? 'Next' : 'Let\'s go'}</button>
        </div>`);
        const input = document.getElementById('gate-name');
        input.focus();
        const register = async (alias, pin) => {
            const result = await act('register', null, alias, pin);
            if (!result) {
                drawGate(alias);
                return true;
            }
            boot.racer = result.racer;
            await unlocked();
            return true;
        };
        const submit = () => {
            const alias = input.value.trim();
            if (alias.length < (s.nameMin || 3)) return toast(`Handles are ${s.nameMin || 3} to ${s.nameMax || 16} characters.`, 'error');
            if (!s.pin) return register(alias);
            choosePin({ steps: STEPS_TWO, who: whoBlock({ alias }) }, (pin) => register(alias, pin));
        };
        document.getElementById('gate-go').onclick = submit;
        input.onkeydown = (e) => { if (e.key === 'Enter') submit(); };
    }

    function thumbAttr(t) {
        return `data-thumb='${esc(JSON.stringify(t.sketch || []))}' data-loop="${t.type === 'circuit' ? '1' : '0'}"`;
    }

    function lot(race, i) {
        const t = race.track || {};
        const live = race.status !== 'lobby';
        const hostEntry = (race.entrants || []).find((e) => e.host);
        const when = live ? 'Racing now' : race.startsIn != null ? `Starts in <span data-count="${race.startsIn}">${until(race.startsIn)}</span>` : 'Host starts it';
        const tags = [
            `<span>${esc(TYPES[race.type] || race.type)}${race.type === 'circuit' ? ' · ' + race.laps + ' laps' : ''}</span>`,
            `<span>${classOnly(race.class, 'Any car')}</span>`,
            race.ranked ? '<span class="rkd">Ranked</span>' : '',
            race.ghost && race.ghost !== 'off' && race.type !== 'drag' ? `<span>Ghost ${race.ghost === 'lap' ? 'lap 1' : 'all'}</span>` : '',
            live ? '<span class="live">Live</span>' : '',
            race.private ? '<span class="pv">Private</span>' : '',
            race.joined ? '<span class="in">You\'re in</span>' : '',
            race.official ? '<span class="seal">Official</span>' : '',
        ].join('');
        const seller = race.official
            ? `By <b>${esc(boot.settings.official)}</b>`
            : `${avatar(hostEntry && hostEntry.photo, race.host, 'xs', hostEntry && hostEntry.accent)}<b>${esc(race.host || '?')}</b>${hostEntry ? rank(hostEntry.rank, rankIndexOf(hostEntry.rank)) : ''}${hostEntry && hostEntry.title ? `<em class="ttl">${esc(hostEntry.title)}</em>` : ''}`;
        const fill = Math.round(100 * Math.min(1, (race.count || 0) / Math.max(1, race.max || 1)));
        const free = !race.official && !(race.buyIn > 0);
        return `<button type="button" class="lot ${selected === race.id ? 'on' : ''} ${race.official ? 'verified' : ''}" data-race="${esc(race.id)}" style="--i:${i || 0}">
            <div class="thumb" ${thumbAttr(t)}></div>
            <div>
                <div class="lot-top"><span>${live ? 'Running' : 'Posted ' + ago(race.age)}</span><span class="rid">#${esc(race.id)}</span></div>
                <h3>${esc(race.official ? (race.name || t.name) : t.name)}</h3>
                <div class="lot-tags">${tags}</div>
                <div class="lot-seller">${seller}</div>
            </div>
            <div class="lot-price">
                <small>${race.official ? 'Prize pot' : 'Buy-in'}</small>
                <b class="${free ? 'free' : ''}">${race.official ? money(race.pot) : free ? 'Free' : money(race.buyIn)}</b>
                <div class="t">${when}</div>
                <div class="fill"><i style="width:${fill}%"></i></div>
                <div class="n">${race.count}/${race.max} in</div>
            </div>
        </button>`;
    }

    function eventLot(ev, i) {
        const t = ev.track || {};
        const s = ev.settings || {};
        return `<button type="button" class="lot verified ${selected === 'ev' + ev.id ? 'on' : ''}" data-event="${ev.id}" style="--i:${i || 0}">
            <div class="thumb" ${thumbAttr(t)}></div>
            <div>
                <div class="lot-top"><span>Scheduled</span><span class="rid">Event ${ev.id}</span></div>
                <h3>${esc(ev.name)}</h3>
                <div class="lot-tags"><span>${esc(t.name || '')}</span>${s.laps > 1 ? `<span>${s.laps} laps</span>` : ''}<span class="seal">Official</span></div>
                <div class="lot-seller">By <b>${esc(boot.settings.official)}</b></div>
            </div>
            <div class="lot-price">
                <small>Sponsor prize</small>
                <b>${money(s.sponsor || 0)}</b>
                <div class="t">Starts in <span data-count="${ev.startsIn}">${until(ev.startsIn)}</span></div>
                <div class="n">Entries not open</div>
            </div>
        </button>`;
    }

    function wall() {
        const races = (board && board.races) || [];
        const openEvents = new Set(races.filter((r) => r.official).map((r) => r.id));
        const events = ((board && board.events) || []).filter((e) => !e.race || !openEvents.has(e.race));
        if (!races.length && !events.length) return '<div class="nl-empty"><b>Nothing up yet</b>The board is quiet. Post a run and see who shows.</div>';
        return races.map((r, i) => lot(r, i)).join('') + events.map((e, i) => eventLot(e, races.length + i)).join('');
    }

    async function pageRaces() {
        main.innerHTML = `<div class="pg">
            ${head('Street runs', '<span id="wall-count">&nbsp;</span>', `<button type="button" class="nl-btn" data-go="host">${svg('post')}Post a run</button>`)}
            <div class="nl-split">
                <div class="nl-col" id="wall-col">
                    <div class="code-in">${svg('key')}<input id="code-in" maxlength="8" autocomplete="off" spellcheck="false" placeholder="Got an invite code?"><button type="button" class="nl-btn sm ghost" data-code>Open</button></div>
                    <div id="wall">${skeleton}</div>
                </div>
                <div class="nl-col nl-post" id="post"></div>
            </div>
        </div>`;
        main.querySelector('[data-go]').onclick = () => go('host');
        const codeIn = document.getElementById('code-in');
        const openCode = async () => {
            const result = await act('raceCode', 'You\'re on the list.', codeIn.value);
            if (!result) return;
            codeIn.value = '';
            selected = result.id;
            refreshBoard(true);
        };
        main.querySelector('[data-code]').onclick = openCode;
        codeIn.onkeydown = (e) => { if (e.key === 'Enter') openCode(); };
        await refreshBoard(true);
        poll = setInterval(() => refreshBoard(false), 4000);
        tick = setInterval(countdowns, 1000);
    }

    function countdowns() {
        main.querySelectorAll('[data-count]').forEach((el) => {
            const left = Math.max(0, Number(el.dataset.count) - 1);
            el.dataset.count = left;
            el.textContent = until(left);
        });
    }

    async function refreshBoard(first) {
        const result = await rpc('races');
        if (page !== 'races' || !result || result.ok === false) return;
        board = result;
        if (boot) boot.race = result.mine || null;
        drawChrome();
        const races = result.races || [];
        if (!selected || (!races.find((r) => r.id === selected) && !String(selected).startsWith('ev'))) {
            selected = result.mine || (races[0] && races[0].id) || ((result.events || [])[0] ? 'ev' + result.events[0].id : null);
        }
        const wallEl = document.getElementById('wall');
        if (!wallEl) return;
        wallEl.classList.toggle('anim', !!first);
        wallEl.innerHTML = wall();
        document.getElementById('wall-count').textContent = `${plural(races.length, 'run')} up · buy-ins are held until the race ends`;
        wallEl.querySelectorAll('[data-race]').forEach((b) => { b.onclick = () => { selected = b.dataset.race; armed = null; refreshPost(true); markSelected(); }; });
        wallEl.querySelectorAll('[data-event]').forEach((b) => { b.onclick = () => { selected = 'ev' + b.dataset.event; armed = null; refreshPost(true); markSelected(); }; });
        thumbs(wallEl);
        photos(wallEl);
        refreshPost(first);
    }

    function markSelected() {
        main.querySelectorAll('.lot').forEach((f) => {
            f.classList.toggle('on', f.dataset.race === selected || ('ev' + f.dataset.event) === selected);
        });
    }

    async function refreshPost(full) {
        const post = document.getElementById('post');
        if (!post) return;
        if (!selected) {
            dropMap();
            post.innerHTML = '<div class="nl-empty"><b>Pick a run</b>See the route and who\'s in.</div>';
            return;
        }
        if (String(selected).startsWith('ev')) return eventPost(post, Number(String(selected).slice(2)));
        const result = await rpc('race', selected);
        if (page !== 'races') return;
        if (!result || result.ok === false) {
            selected = null;
            return refreshPost(true);
        }
        const race = result.race;
        if (full || !document.getElementById('post-map') || mapKey !== 'race:' + race.id) {
            dropMap();
            post.innerHTML = `<div class="nl-h"><h2>${esc(race.official ? (race.name || race.track.name) : race.track.name)}</h2><span>${esc(TYPES[race.type] || race.type)}</span><span class="rid">#${esc(race.id)}</span></div>
                <div class="nl-map" id="post-map"></div>
                <div id="post-body"></div>`;
            mountMap(document.getElementById('post-map'), race.geo, 'race:' + race.id);
        }
        const bodyEl = document.getElementById('post-body');
        if (bodyEl) bodyEl.classList.toggle('anim', !!full);
        postBody(race);
    }

    function postBody(race) {
        const body = document.getElementById('post-body');
        if (!body) return;
        const live = race.status !== 'lobby';
        const canStart = !live && (race.isHost || (race.official && race.staff));
        const canCancel = !live && (race.isHost || race.staff);
        const people = race.entrants.map((e, i) => `<div class="nl-person" style="--i:${i}">
                <span class="n">${i + 1}</span>
                <span class="who">${avatar(e.photo, e.alias, 'sm', e.accent)}<span class="nm">${esc(e.alias)} ${tag(e.tag, e.colour)}${e.host ? '<small>host</small>' : ''}${e.title ? `<em class="ttl">${esc(e.title)}</em>` : ''}</span></span>
                <span class="car">${e.vehicle ? esc(e.vehicle) : ''} ${cls(e.class)}</span>
                ${race.isHost && !e.host && !live ? `<button type="button" class="nl-link red" data-kick="${esc(e.alias)}">kick</button>` : '<span></span>'}
            </div>`).join('');
        body.innerHTML = `<div class="nl-kv">
                <div><label>Buy-in</label><b>${race.buyIn > 0 ? money(race.buyIn) : 'Free'}</b></div>
                <div><label>Pot</label><b>${money(race.pot)}</b></div>
                <div><label>${race.type === 'circuit' ? 'Laps' : 'Length'}</label><b>${race.type === 'circuit' ? race.laps : metres(race.track.length)}</b></div>
                <div><label>Class</label><b>${classOf(race.class) ? esc(classOf(race.class).label) : 'Any'}</b></div>
                <div><label>Ghosting</label><b>${esc((GHOSTS.find((g) => g[0] === race.ghost) || GHOSTS[0])[1])}</b></div>
                <div><label>In</label><b>${race.count} / ${race.max}</b></div>
            </div>
            ${race.ranked ? '<div class="nl-note">Ranked. Your rating moves with where you finish.</div>' : ''}
            ${race.private && race.code ? `<div class="invite"><div><small>INVITE CODE</small><b>${esc(race.code)}</b></div><span>Private run. Only people with the code can see it or get in.</span><button type="button" class="nl-btn sm ghost" data-copy>Copy</button></div>` : ''}
            ${race.private && !race.code && !race.locked ? '<div class="nl-note">Private run. You got in with a code.</div>' : ''}
            ${race.locked ? '<div class="nl-note">Private run. You can see it because you are staff. Getting in still needs the code.</div>' : ''}
            ${live ? '<div class="nl-note red">Already running.</div>' : ''}
            <div class="nl-sec">On the grid</div>
            <div class="nl-people">${people || '<p class="nl-muted">Nobody yet.</p>'}</div>
            <div class="nl-actions">
                ${!race.joined && !live && !race.locked ? `<button type="button" class="nl-btn" data-join>${race.buyIn > 0 ? 'Buy in · ' + money(race.buyIn) : 'Get in'}</button>` : ''}
                ${race.joined ? `<button type="button" class="nl-btn ghost" data-leave>${live ? 'Quit the run' : 'Back out'}</button>` : ''}
                <button type="button" class="nl-btn ghost" data-gps>GPS</button>
                ${canStart ? '<button type="button" class="nl-btn" data-start>Start it</button>' : ''}
                ${canCancel ? `<button type="button" class="nl-link red" data-cancel>${armed === 'cancel' ? 'sure? everyone gets refunded' : 'call it off'}</button>` : ''}
            </div>`;
        photos(body);
        const on = (sel, fn) => { const el = body.querySelector(sel); if (el) el.onclick = fn; };
        on('[data-copy]', () => {
            const area = document.createElement('textarea');
            area.value = race.code;
            document.body.appendChild(area);
            area.select();
            let ok = false;
            try { ok = document.execCommand('copy'); } catch (e) { ok = false; }
            area.remove();
            toast(ok ? 'Code copied.' : 'Copy did not work. Read it off the screen.', ok ? 'ok' : 'error');
        });
        on('[data-join]', async () => { if (await act('join', 'You\'re on the grid.', race.id)) refreshBoard(false); });
        on('[data-leave]', async () => { if (await act('leave', 'You backed out.')) refreshBoard(false); });
        on('[data-gps]', () => {
            const p = race.geo && (race.geo.start || (race.geo.grid || [])[0]);
            if (p) window.post('gps', { x: p.x, y: p.y });
            toast('GPS set.', 'ok');
        });
        on('[data-start]', async () => { if (await act('start', 'Starting. Get to the grid.', race.id)) refreshBoard(false); });
        on('[data-cancel]', async () => {
            if (armed !== 'cancel') { armed = 'cancel'; return postBody(race); }
            armed = null;
            if (await act('cancel', 'Run called off.', race.id)) { selected = null; refreshBoard(true); }
        });
        body.querySelectorAll('[data-kick]').forEach((b) => {
            b.onclick = async () => { if (await act('kick', 'Kicked.', race.id, b.dataset.kick)) refreshBoard(false); };
        });
    }

    function eventPost(post, id) {
        const ev = ((board && board.events) || []).find((e) => e.id === id);
        if (!ev) {
            post.innerHTML = '<p class="nl-muted">That event is gone.</p>';
            return;
        }
        const s = ev.settings || {};
        dropMap();
        post.innerHTML = `<div class="nl-h"><h2>${esc(ev.name)}</h2><span>${esc((ev.track && ev.track.name) || '')}</span><span class="rid">Event ${ev.id}</span></div>
            <div class="nl-map" id="post-map"></div>
            <div class="nl-kv">
                <div><label>Starts in</label><b>${until(ev.startsIn)}</b></div>
                <div><label>Sponsor prize</label><b>${money(s.sponsor || 0)}</b></div>
                <div><label>Entry</label><b>${s.buyIn ? money(s.buyIn) : 'Free'}</b></div>
                <div><label>Laps</label><b>${s.laps || 1}</b></div>
                <div><label>Class</label><b>${classOf(s.class) ? esc(classOf(s.class).label) : 'Any'}</b></div>
                <div><label>Racers</label><b>${s.max || '-'}</b></div>
            </div>
            <div class="nl-note">Entries open ${boot.settings.lobbyMinutes || 15} minutes before the start. Everyone gets a heads-up.</div>
            ${boot.staff ? `<div class="nl-actions">
                <button type="button" class="nl-btn sm" data-open>Open entries now</button>
                <button type="button" class="nl-link red" data-ecancel>${armed === 'ecancel' ? 'sure?' : 'cancel the event'}</button>
            </div>` : ''}`;
        if (ev.track && ev.track.id) {
            load('track', ev.track.id).then((r) => {
                if (r && page === 'races' && selected === 'ev' + id) mountMap(document.getElementById('post-map'), r.track.geo, 'ev:' + id);
            });
        }
        const on = (sel, fn) => { const el = post.querySelector(sel); if (el) el.onclick = fn; };
        on('[data-open]', async () => { if (await act('eventOpen', 'Entries are open.', ev.id)) refreshBoard(true); });
        on('[data-ecancel]', async () => {
            if (armed !== 'ecancel') { armed = 'ecancel'; return eventPost(post, id); }
            armed = null;
            if (await act('eventCancel', 'Event cancelled.', ev.id)) { selected = null; refreshBoard(true); }
        });
    }

    async function ensureTracks(force) {
        if (tracks && !force) return tracks;
        const result = await load('tracks');
        if (!result) return null;
        tracks = result;
        return tracks;
    }

    function trackCard(t, attr, on, i) {
        return `<button type="button" class="tc ${on ? 'on' : ''}" ${attr}="${t.id}" style="--i:${i || 0}">
            <div class="thumb" ${thumbAttr(t)}></div>
            <div><b>${esc(t.name)}${t.verified ? '<span class="badge ok">Verified</span>' : ''}${t.kind === 'official' ? '<span class="badge am">Official</span>' : ''}</b>
                <span>${esc(TYPES[t.type])} · ${metres(t.length)}${t.type !== 'drag' ? ' · ' + plural(t.checkpoints, 'checkpoint') : ''} · ${t.grid} grid</span></div>
            <div class="rec ${t.record ? '' : 'none'}">${t.record ? `<em>${esc(t.record.alias)}</em>${time(t.record.time)}` : 'No time yet'}</div>
        </button>`;
    }

    async function pageHost() {
        if (boot.police) {
            main.innerHTML = `<div class="pg">${head('Post a run')}<div class="nl-empty"><b>Cops can't post street runs</b>Official events are on the board, and the racing app has legal races you can enter.</div></div>`;
            return;
        }
        main.innerHTML = loading('Post a run');
        const data = await ensureTracks(true);
        if (page !== 'host' || !data) return;
        const list = data.tracks.filter((t) => t.kind !== 'official' || boot.staff);
        if (!host.track || !list.find((t) => t.id === host.track)) host.track = list[0] ? list[0].id : null;
        main.innerHTML = `<div class="pg">
            ${head('Post a run', 'Pick a track, set the stakes, and you\'re on the board.')}
            <div class="nl-split">
                <div class="nl-col">
                    <div class="tc-list anim">${list.map((t, i) => trackCard(t, 'data-pick', t.id === host.track, i)).join('') || '<div class="nl-empty"><b>No tracks yet</b>Build one from the Tracks page.</div>'}</div>
                </div>
                <div class="nl-col nl-post" id="host-form"></div>
            </div>
        </div>`;
        main.querySelectorAll('[data-pick]').forEach((b) => {
            b.onclick = () => {
                host.track = Number(b.dataset.pick);
                main.querySelectorAll('[data-pick]').forEach((x) => x.classList.toggle('on', x === b));
                hostForm(list);
            };
        });
        thumbs(main);
        hostForm(list);
    }

    function chips(name, options, value) {
        return `<div class="nl-chips" data-chips="${name}">${options.map(([v, label]) => `<button type="button" data-v="${esc(v)}" class="${String(value) === String(v) ? 'on' : ''}">${esc(label)}</button>`).join('')}</div>`;
    }

    function hostForm(list) {
        const box = document.getElementById('host-form');
        const t = list.find((x) => x.id === host.track);
        if (!box) return;
        if (!t) {
            box.innerHTML = '<div class="nl-empty"><b>Pick a track</b>Your run goes up on that track.</div>';
            return;
        }
        const s = boot.settings;
        const maxRacers = t.type === 'drag' ? 2 : Math.min(s.maxRacers, Math.max(1, t.grid));
        host.max = Math.min(Math.max(host.max, 1), maxRacers);
        if (t.type === 'drag') host.max = 2;
        const rankedOk = !s.verifiedOnly || t.verified;
        if (!rankedOk) host.ranked = false;
        const delays = (s.delays || [0]).map((d) => [d, d === 0 ? 'When I say' : d + ' min']);
        const preview = lot({
            id: 'NEW', status: 'lobby', type: t.type, laps: host.laps, buyIn: host.buyIn, max: host.max, class: host.class, ghost: host.ghost,
            ranked: host.ranked, count: 1, host: boot.racer.alias, startsIn: host.delay ? host.delay * 60 : null, track: t, age: 0, private: host.private,
            entrants: [{ alias: boot.racer.alias, rank: boot.racer.rank, host: true, photo: boot.racer.photo, title: boot.racer.title, accent: boot.racer.accent }],
        });
        box.innerHTML = `<div class="nl-h"><h2>${esc(t.name)}</h2><span>${esc(TYPES[t.type])}</span></div>
            <div class="hf-grid">
                ${t.type === 'circuit' ? `<div class="nl-field"><label>Laps</label><div class="nl-step"><button type="button" data-step="laps:-1">-</button><span>${host.laps}</span><button type="button" data-step="laps:1">+</button></div></div>` : ''}
                ${t.type !== 'drag' ? `<div class="nl-field"><label>Racers</label><div class="nl-step"><button type="button" data-step="max:-1">-</button><span>${host.max}</span><button type="button" data-step="max:1">+</button></div></div>` : ''}
                <div class="nl-field"><label>Buy-in</label><input class="nl-input" id="hf-buyin" type="number" min="${s.buyIn.min}" max="${s.buyIn.max}" step="50" value="${host.buyIn}"></div>
                <div class="nl-field"><label>Start</label>${chips('delay', delays, host.delay)}</div>
            </div>
            <div class="nl-field"><label>Car class</label>${chips('class', classChips(), host.class)}</div>
            ${t.type !== 'drag' ? `<div class="nl-field"><label>Ghosting</label>${chips('ghost', GHOSTS, host.ghost)}</div>` : ''}
            <div class="nl-field"><label>Ranked</label>${rankedOk ? chips('ranked', [['false', 'no'], ['true', 'yes']], host.ranked) : '<div class="nl-muted">Only verified tracks can be ranked.</div>'}</div>
            <div class="nl-field"><label>Who sees it</label>${chips('private', [['false', 'Everyone'], ['true', 'Invite code only']], host.private)}</div>
            ${host.private ? '<div class="nl-note">Private. It stays off the board. You get a code to hand out, and only people who type it in can see the run or get in.</div>' : ''}
            <div class="nl-sec">${host.private ? 'Preview for people with the code' : 'Preview'}</div>
            <div class="hf-preview">${preview}</div>
            <div class="nl-actions"><button type="button" class="nl-btn" data-post>Post it</button><span class="nl-muted">You're in it too. Be at the grid when it goes.</span></div>`;
        thumbs(box);
        photos(box);
        box.querySelectorAll('[data-step]').forEach((b) => {
            b.onclick = () => {
                const [key, d] = b.dataset.step.split(':');
                if (key === 'laps') host.laps = Math.min(s.maxLaps, Math.max(1, host.laps + Number(d)));
                if (key === 'max') host.max = Math.min(maxRacers, Math.max(1, host.max + Number(d)));
                hostForm(list);
            };
        });
        box.querySelectorAll('[data-chips]').forEach((group) => {
            group.querySelectorAll('button').forEach((b) => {
                b.onclick = () => {
                    const key = group.dataset.chips;
                    let v = b.dataset.v;
                    if (key === 'delay') v = Number(v);
                    if (key === 'ranked' || key === 'private') v = v === 'true';
                    host[key] = v;
                    hostForm(list);
                };
            });
        });
        const buyIn = document.getElementById('hf-buyin');
        buyIn.onchange = () => {
            host.buyIn = Math.min(s.buyIn.max, Math.max(s.buyIn.min, Math.round(Number(buyIn.value) || 0)));
            hostForm(list);
        };
        box.querySelector('[data-post]').onclick = async () => {
            const result = await act('host', host.private ? null : 'Your run is up.', {
                track: t.id, laps: host.laps, buyIn: host.buyIn, max: host.max, class: host.class,
                ghost: host.ghost, delay: host.delay, ranked: host.ranked, private: host.private,
            });
            if (result) {
                if (result.code) toast(`Private run up. The code is ${result.code}.`, 'ok');
                boot.race = result.id;
                go('races', { race: result.id });
            }
        };
    }

    async function pageTracks() {
        main.innerHTML = loading('Tracks');
        const data = await ensureTracks(true);
        if (page !== 'tracks' || !data) return;
        drawTracks();
    }

    function drawTracks() {
        const all = tracks.tracks;
        const list = all.filter((t) => trackFilter === 'all' || (trackFilter === 'mine' ? t.mine : t.type === trackFilter));
        if (!trackSel || !all.find((t) => t.id === trackSel)) trackSel = list[0] ? list[0].id : null;
        main.innerHTML = `<div class="pg">
            ${head('Tracks', `${plural(all.length, 'track')} on the server`, tracks.canBuild ? `<button type="button" class="nl-btn" data-build>${svg('build')}Build one</button>` : '')}
            <div class="nl-split">
                <div class="nl-col">
                    ${!tracks.canBuild && tracks.whyNot ? `<div class="nl-note" style="margin:0 0 12px">${esc(tracks.whyNot)}</div>` : ''}
                    <div class="nl-filters">${chips('filter', [['all', 'All'], ['sprint', 'Sprint'], ['circuit', 'Circuit'], ['drag', 'Drag'], ['mine', 'Mine']], trackFilter)}</div>
                    <div class="tc-list anim">${list.map((t, i) => trackCard(t, 'data-track', t.id === trackSel, i)).join('') || '<div class="nl-empty"><b>Nothing here</b>Try another filter.</div>'}</div>
                </div>
                <div class="nl-col nl-post" id="track-post"></div>
            </div>
        </div>`;
        thumbs(main);
        main.querySelectorAll('[data-chips="filter"] button').forEach((b) => { b.onclick = () => { trackFilter = b.dataset.v; drawTracks(); }; });
        main.querySelectorAll('[data-track]').forEach((b) => {
            b.onclick = () => {
                trackSel = Number(b.dataset.track);
                armed = null;
                main.querySelectorAll('[data-track]').forEach((x) => x.classList.toggle('on', x === b));
                trackPost();
            };
        });
        const build = main.querySelector('[data-build]');
        if (build) build.onclick = () => window.post('build', {});
        trackPost();
    }

    async function trackPost() {
        const box = document.getElementById('track-post');
        if (!box) return;
        if (!trackSel) {
            dropMap();
            box.innerHTML = '<div class="nl-empty"><b>Pick a track</b>See the route and the best times.</div>';
            return;
        }
        const id = trackSel;
        const result = await load('track', id);
        if (page !== 'tracks' || trackSel !== id || !result) return;
        const t = result.track;
        dropMap();
        const kind = t.recordKind === 'lap' ? 'fastest laps' : t.recordKind === 'et' ? 'quickest runs' : 'best times';
        const recs = (t.records || []).map((r, i) => `<div class="rec-row ${t.mine && t.mine.place === i + 1 ? 'me' : ''}">
                <span class="p">#${i + 1}</span><span class="who">${esc(r.alias)}</span><span class="car">${esc(r.vehicle || '')}</span>${cls(r.class) || '<span></span>'}<span class="t">${t.recordKind === 'et' ? XR.secs(r.time) : time(r.time)}</span>
            </div>`).join('');
        box.innerHTML = `<div class="nl-h"><h2>${esc(t.name)}</h2><span>${esc(TYPES[t.type])}</span></div>
            <div class="nl-map" id="track-map"></div>
            <div class="nl-kv">
                <div><label>Length</label><b>${metres(t.length)}</b></div>
                <div><label>${t.type === 'drag' ? 'Lanes' : 'Checkpoints'}</label><b>${t.type === 'drag' ? t.grid : t.checkpoints}</b></div>
                <div><label>Grid</label><b>${t.grid}</b></div>
                <div><label>Built by</label><b>${esc(t.author || '-')}</b></div>
                <div><label>Runs</label><b>${t.races}</b></div>
                <div><label>Status</label><b>${t.verified ? 'Verified' : 'Not verified'}</b></div>
            </div>
            ${t.description ? `<p class="nl-muted" style="margin-top:10px">${esc(t.description)}</p>` : ''}
            <div class="nl-sec">${kind}</div>
            ${recs || '<p class="nl-muted">No times yet. Be the first.</p>'}
            ${t.mine && t.mine.place > 10 ? `<div class="nl-note">Your best: ${place(t.mine.place)}, ${time(t.mine.time)}</div>` : ''}
            <div class="nl-actions">
                ${t.kind !== 'official' || boot.staff ? '<button type="button" class="nl-btn" data-hosthere>Post a run here</button>' : ''}
                <button type="button" class="nl-btn ghost" data-gps>GPS</button>
                ${t.canEdit ? '<button type="button" class="nl-btn ghost" data-edit>Edit</button>' : ''}
                ${t.staff ? `<button type="button" class="nl-link" data-verify>${t.verified ? 'unverify' : 'verify'}</button>` : ''}
                ${t.canEdit ? `<button type="button" class="nl-link red" data-del>${armed === 'del' ? 'sure? the times go too' : 'delete'}</button>` : ''}
            </div>`;
        mountMap(document.getElementById('track-map'), t.geo, 'track:' + t.id);
        const on = (sel, fn) => { const el = box.querySelector(sel); if (el) el.onclick = fn; };
        on('[data-hosthere]', () => go('host', { track: t.id }));
        on('[data-gps]', () => { if (t.start) window.post('gps', { x: t.start.x, y: t.start.y }); toast('GPS set.', 'ok'); });
        on('[data-edit]', () => window.post('build', { id: t.id }));
        on('[data-verify]', async () => { if (await act('trackVerify', t.verified ? 'Unverified.' : 'Verified.', t.id, !t.verified)) { await ensureTracks(true); drawTracks(); } });
        on('[data-del]', async () => {
            if (armed !== 'del') { armed = 'del'; return trackPost(); }
            armed = null;
            if (await act('trackDelete', 'Route deleted.', t.id)) { trackSel = null; await ensureTracks(true); drawTracks(); }
        });
    }

    async function pageLadder() {
        main.innerHTML = loading('Ladder');
        const data = await load('ladder');
        if (page !== 'ladder' || !data) return;
        boot.ranks = data.ranks;
        const season = data.season || {};
        const rows = data.racers.map((r, i) => `<div class="lad-row ${data.me === i + 1 ? 'me' : ''} ${i === 0 ? 'top' : ''}" style="--i:${i}">
                <span class="p">#${i + 1}</span>
                <span class="who">${avatar(r.photo, r.alias, 'sm', r.accent)}<span class="nm">${esc(r.alias)} ${tag(r.tag, r.colour)}${r.title ? `<em class="ttl">${esc(r.title)}</em>` : ''}</span></span>
                <span>${rank(r.rank, r.rankIndex)}</span>
                <span class="r">${r.rating}</span>
                <span class="w">${r.wins}W/${r.races}</span>
            </div>`).join('');
        const crews = data.crews.map((c, i) => `<div class="crew-row" style="--i:${i}">
                <span class="p">#${i + 1}</span>
                <span class="mini-patch" style="--c:${esc(c.colour)}">${esc(c.tag)}</span>
                <b>${esc(c.name)}<span class="nl-muted"> · ${c.wins}W</span></b>
                <span class="pts">${c.points}</span>
            </div>`).join('');
        const legend = (data.ranks || []).map((r, i) => rank(r.label, i + 1) + `<em>${Number(r.at)}+</em>`).join('');
        const last = (season.past || [])[0];
        const lastHtml = last && last.standings ? `<div class="nl-sec">Season ${last.id}</div>
            ${(last.standings.racers || []).slice(0, 3).map((r, i) => `<div class="lad-row"><span class="p">#${i + 1}</span><span class="who">${esc(r.alias)} ${r.tag ? tag(r.tag) : ''}</span><span>${rank(r.rank, rankIndexOf(r.rank))}</span><span class="r">${r.rating}</span><span class="w">${r.wins}W</span></div>`).join('')}
            ${(last.standings.crews || [])[0] ? `<div class="nl-note">Top crew: ${esc(last.standings.crews[0].name)} with ${last.standings.crews[0].points} points</div>` : ''}` : '';
        main.innerHTML = `<div class="pg">
            ${head('Ladder', `Ranked races only · season ${season.id || 1} closes in <em>${until(season.endsIn)}</em>`)}
            <div class="nl-split even">
                <div class="nl-col">
                    <div class="lad-head"><div class="lad-season">Season ${season.id || 1}</div><div class="lad-ends">Closes in ${until(season.endsIn)}</div><div class="lad-ranks">${legend}</div></div>
                    <div class="nl-sec">Racers</div>
                    ${rows || '<p class="nl-muted">Nobody has run a ranked race this season yet.</p>'}
                </div>
                <div class="nl-col nl-post">
                    <div class="nl-sec" style="margin-top:0">Crews</div>
                    ${crews || '<p class="nl-muted">No crews yet.</p>'}
                    ${lastHtml}
                </div>
            </div>
        </div>`;
        photos(main);
    }

    async function pageCrew() {
        main.innerHTML = loading('Crew');
        const data = await load('crew');
        if (page !== 'crew' || !data) return;
        if (!data.crew) return crewNone(data);
        const c = data.crew;
        const members = data.members.map((m, i) => `<div class="nl-person" style="--i:${i}">
                <span class="n">${m.leader ? '★' : ''}</span>
                <span class="who">${esc(m.alias)}</span>
                <span class="car">${m.rating} · ${m.wins}W</span>
                ${data.leader && !m.leader ? `<span><button type="button" class="nl-link" data-promote="${esc(m.alias)}">lead</button> <button type="button" class="nl-link red" data-kick="${esc(m.alias)}">kick</button></span>` : rank(m.rank, rankIndexOf(m.rank))}
            </div>`).join('');
        main.innerHTML = `<div class="pg">
            ${head('Crew', 'Ranked results earn your crew season points.')}
            <div class="nl-split even">
            <div class="nl-col">
                <div class="crew-top">
                    <div class="patch" style="--c:${esc(c.colour)}"><b>${esc(c.tag)}</b></div>
                    <div><h3>${esc(c.name)}</h3>
                        <div class="nl-kv" style="grid-template-columns:repeat(3,110px)">
                            <div><label>Place</label><b>${data.place ? place(data.place) : '-'}</b></div>
                            <div><label>Points</label><b>${c.points}</b></div>
                            <div><label>Wins</label><b>${c.wins}</b></div>
                        </div>
                    </div>
                </div>
                <div class="nl-sec">Members ${data.members.length} / ${data.max}</div>
                <div class="nl-people anim">${members}</div>
            </div>
            <div class="nl-col nl-post">
                ${data.leader ? `<div class="nl-sec" style="margin-top:0">Bring someone in</div>
                    <div class="look-row" style="margin-top:0"><input class="nl-input" id="cr-invite" placeholder="Their handle"><button type="button" class="nl-btn sm" data-invite>Send invite</button></div>
                    <div class="nl-sec">Colours</div>
                    <div class="swatches">${data.colours.map((col) => `<button type="button" style="background:${esc(col)}" class="${col === c.colour ? 'on' : ''}" data-colour="${esc(col)}"></button>`).join('')}</div>` : ''}
                <div class="nl-sec">Points</div>
                <p class="nl-muted">Every ranked run scores points for the crew by where each member finishes. Points reset with the season.</p>
                <div class="nl-actions">
                    <button type="button" class="nl-btn ghost" data-leave>${data.leader && data.members.length > 1 ? 'Leave (the lead passes on)' : 'Leave'}</button>
                    ${data.leader ? `<button type="button" class="nl-link red" data-disband>${armed === 'disband' ? 'sure? the crew is gone for good' : 'disband'}</button>` : ''}
                </div>
            </div>
            </div>
        </div>`;
        const on = (sel, fn) => { const el = main.querySelector(sel); if (el) el.onclick = fn; };
        on('[data-invite]', async () => {
            const input = document.getElementById('cr-invite');
            if (await act('crewInvite', 'Invite sent.', input.value)) input.value = '';
        });
        on('[data-leave]', async () => { if (await act('crewLeave', 'You left the crew.')) { await rebootSilently(); pageCrew(); } });
        on('[data-disband]', async () => {
            if (armed !== 'disband') { armed = 'disband'; return pageCrew(); }
            armed = null;
            if (await act('crewDisband', 'Crew disbanded.')) { await rebootSilently(); pageCrew(); }
        });
        main.querySelectorAll('[data-kick]').forEach((b) => { b.onclick = async () => { if (await act('crewKick', 'Kicked.', b.dataset.kick)) pageCrew(); }; });
        main.querySelectorAll('[data-promote]').forEach((b) => { b.onclick = async () => { if (await act('crewPromote', 'New leader.', b.dataset.promote)) pageCrew(); }; });
        main.querySelectorAll('[data-colour]').forEach((b) => { b.onclick = async () => { if (await act('crewColour', null, b.dataset.colour)) pageCrew(); }; });
    }

    function crewNone(data) {
        let pick = data.colours[0];
        const draw = () => {
            const name = (document.getElementById('cr-name') || {}).value || '';
            const tagValue = ((document.getElementById('cr-tag') || {}).value || '').toUpperCase();
            const preview = document.getElementById('cr-patch');
            if (preview) preview.innerHTML = `<div class="patch" style="--c:${esc(pick)}"><b>${esc(tagValue || '???')}</b></div><h3>${esc(name || 'Your crew')}</h3>`;
        };
        main.innerHTML = `<div class="pg">
            ${head('Crew', 'Start one, or join one when someone invites you.')}
            <div class="nl-split even">
            <div class="nl-col">
                ${data.invite ? `<div class="inv"><div class="mini-patch" style="--c:${esc(data.invite.crew.colour)}">${esc(data.invite.crew.tag)}</div>
                    <div style="flex:1"><b class="inv-name">${esc(data.invite.crew.name)}</b><div class="nl-muted">${esc(data.invite.from)} wants you in.</div></div>
                    <button type="button" class="nl-btn sm" data-yes>Join</button><button type="button" class="nl-link red" data-no>no</button></div>` : ''}
                <div class="nl-h"><h2>Start a crew</h2></div>
                <div class="nl-field"><label>Name</label><input class="nl-input" id="cr-name" maxlength="24" placeholder="Night Owls"></div>
                <div class="nl-field"><label>Tag</label><input class="nl-input" id="cr-tag" maxlength="4" placeholder="OWL" style="width:140px;text-transform:uppercase"></div>
                <div class="nl-field"><label>Colours</label><div class="swatches">${data.colours.map((col, i) => `<button type="button" style="background:${esc(col)}" class="${i === 0 ? 'on' : ''}" data-pick="${esc(col)}"></button>`).join('')}</div></div>
                <div class="nl-actions"><button type="button" class="nl-btn" data-make>${data.cost > 0 ? 'Start it for ' + money(data.cost) : 'Start it'}</button></div>
            </div>
            <div class="nl-col nl-post"><div class="crew-top preview" id="cr-patch"></div>
                <p class="nl-muted" style="margin-top:16px">Up to ${data.max} racers. Ranked results earn the crew season points.</p></div>
            </div>
        </div>`;
        draw();
        document.getElementById('cr-name').oninput = draw;
        document.getElementById('cr-tag').oninput = draw;
        main.querySelectorAll('[data-pick]').forEach((b) => {
            b.onclick = () => {
                pick = b.dataset.pick;
                main.querySelectorAll('[data-pick]').forEach((x) => x.classList.toggle('on', x === b));
                draw();
            };
        });
        const on = (sel, fn) => { const el = main.querySelector(sel); if (el) el.onclick = fn; };
        on('[data-make]', async () => {
            const r = await act('crewCreate', 'Crew started.', { name: document.getElementById('cr-name').value, tag: document.getElementById('cr-tag').value, colour: pick });
            if (r) { await rebootSilently(); pageCrew(); }
        });
        on('[data-yes]', async () => { if (await act('crewAnswer', 'Welcome in.', true)) { await rebootSilently(); pageCrew(); } });
        on('[data-no]', async () => { if (await act('crewAnswer', null, false)) pageCrew(); });
    }

    async function rebootSilently() {
        const fresh = await rpc('boot', { keep: true });
        if (fresh && fresh.ok) {
            boot = fresh;
            drawChrome();
        }
    }

    let look = { accent: null };
    let snapBusy = false;

    function idCard(r, data) {
        const ac = r.accent || '#b6ff3b';
        const car = data.car;
        const best = car && car.best;
        return `<div class="id-card" style="--ac:${esc(ac)}">
            <div class="kicker">Racer card · Season ${boot.season ? boot.season.id : 1}</div>
            <div class="id-head">
                ${avatar(r.photo, r.alias, 'xl', ac)}
                <div class="id-name">
                    <div class="alias">${esc(r.alias)}</div>
                    ${r.title ? `<div class="ttl">${esc(r.title)}</div>` : ''}
                </div>
            </div>
            ${r.bio ? `<div class="bio">&ldquo;${esc(r.bio)}&rdquo;</div>` : ''}
            <div class="id-rank">${rank(r.rank, r.rankIndex)} ${r.crew ? tag(r.crew.tag, r.crew.colour) : ''}</div>
            <div class="stats">
                <div><label>Rating</label><b>${r.rating}</b></div>
                <div><label>Peak</label><b>${r.peak}</b></div>
                <div><label>Records</label><b>${data.records}</b></div>
                <div><label>Runs</label><b>${r.races}</b></div>
                <div><label>Wins</label><b>${r.wins}</b></div>
                <div><label>Podiums</label><b>${r.podiums}</b></div>
            </div>
            ${car ? `<div class="sig">
                <small>Signature ride</small>
                <div class="sig-car"><b>${esc(car.label)}</b>${cls(car.class)}</div>
                <span>${best ? `best ${best.kind === 'et' ? XR.secs(best.time) + 's' : time(best.time)} on ${esc(best.track)}, ${place(best.place)}` : 'no times in it yet'} · ${plural(car.races, 'run')} · ${car.wins}W</span>
            </div>` : ''}
        </div>`;
    }

    function crop(src) {
        const limit = Math.floor(((boot.settings && boot.settings.snapshotSize) || 60000) * 0.9);
        return new Promise((resolve) => {
            const img = new Image();
            img.onload = () => {
                const side = Math.round(Math.min(img.width, img.height) * 0.72);
                const sx = Math.round((img.width - side) / 2);
                const sy = Math.round((img.height - side) / 2);
                const canvas = document.createElement('canvas');
                canvas.width = canvas.height = 240;
                canvas.getContext('2d').drawImage(img, sx, sy, side, side, 0, 0, 240, 240);
                let q = 0.86;
                let out = canvas.toDataURL('image/jpeg', q);
                while (out.length > limit && q > 0.35) {
                    q -= 0.1;
                    out = canvas.toDataURL('image/jpeg', q);
                }
                resolve(out.length <= limit ? out : null);
            };
            img.onerror = () => resolve(null);
            img.src = src;
        });
    }

    function showSnap(shot) {
        const site = root.querySelector('.tb-screen');
        const old = site.querySelector('.snap-sheet');
        if (old) old.remove();
        const sheet = document.createElement('div');
        sheet.className = 'snap-sheet';
        sheet.innerHTML = `<div class="snap-box">
            <div class="snap-film"><img src="${shot}" alt=""><span>${esc(boot.racer.alias)}</span></div>
            <div class="nl-actions"><button type="button" class="nl-btn" data-keep>Use it</button><button type="button" class="nl-btn ghost" data-again>Retake</button><button type="button" class="nl-link red" data-bin>bin it</button></div>
        </div>`;
        site.appendChild(sheet);
        sheet.querySelector('[data-bin]').onclick = () => sheet.remove();
        sheet.querySelector('[data-again]').onclick = () => { sheet.remove(); snapshot(); };
        sheet.querySelector('[data-keep]').onclick = async () => {
            const result = await act('photoSnap', 'Photo saved.', shot);
            if (!result) return;
            sheet.remove();
            meSaved(result);
        };
    }

    async function snapshot() {
        if (snapBusy) return;
        snapBusy = true;
        root.classList.add('snapping');
        await new Promise((resolve) => setTimeout(resolve, 120));
        const result = await window.post('snapshot', {});
        root.classList.remove('snapping');
        snapBusy = false;
        if (!result || !result.ok || !result.image) return toast((result && result.error) || 'The snapshot did not work. Try again.', 'error');
        const shot = await crop(result.image);
        if (!shot) return toast('The snapshot did not work. Try again.', 'error');
        showSnap(shot);
    }

    function meSaved(result) {
        if (result && result.racer) boot.racer = result.racer;
        drawChrome();
        pageMe();
    }

    async function pageMe() {
        main.innerHTML = loading('Me');
        const data = await load('profile');
        if (page !== 'me' || !data) return;
        const r = data.racer;
        const s = boot.settings || {};
        const accents = data.accents || [];
        look.accent = r.accent || accents[0] || null;
        const titles = data.titles || [];
        const earned = titles.filter((t) => t.earned);
        const locked = titles.filter((t) => !t.earned);
        const log = (data.recent || []).map((x) => {
            const d = x.at ? new Date(x.at * 1000) : null;
            return `<div class="log-row">
                <span>${d ? d.toLocaleDateString([], { month: 'short', day: 'numeric' }) + ' ' + d.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }) : ''}</span>
                <b>${esc(x.track || '')}${x.official ? ' <span class="badge am">event</span>' : ''}</b>
                <span class="pos ${x.dnf ? 'dnf' : ''}">${x.dnf ? 'DNF' : 'P' + x.position + '/' + x.starters}</span>
                <span>${x.dnf ? '' : time(x.time)}</span>
                <span class="m">${x.payout > 0 ? '+' + money(x.payout) : ''}</span>
                <span class="d ${x.delta > 0 ? 'up' : x.delta < 0 ? 'down' : ''}">${x.ranked ? (x.delta > 0 ? '+' : '') + x.delta : ''}</span>
            </div>`;
        }).join('');
        const link = r.photo && r.photo.startsWith('https://') ? r.photo : '';
        main.innerHTML = `<div class="pg">
            ${head('Me', 'Your racer card, your look and your tablet.')}
            <div class="nl-split even me-page">
            <div class="nl-col">
                ${idCard(r, data)}
                <div class="nl-kv">
                    <div><label>Taken home</label><b>${money(r.earned)}</b></div>
                    <div><label>This season</label><b>${r.seasonWins}W / ${r.seasonRaces}</b></div>
                    <div><label>Next rank</label><b>${r.next ? esc(r.next.label) + ' at ' + r.next.at : 'Top of the pile'}</b></div>
                </div>
                ${r.provisional ? '<div class="nl-note">Your first runs move your rating twice as far.</div>' : ''}
                <div class="nl-sec">Recent races</div>
                ${log || '<p class="nl-muted">No races yet.</p>'}
            </div>
            <div class="nl-col nl-post me-edit">
                <div class="nl-sec" style="margin-top:0">Photo</div>
                <div class="ph-row">
                    ${avatar(r.photo, r.alias, 'lg', r.accent)}
                    <div class="ph-tools">
                        <div class="ph-link"><input class="nl-input" id="me-photo" spellcheck="false" placeholder="https://i.imgur.com/yourphoto.png" value="${esc(link)}"><button type="button" class="nl-btn sm" data-photo-link>Use link</button></div>
                        <div class="ph-btns">${s.snapshots ? '<button type="button" class="nl-btn sm ghost" data-snap>Take a snapshot</button>' : ''}${r.photo ? '<button type="button" class="nl-link red" data-photo-clear>remove photo</button>' : ''}</div>
                        <div class="ph-hint">Links from ${esc((data.photoHosts || []).join(', ') || 'the hosts your server allows')}.</div>
                    </div>
                </div>
                <div class="nl-sec">Title</div>
                <div class="titles">
                    <button type="button" class="tl ${!r.titleId ? 'on' : ''}" data-title="">none</button>
                    ${earned.map((t) => `<button type="button" class="tl ${t.special ? 'gold' : ''} ${r.titleId === t.id ? 'on' : ''}" data-title="${esc(t.id)}">${esc(t.label)}</button>`).join('')}
                </div>
                ${locked.length ? `<div class="locked">${locked.map((t) => `<div class="lk">
                    <b>${esc(t.label)}</b><span>${esc(t.hint || '')}</span>
                    <div class="bar"><i style="width:${Math.round((100 * (t.have || 0)) / (t.need || 1))}%"></i></div>
                    <em>${t.have || 0}/${t.need || 1}</em>
                </div>`).join('')}</div>` : ''}
                <div class="nl-sec">Tagline and colour</div>
                <div class="nl-field"><input class="nl-input" id="me-bio" maxlength="${s.bioMax || 80}" placeholder="say something. or don't." value="${esc(r.bio || '')}"></div>
                <div class="look-row">
                    <div class="swatches">${accents.map((col) => `<button type="button" style="background:${esc(col)}" class="${col === look.accent ? 'on' : ''}" data-accent="${esc(col)}"></button>`).join('')}</div>
                    <button type="button" class="nl-btn sm" data-look>Save</button>
                </div>
                <div class="nl-sec">Signature ride</div>
                <div class="sig-row">
                    ${data.car ? `<b>${esc(data.car.label)}</b>${cls(data.car.class)}` : '<span class="nl-muted">Nothing pinned.</span>'}
                    <span class="grow"></span>
                    <button type="button" class="nl-btn sm ghost" data-car>Pin the car I'm driving</button>
                    ${data.car ? '<button type="button" class="nl-link red" data-car-clear>unpin</button>' : ''}
                </div>
                ${s.pin ? `<div class="nl-sec">Tablet PIN</div>
                <div class="pin-change">
                    <input class="nl-input" id="me-pin-old" type="password" inputmode="numeric" maxlength="${pinLen().max}" placeholder="current">
                    <input class="nl-input" id="me-pin-new" type="password" inputmode="numeric" maxlength="${pinLen().max}" placeholder="new">
                    <button type="button" class="nl-btn sm ghost" data-pin>Change PIN</button>
                </div>` : ''}
                <div class="nl-sec">Change your handle</div>
                <div class="look-row"><input class="nl-input" id="me-alias" maxlength="${s.nameMax}" value="${esc(r.alias)}"><button type="button" class="nl-btn sm" data-rename>Change it</button></div>
            </div>
            </div>
        </div>`;
        photos(main);
        const on = (sel, fn) => { const el = main.querySelector(sel); if (el) el.onclick = fn; };
        on('[data-rename]', async () => {
            const result = await act('alias', 'Handle changed.', document.getElementById('me-alias').value);
            if (result) meSaved(result);
        });
        on('[data-photo-link]', async () => {
            const value = document.getElementById('me-photo').value.trim();
            if (!value) return toast('Paste a link first.', 'error');
            const result = await act('photoLink', 'Photo saved.', value);
            if (result) meSaved(result);
        });
        on('[data-photo-clear]', async () => {
            const result = await act('photoLink', 'Photo removed.', '');
            if (result) meSaved(result);
        });
        on('[data-snap]', snapshot);
        main.querySelectorAll('[data-title]').forEach((b) => {
            b.onclick = async () => {
                const result = await act('look', null, { title: b.dataset.title });
                if (result) meSaved(result);
            };
        });
        main.querySelectorAll('[data-accent]').forEach((b) => {
            b.onclick = () => {
                look.accent = b.dataset.accent;
                main.querySelectorAll('[data-accent]').forEach((x) => x.classList.toggle('on', x === b));
                const card = main.querySelector('.id-card');
                if (card) card.style.setProperty('--ac', look.accent);
            };
        });
        on('[data-look]', async () => {
            const result = await act('look', 'Saved.', { bio: document.getElementById('me-bio').value, accent: look.accent || '' });
            if (result) meSaved(result);
        });
        on('[data-car]', async () => {
            const result = await act('car', 'Ride pinned.', false);
            if (result) meSaved(result);
        });
        on('[data-car-clear]', async () => {
            const result = await act('car', 'Unpinned.', true);
            if (result) meSaved(result);
        });
        on('[data-pin]', async () => {
            const oldPin = document.getElementById('me-pin-old');
            const newPin = document.getElementById('me-pin-new');
            const len = pinLen();
            if (!/^[0-9]+$/.test(newPin.value) || newPin.value.length < len.min || newPin.value.length > len.max) {
                return toast(`PINs are ${len.min} to ${len.max} digits.`, 'error');
            }
            if (await act('pin', 'PIN changed.', newPin.value, oldPin.value)) {
                oldPin.value = '';
                newPin.value = '';
            }
        });
    }

    let staffForm = { name: '', track: null, inMinutes: 60, laps: 3, buyIn: 0, sponsor: 5000, max: 12, class: 'any', ghost: 'lap', ranked: true };

    async function pageStaff() {
        main.innerHTML = loading('Admin');
        const [events, data] = await Promise.all([load('events'), ensureTracks(true)]);
        if (page !== 'staff' || !events || !data) return;
        const list = data.tracks;
        if (!staffForm.track && list[0]) staffForm.track = list[0].id;
        const unverified = list.filter((t) => !t.verified);
        main.innerHTML = `<div class="pg">
            ${head('Admin', 'Official events and track checks.')}
            <div class="nl-split even">
            <div class="nl-col">
                <div class="nl-sec" style="margin-top:0">Schedule an event</div>
                <div class="nl-field"><label>Name</label><input class="nl-input" id="sf-name" maxlength="48" value="${esc(staffForm.name)}" placeholder="Friday Night Cup"></div>
                <div class="nl-field"><label>Track</label><select class="nl-input" id="sf-track">${list.map((t) => `<option value="${t.id}" ${t.id === staffForm.track ? 'selected' : ''}>${esc(t.name)} (${esc(TYPES[t.type])})${t.verified ? '' : ' - not verified'}</option>`).join('')}</select></div>
                <div class="hf-grid">
                    <div class="nl-field"><label>Starts in (minutes)</label><input class="nl-input" id="sf-in" type="number" min="1" value="${staffForm.inMinutes}"></div>
                    <div class="nl-field"><label>Laps</label><input class="nl-input" id="sf-laps" type="number" min="1" max="${boot.settings.maxLaps}" value="${staffForm.laps}"></div>
                    <div class="nl-field"><label>Entry</label><input class="nl-input" id="sf-buyin" type="number" min="0" value="${staffForm.buyIn}"></div>
                    <div class="nl-field"><label>Sponsor prize</label><input class="nl-input" id="sf-sponsor" type="number" min="0" value="${staffForm.sponsor}"></div>
                    <div class="nl-field"><label>Racers</label><input class="nl-input" id="sf-max" type="number" min="1" max="${boot.settings.maxRacers}" value="${staffForm.max}"></div>
                </div>
                <div class="nl-field"><label>Car class</label>${chips('sclass', classChips(), staffForm.class)}</div>
                <div class="nl-field"><label>Ghosting</label>${chips('sghost', GHOSTS, staffForm.ghost)}</div>
                <div class="nl-field"><label>Ranked</label>${chips('sranked', [['true', 'yes'], ['false', 'no']], staffForm.ranked)}</div>
                <div class="nl-actions"><button type="button" class="nl-btn" data-schedule>Put it on the calendar</button></div>
            </div>
            <div class="nl-col nl-post">
                <div class="nl-sec" style="margin-top:0">Coming up</div>
                ${events.events.map((e) => `<div class="staff-row"><div><b>${esc(e.name)}</b><span>${esc(e.track ? e.track.name : '?')} · in ${until(e.startsIn)} · ${e.status === 'open' ? e.count + ' entered' : 'entries not open'}</span></div>
                    <div>${e.status !== 'open' ? `<button type="button" class="nl-link" data-eopen="${e.id}">open</button> ` : ''}<button type="button" class="nl-link" data-estart="${e.id}">start now</button> <button type="button" class="nl-link red" data-ecancel="${e.id}">cancel</button></div></div>`).join('') || '<p class="nl-muted">Nothing scheduled.</p>'}
                <div class="nl-sec">Waiting to be verified</div>
                ${unverified.map((t) => `<div class="staff-row"><div><b>${esc(t.name)}</b><span>${esc(TYPES[t.type])} · ${metres(t.length)} · by ${esc(t.author || '?')}</span></div><div><button type="button" class="nl-link" data-check="${t.id}">look</button> <button type="button" class="nl-link" data-verify="${t.id}">verify</button></div></div>`).join('') || '<p class="nl-muted">Every track is verified.</p>'}
            </div>
            </div>
        </div>`;
        const read = () => {
            staffForm.name = document.getElementById('sf-name').value;
            staffForm.track = Number(document.getElementById('sf-track').value);
            staffForm.inMinutes = Number(document.getElementById('sf-in').value) || 60;
            staffForm.laps = Number(document.getElementById('sf-laps').value) || 1;
            staffForm.buyIn = Number(document.getElementById('sf-buyin').value) || 0;
            staffForm.sponsor = Number(document.getElementById('sf-sponsor').value) || 0;
            staffForm.max = Number(document.getElementById('sf-max').value) || 8;
        };
        main.querySelectorAll('[data-chips]').forEach((group) => {
            group.querySelectorAll('button').forEach((b) => {
                b.onclick = () => {
                    read();
                    const key = { sclass: 'class', sghost: 'ghost', sranked: 'ranked' }[group.dataset.chips];
                    staffForm[key] = key === 'ranked' ? b.dataset.v === 'true' : b.dataset.v;
                    pageStaff();
                };
            });
        });
        main.querySelector('[data-schedule]').onclick = async () => {
            read();
            if (await act('eventCreate', 'Event scheduled.', staffForm)) pageStaff();
        };
        main.querySelectorAll('[data-eopen]').forEach((b) => { b.onclick = async () => { if (await act('eventOpen', 'Entries open.', Number(b.dataset.eopen))) pageStaff(); }; });
        main.querySelectorAll('[data-estart]').forEach((b) => { b.onclick = async () => { if (await act('eventStart', 'Starting.', Number(b.dataset.estart))) pageStaff(); }; });
        main.querySelectorAll('[data-ecancel]').forEach((b) => { b.onclick = async () => { if (await act('eventCancel', 'Cancelled.', Number(b.dataset.ecancel))) pageStaff(); }; });
        main.querySelectorAll('[data-verify]').forEach((b) => { b.onclick = async () => { if (await act('trackVerify', 'Verified.', Number(b.dataset.verify), true)) { tracks = null; pageStaff(); } }; });
        main.querySelectorAll('[data-check]').forEach((b) => { b.onclick = () => { trackSel = Number(b.dataset.check); trackFilter = 'all'; go('tracks'); }; });
    }

    meBox.onclick = () => {
        if (boot && boot.racer && !boot.lock && page !== 'me') go('me');
    };

    XR.on('laptop:open', async (data) => {
        boot = data.boot;
        tracks = null;
        board = null;
        page = data.page || 'races';
        clearTimeout(shut);
        gate.classList.add('hidden');
        gate.classList.remove('leaving');
        root.classList.remove('hidden', 'closing');
        root.classList.add('opening');
        setTimeout(() => root.classList.remove('opening'), 1000);
        tickClock();
        clearInterval(clockTimer);
        clockTimer = setInterval(tickClock, 10000);
        drawChrome();
        render();
        if (page !== 'races' && boot.racer && !boot.lock) {
            const result = await rpc('races');
            if (result && result.ok !== false) {
                board = result;
                drawSeason();
            }
        }
    });

    XR.on('laptop:close', () => {
        root.classList.add('closing');
        clearTimeout(shut);
        shut = setTimeout(() => {
            root.classList.add('hidden');
            root.classList.remove('closing');
        }, 200);
        clearInterval(clockTimer);
        root.classList.remove('snapping');
        padKeys = null;
        const sheet = root.querySelector('.snap-sheet');
        if (sheet) sheet.remove();
        stopTimers();
        dropMap();
    });

    document.addEventListener('keydown', (e) => {
        if (!padKeys || root.classList.contains('hidden') || gate.classList.contains('hidden')) return;
        if (e.target && e.target.tagName === 'INPUT') return;
        padKeys(e);
    });

    document.getElementById('lp-close').onclick = () => XR.closeApp('laptop');
})();
