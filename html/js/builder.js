(() => {
    const root = document.getElementById('builder');
    const $ = (id) => document.getElementById(id);
    const top = $('st-top');
    const rail = $('st-rail');
    const panel = $('st-panel');
    const inspect = $('st-inspect');
    const profileEl = $('st-profile');
    const wrap = $('st-wrap');
    const mapEl = $('st-map');
    const canvas = $('st-canvas');
    const empty = $('st-empty');
    const problemsBox = $('st-problems');
    const modal = $('st-modal');
    const toasts = $('st-toasts');
    const { esc } = XR;

    const TYPES = { sprint: 'Sprint', circuit: 'Circuit', drag: 'Drag' };
    const ICON = {
        route: '<path d="M5 19c3-6 11-2 14-8"/><circle cx="5" cy="19" r="2"/><circle cx="19" cy="7" r="2"/>',
        props: '<path d="M8 21h8M12 3l6 15H6z"/>',
        kits: '<rect x="3" y="3" width="7" height="7" rx="1.5"/><rect x="14" y="3" width="7" height="7" rx="1.5"/><rect x="3" y="14" width="7" height="7" rx="1.5"/><rect x="14" y="14" width="7" height="7" rx="1.5"/>',
        auto: '<path d="M4 20h16M6 16V8M10 16V5M14 16V8M18 16V11"/>',
        pit: '<path d="M4 7h11l3 4h2v6H4z"/><circle cx="8" cy="17" r="2"/><circle cx="16" cy="17" r="2"/>',
        details: '<path d="M4 6h16M4 12h10M4 18h7"/>',
        tracks: '<path d="M3 7h18M3 12h18M3 17h18"/>',
        undo: '<path d="M9 14L4 9l5-5"/><path d="M4 9h10a6 6 0 0 1 0 12h-3"/>',
        redo: '<path d="M15 14l5-5-5-5"/><path d="M20 9H10a6 6 0 0 0 0 12h3"/>',
        world: '<path d="M2 12s4-7 10-7 10 7 10 7-4 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/>',
        drive: '<path d="M5 17h14l-2-6H7z"/><circle cx="8" cy="17" r="2"/><circle cx="16" cy="17" r="2"/><path d="M7 11l2-4h6l2 4"/>',
        close: '<path d="M6 6l12 12M18 6L6 18"/>',
        search: '<circle cx="11" cy="11" r="6"/><path d="M20 20l-4-4"/>',
        flag: '<path d="M5 21V4M5 4h12l-2 4 2 4H5"/>',
        cone: '<path d="M9 4h6l4 15H5zM7 13h10"/>',
        wall: '<rect x="3" y="9" width="18" height="8" rx="1"/><path d="M8 9v8M13 9v8M18 9v8"/>',
        tyre: '<circle cx="12" cy="12" r="8"/><circle cx="12" cy="12" r="3"/>',
        ramp: '<path d="M3 19h18L21 8z"/>',
        light: '<path d="M9 21h6M10 17h4l1-4a5 5 0 1 0-6 0z"/>',
        seat: '<path d="M4 20h16M6 16h12M8 12h8M10 8h4"/>',
        tool: '<path d="M14 7l3-3 3 3-3 3M17 4l-9 9-4 1 1-4 9-9"/>',
        gate: '<path d="M5 21V8a7 7 0 0 1 14 0v13"/>',
        box: '<rect x="4" y="6" width="16" height="12" rx="1"/>',
    };
    const GROUP_ICON = {
        'Cones': 'cone', 'Barriers': 'wall', 'Tyres': 'tyre', 'Start and finish': 'flag', 'Flags and signs': 'flag', 'Ramps and jumps': 'ramp',
        'Stunt track': 'ramp', 'Gates and hoops': 'gate', 'Lights': 'light', 'Crowd and paddock': 'seat', 'Pit lane': 'tool', 'Scenery': 'box',
    };
    const svg = (name) => `<svg viewBox="0 0 24 24">${ICON[name] || ICON.box}</svg>`;

    let tracks = [];
    let draft = null;
    let meta = { staff: false, props: [], kits: [], classes: [], width: { min: 6, max: 40, default: 14 }, limits: { checkpoints: 80, grid: 16, props: 250, mine: 10 }, maxLaps: 20, tags: [], maxTags: 3, covers: false, remix: true, lay: { spacing: 6, offset: 1.5, turn: 90 }, reach: 40 };
    let me = null;
    let undoN = 0;
    let redoN = 0;
    let tool = 'tracks';
    let view = 'map';
    let bmap = null;
    let fitNext = true;
    let sel = [];
    let armed = false;
    let propQuery = '';
    let propGroup = 'all';
    let recent = [];
    let lay = null;
    const gridOpts = { count: 8, spacing: 8, gap: 5 };
    let step = 0.5;
    let busy = false;
    let shown = null;

    const toast = (text, kind) => XR.toast(toasts, text, kind);

    async function call(name, data) {
        if (busy && name !== 'builderGoto') return null;
        const result = await window.post(name, data || {});
        if (!result) {
            toast('The studio did not answer.', 'error');
            return null;
        }
        if (result.ok === false) {
            toast(result.error || 'That did not work.', 'error');
            return null;
        }
        return result;
    }

    function apply(result, keepSel) {
        if (!result) return;
        if (result.draft !== undefined) draft = result.draft || null;
        if (result.undo !== undefined) {
            undoN = result.undo;
            redoN = result.redo;
        }
        if (result.error) toast(result.error, 'error');
        if (result.note) toast(result.note);
        if (result.select) sel = result.select.map((i) => ({ group: 'props', index: i }));
        else if (!keepSel) sel = sel.filter((r) => el(r));
        render();
    }

    async function mutate(name, data, keepSel) {
        const result = await call(name, data);
        if (result) apply(result, keepSel);
        return result;
    }

    const propList = () => {
        const out = [];
        (meta.props || []).forEach((g) => (g.items || []).forEach((i) => out.push({ model: i.model, label: i.label, group: g.group })));
        return out;
    };
    const propLabel = (model) => {
        const found = propList().find((p) => p.model === model);
        return found ? found.label : model;
    };
    const propGroupOf = (model) => {
        const found = propList().find((p) => p.model === model);
        return found ? found.group : '';
    };

    function el(ref) {
        if (!draft || !ref) return null;
        const i = ref.index;
        switch (ref.group) {
            case 'start': case 'finish': return draft[ref.group] || null;
            case 'grid': case 'checkpoints': case 'props': return (draft[ref.group] || [])[i - 1] || null;
            case 'alt': { const g = (draft.checkpoints || [])[i - 1]; return g && g.alt ? g.alt : null; }
            case 'pitEntry': return draft.pit && draft.pit.entry ? draft.pit.entry : null;
            case 'pitExit': return draft.pit && draft.pit.exit ? draft.pit.exit : null;
            case 'pitBoxes': return draft.pit && draft.pit.boxes ? draft.pit.boxes[i - 1] || null : null;
            default: return null;
        }
    }

    const same = (a, b) => a.group === b.group && (a.index || 0) === (b.index || 0);
    const isSel = (ref) => sel.some((r) => same(r, ref));
    const isGate = (ref) => ['start', 'finish', 'checkpoints', 'alt', 'pitEntry', 'pitExit'].includes(ref.group);

    function select(ref, additive) {
        if (!ref) { sel = []; render(); return; }
        if (additive && ref.group === 'props' && sel.every((r) => r.group === 'props')) {
            sel = isSel(ref) ? sel.filter((r) => !same(r, ref)) : sel.concat([ref]);
        } else {
            sel = [ref];
        }
        render();
    }

    function nameOf(ref) {
        switch (ref.group) {
            case 'start': return draft && draft.type === 'circuit' ? 'Start / finish line' : 'Start line';
            case 'finish': return 'Finish line';
            case 'grid': return draft && draft.type === 'drag' ? (ref.index === 1 ? 'Left lane' : 'Right lane') : `Grid slot ${ref.index}`;
            case 'checkpoints': return `Checkpoint ${ref.index}`;
            case 'alt': return `Alternate for ${ref.index}`;
            case 'pitEntry': return 'Pit lane way in';
            case 'pitExit': return 'Pit lane way out';
            case 'pitBoxes': return `Pit box ${ref.index}`;
            case 'props': { const p = el(ref); return p ? propLabel(p.m) : 'Prop'; }
            default: return '';
        }
    }

    function path() {
        return draft ? SatMap.pathOf(draft) : [];
    }

    function problems(d) {
        const out = [];
        if (!d) return out;
        const grid = (d.grid || []).length;
        if (!d.name || d.name.length < 3) out.push('A name');
        if (d.type === 'drag') {
            if (grid < 2) out.push('Two lanes on the grid');
            if (!d.finish) out.push('A finish line');
            return out;
        }
        if (grid < 1) out.push('At least one grid slot');
        if (d.type === 'circuit') {
            if (!d.start) out.push('A start line');
            if ((d.checkpoints || []).length < 2) out.push('At least 2 checkpoints');
            if (d.pit && (!d.pit.entry || !d.pit.exit)) out.push('A pit lane way in and way out');
        } else if (!d.finish) {
            out.push('A finish line');
        }
        return out;
    }

    function stats() {
        const pts = path();
        let length = 0;
        let climb = 0;
        let drop = 0;
        const profile = [];
        pts.forEach((p, i) => {
            if (i > 0) {
                const a = pts[i - 1];
                length += Math.hypot(p.x - a.x, p.y - a.y);
                const dz = (p.z || 0) - (a.z || 0);
                if (dz > 0) climb += dz; else drop -= dz;
            }
            profile.push({ d: length, z: p.z || 0 });
        });
        const laps = draft && draft.type === 'circuit' ? (draft.laps || 1) : 1;
        return { length, climb, drop, profile, laps };
    }

    function drawTop() {
        const undo = `<button type="button" class="st-btn icon" data-act="undo" title="Undo (Ctrl+Z)" ${undoN ? '' : 'disabled'}>${svg('undo')}</button>
            <button type="button" class="st-btn icon" data-act="redo" title="Redo (Ctrl+Y)" ${redoN ? '' : 'disabled'}>${svg('redo')}</button>`;
        const brand = '<div class="st-brand"><div class="st-logo"><svg viewBox="0 0 24 24"><path d="M4 18c4-8 8 2 16-10"/></svg></div><div><b>Track studio</b><span>XS-Racing</span></div></div>';
        if (!draft) {
            top.innerHTML = `${brand}<span class="st-grow"></span><button type="button" class="st-btn icon" data-act="close" title="Close">${svg('close')}</button>`;
        } else {
            const published = draft.published === true;
            top.innerHTML = `${brand}
                <input class="st-name" data-field="name" maxlength="48" placeholder="Name your track" value="${esc(draft.name || '')}">
                <div class="st-seg">${Object.keys(TYPES).map((k) => `<button type="button" data-type="${k}" class="${draft.type === k ? 'on' : ''}">${TYPES[k]}</button>`).join('')}</div>
                ${draft.type === 'circuit' ? `<label class="st-mini">Laps<input type="number" data-field="laps" min="1" max="${meta.maxLaps}" value="${draft.laps || 3}"></label>` : ''}
                <label class="st-mini">Class<select data-field="class"><option value="any">Any car</option>${(meta.classes || []).map((c) => `<option value="${esc(c.id)}" ${draft.class === c.id ? 'selected' : ''}>${esc(c.label)}</option>`).join('')}</select></label>
                <span class="st-grow"></span>
                ${undo}
                <button type="button" class="st-btn" data-act="edit" title="Fly around and move things by hand">${svg('world')}Edit in world</button>
                <button type="button" class="st-btn" data-act="test">${svg('drive')}Test drive</button>
                <button type="button" class="st-btn" data-act="save">Save</button>
                <button type="button" class="st-btn ${published ? 'live' : 'go'}" data-act="publish">${published ? 'Published' : 'Publish'}</button>
                <button type="button" class="st-btn icon" data-act="close" title="Close">${svg('close')}</button>`;
        }
        top.querySelectorAll('[data-field]').forEach((input) => {
            input.onchange = () => mutate('builderField', { key: input.dataset.field, value: input.value }, true);
        });
        top.querySelectorAll('[data-type]').forEach((b) => {
            b.onclick = () => { if (draft.type !== b.dataset.type) mutate('builderField', { key: 'type', value: b.dataset.type }); };
        });
        top.querySelectorAll('[data-act]').forEach((b) => { b.onclick = () => topAction(b.dataset.act); });
    }

    async function save(published) {
        const result = await call('builderSave', published === undefined ? {} : { published });
        if (!result) return false;
        tracks = result.tracks || tracks;
        draft.id = result.id;
        draft.published = result.published;
        if (result.published && published === true) toast('Published. Everyone can find it in the app now.', 'ok');
        else if (published === false) toast('Back to a draft. Only you can see it.', 'ok');
        else toast(result.published ? 'Saved.' : 'Draft saved.', 'ok');
        render();
        return true;
    }

    async function topAction(act) {
        if (act === 'close') return XR.closeApp('builder');
        if (act === 'undo') return mutate('builderUndo', {});
        if (act === 'redo') return mutate('builderRedo', {});
        if (act === 'save') return save();
        if (act === 'publish') return save(!(draft && draft.published));
        if (act === 'test') return call('builderTest', {});
        if (act === 'edit') {
            const result = await call('builderEdit', {});
            if (result) root.classList.add('hidden');
        }
        return null;
    }

    const TOOLS = [
        ['tracks', 'Tracks'], ['route', 'Route'], ['props', 'Props'], ['kits', 'Kits'], ['auto', 'Auto'], ['pit', 'Pit'], ['details', 'Details'],
    ];

    function drawRail() {
        rail.innerHTML = TOOLS.map(([id, label]) => {
            const off = id !== 'tracks' && !draft;
            const hide = id === 'pit' && draft && draft.type !== 'circuit';
            if (hide) return '';
            return `<button type="button" data-tool="${id}" class="${tool === id ? 'on' : ''}" ${off ? 'disabled' : ''}>${svg(id)}${label}</button>`;
        }).join('');
        rail.querySelectorAll('[data-tool]').forEach((b) => { b.onclick = () => { tool = b.dataset.tool; render(); }; });
    }

    function place(what, extra) {
        window.post('builderPlace', Object.assign({ what }, extra || {}));
        root.classList.add('hidden');
    }

    function li(ref, num, label, meta2, tag) {
        return `<div class="st-li ${isSel(ref) ? 'on' : ''}" data-ref="${ref.group}:${ref.index || 0}">
            <span class="num">${num}</span><span class="lbl">${esc(label)}</span>${tag ? `<span class="tag">${esc(tag)}</span>` : ''}<span class="meta">${esc(meta2 || '')}</span></div>`;
    }

    function bindRefs(scope) {
        scope.querySelectorAll('[data-ref]').forEach((row) => {
            row.onclick = (e) => {
                const [group, index] = row.dataset.ref.split(':');
                const ref = { group, index: Number(index) || undefined };
                select(ref, e.shiftKey || e.ctrlKey);
                focusOn(el(ref));
            };
        });
    }

    function gateSec(key, title, hint, dot) {
        const g = draft[key];
        return `<div class="st-sec">
            <div class="st-sec-head"><b><i class="st-dot ${dot}"></i>${esc(title)}</b><span>${g ? Math.round(g.w) + ' m wide' : 'Not set'}</span></div>
            <p>${esc(hint)}</p>
            <div class="st-row">
                <button type="button" class="st-btn sm" data-place="${key}">Place with camera</button>
                <button type="button" class="st-btn sm" data-here="${key}">At my spot</button>
                ${g ? `<button type="button" class="st-btn sm" data-pick="${key}">Select</button>` : ''}
            </div>
        </div>`;
    }

    function panelRoute() {
        const t = draft.type;
        const gridMax = t === 'drag' ? 2 : meta.limits.grid;
        const grid = (draft.grid || []).map((s, i) => li({ group: 'grid', index: i + 1 }, i + 1, t === 'drag' ? (i === 0 ? 'Left lane' : 'Right lane') : `Slot ${i + 1}`, `${Math.round(s.w || 0)}°`)).join('');
        const cps = (draft.checkpoints || []).map((g, i) => li({ group: 'checkpoints', index: i + 1 }, i + 1, `Checkpoint ${i + 1}`, `${Math.round(g.w)} m`, g.alt ? 'ALT' : '')).join('');
        const selectedCp = sel.length === 1 && sel[0].group === 'checkpoints' ? sel[0].index : null;
        return `<div class="st-head"><h2>Route</h2><p>Where the race goes. Place things with the camera, or drive there and drop them where you are.</p></div>
            <div class="st-sec">
                <div class="st-sec-head"><b><i class="st-dot grid"></i>${t === 'drag' ? 'Lanes' : 'Grid'}</b><span>${(draft.grid || []).length} / ${gridMax}</span></div>
                <p>${t === 'drag' ? 'Where the two cars stage. Left lane first.' : 'Where cars line up for the start. Slot 1 is pole.'}</p>
                <div class="st-row">
                    <button type="button" class="st-btn sm" data-place="grid">Place with camera</button>
                    <button type="button" class="st-btn sm" data-here="grid">At my spot</button>
                </div>
                ${t !== 'drag' ? `<div class="st-row" style="margin-top:8px;align-items:center">
                    <label class="st-mini">Cars<input type="number" min="1" max="${gridMax}" value="${gridOpts.count}" data-grid-count style="width:50px"></label>
                    <button type="button" class="st-btn sm" data-act="autogrid">Build the grid for me</button>
                </div>` : ''}
                ${grid ? `<div class="st-list">${grid}</div>` : ''}
            </div>
            ${t !== 'drag' ? gateSec('start', t === 'circuit' ? 'Start / finish line' : 'Start line', t === 'circuit' ? 'Every lap ends here. Just in front of the grid, facing the way the race goes.' : 'Just in front of the grid. Optional for a sprint.', 'gate') : ''}
            ${t !== 'drag' ? `<div class="st-sec">
                <div class="st-sec-head"><b><i class="st-dot"></i>Checkpoints</b><span>${(draft.checkpoints || []).length} / ${meta.limits.checkpoints}</span></div>
                <p>Gates racers drive through in order. Each faces the way you came from the last one. Mouse wheel sets the width.</p>
                <div class="st-row">
                    <button type="button" class="st-btn sm" data-place="checkpoint">Place with camera</button>
                    <button type="button" class="st-btn sm" data-here="checkpoint">At my spot</button>
                    ${selectedCp ? `<button type="button" class="st-btn sm" data-insert="${selectedCp}">Add after ${selectedCp}</button>` : ''}
                </div>
                <div class="st-row">
                    <button type="button" class="st-btn sm" data-act="snapall" title="Line every gate up with the road under it">Snap all to the road</button>
                    <button type="button" class="st-btn sm" data-act="reverse">Reverse the route</button>
                </div>
                ${cps ? `<div class="st-list">${cps}</div>` : ''}
            </div>` : ''}
            ${t !== 'circuit' ? gateSec('finish', 'Finish line', t === 'drag' ? 'Across both lanes at the end of the strip. A quarter mile is 402 m.' : 'Where the race ends.', 'gate') : ''}`;
    }

    function panelProps() {
        const groups = (meta.props || []).map((g) => g.group);
        const q = propQuery.toLowerCase();
        let list = propList();
        if (propGroup === 'recent') list = recent.map((m) => list.find((p) => p.model === m)).filter(Boolean);
        else if (propGroup !== 'all') list = list.filter((p) => p.group === propGroup);
        if (q) list = list.filter((p) => p.label.toLowerCase().includes(q) || p.model.includes(q));
        const counts = {};
        (draft.props || []).forEach((p) => { counts[p.m] = (counts[p.m] || 0) + 1; });
        const sections = {};
        list.forEach((p) => { (sections[p.group] = sections[p.group] || []).push(p); });
        const palette = Object.keys(sections).map((g) => `<div class="st-group">${esc(g)}</div><div class="st-palette">${sections[g].map((p) => `<button type="button" class="st-tile" data-prop="${esc(p.model)}" title="${esc(p.model)}"><i>${svg(GROUP_ICON[p.group])}</i><span>${esc(p.label)}</span>${counts[p.model] ? `<span class="n">${counts[p.model]}</span>` : ''}</button>`).join('')}</div>`).join('');
        const placed = Object.keys(counts).sort((a, b) => counts[b] - counts[a]).map((m) => `<div class="st-li" data-model="${esc(m)}"><span class="num">${counts[m]}×</span><span class="lbl">${esc(propLabel(m))}</span><span class="meta">select</span></div>`).join('');
        return `<div class="st-head"><h2>Props</h2><p>${(draft.props || []).length} of ${meta.limits.props} placed. Pick one and place as many as you like. R switches between turning, pitch and roll.</p></div>
            <div class="st-search"><svg viewBox="0 0 24 24">${ICON.search}</svg><input class="st-input" data-prop-search placeholder="Search ${propList().length} props" value="${esc(propQuery)}"></div>
            <div class="st-chips">${['all', 'recent'].concat(groups).map((g) => `<button type="button" class="st-chip ${propGroup === g ? 'on' : ''}" data-group="${esc(g)}">${g === 'all' ? 'All' : g === 'recent' ? 'Recent' : esc(g)}</button>`).join('')}</div>
            <div class="st-palette-wrap">${palette || '<div class="st-empty-line">Nothing matches that.</div>'}</div>
            ${placed ? `<div class="st-sec"><div class="st-sec-head"><b><i class="st-dot prop"></i>On this track</b><span>click to select</span></div><div class="st-list">${placed}</div></div>` : ''}`;
    }

    function panelKits() {
        return `<div class="st-head"><h2>Kits</h2><p>Groups of props that go down together. Place one, then move any piece on its own.</p></div>
            <div style="padding:0 12px">${(meta.kits || []).map((k) => `<button type="button" class="st-kit" data-kit="${esc(k.id)}"><i>${svg('kits')}</i><div><b>${esc(k.label)}</b><span>${k.count} props</span></div></button>`).join('') || '<div class="st-empty-line">No kits in the config.</div>'}</div>`;
    }

    function pointName(i, pts) {
        if (i === 0) return draft.type === 'drag' ? 'Lanes' : (draft.start ? 'Start' : 'Grid');
        if (i === pts.length - 1) return draft.type === 'circuit' ? 'Start / finish' : 'Finish';
        return `Checkpoint ${i}`;
    }

    function panelAuto() {
        const pts = path();
        if (!lay) lay = { model: 'prop_mp_barrier_02b', side: 'both', spacing: meta.lay.spacing, offset: meta.lay.offset, turn: meta.lay.turn, from: 1, to: Math.max(1, pts.length - 1) };
        lay.to = Math.min(Math.max(lay.to, 1), Math.max(1, pts.length - 1));
        lay.from = Math.min(lay.from, lay.to);
        const segs = [];
        for (let i = 0; i < pts.length - 1; i++) segs.push(`${pointName(i, pts)} → ${pointName(i + 1, pts)}`);
        const options = propList().map((p) => `<option value="${esc(p.model)}" ${lay.model === p.model ? 'selected' : ''}>${esc(p.group)}: ${esc(p.label)}</option>`).join('');
        return `<div class="st-head"><h2>Auto</h2><p>Let the studio do the boring bits.</p></div>
            <div class="st-sec">
                <div class="st-sec-head"><b><i class="st-dot prop"></i>Line the route</b></div>
                <p>Lays props along the edges of the route, following each gate's width. Great for barriers, cones and tyre walls.</p>
                ${pts.length < 2 ? '<div class="st-empty-line">Lay out the route first.</div>' : `
                <label class="st-field"><span>Prop</span><select class="st-select" data-lay="model">${options}</select></label>
                <label class="st-field"><span>Side</span><div class="st-seg">${['left', 'both', 'right'].map((s) => `<button type="button" data-lay-side="${s}" class="${lay.side === s ? 'on' : ''}">${s[0].toUpperCase() + s.slice(1)}</button>`).join('')}</div></label>
                <div class="st-split3">
                    <label class="st-field"><span>Gap (m)</span><input class="st-input" type="number" step="0.5" data-lay="spacing" value="${lay.spacing}"></label>
                    <label class="st-field"><span>Outside (m)</span><input class="st-input" type="number" step="0.5" data-lay="offset" value="${lay.offset}"></label>
                    <label class="st-field"><span>Turn</span><select class="st-select" data-lay="turn">${[0, 90, 180, 270].map((d) => `<option value="${d}" ${Number(lay.turn) === d ? 'selected' : ''}>${d}°</option>`).join('')}</select></label>
                </div>
                <div class="st-split">
                    <label class="st-field"><span>From</span><select class="st-select" data-lay="from">${segs.map((s, i) => `<option value="${i + 1}" ${lay.from === i + 1 ? 'selected' : ''}>${esc(s.split(' → ')[0])}</option>`).join('')}</select></label>
                    <label class="st-field"><span>To</span><select class="st-select" data-lay="to">${segs.map((s, i) => `<option value="${i + 1}" ${lay.to === i + 1 ? 'selected' : ''}>${esc(s.split(' → ')[1])}</option>`).join('')}</select></label>
                </div>
                <button type="button" class="st-btn go wide" data-act="lay">Lay them</button>`}
            </div>
            <div class="st-sec">
                <div class="st-sec-head"><b><i class="st-dot"></i>Snap to the road</b></div>
                <p>Moves every gate onto the middle of the road under it and turns it to match. Gates far from a road stay put.</p>
                <button type="button" class="st-btn wide" data-act="snapall">Snap every gate</button>
            </div>`;
    }

    function panelPit() {
        const pit = draft.pit || {};
        const boxes = (pit.boxes || []).map((b, i) => li({ group: 'pitBoxes', index: i + 1 }, i + 1, `Box ${i + 1}`, `${Math.round(b.h || 0)}°`)).join('');
        return `<div class="st-head"><h2>Pit lane</h2><p>Cars that cross the way in are held to the speed limit until the way out. Stopping in a box for a few seconds fixes the car.</p></div>
            <div class="st-sec">
                <div class="st-sec-head"><b><i class="st-dot pit"></i>Way in</b><span>${pit.entry ? 'Set' : 'Not set'}</span></div>
                <div class="st-row"><button type="button" class="st-btn sm" data-place="pitEntry">Place with camera</button>${pit.entry ? '<button type="button" class="st-btn sm" data-pick="pitEntry">Select</button>' : ''}</div>
            </div>
            <div class="st-sec">
                <div class="st-sec-head"><b><i class="st-dot pit"></i>Way out</b><span>${pit.exit ? 'Set' : 'Not set'}</span></div>
                <div class="st-row"><button type="button" class="st-btn sm" data-place="pitExit">Place with camera</button>${pit.exit ? '<button type="button" class="st-btn sm" data-pick="pitExit">Select</button>' : ''}</div>
            </div>
            <div class="st-sec">
                <div class="st-sec-head"><b><i class="st-dot pit"></i>Boxes</b><span>${(pit.boxes || []).length} / 8</span></div>
                <div class="st-row"><button type="button" class="st-btn sm" data-place="pitBox">Place with camera</button><button type="button" class="st-btn sm" data-here="pitBox">At my spot</button></div>
                ${boxes ? `<div class="st-list">${boxes}</div>` : ''}
            </div>
            ${draft.pit ? `<div class="st-sec">
                <label class="st-field"><span>Speed limit (km/h)</span><input class="st-input" type="number" min="20" max="160" step="5" data-pit-limit value="${pit.limit || 60}"></label>
                <button type="button" class="st-btn danger wide" data-act="nopit">Remove the pit lane</button>
            </div>` : ''}
            <div class="st-note">Make the start / finish line wide enough to cover the pit lane, or racers who pit will miss the lap.</div>`;
    }

    function coverSrc(key, img) {
        if (!key || !img) return;
        const parts = key.split(':');
        XR.rpc('trackCover', Number(parts[1]), Number(parts[2])).then((r) => {
            if (r && r.ok && r.data) img.style.backgroundImage = `url("${r.data}")`;
        });
    }

    function panelDetails() {
        const need = problems(draft);
        const tags = (meta.tags || []).map((t) => `<button type="button" class="st-chip ${(draft.tags || []).includes(t) ? 'on' : ''}" data-tag="${esc(t)}">${esc(t)}</button>`).join('');
        const checks = [
            ['A name', draft.name && draft.name.length >= 3],
            [draft.type === 'drag' ? 'Two lanes' : 'A grid', draft.type === 'drag' ? (draft.grid || []).length >= 2 : (draft.grid || []).length >= 1],
        ];
        if (draft.type === 'circuit') {
            checks.push(['A start line', !!draft.start]);
            checks.push(['2 or more checkpoints', (draft.checkpoints || []).length >= 2]);
            if (draft.pit) checks.push(['Pit way in and out', !!(draft.pit.entry && draft.pit.exit)]);
        } else {
            checks.push(['A finish line', !!draft.finish]);
        }
        return `<div class="st-head"><h2>Details</h2><p>How your track shows up in the app.</p></div>
            <div class="st-sec">
                <label class="st-field"><span>Description</span><textarea class="st-text" maxlength="160" data-desc placeholder="What racers should know">${esc(draft.description || '')}</textarea></label>
                <div class="st-field"><span>Tags · up to ${meta.maxTags}</span></div>
                <div class="st-chips" style="margin:0">${tags}</div>
            </div>
            <div class="st-sec">
                <div class="st-sec-head"><b>Cover photo</b></div>
                <div class="st-cover" data-cover>${draft.cover ? '' : 'No cover yet'}</div>
                ${meta.covers ? `<button type="button" class="st-btn wide" data-act="cover" ${draft.id ? '' : 'disabled'}>${draft.id ? 'Take a cover photo' : 'Save the track first'}</button>` : '<p style="margin:0">Covers need screenshot-basic on the server.</p>'}
            </div>
            <div class="st-sec">
                ${meta.remix ? `<div class="st-toggle ${draft.noRemix ? '' : 'on'}" data-toggle="remix"><span>Others can remix it</span><i></i></div>` : ''}
                ${meta.staff ? `<div class="st-toggle ${draft.kind === 'official' ? 'on' : ''}" data-toggle="kind"><span>Official track</span><i></i></div>
                    <div class="st-toggle ${draft.verified ? 'on' : ''}" data-toggle="verified"><span>Verified for ranked</span><i></i></div>` : ''}
            </div>
            <div class="st-sec">
                <div class="st-sec-head"><b>Ready to publish</b><span>${need.length ? need.length + ' to go' : 'Good to go'}</span></div>
                <div class="st-check">${checks.map(([label, ok]) => `<div class="${ok ? 'ok' : ''}">${esc(label)}</div>`).join('')}</div>
                <div class="st-row" style="margin-top:12px">
                    <button type="button" class="st-btn ${draft.published ? '' : 'go'} wide" data-act="publish2" ${need.length && !draft.published ? 'disabled' : ''}>${draft.published ? 'Take it back to a draft' : 'Publish it'}</button>
                </div>
                <div class="st-row">${draft.id ? `<button type="button" class="st-btn danger wide" data-act="delete">${armed ? 'Sure? This deletes it for good' : 'Delete track'}</button>` : '<button type="button" class="st-btn danger wide" data-act="discard">Throw this draft away</button>'}</div>
            </div>`;
    }

    function panelTracks() {
        const mine = tracks.length;
        const rows = tracks.map((t) => `<button type="button" class="st-track ${draft && draft.id === t.id ? 'on' : ''}" data-id="${t.id}">
                <div class="thumb" style="display:grid;place-items:center;color:var(--st-faint)">${svg(t.type === 'drag' ? 'auto' : t.type === 'circuit' ? 'tyre' : 'route')}</div>
                <div><b>${esc(t.name)}</b><span>${esc(TYPES[t.type] || t.type)} · ${XR.metres(t.length || 0)} · ${t.props || 0} props</span>
                <div class="st-badges">${t.published ? '<span class="st-pill live">Published</span>' : '<span class="st-pill draft">Draft</span>'}${t.kind === 'official' ? '<span class="st-pill off">Official</span>' : ''}${t.verified ? '<span class="st-pill">Verified</span>' : ''}${t.ready === false ? '<span class="st-pill">Unfinished</span>' : ''}</div></div>
            </button>`).join('');
        return `<div class="st-head"><h2>Your tracks</h2><p>${meta.staff ? 'Every track on the server.' : `${mine} of ${meta.limits.mine} tracks. Drafts count too.`}</p></div>
            <div class="st-new">
                <button type="button" class="st-btn" data-new="sprint">+ Sprint</button>
                <button type="button" class="st-btn" data-new="circuit">+ Circuit</button>
                <button type="button" class="st-btn" data-new="drag">+ Drag</button>
            </div>
            <div style="padding:0 12px 12px">${rows || '<div class="st-empty-line">Nothing yet. Start one above.</div>'}</div>`;
    }

    function drawPanel() {
        if (!draft && tool !== 'tracks') tool = 'tracks';
        if (tool === 'pit' && draft && draft.type !== 'circuit') tool = 'route';
        const body = { route: panelRoute, props: panelProps, kits: panelKits, auto: panelAuto, pit: panelPit, details: panelDetails, tracks: panelTracks }[tool];
        panel.innerHTML = body();
        bindPanel();
    }

    function bindPanel() {
        panel.querySelectorAll('[data-place]').forEach((b) => { b.onclick = () => place(b.dataset.place); });
        panel.querySelectorAll('[data-insert]').forEach((b) => { b.onclick = () => place('checkpoint', { after: Number(b.dataset.insert) }); });
        panel.querySelectorAll('[data-here]').forEach((b) => { b.onclick = () => mutate('builderHere', { what: b.dataset.here }); });
        panel.querySelectorAll('[data-pick]').forEach((b) => { b.onclick = () => { select({ group: b.dataset.pick }); focusOn(el({ group: b.dataset.pick })); }; });
        panel.querySelectorAll('[data-prop]').forEach((b) => {
            b.onclick = () => {
                recent = [b.dataset.prop].concat(recent.filter((m) => m !== b.dataset.prop)).slice(0, 12);
                place('prop', { model: b.dataset.prop });
            };
        });
        panel.querySelectorAll('[data-kit]').forEach((b) => { b.onclick = () => place('kit', { id: b.dataset.kit }); });
        panel.querySelectorAll('[data-group]').forEach((b) => { b.onclick = () => { propGroup = b.dataset.group; drawPanel(); }; });
        const search = panel.querySelector('[data-prop-search]');
        if (search) {
            search.oninput = () => {
                propQuery = search.value;
                const caret = search.selectionStart;
                drawPanel();
                const again = panel.querySelector('[data-prop-search]');
                again.focus();
                again.setSelectionRange(caret, caret);
            };
        }
        panel.querySelectorAll('[data-model]').forEach((row) => {
            row.onclick = () => {
                sel = (draft.props || []).map((p, i) => (p.m === row.dataset.model ? { group: 'props', index: i + 1 } : null)).filter(Boolean);
                render();
            };
        });
        panel.querySelectorAll('[data-new]').forEach((b) => {
            b.onclick = async () => {
                const result = await call('builderNew', { type: b.dataset.new });
                if (result) { sel = []; armed = false; fitNext = true; tool = 'route'; apply(result); }
            };
        });
        panel.querySelectorAll('[data-id]').forEach((b) => {
            b.onclick = async () => {
                const result = await call('builderLoad', { id: Number(b.dataset.id) });
                if (result) { sel = []; armed = false; fitNext = true; tool = 'route'; apply(result); }
            };
        });
        const count = panel.querySelector('[data-grid-count]');
        if (count) count.onchange = () => { gridOpts.count = Number(count.value) || 8; };
        panel.querySelectorAll('[data-lay]').forEach((input) => {
            input.onchange = () => {
                const key = input.dataset.lay;
                lay[key] = key === 'model' ? input.value : Number(input.value);
                if (key === 'from' && lay.from > lay.to) lay.to = lay.from;
                if (key === 'to' && lay.to < lay.from) lay.from = lay.to;
                drawPanel();
            };
        });
        panel.querySelectorAll('[data-lay-side]').forEach((b) => { b.onclick = () => { lay.side = b.dataset.laySide; drawPanel(); }; });
        const limit = panel.querySelector('[data-pit-limit]');
        if (limit) limit.onchange = () => mutate('builderField', { key: 'limit', value: Number(limit.value) }, true);
        const desc = panel.querySelector('[data-desc]');
        if (desc) desc.onchange = () => mutate('builderField', { key: 'description', value: desc.value }, true);
        panel.querySelectorAll('[data-tag]').forEach((b) => {
            b.onclick = () => {
                const tags = (draft.tags || []).slice();
                const at = tags.indexOf(b.dataset.tag);
                if (at >= 0) tags.splice(at, 1);
                else if (tags.length < meta.maxTags) tags.push(b.dataset.tag);
                else return toast(`Up to ${meta.maxTags} tags.`, 'error');
                mutate('builderField', { key: 'tags', value: tags }, true);
            };
        });
        panel.querySelectorAll('[data-toggle]').forEach((t) => {
            t.onclick = () => {
                const key = t.dataset.toggle;
                if (key === 'remix') mutate('builderField', { key: 'noRemix', value: !draft.noRemix }, true);
                if (key === 'kind') mutate('builderField', { key: 'kind', value: draft.kind === 'official' ? 'street' : 'official' }, true);
                if (key === 'verified') mutate('builderField', { key: 'verified', value: !draft.verified }, true);
            };
        });
        const cover = panel.querySelector('[data-cover]');
        if (cover && draft && draft.cover) coverSrc(draft.cover, cover);
        panel.querySelectorAll('[data-act]').forEach((b) => { b.onclick = () => panelAction(b.dataset.act); });
        bindRefs(panel);
    }

    async function panelAction(act) {
        if (act === 'autogrid') return mutate('builderAutoGrid', gridOpts);
        if (act === 'reverse') return mutate('builderReverse', {});
        if (act === 'nopit') return mutate('builderRemove', { group: 'pit' });
        if (act === 'publish2') return save(!draft.published);
        if (act === 'snapall') {
            const result = await mutate('builderSnapRoad', { all: true }, true);
            if (result) toast(result.missed ? `Snapped ${result.snapped}. ${result.missed} were off the road or too far to load, fly closer to them.` : `Snapped ${result.snapped} to the road.`, result.snapped ? 'ok' : 'error');
            return result;
        }
        if (act === 'lay') {
            const result = await mutate('builderAutoLay', lay);
            if (result && result.added !== undefined) toast(result.full ? `Laid ${result.added}. The prop limit is reached.` : `Laid ${result.added} props. They are selected, move or delete them in one go.`, 'ok');
            return result;
        }
        if (act === 'cover') {
            const result = await call('builderCover', {});
            if (result) root.classList.add('hidden');
            return result;
        }
        if (act === 'discard') {
            await call('builderDiscard', {});
            draft = null;
            sel = [];
            tool = 'tracks';
            render();
            return null;
        }
        if (act === 'delete') {
            if (!armed) { armed = true; return drawPanel(); }
            const result = await call('builderDelete', {});
            if (result) {
                tracks = result.tracks || tracks;
                draft = null;
                sel = [];
                armed = false;
                tool = 'tracks';
                toast('Deleted.', 'ok');
                render();
            }
        }
        return null;
    }

    function pad(prefix) {
        const stepButtons = [0.1, 0.5, 1, 5].map((s) => `<button type="button" data-step="${s}" class="${step === s ? 'on' : ''}">${s} m</button>`).join('');
        return `<div class="st-pad">
                <span></span><button type="button" data-nudge="0,1,0" title="North">↑</button><span></span>
                <div class="side" style="grid-row:1"><button type="button" data-nudge="0,0,1" title="Up">Up</button></div>
                <button type="button" data-nudge="-1,0,0" title="West">←</button><button type="button" data-nudge="0,0,0,15" title="Turn left">⟲</button><button type="button" data-nudge="1,0,0" title="East">→</button>
                <div class="side" style="grid-row:2"><button type="button" data-nudge="0,0,-1" title="Down">Down</button></div>
                <span></span><button type="button" data-nudge="0,-1,0" title="South">↓</button><button type="button" data-nudge="0,0,0,-15" title="Turn right">⟳</button>
                <div class="side" style="grid-row:3"><span style="color:var(--st-faint);font-size:11px;align-self:center">${esc(prefix || '')}</span></div>
            </div>
            <div class="st-steps">${stepButtons}</div>`;
    }

    function rangeRow(key, label, min, max, value, stepAttr) {
        return `<label class="st-field"><span>${esc(label)}</span><div class="st-range"><input type="range" min="${min}" max="${max}" step="${stepAttr || 1}" value="${value}" data-set="${key}"><input class="st-input" type="number" min="${min}" max="${max}" step="${stepAttr || 1}" value="${value}" data-set="${key}"></div></label>`;
    }

    function drawInspect() {
        if (!draft) {
            inspect.innerHTML = '<div class="st-insp-empty"><div class="st-head" style="padding:0 0 10px"><h2>Start here</h2></div>Open one of your tracks, or start a new sprint, circuit or drag strip on the left.</div>';
            return;
        }
        const live = sel.filter((r) => el(r));
        if (!live.length) {
            const s = stats();
            const need = problems(draft);
            inspect.innerHTML = `<div class="st-head"><h2>${esc(draft.name || 'Untitled')}</h2><p>${esc(TYPES[draft.type])} · ${draft.published ? 'published' : 'draft'}</p></div>
                <div class="st-sec"><div class="st-kv">
                    <span>Length</span><b>${XR.metres(s.length)}</b>
                    <span>Climb</span><b>${Math.round(s.climb)} m</b>
                    <span>Grid</span><b>${(draft.grid || []).length}</b>
                    <span>Checkpoints</span><b>${(draft.checkpoints || []).length}</b>
                    <span>Alternates</span><b>${(draft.checkpoints || []).filter((g) => g.alt).length}</b>
                    <span>Props</span><b>${(draft.props || []).length}</b>
                    ${draft.pit ? `<span>Pit boxes</span><b>${(draft.pit.boxes || []).length}</b>` : ''}
                </div></div>
                <div class="st-sec"><div class="st-sec-head"><b>${need.length ? 'Still needs' : 'Ready to race'}</b></div>
                    ${need.length ? `<div class="st-check">${need.map((n) => `<div>${esc(n)}</div>`).join('')}</div>` : '<p style="margin:0">Take it for a test drive, then publish it.</p>'}</div>
                <div class="st-sec"><div class="st-sec-head"><b>Shortcuts</b></div><div class="st-kv">
                    <span>Undo / redo</span><b>Ctrl Z / Y</b><span>Delete selection</span><b>Del</b><span>Copy props</span><b>D</b><span>Add to selection</span><b>Shift click</b><span>Fit the map</span><b>F</b>
                </div></div>`;
            return;
        }
        if (live.length > 1) {
            inspect.innerHTML = `<div class="st-head"><h2>${live.length} props</h2><p>Move, turn, copy or mirror them together.</p></div>
                <div class="st-sec">${pad('all of them')}</div>
                <div class="st-sec">
                    <div class="st-row"><button type="button" class="st-btn sm" data-group-rot="-15">Turn group ⟳ 15°</button><button type="button" class="st-btn sm" data-group-rot="15">Turn group ⟲ 15°</button></div>
                    <div class="st-row"><button type="button" class="st-btn sm" data-act="dup">Copy (D)</button><button type="button" class="st-btn sm" data-act="mirror" title="Copies them across the route">Mirror to the other side</button></div>
                    <div class="st-row"><button type="button" class="st-btn sm danger" data-act="delmany">Delete all ${live.length}</button><button type="button" class="st-btn sm" data-act="clear">Clear selection</button></div>
                </div>`;
            bindInspect(live);
            return;
        }
        const ref = live[0];
        const item = el(ref);
        const gate = isGate(ref);
        const slot = ref.group === 'grid';
        const prop = ref.group === 'props';
        const heading = Math.round(((slot ? item.w : item.h) || 0) * 10) / 10;
        const goLabel = meta.staff ? 'Go there' : 'Mark on GPS';
        inspect.innerHTML = `<div class="st-head"><h2>${esc(nameOf(ref))}</h2><p>${prop ? esc(propGroupOf(item.m)) : gate ? `${Math.round(item.w)} m wide gate` : ''}</p></div>
            <div class="st-sec">
                <div class="st-split3">
                    ${['x', 'y', 'z'].map((k) => `<label class="st-field"><span>${k.toUpperCase()}</span><input class="st-input" type="number" step="0.1" value="${Number(item[k]).toFixed(2)}" data-set="${k}"></label>`).join('')}
                </div>
                ${pad()}
            </div>
            <div class="st-sec">
                ${rangeRow('h', 'Heading', 0, 359, heading)}
                ${gate ? rangeRow('w', 'Width (m)', meta.width.min, meta.width.max, Math.round(item.w)) : ''}
                ${prop ? rangeRow('rx', 'Pitch', -89, 89, item.rx || 0) + rangeRow('ry', 'Roll', -89, 89, item.ry || 0) : ''}
                ${prop ? `<div class="st-toggle ${item.g ? 'on' : ''}" data-ground><span>Settle on the ground when it spawns</span><i></i></div>` : ''}
            </div>
            <div class="st-sec">
                <div class="st-row">
                    <button type="button" class="st-btn sm" data-act="world">${svg('world')}Edit in world</button>
                    <button type="button" class="st-btn sm" data-act="goto">${goLabel}</button>
                </div>
                <div class="st-row">
                    ${gate ? '<button type="button" class="st-btn sm" data-act="snap">Snap to road</button>' : ''}
                    ${ref.group === 'checkpoints' ? (item.alt ? '<button type="button" class="st-btn sm" data-act="altpick">Select alternate</button><button type="button" class="st-btn sm" data-act="altdel">Remove alternate</button>' : '<button type="button" class="st-btn sm" data-act="alt" title="A second gate racers can take instead">Add alternate</button>') : ''}
                    ${ref.group === 'alt' ? '<button type="button" class="st-btn sm" data-act="altmain">Select main gate</button>' : ''}
                    ${ref.group === 'checkpoints' || slot ? '<button type="button" class="st-btn sm" data-act="up">Earlier</button><button type="button" class="st-btn sm" data-act="down">Later</button>' : ''}
                    ${prop ? '<button type="button" class="st-btn sm" data-act="dup">Copy (D)</button><button type="button" class="st-btn sm" data-act="mirror">Mirror across</button>' : ''}
                </div>
                <div class="st-row"><button type="button" class="st-btn sm danger" data-act="del">Delete</button></div>
            </div>`;
        bindInspect(live);
    }

    function bindInspect(live) {
        inspect.querySelectorAll('[data-step]').forEach((b) => { b.onclick = () => { step = Number(b.dataset.step); drawInspect(); }; });
        inspect.querySelectorAll('[data-nudge]').forEach((b) => {
            b.onclick = () => {
                const [dx, dy, dz, dh] = b.dataset.nudge.split(',').map(Number);
                mutate('builderNudge', { refs: live, dx: dx * step, dy: dy * step, dz: dz * (step / 2), dh: dh || 0 }, true);
            };
        });
        inspect.querySelectorAll('[data-set]').forEach((input) => {
            const fire = () => mutate('builderSet', { group: live[0].group, index: live[0].index, key: input.dataset.set, value: Number(input.value) }, true);
            input.onchange = fire;
            if (input.type === 'range') {
                input.oninput = () => {
                    const twin = inspect.querySelector(`.st-input[data-set="${input.dataset.set}"]`);
                    if (twin) twin.value = input.value;
                };
            }
        });
        const ground = inspect.querySelector('[data-ground]');
        if (ground) ground.onclick = () => mutate('builderSet', { group: 'props', index: live[0].index, key: 'g', value: !el(live[0]).g }, true);
        inspect.querySelectorAll('[data-group-rot]').forEach((b) => {
            b.onclick = () => mutate('builderRotate', { indexes: live.map((r) => r.index), degrees: Number(b.dataset.groupRot) }, true);
        });
        inspect.querySelectorAll('[data-act]').forEach((b) => { b.onclick = () => inspectAction(b.dataset.act, live); });
    }

    async function inspectAction(act, live) {
        const ref = live[0];
        const item = el(ref);
        const props = live.filter((r) => r.group === 'props').map((r) => r.index);
        if (act === 'clear') return select(null);
        if (act === 'dup') return mutate('builderDuplicate', { indexes: props });
        if (act === 'mirror') return mutate('builderMirror', { indexes: props });
        if (act === 'delmany') { sel = []; return mutate('builderDeleteMany', { indexes: props }); }
        if (act === 'del') {
            sel = [];
            if (ref.group === 'props') return mutate('builderDeleteMany', { indexes: [ref.index] });
            return mutate('builderRemove', { group: ref.group, index: ref.index });
        }
        if (act === 'goto') return window.post('builderGoto', { x: item.x, y: item.y, z: item.z });
        if (act === 'world') return topAction('edit');
        if (act === 'snap') {
            const result = await mutate('builderSnapRoad', { refs: [ref] }, true);
            if (result) toast(result.snapped ? 'Snapped to the road.' : 'No road close enough, or it is too far away to load.', result.snapped ? 'ok' : 'error');
            return result;
        }
        if (act === 'alt') return place('alt', { index: ref.index });
        if (act === 'altdel') return mutate('builderRemove', { group: 'alt', index: ref.index }, true);
        if (act === 'altpick') return select({ group: 'alt', index: ref.index });
        if (act === 'altmain') return select({ group: 'checkpoints', index: ref.index });
        if (act === 'up' || act === 'down') {
            const to = ref.index + (act === 'up' ? -1 : 1);
            const result = await mutate('builderMove', { group: ref.group, index: ref.index, dir: act }, true);
            if (result && to >= 1 && to <= (draft[ref.group] || []).length) { sel = [{ group: ref.group, index: to }]; render(); }
            return result;
        }
        return null;
    }

    function focusOn(p) {
        if (!p || !bmap || view !== 'map') return;
        bmap.map.panTo(bmap.toLatLng(p.x, p.y), { animate: true });
    }

    function drawMap() {
        if (view !== 'map') return;
        if (!bmap) {
            bmap = SatMap.create(mapEl, { ink: '#ffb020' });
            if (!bmap) return;
            bmap.map.on('click', () => { if (sel.length) select(null); });
        }
        bmap.invalidate();
        bmap.clear();
        if (!draft) {
            if (me) bmap.icon(me, '<div class="st-me"></div>', 16, 900);
            if (fitNext) { bmap.fit(me ? [me] : [], 5); fitNext = false; }
            empty.classList.add('hidden');
            return;
        }
        empty.classList.add('hidden');
        const pts = path();
        if (pts.length > 1) {
            bmap.line(pts, { color: '#000', weight: 7, opacity: 0.5 });
            bmap.line(pts, { color: '#ffb020', weight: 3, dashArray: '8 7', opacity: 0.9 });
        }
        const pick = (ref) => (e) => select(ref, e.shiftKey || e.ctrlKey);
        (draft.props || []).forEach((p, i) => {
            const ref = { group: 'props', index: i + 1 };
            const on = isSel(ref);
            bmap.dot(p, { radius: on ? 6 : 4, color: on ? '#fff' : '#2a1140', weight: on ? 2 : 1, fillColor: on ? '#ffb020' : '#c58cff', fillOpacity: 1 }, pick(ref));
        });
        if (draft.pit) {
            ['entry', 'exit'].forEach((key) => {
                const g = draft.pit[key];
                if (!g) return;
                const ref = { group: key === 'entry' ? 'pitEntry' : 'pitExit' };
                bmap.line(SatMap.gateEnds(g), { color: '#ff7a3c', weight: 6 }, pick(ref));
                bmap.icon(g, `<div class="st-mk pit ${isSel(ref) ? 'sel' : ''}">${key === 'entry' ? 'IN' : 'OUT'}</div>`, 24, 550, pick(ref));
            });
            (draft.pit.boxes || []).forEach((b, i) => {
                const ref = { group: 'pitBoxes', index: i + 1 };
                bmap.shape(SatMap.carBox({ x: b.x, y: b.y, w: b.h }), { color: '#ff7a3c', weight: 2, fillColor: '#ff7a3c', fillOpacity: 0.3 }, pick(ref));
                bmap.icon(b, `<div class="st-mk pit ${isSel(ref) ? 'sel' : ''}">P${i + 1}</div>`, 22, 450, pick(ref));
            });
        }
        (draft.grid || []).forEach((s, i) => {
            const ref = { group: 'grid', index: i + 1 };
            bmap.shape(SatMap.carBox(s), { color: '#4ea1ff', weight: 2, fillColor: '#4ea1ff', fillOpacity: 0.35 }, pick(ref));
            bmap.icon(s, `<div class="st-mk blue ${isSel(ref) ? 'sel' : ''}">${i + 1}</div>`, 22, 400, pick(ref));
        });
        (draft.checkpoints || []).forEach((g, i) => {
            const ref = { group: 'checkpoints', index: i + 1 };
            bmap.line(SatMap.gateEnds(g), { color: '#ffb020', weight: 6 }, pick(ref));
            bmap.icon(g, `<div class="st-mk ${isSel(ref) ? 'sel' : ''}">${i + 1}</div>`, 22, 500, pick(ref));
            if (g.alt) {
                const aref = { group: 'alt', index: i + 1 };
                bmap.line([g, g.alt], { color: '#78dcff', weight: 2, dashArray: '3 5', opacity: 0.8 });
                bmap.line(SatMap.gateEnds(g.alt), { color: '#78dcff', weight: 6, dashArray: '6 4' }, pick(aref));
                bmap.icon(g.alt, `<div class="st-mk alt ${isSel(aref) ? 'sel' : ''}">${i + 1}</div>`, 22, 500, pick(aref));
            }
        });
        ['start', 'finish'].forEach((key) => {
            const g = draft[key];
            if (!g) return;
            const ref = { group: key };
            bmap.line(SatMap.gateEnds(g), Object.assign({ color: '#ffffff', weight: 6 }, key === 'finish' ? { dashArray: '4 4' } : {}), pick(ref));
            bmap.icon(g, `<div class="st-mk white ${isSel(ref) ? 'sel' : ''}">${key === 'start' ? 'S' : 'F'}</div>`, 24, 600, pick(ref));
        });
        if (me) bmap.icon(me, '<div class="st-me"></div>', 16, 900);
        if (fitNext) {
            const all = allPoints();
            bmap.fit(all.length ? all : (me ? [me] : []), all.length ? 6.5 : 5.5);
            fitNext = false;
        }
    }

    function allPoints() {
        if (!draft) return [];
        const pit = draft.pit ? [draft.pit.entry, draft.pit.exit].concat(draft.pit.boxes || []) : [];
        const alts = (draft.checkpoints || []).map((g) => g.alt);
        return [].concat(draft.grid || [], draft.checkpoints || [], draft.props || [], [draft.start, draft.finish], pit, alts).filter(Boolean);
    }

    function drawPlan() {
        if (view !== 'plan') return;
        const w = canvas.clientWidth || 900;
        const h = canvas.clientHeight || 600;
        canvas.width = w;
        canvas.height = h;
        const ctx = canvas.getContext('2d');
        ctx.fillStyle = '#0b0d10';
        ctx.fillRect(0, 0, w, h);
        ctx.strokeStyle = 'rgba(255, 255, 255, 0.04)';
        ctx.lineWidth = 1;
        for (let x = 0; x < w; x += 40) { ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, h); ctx.stroke(); }
        for (let y = 0; y < h; y += 40) { ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(w, y); ctx.stroke(); }
        const pts = allPoints();
        if (!pts.length) {
            empty.textContent = draft ? 'Nothing placed yet. Start with the grid.' : 'No track open.';
            empty.classList.remove('hidden');
            return;
        }
        empty.classList.add('hidden');
        let minX = Infinity, maxX = -Infinity, minY = Infinity, maxY = -Infinity;
        pts.forEach((p) => { minX = Math.min(minX, p.x); maxX = Math.max(maxX, p.x); minY = Math.min(minY, p.y); maxY = Math.max(maxY, p.y); });
        const padding = 60;
        const span = Math.max(maxX - minX, maxY - minY, 40);
        const scale = Math.min((w - padding * 2) / Math.max(maxX - minX, span * 0.3), (h - padding * 2) / Math.max(maxY - minY, span * 0.3));
        const ox = (w - (maxX - minX) * scale) / 2;
        const oy = (h - (maxY - minY) * scale) / 2;
        const P = (p) => ({ x: ox + (p.x - minX) * scale, y: h - (oy + (p.y - minY) * scale) });
        const fwd = (hd) => { const r = (hd || 0) * Math.PI / 180; return { x: -Math.sin(r), y: Math.cos(r) }; };
        const route = path();
        if (route.length > 1) {
            ctx.strokeStyle = 'rgba(255, 176, 32, 0.6)';
            ctx.lineWidth = 3;
            ctx.setLineDash([8, 6]);
            ctx.beginPath();
            route.forEach((p, i) => { const c = P(p); if (i === 0) ctx.moveTo(c.x, c.y); else ctx.lineTo(c.x, c.y); });
            ctx.stroke();
            ctx.setLineDash([]);
        }
        const gate = (g, colour, label, dashed, selected) => {
            const c = P(g);
            const f = fwd(g.h);
            const half = (g.w / 2) * scale;
            const rx = f.y, ry = -f.x;
            ctx.lineWidth = selected ? 7 : 5;
            ctx.strokeStyle = selected ? '#ffffff' : colour;
            if (dashed) ctx.setLineDash([5, 5]);
            ctx.beginPath(); ctx.moveTo(c.x - rx * half, c.y + ry * half); ctx.lineTo(c.x + rx * half, c.y - ry * half); ctx.stroke();
            ctx.setLineDash([]);
            if (label) {
                ctx.fillStyle = '#0b0d10';
                ctx.beginPath(); ctx.arc(c.x, c.y, 11, 0, Math.PI * 2); ctx.fill();
                ctx.strokeStyle = colour; ctx.lineWidth = 2; ctx.stroke();
                ctx.fillStyle = '#fff';
                ctx.font = '700 10px Segoe UI, sans-serif';
                ctx.textAlign = 'center';
                ctx.textBaseline = 'middle';
                ctx.fillText(label, c.x, c.y + 1);
            }
        };
        (draft.checkpoints || []).forEach((g, i) => {
            gate(g, '#ffb020', String(i + 1), false, isSel({ group: 'checkpoints', index: i + 1 }));
            if (g.alt) gate(g.alt, '#78dcff', String(i + 1), true, isSel({ group: 'alt', index: i + 1 }));
        });
        if (draft.start) gate(draft.start, '#ffffff', 'S', false, isSel({ group: 'start' }));
        if (draft.finish) gate(draft.finish, '#e8e8e8', 'F', true, isSel({ group: 'finish' }));
        if (draft.pit) ['entry', 'exit'].forEach((k) => { if (draft.pit[k]) gate(draft.pit[k], '#ff7a3c', k === 'entry' ? 'IN' : 'OUT', false, false); });
        (draft.grid || []).forEach((s, i) => {
            const c = P(s);
            ctx.save();
            ctx.translate(c.x, c.y);
            ctx.rotate(-(s.w || 0) * Math.PI / 180);
            const cw = Math.max(6, 2.1 * scale), cl = Math.max(10, 4.6 * scale);
            ctx.fillStyle = 'rgba(78, 161, 255, 0.35)';
            ctx.strokeStyle = isSel({ group: 'grid', index: i + 1 }) ? '#fff' : '#4ea1ff';
            ctx.lineWidth = 2;
            ctx.fillRect(-cw / 2, -cl / 2, cw, cl);
            ctx.strokeRect(-cw / 2, -cl / 2, cw, cl);
            ctx.restore();
        });
        (draft.props || []).forEach((p, i) => {
            const c = P(p);
            ctx.fillStyle = isSel({ group: 'props', index: i + 1 }) ? '#ffb020' : '#c58cff';
            ctx.beginPath(); ctx.arc(c.x, c.y, 3.5, 0, Math.PI * 2); ctx.fill();
        });
        const metres = [10, 25, 50, 100, 250, 500, 1000].find((m) => m * scale > 70) || 1000;
        ctx.strokeStyle = '#d6e2ef';
        ctx.fillStyle = '#d6e2ef';
        ctx.lineWidth = 2;
        ctx.beginPath(); ctx.moveTo(24, h - 24); ctx.lineTo(24 + metres * scale, h - 24); ctx.stroke();
        ctx.font = '700 11px Segoe UI, sans-serif';
        ctx.textAlign = 'left';
        ctx.fillText(`${metres} m`, 30 + metres * scale, h - 20);
    }

    function drawProfile() {
        if (!draft) { profileEl.innerHTML = ''; return; }
        const s = stats();
        const prof = s.profile;
        let chart = '<div style="padding-top:30px;color:var(--st-faint);font-size:12px">The climb shows up once the route has two points.</div>';
        if (prof.length > 1) {
            const W = 1000, H = 90;
            const zs = prof.map((p) => p.z);
            const lo = Math.min(...zs), hi = Math.max(...zs);
            const range = Math.max(hi - lo, 4);
            const X = (d) => (d / Math.max(s.length, 1)) * W;
            const Y = (z) => H - 8 - ((z - lo) / range) * (H - 22);
            const line = prof.map((p) => `${X(p.d).toFixed(1)},${Y(p.z).toFixed(1)}`).join(' ');
            const ticks = prof.map((p, i) => `<line x1="${X(p.d).toFixed(1)}" x2="${X(p.d).toFixed(1)}" y1="${Y(p.z).toFixed(1)}" y2="${H}" stroke="rgba(255,255,255,0.08)"/><circle cx="${X(p.d).toFixed(1)}" cy="${Y(p.z).toFixed(1)}" r="3" fill="${i === 0 || i === prof.length - 1 ? '#fff' : '#ffb020'}"/>`).join('');
            chart = `<svg viewBox="0 0 ${W} ${H}" preserveAspectRatio="none">
                <defs><linearGradient id="st-elev-fill" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="rgba(255,176,32,0.35)"/><stop offset="1" stop-color="rgba(255,176,32,0)"/></linearGradient></defs>
                <polygon points="0,${H} ${line} ${W},${H}" fill="url(#st-elev-fill)"/>
                <polyline points="${line}" fill="none" stroke="#ffb020" stroke-width="2" vector-effect="non-scaling-stroke"/>
                ${ticks}
            </svg>`;
            chart = `<div class="st-elev-head"><span>Elevation</span><span>${Math.round(lo)} m – ${Math.round(hi)} m</span></div>${chart}`;
        }
        const lap = s.length / 32;
        profileEl.innerHTML = `<div class="st-elev">${chart}</div>
            <div class="st-stats">
                <div><b>${XR.metres(s.length)}</b><span>${draft.type === 'circuit' ? 'Lap' : 'Length'}</span></div>
                <div><b>${s.length > 0 ? XR.time(lap * 1000 * s.laps).replace(/\.\d+$/, '') : '-'}</b><span>About</span></div>
                <div><b>${Math.round(s.climb) > 0 ? '+' : ''}${Math.round(s.climb)} m</b><span>Climb</span></div>
                <div><b>${Math.round(s.drop) > 0 ? '-' : ''}${Math.round(s.drop)} m</b><span>Drop</span></div>
            </div>`;
    }

    function drawProblems() {
        if (!draft) { problemsBox.innerHTML = ''; return; }
        const list = problems(draft);
        problemsBox.innerHTML = list.length
            ? list.slice(0, 3).map((p) => `<span>Needs: ${esc(p)}</span>`).join('')
            : '<span class="ok">Ready to race. Try a test drive.</span>';
    }

    function render() {
        drawTop();
        drawRail();
        drawPanel();
        drawInspect();
        drawMap();
        drawPlan();
        drawProfile();
        drawProblems();
    }

    document.querySelectorAll('#st-view [data-view]').forEach((b) => {
        b.onclick = () => {
            view = b.dataset.view;
            document.querySelectorAll('#st-view [data-view]').forEach((x) => x.classList.toggle('on', x === b));
            wrap.classList.toggle('plan', view === 'plan');
            if (view === 'map') { fitNext = true; drawMap(); } else { drawPlan(); }
        };
    });
    $('st-fit').onclick = () => { fitNext = true; drawMap(); drawPlan(); };
    $('st-me').onclick = () => { if (bmap && me) bmap.map.setView(bmap.toLatLng(me.x, me.y), 6, { animate: true }); };

    function cropCover(src) {
        return new Promise((resolve) => {
            const img = new Image();
            img.onload = () => {
                let sw = img.width;
                let sh = Math.round(sw * 9 / 16);
                if (sh > img.height) { sh = img.height; sw = Math.round(sh * 16 / 9); }
                const sx = Math.round((img.width - sw) / 2);
                const sy = Math.round((img.height - sh) / 2);
                const out = document.createElement('canvas');
                out.width = 640;
                out.height = 360;
                out.getContext('2d').drawImage(img, sx, sy, sw, sh, 0, 0, 640, 360);
                let q = 0.85;
                let data = out.toDataURL('image/jpeg', q);
                while (data.length > 80000 && q > 0.35) { q -= 0.1; data = out.toDataURL('image/jpeg', q); }
                resolve(data.length <= 88000 ? data : null);
            };
            img.onerror = () => resolve(null);
            img.src = src;
        });
    }

    XR.on('builder:cover', async (data) => {
        const shot = await cropCover(data.image);
        if (!shot) return toast('That photo did not work. Try again.', 'error');
        modal.innerHTML = `<div class="st-dialog"><h3>Cover photo</h3><p>This is what people see on your track's card in the app.</p><img src="${shot}" alt="">
            <div class="st-row"><button type="button" class="st-btn" data-m="cancel">Cancel</button><button type="button" class="st-btn" data-m="again">Retake</button><button type="button" class="st-btn go" data-m="use">Use it</button></div></div>`;
        modal.classList.remove('hidden');
        modal.querySelector('[data-m="cancel"]').onclick = () => modal.classList.add('hidden');
        modal.querySelector('[data-m="again"]').onclick = async () => {
            modal.classList.add('hidden');
            const result = await call('builderCover', {});
            if (result) root.classList.add('hidden');
        };
        modal.querySelector('[data-m="use"]').onclick = async () => {
            const result = await call('builderCoverSave', { image: shot });
            modal.classList.add('hidden');
            if (result) {
                draft.cover = result.cover;
                toast('Cover saved.', 'ok');
                drawPanel();
            }
        };
        return null;
    });

    document.addEventListener('keydown', (e) => {
        if (root.classList.contains('hidden') || !draft) return;
        const tag = (e.target && e.target.tagName) || '';
        if (tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT') return;
        const key = e.key.toLowerCase();
        if (e.ctrlKey && key === 'z' && !e.shiftKey) { e.preventDefault(); topAction('undo'); }
        else if (e.ctrlKey && (key === 'y' || (key === 'z' && e.shiftKey))) { e.preventDefault(); topAction('redo'); }
        else if (key === 'delete' && sel.length) {
            const props = sel.filter((r) => r.group === 'props').map((r) => r.index);
            if (props.length === sel.length) { sel = []; mutate('builderDeleteMany', { indexes: props }); } else if (sel.length === 1) inspectAction('del', sel);
        } else if (key === 'd' && sel.length && sel.every((r) => r.group === 'props')) {
            mutate('builderDuplicate', { indexes: sel.map((r) => r.index) });
        } else if (key === 'f') {
            fitNext = true;
            drawMap();
        }
    });

    XR.on('builder:open', (data) => {
        tracks = data.tracks || [];
        draft = data.draft || null;
        meta = Object.assign(meta, data.meta || {});
        me = data.me || me;
        undoN = data.undo || 0;
        redoN = data.redo || 0;
        armed = false;
        sel = sel.filter((r) => el(r));
        if (!draft) tool = 'tracks';
        else if (tool === 'tracks') tool = 'route';
        const key = draft ? String(draft.id || 'new') + draft.type : null;
        if (key !== shown) fitNext = true;
        shown = key;
        modal.classList.add('hidden');
        root.classList.remove('hidden');
        render();
        if (data.message) toast(data.message, 'error');
    });

    XR.on('builder:close', () => {
        root.classList.add('hidden');
        modal.classList.add('hidden');
    });
})();
