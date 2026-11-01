window.resourceName = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'XS-Racing';

window.post = window.post || ((name, data = {}) =>
    fetch(`https://${window.resourceName}/${name}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify(data),
    }).then((r) => r.json()).catch(() => null));

window.XR = (() => {
    const handlers = {};

    const esc = (v) => String(v == null ? '' : v).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
    const money = (v) => {
        const n = Math.round(Number(v) || 0);
        return (n < 0 ? '-$' : '$') + Math.abs(n).toString().replace(/\B(?=(\d{3})+(?!\d))/g, ',');
    };
    const pad = (n, w) => String(n).padStart(w, '0');

    function time(ms) {
        if (ms == null || isNaN(ms)) return '--:--.---';
        ms = Math.max(0, Math.floor(ms));
        return `${Math.floor(ms / 60000)}:${pad(Math.floor((ms % 60000) / 1000), 2)}.${pad(ms % 1000, 3)}`;
    }

    function secs(ms, places = 3) {
        if (ms == null || isNaN(ms)) return '-';
        return (ms / 1000).toFixed(places);
    }

    function delta(ms) {
        if (ms == null || isNaN(ms)) return '';
        return `${ms >= 0 ? '+' : '-'}${(Math.abs(ms) / 1000).toFixed(2)}`;
    }

    function until(seconds) {
        seconds = Math.max(0, Math.floor(seconds || 0));
        const d = Math.floor(seconds / 86400);
        const h = Math.floor((seconds % 86400) / 3600);
        const m = Math.floor((seconds % 3600) / 60);
        const s = seconds % 60;
        if (d > 0) return `${d}d ${h}h`;
        if (h > 0) return `${h}h ${pad(m, 2)}m`;
        return `${m}:${pad(s, 2)}`;
    }

    const metres = (m) => (m >= 1000 ? `${(m / 1000).toFixed(1)} km` : `${Math.round(m || 0)} m`);
    const speed = (ms, units) => (units === 'kmh' ? `${(ms * 3.6).toFixed(1)} km/h` : `${(ms * 2.23694).toFixed(1)} mph`);
    const plural = (n, one, many) => `${n} ${n === 1 ? one : (many || one + 's')}`;
    const place = (n) => {
        const s = ['th', 'st', 'nd', 'rd'];
        const v = n % 100;
        return n + (s[(v - 20) % 10] || s[v] || s[0]);
    };
    const tilt = (seed) => {
        const x = Math.sin((Number(seed) || 1) * 12.9898) * 43758.5453;
        return ((x - Math.floor(x)) * 5 - 2.5).toFixed(2);
    };
    const rank = (label, index) => `<span class="rk r${index || 1}">${esc(label || 'Rookie')}</span>`;
    const tag = (t, colour) => (t ? `<span class="tag" style="background:${esc(colour || '#e6edf3')}">${esc(t)}</span>` : '');

    function on(action, fn) {
        (handlers[action] = handlers[action] || []).push(fn);
    }

    function dispatch(action, data) {
        (handlers[action] || []).forEach((fn) => {
            try { fn(data || {}); } catch (err) { console.error(`[XS-Racing] ${action}`, err); }
        });
    }

    window.addEventListener('message', (event) => {
        const msg = event.data;
        if (!msg || !msg.action) return;
        dispatch(msg.action, msg.data);
    });

    function fit() {
        const s = Math.max(0.5, Math.min(window.innerWidth / 1600, window.innerHeight / 900));
        document.documentElement.style.setProperty('--s', String(s));
    }
    window.addEventListener('resize', fit);
    fit();

    function toast(box, text, kind) {
        if (!box || !text) return;
        const el = document.createElement('div');
        el.className = `xr-toast ${kind === 'error' ? 't-err' : kind === 'ok' ? 't-ok' : ''}`;
        el.textContent = text;
        box.appendChild(el);
        setTimeout(() => el.classList.add('out'), 3200);
        setTimeout(() => el.remove(), 3700);
    }

    const rpc = (name, ...args) => window.post('rpc', { name, args });

    const photoCache = new Map();

    function photoSrc(key) {
        if (!key) return Promise.resolve(null);
        if (key.startsWith('https://')) return Promise.resolve(key);
        if (!key.startsWith('snap:')) return Promise.resolve(null);
        if (!photoCache.has(key)) {
            const cut = key.lastIndexOf(':');
            const alias = key.slice(5, cut);
            photoCache.set(key, rpc('photo', alias, Number(key.slice(cut + 1))).then((r) => (r && r.ok && r.data) || null).catch(() => null));
        }
        return photoCache.get(key);
    }

    function initials(alias) {
        return String(alias || '').replace(/[^A-Za-z0-9]/g, '').slice(0, 2).toUpperCase() || '?';
    }

    const shown = new Map();

    function avatar(photo, alias, size, accent) {
        const src = photo ? shown.get(photo) : null;
        const style = [accent ? `--ac:${esc(accent)}` : '', src ? `background-image:url(&quot;${esc(src)}&quot;)` : ''].filter(Boolean).join(';');
        return `<span class="av ${size || ''}${src ? ' has' : ''}" data-photo="${esc(photo || '')}"${src ? ` data-done="${esc(photo)}"` : ''}${style ? ` style="${style}"` : ''}><b>${esc(initials(alias))}</b></span>`;
    }

    function photos(scope) {
        (scope || document).querySelectorAll('.av[data-photo]').forEach((el) => {
            const key = el.dataset.photo;
            if (!key || el.dataset.done === key) return;
            el.dataset.done = key;
            photoSrc(key).then((src) => {
                if (!src || el.dataset.photo !== key) return;
                const img = new Image();
                img.onload = () => {
                    shown.set(key, src);
                    el.style.backgroundImage = `url("${src}")`;
                    el.classList.add('has');
                };
                img.src = src;
            });
        });
    }

    function closeApp(app) {
        dispatch(`${app}:close`, {});
        window.post('close');
    }

    document.addEventListener('keydown', (e) => {
        if (e.key !== 'Escape') return;
        if (!document.getElementById('laptop').classList.contains('hidden')) closeApp('laptop');
        else if (!document.getElementById('builder').classList.contains('hidden')) closeApp('builder');
        else if (!document.getElementById('hub').classList.contains('hidden')) closeApp('hub');
    });

    return { esc, money, time, secs, delta, until, metres, speed, plural, place, tilt, rank, tag, on, dispatch, toast, rpc, closeApp, avatar, photos };
})();
