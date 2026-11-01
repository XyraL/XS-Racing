XR.sketch = (canvas, points, opts = {}) => {
    if (!canvas || !points) return;
    const list = points.map((p) => (Array.isArray(p) ? { x: p[0], y: p[1] } : p)).filter((p) => p && p.x != null);
    const w = canvas.clientWidth || canvas.width;
    const h = canvas.clientHeight || canvas.height;
    canvas.width = w * 2;
    canvas.height = h * 2;
    const ctx = canvas.getContext('2d');
    ctx.scale(2, 2);
    ctx.clearRect(0, 0, w, h);
    if (list.length < 2) return;

    let minX = Infinity, maxX = -Infinity, minY = Infinity, maxY = -Infinity;
    list.forEach((p) => {
        minX = Math.min(minX, p.x); maxX = Math.max(maxX, p.x);
        minY = Math.min(minY, p.y); maxY = Math.max(maxY, p.y);
    });
    const pad = opts.pad || 12;
    const span = Math.max(maxX - minX, maxY - minY, 1);
    const scale = Math.min((w - pad * 2) / Math.max(maxX - minX, span * 0.25), (h - pad * 2) / Math.max(maxY - minY, span * 0.25));
    const ox = (w - (maxX - minX) * scale) / 2;
    const oy = (h - (maxY - minY) * scale) / 2;
    const pts = list.map((p) => ({ x: ox + (p.x - minX) * scale, y: h - (oy + (p.y - minY) * scale) }));

    let seed = Math.abs(Math.floor(list[0].x * 7 + list[0].y * 13)) % 9973 + 1;
    const rand = () => {
        seed = (seed * 16807) % 2147483647;
        return (seed / 2147483647) - 0.5;
    };
    const ink = opts.ink || '#151515';
    ctx.lineCap = 'round';
    ctx.lineJoin = 'round';
    ctx.strokeStyle = ink;
    for (let pass = 0; pass < 2; pass++) {
        ctx.globalAlpha = pass === 0 ? 0.9 : 0.55;
        ctx.lineWidth = pass === 0 ? (opts.width || 3.2) : (opts.width || 3.2) * 0.6;
        ctx.beginPath();
        pts.forEach((p, i) => {
            const jx = p.x + rand() * 1.6;
            const jy = p.y + rand() * 1.6;
            if (i === 0) ctx.moveTo(jx, jy); else ctx.lineTo(jx, jy);
        });
        ctx.stroke();
    }
    ctx.globalAlpha = 1;
    const first = pts[0];
    ctx.fillStyle = opts.start || ink;
    ctx.beginPath();
    ctx.arc(first.x, first.y, 4.5, 0, Math.PI * 2);
    ctx.fill();
    if (!opts.loop) {
        const last = pts[pts.length - 1];
        const s = 4;
        for (let i = 0; i < 2; i++) {
            for (let j = 0; j < 2; j++) {
                ctx.fillStyle = (i + j) % 2 === 0 ? ink : (opts.paper || '#eceae1');
                ctx.fillRect(last.x - s + i * s, last.y - s + j * s, s, s);
            }
        }
        ctx.strokeStyle = ink;
        ctx.lineWidth = 1;
        ctx.strokeRect(last.x - s, last.y - s, s * 2, s * 2);
    }
};
