(() => {
    const hud = document.getElementById('hud');
    const board = document.getElementById('hd-board');
    const lights = document.getElementById('hd-lights');
    const notice = document.getElementById('hd-notice');
    const finished = document.getElementById('hd-finished');
    const tree = document.getElementById('hd-tree');
    const results = document.getElementById('results');
    const { esc, money, time, delta, secs, speed, tag, avatar, photos } = XR;

    let state = null;
    let lapBase = 0;
    let totalBase = 0;
    let raf = null;
    let lightTimers = [];
    let treeTimers = [];
    let noticeTimer = null;
    let resultsTimer = null;

    const show = () => hud.classList.remove('hidden');
    const clearAll = (list) => { list.forEach(clearTimeout); list.length = 0; };

    function ticker() {
        cancelAnimationFrame(raf);
        const step = () => {
            const clock = document.getElementById('hd-clock');
            if (!clock || !state) return;
            const now = performance.now();
            clock.textContent = time(state.type === 'circuit' ? now - lapBase : now - totalBase);
            raf = requestAnimationFrame(step);
        };
        raf = requestAnimationFrame(step);
    }

    function drawBoard(d) {
        const rows = (d.standings || []).map((r) => `<div class="hd-row ${r.me ? 'me' : ''} ${r.d ? 'out' : ''}">
                <span class="p">${r.p}</span>
                <span class="n">${esc(r.a)} ${r.g ? tag(r.g, r.c) : ''}</span>
                <span class="x">${r.d ? 'DNF' : r.f ? time(r.f) : ''}</span>
            </div>`).join('');
        const lap = d.type === 'circuit' ? `LAP<b>${Math.min(d.lap, d.laps)}/${d.laps}</b>` : `CHECKPOINT<b>${d.next}/${d.total}</b>`;
        board.innerHTML = `<div class="hd-plate">
                <div class="hd-top">
                    <div class="hd-pos">${d.test ? '<b>TEST</b>' : `<b>P${d.pos || '-'}</b><small>/${d.of || 1}</small>`}</div>
                    <div class="hd-lap">${lap}</div>
                </div>
                <div class="hd-clock" id="hd-clock">${time(d.type === 'circuit' ? d.lapElapsed : d.elapsed)}</div>
                <div class="hd-times">
                    ${d.type === 'circuit' ? `<div>Best lap<b>${time(d.best)}</b></div><div>Last lap<b>${time(d.last)}</b></div>` : `<div>Race time<b>${time(d.elapsed)}</b></div><div>Best<b>${time(d.best)}</b></div>`}
                </div>
                ${d.delta != null ? `<div class="hd-delta ${d.delta > 0 ? 'up' : 'down'}">${delta(d.delta)}</div>` : ''}
            </div>
            ${rows ? `<div class="hd-list">${rows}</div>` : ''}`;
    }

    XR.on('hud:race', (d) => {
        state = d;
        show();
        const now = performance.now();
        lapBase = now - (d.lapElapsed || 0);
        totalBase = now - (d.elapsed || 0);
        board.classList.remove('hidden');
        finished.classList.add('hidden');
        drawBoard(d);
        ticker();
    });

    XR.on('hud:countdown', (d) => {
        show();
        results.classList.add('hidden');
        finished.classList.add('hidden');
        clearAll(lightTimers);
        const count = Math.max(1, Math.min(8, d.lights || 5));
        lights.innerHTML = Array.from({ length: count }, () => '<span class="lt"></span>').join('') + '<div class="hd-go hidden">GO</div>';
        lights.classList.remove('hidden');
        const bulbs = lights.querySelectorAll('.lt');
        const go = lights.querySelector('.hd-go');
        const total = Math.max(0, d.ms || 0);
        bulbs.forEach((b, i) => {
            const at = total - (count - i) * 1000;
            lightTimers.push(setTimeout(() => b.classList.add('red'), Math.max(0, at)));
        });
        lightTimers.push(setTimeout(() => {
            bulbs.forEach((b) => { b.classList.remove('red'); b.classList.add('go'); });
            go.classList.remove('hidden');
        }, total));
        lightTimers.push(setTimeout(() => lights.classList.add('hidden'), total + 1400));
    });

    XR.on('hud:notice', (d) => {
        show();
        notice.textContent = d.text || '';
        notice.classList.remove('hidden');
        notice.style.animation = 'none';
        void notice.offsetWidth;
        notice.style.animation = '';
        clearTimeout(noticeTimer);
        noticeTimer = setTimeout(() => notice.classList.add('hidden'), 2600);
    });

    XR.on('hud:finished', (d) => {
        show();
        cancelAnimationFrame(raf);
        finished.innerHTML = `<b>FINISHED</b><span>${time(d.time)}</span><small>${d.test ? 'Test run done' : 'Waiting for the rest'}</small>`;
        finished.classList.remove('hidden');
    });

    function bulbsFor() {
        return `<span class="bulb sm stage"></span><span class="bulb sm stage"></span>
            <span class="bulb amber"></span><span class="bulb amber"></span><span class="bulb amber"></span>
            <span class="bulb green"></span><span class="bulb red"></span>`;
    }

    XR.on('hud:tree', (d) => {
        show();
        if (d.phase === 'stage') {
            clearAll(treeTimers);
            tree.dataset.lane = d.lane || 1;
            tree.innerHTML = `<div class="tree-head"><span>${d.lane === 2 ? (esc(d.opponent || 'Open')) : 'You'}</span><span>${d.lane === 2 ? 'You' : (esc(d.opponent || 'Open'))}</span></div>
                <div class="tree-cols"><div class="tree-col" data-col="1">${bulbsFor()}</div><div class="tree-pole"></div><div class="tree-col" data-col="2">${bulbsFor()}</div></div>
                <div class="tree-note">Staged. Hold the brake.</div>`;
            tree.querySelectorAll('.bulb.stage').forEach((b) => b.classList.add('on'));
            tree.classList.remove('hidden');
            return;
        }
        const note = tree.querySelector('.tree-note');
        const lane = Number(tree.dataset.lane || 1);
        if (d.phase === 'tree') {
            const ambers = [1, 2].map((c) => tree.querySelectorAll(`[data-col="${c}"] .bulb.amber`));
            const greens = tree.querySelectorAll('.bulb.green');
            const greenIn = Math.max(0, d.greenIn || 0);
            if (d.pro) {
                treeTimers.push(setTimeout(() => ambers.forEach((list) => list.forEach((b) => b.classList.add('on'))), Math.max(0, greenIn - 400)));
            } else {
                [1500, 1000, 500].forEach((before, i) => {
                    treeTimers.push(setTimeout(() => ambers.forEach((list) => list[i] && list[i].classList.add('on')), Math.max(0, greenIn - before)));
                });
            }
            treeTimers.push(setTimeout(() => {
                tree.querySelectorAll('.bulb.amber').forEach((b) => b.classList.remove('on'));
                greens.forEach((b) => b.classList.add('on'));
                if (note) note.textContent = 'GO';
            }, greenIn));
            if (note) note.textContent = 'Watch the tree';
        } else if (d.phase === 'red') {
            clearAll(treeTimers);
            tree.querySelectorAll('.bulb.amber, .bulb.green').forEach((b) => b.classList.remove('on'));
            const red = tree.querySelector(`[data-col="${lane}"] .bulb.red`);
            if (red) red.classList.add('on');
            if (note) note.textContent = 'Red light. You jumped it.';
        } else if (d.phase === 'done') {
            if (note) note.textContent = 'Through the traps. Waiting on the other lane.';
        }
    });

    XR.on('hud:hide', () => {
        cancelAnimationFrame(raf);
        clearAll(lightTimers);
        clearAll(treeTimers);
        state = null;
        [board, lights, notice, finished, tree].forEach((el) => el.classList.add('hidden'));
    });

    const MARKS = [[18.288, '60\''], [100.584, '330\''], [201.168, '1/8'], [304.8, '1000\''], [402.336, '1/4']];

    function slip(d) {
        const lanes = { 1: null, 2: null };
        (d.rows || []).forEach((r) => { lanes[r.lane || (lanes[1] ? 2 : 1)] = r; });
        const cell = (r, fn) => (r && r.run ? fn(r.run, r) : '');
        const split = (run, mark) => {
            const s = (run.splits || []).find((x) => Math.abs(x.d - mark) < 2);
            return s ? s : null;
        };
        const unit = d.units === 'kmh' ? 'KM/H' : 'MPH';
        const bare = (v) => speed(v, d.units).replace(/ (mph|km\/h)/, '');
        let end = 0;
        (d.rows || []).forEach((r) => ((r.run && r.run.splits) || []).forEach((x) => { end = Math.max(end, x.d); }));
        const finalLabel = Math.abs(end - 402.336) < 3 ? '1/4 ' : Math.abs(end - 201.168) < 3 ? '1/8 ' : '';
        const rows = [['R/T', (run, r) => (r.foul ? 'RED' : secs(run.rt))]];
        MARKS.forEach(([m, label]) => {
            if (m > end - 2 || !(d.rows || []).some((r) => r.run && split(r.run, m))) return;
            rows.push([label, (run) => { const s = split(run, m); return s ? secs(s.t) : ''; }]);
            if (label === '1/8') rows.push([`${label} ${unit}`, (run) => { const s = split(run, m); return s ? bare(s.v) : ''; }]);
        });
        rows.push([`${finalLabel}ET`, (run) => secs(run.et)]);
        rows.push([`${finalLabel}${unit}`, (run) => (run.trap ? bare(run.trap) : '')]);
        const winner = (d.rows || [])[0];
        const now = new Date();
        return `<div class="slip">
            <h3>${esc((d.track || '').toUpperCase())}</h3>
            <div class="sub">${now.toLocaleDateString()} · ${now.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}</div>
            <hr>
            <div class="slip-grid">
                <div class="head"></div><div class="head">LEFT</div><div class="head">RIGHT</div>
                <div></div><div>${esc(lanes[1] ? lanes[1].alias : '-')}</div><div>${esc(lanes[2] ? lanes[2].alias : '-')}</div>
                ${rows.map(([label, fn]) => `<div>${label}</div><div>${cell(lanes[1], fn)}</div><div>${cell(lanes[2], fn)}</div>`).join('')}
            </div>
            <hr>
            <div class="foot">${winner && !d.test && (d.rows || []).length > 1 ? `${esc(winner.alias)} <span class="win">WIN</span>` : d.test ? 'Test pass' : 'Solo pass'}
                ${d.me && d.me.payout ? `<div>Paid ${money(d.me.payout)}</div>` : ''}${d.me && d.me.delta ? `<div>Rating ${d.me.delta > 0 ? '+' : ''}${d.me.delta}</div>` : ''}</div>
        </div>`;
    }

    function polaroid(d) {
        const me = d.me || {};
        const rows = (d.rows || []).slice(0, 8).map((r) => `<div class="res-row ${r.pos === me.pos ? 'me' : ''} ${r.dnf ? 'out' : ''}">
                <span class="p">${r.pos}</span>
                <span class="n">${avatar(r.photo, r.alias, 'xs')}${esc(r.alias)} ${r.tag ? tag(r.tag, r.colour) : ''}</span>
                <span class="t">${r.dsq ? 'DSQ' : r.dnf ? 'DNF' : time(r.time)}</span>
                <span class="m">${r.payout > 0 ? money(r.payout) : ''}</span>
            </div>`).join('');
        const bits = [];
        bits.push(me.payout > 0 ? `took ${money(me.payout)}` : 'no money this time');
        if (d.ranked && me.delta) bits.push(`<span class="${me.delta > 0 ? 'up' : 'down'}">${me.delta > 0 ? '+' : ''}${me.delta}</span>`);
        return `<div class="res-pol">
            <div class="res-photo">
                <div class="kick">${d.official ? 'Sanctioned event' : 'Street race'} · ${d.ranked ? 'ranked' : 'unranked'}</div>
                <div class="name">${esc(d.name || d.track)}</div>
                <div class="big">${me.pos ? 'P' + me.pos : '-'}</div>
                <div class="res-rows">${rows}</div>
            </div>
            <div class="res-cap">${bits.join(' · ')}${me.record ? '<span class="pb">track record</span>' : me.pb ? '<span class="pb">PB</span>' : ''}</div>
        </div>`;
    }

    XR.on('hud:results', (d) => {
        cancelAnimationFrame(raf);
        [board, lights, notice, finished, tree].forEach((el) => el.classList.add('hidden'));
        state = null;
        results.innerHTML = d.type === 'drag' ? slip(d) : polaroid(d);
        photos(results);
        results.classList.remove('hidden', 'out');
        clearTimeout(resultsTimer);
        resultsTimer = setTimeout(() => {
            results.classList.add('out');
            setTimeout(() => results.classList.add('hidden'), 600);
        }, 14000);
    });

    XR.on('laptop:open', () => {
        results.classList.add('hidden');
    });
})();
