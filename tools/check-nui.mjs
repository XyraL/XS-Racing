// Every callback the page posts has a RegisterNUICallback on the client, every
// laptop rpc is on the client's RPC list and has a server Serve, and every
// message the client sends is handled by an XR.on in the page.
//
//   node tools/check-nui.mjs
import { readFileSync, readdirSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const read = (rel) => readFileSync(path.join(ROOT, rel), 'utf8');
const list = (dir, ext) => readdirSync(path.join(ROOT, dir)).filter((n) => n.endsWith(ext)).map((n) => `${dir}/${n}`);

const js = list('html/js', '.js').filter((f) => !f.endsWith('mock.js'));
const client = list('client', '.lua');
const server = list('server', '.lua');

const posted = new Map();
const rpcs = new Map();
const handled = new Set();
for (const file of js) {
    const src = read(file);
    for (const m of src.matchAll(/window\.post\(\s*['"`](\w+)['"`]/g)) posted.set(m[1], file);
    if (file.endsWith('builder.js')) for (const m of src.matchAll(/\bcall\(\s*['"`](\w+)['"`]/g)) posted.set(m[1], file);
    if (file.endsWith('laptop.js')) for (const m of src.matchAll(/\b(?:act|load|rpc)\(\s*['"`](\w+)['"`]/g)) rpcs.set(m[1], file);
    for (const m of src.matchAll(/XR\.on\(\s*['"`]([\w:]+)['"`]/g)) handled.add(m[1]);
}

const registered = new Map();
const whitelist = new Set();
const sent = [];
const apps = [];
for (const file of client) {
    const src = read(file);
    for (const m of src.matchAll(/RegisterNUICallback\(\s*['"](\w+)['"]/g)) {
        if (registered.has(m[1])) {
            console.error(`check-nui — ${m[1]} registered twice (${registered.get(m[1])} and ${file})`);
            process.exit(1);
        }
        registered.set(m[1], file);
    }
    const rpc = src.match(/local RPC = \{([\s\S]*?)\n\}/);
    if (rpc) for (const m of rpc[1].matchAll(/(\w+)\s*=\s*true/g)) whitelist.add(m[1]);
    for (const m of src.matchAll(/UI\.Send\(\s*['"]([\w:]+)['"]/g)) sent.push({ action: m[1], file });
    for (const m of src.matchAll(/UI\.Show\(\s*['"](\w+)['"]/g)) apps.push({ app: m[1], file });
}

const served = new Set();
for (const file of server) {
    for (const m of read(file).matchAll(/Serve\(\s*['"](\w+)['"]/g)) served.add(m[1]);
}

const problems = [];
for (const [name, file] of posted) if (!registered.has(name)) problems.push(`${file} posts ${name}, which no client file registers`);
for (const [name, file] of rpcs) {
    if (!whitelist.has(name)) problems.push(`${file} calls rpc ${name}, which client/main.lua does not pass on`);
    if (!served.has(name)) problems.push(`${file} calls rpc ${name}, which no server file serves`);
}
for (const name of whitelist) if (!served.has(name)) problems.push(`client RPC list has ${name}, which no server file serves`);
for (const { action, file } of sent) if (!handled.has(action)) problems.push(`${file} sends ${action}, which the page never handles`);
for (const { app, file } of apps) {
    for (const suffix of ['open', 'close']) {
        if (!handled.has(`${app}:${suffix}`)) problems.push(`${file} shows ${app}, but the page has no ${app}:${suffix}`);
    }
}

if (problems.length) {
    console.error(`check-nui — ${problems.length} problem(s)`);
    for (const p of problems) console.error(`  ${p}`);
    process.exit(1);
}
const unused = [...registered.keys()].filter((n) => !posted.has(n) && n !== 'rpc');
const unusedRpc = [...whitelist].filter((n) => !rpcs.has(n));
console.log(`check-nui ok — ${posted.size} callbacks, ${rpcs.size} laptop calls, ${sent.length + apps.length * 2} messages${unused.length ? `, registered but never posted: ${unused.join(' ')}` : ''}${unusedRpc.length ? `, passed on but never called: ${unusedRpc.join(' ')}` : ''}`);
