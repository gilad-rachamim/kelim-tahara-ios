/* גשק בין SwiftUI לבין tahara-core.js (אותו קוד כמו באתר). כאן אין חישוב הלכתי – רק איסוף ותרגום לטקסט. */
var TB = (function () {
  'use strict';
  var H = hebcal, C = TaharaCore;
  var CITIES = [
    ['yerushalaim', 'ירושלים', 31.778, 35.235], ['tel-aviv', 'תל אביב', 32.08, 34.78], ['haifa', 'חיפה', 32.79, 34.99],
    ['beer-sheva', 'באר שבע', 31.25, 34.79], ['bnei-brak', 'בני ברק', 32.084, 34.834], ['beit-shemesh', 'בית שמש', 31.747, 34.988],
    ['netanya', 'נתניה', 32.32, 34.85], ['ashdod', 'אשדוד', 31.8, 34.65], ['modiin-ilit', 'מודיעין עילית', 31.932, 35.044],
    ['elad', 'אלעד', 32.052, 34.951], ['tveria', 'טבריה', 32.79, 35.53], ['tzfat', 'צפת', 32.965, 35.496],
    ['kiryat-shmona', 'קריית שמונה', 33.2, 35.57], ['eilat', 'אילת', 29.557, 34.952]
  ];
  var DESC = {
    sephardi_ovadia: 'עונה בינונית ביום ל׳ בעונה שבה ראתה, בלי אור זרוע. הפסק טהרה ביום הרביעי.',
    morocco: 'כמו ספרדים בחישוב העונות. הפסק טהרה מהיום החמישי. בשאלות שלא נמצא להן מקור מתועד – מסומן לשאול את הרב.',
    ben_ish_chai: 'עונה בינונית ביום ל׳, אור זרוע "ראוי להחמיר". הפסק ביום החמישי – לאמת עם הרב.',
    ashkenaz: 'יום ל׳ וגם וסת החודש (חכמת אדם), עם אור זרוע. הפסק טהרה ביום החמישי (רמ"א).',
    chabad: 'עונה בינונית מעת לעת – הלילה והיום של יום ל׳. ההפלגה נספרת מסוף הראייה.'
  };
  var SRC = {
    beinonit: 'שו"ע יו"ד קפט:א; חכמת אדם קיב:ה', beinonit_24h: 'שו"ע הרב, סימן קפט',
    chodesh: 'שו"ע יו"ד קפט:ב, ו; חכמת אדם קיב:ו',
    haflaga: 'שו"ע יו"ד קפט:ב; חכמת אדם קיב:ז', old_haflaga: 'רמ"א יו"ד קפט:יג; חכמת אדם קיב:כ',
    kavua: 'שו"ע יו"ד קפט:ב, ו; עקירה – קפט:ב', or_zarua: 'ש"ך יו"ד קפד ס"ק ז'
  };
  var ALERT = {
    hefsek_yom_tov: 'יום ההפסק הוא יום טוב. לא נמצא מקור שנבדק לחישוב – שואלים רב.',
    hefsek_shabbat: 'יום ההפסק הוא שבת – כדאי לברר עם הרב מראש מה מכינים לפני שבת.',
    leil_shabbat: 'ליל הטבילה הוא ליל שבת. לפי הרמ"א מותר לטבול כשלא יכלה לטבול קודם; אם יכלה לטבול קודם – יש מקומות שנהגו לאסור (רמ"א יו"ד קצז:ב). בודקים עם הרב ועם המקווה.',
    motzei_shabbat: 'ליל הטבילה הוא מוצאי שבת. לפי הרמ"א, במקום שנהגו להחמיר בליל שבת (כשיכלה לטבול קודם) – גם במוצאי שבת לא טובלת (רמ"א יו"ד קצז:ב). בודקים עם הרב, וגם את ההכנות.',
    yom_tov: 'ליל הטבילה הוא ליל יום טוב. לא נמצא מקור שנבדק – שואלים רב.',
    postponed_yom_kippur: 'הלילה המקורי הוא ליל יום הכיפורים – אסור לטבול בו (שו"ע או"ח תריג:יב). הטבילה נדחית ללילה שאחריו.',
    postponed_tisha_bav: 'הלילה המקורי הוא ליל תשעה באב – לא טובלים בו (שו"ע או"ח תקנד:ח). הטבילה נדחית ללילה שאחריו.'
  };
  var EXTRA_RAV = { guf: 'וסת הגוף (סימנים בגוף) או וסת על ידי אכילה או מאמץ – לא מחושב', tashmish: 'דם מחמת תשמיש – שואלים רב מיד' };

  function city(id) { for (var i = 0; i < CITIES.length; i++) if (CITIES[i][0] === id) return CITIES[i]; return CITIES[0]; }
  function geo(id) { var c = city(id); return { lat: c[2], lng: c[3], elev: 0, tz: 'Asia/Jerusalem' }; }
  function gd(d) { return d.getDate() + '.' + (d.getMonth() + 1) + '.' + d.getFullYear(); }
  /* כל הערים בישראל – השעה מוצגת בשעון ישראל גם אם הטלפון באזור זמן אחר */
  var HM = new Intl.DateTimeFormat('en-GB', { timeZone: 'Asia/Jerusalem', hour: '2-digit', minute: '2-digit', hourCycle: 'h23' });
  function hm(d) { return HM.format(d); }
  function when(abs, onah) {
    var d = C.describe(abs, onah);
    if (onah === 'day') return 'יום ' + C.DOW[d.dow] + ', ' + d.hebrew + ' (' + gd(d.greg) + ') – ביום, מהנץ עד השקיעה';
    return 'ליל ' + d.hebrew + ' – מהשקיעה של יום ' + C.DOW[d.dowEve] + ' ' + gd(d.gregEve) + ' עד הנץ';
  }
  function dayLine(abs) { var d = C.describe(abs, 'day'); return 'יום ' + C.DOW[d.dow] + ', ' + d.hebrew + ' (' + gd(d.greg) + ')'; }
  function presetOf(S) { return C.PRESETS[S.preset] || C.PRESETS.sephardi_ovadia; }
  function ymdOfOnah(abs, onah) { var d = C.describe(abs, onah); return onah === 'night' ? d.ymdEve : d.ymd; }
  function at(ymd, h) { var a = ymd.split('-'); return new Date(+a[0], +a[1] - 1, +a[2], h, 0).getTime(); }
  function uniq(a) { return a.filter(function (v, i) { return a.indexOf(v) === i; }); }

  function presets() {
    return ['sephardi_ovadia', 'morocco', 'ben_ish_chai', 'ashkenaz', 'chabad'].map(function (k) {
      var p = C.PRESETS[k];
      return { id: k, name: p.name, desc: DESC[k], unverified: (p.unverified || []).map(function (u) { return C.RAV[u] || u; }),
        sources: Object.keys(p.sources || {}).map(function (s) { return p.sources[s]; }), dochak: p.dochak || '', notes: p.notes || [] };
    });
  }
  function cities() { return CITIES.map(function (c) { return { id: c[0], name: c[1] }; }); }

  /* ymd: תאריך לועזי שנבחר. part: day|eve|dawn. time: ריק או HH:MM. near: before|after|between */
  function draft(ymd, part, time, cityId, near) {
    var r, ab = C.absFromYmd(ymd);
    if (time) {
      var a = ymd.split('-').map(Number);
      r = C.onahFromClock(a[0], a[1], a[2], time, geo(cityId));
      if (r.near && near) {
        if (near === 'before') { r.onah = r.near === 'sunset' ? 'day' : 'night'; r.abs = ab; }
        else if (near === 'after') { r.onah = r.near === 'sunset' ? 'night' : 'day'; r.abs = r.near === 'sunset' ? ab + 1 : ab; }
        else r.doubt = true;
      }
    } else r = part === 'day' ? { abs: ab, onah: 'day' } : part === 'eve' ? { abs: ab + 1, onah: 'night' } : { abs: ab, onah: 'night' };
    return { abs: r.abs, onah: r.onah, doubt: !!r.doubt, askNear: (time && r.near && !near) ? r.near : '',
      sunset: r.sunset ? hm(r.sunset) : '', sunrise: r.sunrise ? hm(r.sunrise) : '', tzeit: r.tzeit ? hm(r.tzeit) : '',
      text: when(r.abs, r.onah), future: r.abs > C.absFromYmd(C.ymd(new Date())) + 1 };
  }

  function mikvehInfo(S, p) {
    if (S.cycle.start == null) return null;
    var m = C.mikveh(S.cycle.start, p, S.cycle.hefsek);
    var g = geo(S.city), loc = new H.GeoLocation('', g.lat, g.lng, 0, g.tz);
    var zH = new H.Zmanim(loc, m.hefsek.greg, false), zT = new H.Zmanim(loc, m.tevila.gregEve, false);
    var alerts = m.alerts.map(function (a) { return ALERT[a]; }).filter(Boolean);
    if (m.postponedFrom) alerts.unshift('הלילה המקורי היה ליל ' + m.postponedFrom.hebrew + '.');
    return { m: m, out: {
      tevila: 'ליל ' + m.tevila.hebrew,
      tevilaSub: 'מוצאי יום ' + C.DOW[m.tevila.dowEve] + ', ' + gd(m.tevila.gregEve) + ', אחרי צאת הכוכבים (בערך ' + hm(zT.tzeit()) + ' ב' + city(S.city)[1] + ')',
      hefsek: 'יום ' + C.DOW[m.hefsek.dow] + ', ' + m.hefsek.hebrew + ' (' + gd(m.hefsek.greg) + '), לפני השקיעה (' + hm(zH.sunset()) + '), ולכתחילה לפני ערבית של הקהל.' +
        (m.hefsekLate ? ' (לפי היום שהוזן)' : ' (היום ה-' + m.minDays + ' כולל יום הראייה)'),
      hefsekYmd: m.hefsek.ymd, earliestYmd: m.earliestHefsek.ymd,
      clean: 'מ' + dayLine(m.cleanFirst.abs) + ' עד ' + dayLine(m.cleanLast.abs) + '. לכתחילה בודקים פעמיים ביום, בבוקר וסמוך לשקיעה.',
      cleanStart: m.cleanFirst.abs, tevilaAbs: m.tevila.abs, alerts: alerts
    } };
  }

  /* הכול בבת אחת: ראיות, עונות, ליל טבילה, התראות */
  function compute(S) {
    var p = presetOf(S), r = C.compute(S.sightings, p, S.status), today = C.absFromYmd(C.ymd(new Date()));
    ['guf', 'tashmish'].forEach(function (k) { if (S.status[k] && r.needRav.indexOf(k) < 0) r.needRav.push(k); });
    var onot = C.merge(r.onot).map(function (o) {
      var oz = o.parts.every(function (x) { return x.type === 'or_zarua'; });
      return {
        abs: o.abs, onah: o.onah, past: o.abs < today, doubt: !!o.doubt, orZarua: oz,
        label: uniq(o.parts.map(function (x) { return (C.LABEL[x.type] || x.type) + (x.alsoBeinonit ? ' (וגם עונה בינונית)' : '') + (x.recommended ? ' – ראוי להחמיר' : ''); })).join(' + '),
        when: when(o.abs, o.onah) + (o.type === 'chodesh_partial' ? ' – רק עד ' + o.untilNetzPlusMin + ' דקות אחרי הנץ' : ''),
        why: o.parts.map(function (x) { return x.why + '. מקור: ' + (SRC[x.rule] || 'שו"ע יו"ד קפט'); })
      };
    });
    var mk = mikvehInfo(S, p), times = [];
    onot.forEach(function (o) { if (o.past) return; var y = ymdOfOnah(o.abs, o.onah); times.push(o.onah === 'night' ? at(y, 19) : at(y, 7)); });
    if (mk && mk.m.tevila.abs >= today) { times.push(at(mk.m.hefsek.ymd, 14)); times.push(at(mk.m.tevila.ymdEve, 18)); }
    var prev = null;
    var seen = S.sightings.map(function (q, i) {
      var gap = '';
      if (!q.missed) { if (prev) gap = 'הפלגה: ' + C.haflagaLen(prev, q, p) + ' ימים'; prev = q; }
      return { index: i, text: (q.missed ? 'עברה בלי ראייה: ' : '') + when(q.abs, q.onah), gap: gap, missed: !!q.missed, doubt: !!q.doubt };
    }).reverse();
    var fixed = r.fixed ? 'זוהה ' + C.LABEL[r.fixed.kind === 'chodesh' ? 'chodesh_kavua' : 'haflaga_kavua'] + '. וסת קבוע נעקר רק אחרי שלוש פעמים שעברו בלי ראייה.' : '';
    return { onot: onot, needRav: r.needRav.map(function (k) { return C.RAV[k] || EXTRA_RAV[k] || k; }), fixed: fixed, seen: seen,
      mikveh: mk ? mk.out : null, remindAt: times.filter(function (t) { return t > Date.now(); }).sort(),
      ravText: C.ravText(S.sightings, p, r).replace('מהמחשבון באתר הכלים', 'מאפליקציית לוח טהרה') };
  }

  /* לוח חודש עברי שמכיל את היום offset חודשים מהיום */
  function month(S, offset) {
    var p = presetOf(S), r = C.compute(S.sightings, p, S.status), today = C.absFromYmd(C.ymd(new Date()));
    var hd = new H.HDate(today), first = new H.HDate(1, hd.getMonth(), hd.getFullYear()).abs();
    var k;
    for (k = 0; k < offset; k++) first += new H.HDate(first).daysInMonth();
    for (k = 0; k > offset; k--) { var pm = new H.HDate(first - 1); first = new H.HDate(1, pm.getMonth(), pm.getFullYear()).abs(); }
    var marks = {};
    function put(ymd, m) { (marks[ymd] = marks[ymd] || []).push(m); }
    S.sightings.forEach(function (q) { if (!q.missed) put(ymdOfOnah(q.abs, q.onah), 'see'); });
    C.merge(r.onot).forEach(function (o) { put(ymdOfOnah(o.abs, o.onah), o.doubt ? 'doubt' : 'onah'); });
    var mk = mikvehInfo(S, p);
    if (mk) {
      put(mk.m.hefsek.ymd, 'hefsek');
      for (var i = 0; i < 7; i++) put(C.describe(mk.m.cleanFirst.abs + i, 'day').ymd, 'clean');
      put(mk.m.tevila.ymdEve, 'tevila');
    }
    var n = new H.HDate(first).daysInMonth(), days = [];
    for (var a = first; a < first + n; a++) {
      var d = C.describe(a, 'day'), info = C.dayInfo(a);
      days.push({ abs: a, heb: H.gematriya(info.day), greg: d.greg.getDate() + '.' + (d.greg.getMonth() + 1), ymd: d.ymd, dow: d.dow,
        today: a === today, shabbat: info.shabbat, chag: info.chag, holiday: info.names.join(' · '), marks: uniq(marks[d.ymd] || []) });
    }
    var title = new H.HDate(first).renderGematriya(true).split(' ').slice(1).join(' ');
    return { title: title, days: days };
  }

  return {
    presets: function () { return JSON.stringify(presets()); },
    cities: function () { return JSON.stringify(cities()); },
    draft: function (j) { var a = JSON.parse(j); return JSON.stringify(draft(a.ymd, a.part, a.time, a.city, a.near)); },
    compute: function (j) { return JSON.stringify(compute(JSON.parse(j))); },
    month: function (j, off) { return JSON.stringify(month(JSON.parse(j), off)); }
  };
})();
