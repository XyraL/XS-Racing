const SatMap = (() => {
    const MAP = {
        imageW: 4096,
        imageH: 6144,
        tileSize: 512,
        nativeZoom: 4,
        maxZoom: 7,
        world: { minX: -4140, maxX: 4860, minY: -5100, maxY: 8400 },
    };

    function pathOf(geo) {
        const out = [];
        const add = (p) => { if (p && p.x != null) out.push(p); };
        if (!geo) return out;
        const grid = geo.grid || [];
        if (geo.type === 'drag') {
            add(grid[0]);
            add(geo.finish);
            return out;
        }
        add(geo.start || grid[0]);
        (geo.checkpoints || []).forEach(add);
        add(geo.type === 'circuit' ? geo.start : geo.finish);
        return out;
    }

    function pixel(x, y) {
        const W = MAP.world;
        return {
            x: ((x - W.minX) / (W.maxX - W.minX)) * MAP.imageW,
            y: ((W.maxY - y) / (W.maxY - W.minY)) * MAP.imageH,
        };
    }

    function gateEnds(g) {
        const r = (g.h || 0) * Math.PI / 180;
        const fx = -Math.sin(r), fy = Math.cos(r);
        const half = (g.w || 12) / 2;
        return [{ x: g.x - fy * half, y: g.y + fx * half }, { x: g.x + fy * half, y: g.y - fx * half }];
    }

    function carBox(s) {
        const r = (s.w || 0) * Math.PI / 180;
        const fx = -Math.sin(r), fy = Math.cos(r);
        const rx = fy, ry = -fx;
        const hl = 2.4, hw = 1.05;
        return [[hl, hw], [hl, -hw], [-hl, -hw], [-hl, hw]].map(([a, b]) => ({ x: s.x + fx * a + rx * b, y: s.y + fy * a + ry * b }));
    }

    function thumb(el, points, opts = {}) {
        if (!el) return;
        const list = (points || []).map((p) => (Array.isArray(p) ? { x: p[0], y: p[1] } : p)).filter((p) => p && p.x != null);
        const w = el.clientWidth || 150;
        const h = el.clientHeight || 100;
        el.innerHTML = '';
        if (!list.length) return;
        const px = list.map((p) => pixel(p.x, p.y));
        let minX = Infinity, maxX = -Infinity, minY = Infinity, maxY = -Infinity;
        px.forEach((p) => { minX = Math.min(minX, p.x); maxX = Math.max(maxX, p.x); minY = Math.min(minY, p.y); maxY = Math.max(maxY, p.y); });
        let zoom = MAP.nativeZoom;
        while (zoom > 1 && ((maxX - minX) * 2 ** (zoom - 4) > w * 0.78 || (maxY - minY) * 2 ** (zoom - 4) > h * 0.78)) zoom -= 1;
        const scale = 2 ** (zoom - 4);
        const cx = ((minX + maxX) / 2) * scale;
        const cy = ((minY + maxY) / 2) * scale;
        const ox = cx - w / 2;
        const oy = cy - h / 2;
        const cols = (MAP.imageW * scale) / MAP.tileSize;
        const rows = (MAP.imageH * scale) / MAP.tileSize;
        let html = '';
        for (let tx = Math.floor(ox / 512); tx <= Math.floor((ox + w) / 512); tx++) {
            for (let ty = Math.floor(oy / 512); ty <= Math.floor((oy + h) / 512); ty++) {
                if (tx < 0 || ty < 0 || tx >= cols || ty >= rows) continue;
                html += `<img src="${window.SATMAP_BASE || ''}assets/maps/tiles/${zoom}_${tx}_${ty}.webp" style="position:absolute;left:${tx * 512 - ox}px;top:${ty * 512 - oy}px;width:512px;height:512px" alt="">`;
            }
        }
        const line = px.map((p) => `${(p.x * scale - ox).toFixed(1)},${(p.y * scale - oy).toFixed(1)}`).join(' ');
        const first = px[0];
        const last = px[px.length - 1];
        html += `<svg class="thumb-ink" viewBox="0 0 ${w} ${h}" style="position:absolute;inset:0;width:100%;height:100%">
            <polyline points="${line}" fill="none" stroke="rgba(0,0,0,0.7)" stroke-width="5" stroke-linejoin="round" stroke-linecap="round"/>
            <polyline points="${line}" fill="none" stroke="${opts.ink || '#b6ff3b'}" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round"/>
            <circle cx="${(first.x * scale - ox).toFixed(1)}" cy="${(first.y * scale - oy).toFixed(1)}" r="3.5" fill="#fff"/>
            ${opts.loop ? '' : `<rect x="${(last.x * scale - ox - 3.5).toFixed(1)}" y="${(last.y * scale - oy - 3.5).toFixed(1)}" width="7" height="7" fill="#fff" stroke="#000"/>`}
        </svg>`;
        el.innerHTML = html;
    }

    function create(el, opts = {}) {
        if (typeof L === 'undefined') {
            el.innerHTML = '<div class="map-missing">The map library is missing from html/vendor/leaflet.</div>';
            return null;
        }
        const map = L.map(el, {
            crs: L.CRS.Simple,
            minZoom: 1,
            maxZoom: MAP.maxZoom,
            zoomControl: false,
            attributionControl: false,
            zoomSnap: 0.25,
            wheelPxPerZoomLevel: 90,
        });
        const sw = map.unproject([0, MAP.imageH], MAP.nativeZoom);
        const ne = map.unproject([MAP.imageW, 0], MAP.nativeZoom);
        const bounds = new L.LatLngBounds(sw, ne);
        L.tileLayer(`${window.SATMAP_BASE || ''}assets/maps/tiles/{z}_{x}_{y}.webp`, {
            tileSize: MAP.tileSize,
            minZoom: 0,
            maxZoom: MAP.maxZoom,
            maxNativeZoom: MAP.nativeZoom,
            noWrap: true,
            bounds,
        }).addTo(map);
        map.setMaxBounds(bounds.pad(0.1));
        map.fitBounds(bounds);
        const layer = L.layerGroup().addTo(map);
        const ink = opts.ink || '#b6ff3b';

        function toLatLng(x, y) {
            const p = pixel(x, y);
            return map.unproject([p.x, p.y], MAP.nativeZoom);
        }

        function clickable(item, onClick) {
            if (onClick) {
                item.on('click', (e) => {
                    L.DomEvent.stopPropagation(e);
                    onClick(e.originalEvent || {});
                });
            }
            return item.addTo(layer);
        }

        function icon(p, html, size, z, onClick) {
            const m = L.marker(toLatLng(p.x, p.y), {
                icon: L.divIcon({ className: '', html, iconSize: [size, size], iconAnchor: [size / 2, size / 2] }),
                keyboard: false,
                interactive: !!onClick,
                zIndexOffset: z || 0,
            });
            return clickable(m, onClick);
        }

        function line(points, style, onClick) {
            return clickable(L.polyline(points.map((p) => toLatLng(p.x, p.y)), Object.assign({ interactive: !!onClick, lineCap: 'round', lineJoin: 'round' }, style)), onClick);
        }

        function shape(points, style, onClick) {
            return clickable(L.polygon(points.map((p) => toLatLng(p.x, p.y)), Object.assign({ interactive: !!onClick }, style)), onClick);
        }

        function dot(p, style, onClick) {
            return clickable(L.circleMarker(toLatLng(p.x, p.y), Object.assign({ interactive: !!onClick, radius: 4 }, style)), onClick);
        }

        function fit(points, maxZoom = 5.6) {
            const list = (points || []).filter(Boolean);
            if (!list.length) {
                map.fitBounds(bounds);
                return;
            }
            if (list.length === 1) {
                map.setView(toLatLng(list[0].x, list[0].y), maxZoom, { animate: false });
                return;
            }
            map.fitBounds(L.latLngBounds(list.map((p) => toLatLng(p.x, p.y))).pad(0.25), { maxZoom, animate: false });
        }

        function route(geo) {
            layer.clearLayers();
            const path = pathOf(geo);
            if (path.length >= 2) {
                line(path, { className: 'route-under', color: '#000', weight: 10 });
                line(path, { className: 'route-ink', color: ink, weight: 4 });
            }
            (geo && geo.grid || []).forEach((s) => icon(s, '<div class="mk-grid"></div>', 14, 100));
            (geo && geo.checkpoints || []).forEach((g, i) => icon(g, `<div class="mk-num">${i + 1}</div>`, 26, 200));
            const start = geo && (geo.start || (geo.grid || [])[0]);
            if (start && geo.type !== 'drag') icon(start, '<div class="mk-start">S</div>', 30, 300);
            const finish = geo && (geo.type === 'circuit' ? null : geo.finish);
            if (finish) icon(finish, '<div class="mk-finish"></div>', 30, 300);
            fit(path);
        }

        let gone = false;
        const resize = () => { if (!gone && map._loaded) map.invalidateSize(); };
        setTimeout(resize, 60);
        return {
            map, route, fit, icon, line, shape, dot, gateEnds, carBox, toLatLng,
            clear: () => layer.clearLayers(),
            remove: () => { gone = true; map.remove(); },
            invalidate: resize,
        };
    }

    return { create, pathOf, thumb, gateEnds, carBox };
})();
