// FiveM's NUI runs Chromium 103. Anything newer is silently dropped there while
// it still looks fine in a desktop browser, so scan the page for it.
//
//   node tools/check-cef.mjs
import { readFileSync, readdirSync, statSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', 'html');

const CSS = [
    [/color-mix\(/, 'color-mix() needs 111'],
    [/:has\(/, ':has() needs 105'],
    [/@container\b|container-type\s*:/, 'container queries need 105'],
    [/\b\d*\.?\d+(dvh|svh|lvh|dvw|svw|lvw)\b/, 'dynamic viewport units need 108'],
    [/\boklch\(|\boklab\(/, 'oklch/oklab need 111'],
    [/light-dark\(/, 'light-dark() needs 123'],
    [/@starting-style/, '@starting-style needs 117'],
    [/text-wrap\s*:\s*(balance|pretty)/, 'text-wrap balance needs 114'],
    [/subgrid/, 'subgrid needs 117'],
    [/^\s*(translate|rotate|scale)\s*:/, 'individual transform properties need 104'],
    [/^\s*&/, 'CSS nesting needs 112'],
    [/\brlh\b|\blh\b(?=[;\s)])/, 'lh units need 109'],
];

const JS = [
    [/\.toSorted\(|\.toReversed\(|\.toSpliced\(/, 'change-array-by-copy needs 110'],
    [/\.findLast(Index)?\(/, 'findLast is fine from 97, flagged only as a reminder'],
    [/Object\.groupBy|Map\.groupBy/, 'groupBy needs 117'],
    [/Promise\.withResolvers/, 'Promise.withResolvers needs 119'],
    [/Array\.fromAsync/, 'Array.fromAsync needs 121'],
    [/\.isWellFormed\(|\.toWellFormed\(/, 'well-formed strings need 111'],
    [/\.showPopover\(|\bpopover=/, 'popover needs 114'],
    [/\.with\(\s*-?\d+\s*,/, 'Array.with needs 110'],
];
const SOFT = new Set(['findLast is fine from 97, flagged only as a reminder']);

const files = [];
(function walk(dir) {
    for (const name of readdirSync(dir)) {
        const full = path.join(dir, name);
        if (statSync(full).isDirectory()) walk(full);
        else if (/\.(css|js|html)$/.test(name) && !name.endsWith('mock.js')) files.push(full);
    }
})(ROOT);

const problems = [];
for (const file of files) {
    const rules = file.endsWith('.js') ? JS : file.endsWith('.css') ? CSS : [...CSS, ...JS];
    readFileSync(file, 'utf8').split(/\r?\n/).forEach((line, i) => {
        if (/^\s*(\/\/|\/\*|\*)/.test(line)) return;
        for (const [re, why] of rules) {
            if (SOFT.has(why) || !re.test(line)) continue;
            problems.push(`  ${path.relative(ROOT, file)}:${i + 1}  ${why}  ${line.trim().slice(0, 60)}`);
        }
    });
}

if (problems.length) {
    console.error(`check-cef — ${problems.length} thing(s) Chromium 103 cannot do`);
    for (const p of problems) console.error(p);
    process.exit(1);
}
console.log(`check-cef ok — ${files.length} page files use nothing newer than Chromium 103`);
