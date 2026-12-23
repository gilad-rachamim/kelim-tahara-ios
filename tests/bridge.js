// node tests/bridge.js – טוען את אותם קבצים כמו האפליקציה ובודק את הגשר מול הליבה
const fs = require('fs'), vm = require('vm'), assert = require('assert');
const ctx = { console, Intl, Date, JSON }; ctx.window = ctx.self = ctx.globalThis = ctx; vm.createContext(ctx);
const load = f => vm.runInContext(fs.readFileSync(__dirname + '/../Sources/js/' + f, 'utf8'), ctx, { filename: f });
load('hebcal.js'); load('tahara-core.js');
load('bridge.js');
const TB = vm.runInContext('TB', ctx), C = ctx.TaharaCore;
const S = { preset: 'sephardi_ovadia', city: 'yerushalaim', sightings: [], status: {}, cycle: { start: null, hefsek: null } };
assert.strictEqual(JSON.parse(TB.presets()).length, 5);
let abs = C.absFromYmd('2026-11-01');
for (const gap of [0, 29, 31]) { abs += gap; S.sightings.push({ abs, onah: 'day' }); }
S.cycle.start = abs;
const r = JSON.parse(TB.compute(JSON.stringify(S)));
assert.strictEqual(String(r.onot.map(o => o.abs + o.onah)), String(C.merge(C.compute(S.sightings, C.PRESETS.sephardi_ovadia, {}).onot).map(o => o.abs + o.onah)));
assert(r.mikveh && r.mikveh.tevilaAbs === C.mikveh(abs, C.PRESETS.sephardi_ovadia).tevila.abs);
assert(r.onot.length && r.seen.length === 3);
const m = JSON.parse(TB.month(JSON.stringify(S), 0)); assert(m.days.length >= 29 && m.title);
const d = JSON.parse(TB.draft(JSON.stringify({ ymd: '2026-12-20', part: 'eve', time: '', city: 'haifa', near: '' })));
assert(d.abs === C.absFromYmd('2026-12-20') + 1 && d.onah === 'night');
const near = JSON.parse(TB.draft(JSON.stringify({ ymd: '2026-12-20', part: 'day', time: '16:40', city: 'yerushalaim', near: '' })));
assert.strictEqual(near.askNear, 'sunset');
console.log('OK', r.onot.length, 'onot;', m.title, ';', r.mikveh.tevila, ';', d.text);
const mor = JSON.parse(TB.presets()).find(p => p.id === 'morocco');
assert(mor.dochak && mor.notes.length === 2 && mor.desc.includes('מהיום החמישי'));
console.log('OK morocco');
