/**
 * FCP Bridge — links the new app's Firebase database with Google Sheets. Free: it runs as the
 * Fibro Coir Google account, so the Firebase paid plan is not needed.
 *
 *   importEcHistory()  copies every reading from the old EC sheet into Firebase. Safe to run
 *                      again: each sheet row always lands on the same record, so nothing doubles.
 *   copyToSheet()      copies new and edited EC readings from Firebase into a Google Sheet, so
 *                      the data can still be opened as a sheet. startCopying() runs it every 10 min.
 *   dailyMessage()     fetches a new quote about work, quality and consistency from the internet
 *                      (DummyJSON quotes, Wikiquote) for the app's morning message. startDaily() runs it daily.
 *
 * Set-up (once, signed in as the Fibro Coir Google account that owns the Firebase project):
 *   1. script.new → name it "FCP Bridge" → paste this file as Code.gs.
 *   2. Project Settings → tick "Show appsscript.json" → paste apps-script/bridge/appsscript.json.
 *   3. Run importEcHistory (allow access). Run it again if it stops at the time limit; it carries on.
 *   4. Run startCopying. The log shows the link to the copy sheet.
 *   5. Run startDaily (once). A new message is ready every morning before 6.
 */

var CFG = {
  PROJECT: 'fibro-coir',
  EC_SHEET: '1W0EoXjd-rn7-X68jqzMJ2aZPQmud_Nm0N1UcgTvu5ew',   // old EC Log sheet (day tabs)
  COPY_NAME: 'FCP App data (copy from Firebase)',
  TZ: 'Asia/Kolkata',
  FALLBACK_LIMITS: { Belt: 0.70, Block: 1.10, Yard: 0.30 },
};

// ======================================================================== Firestore (REST)

var DOCS_ = 'https://firestore.googleapis.com/v1/projects/' + CFG.PROJECT + '/databases/(default)/documents';

function fsCall_(method, path, body) {
  var r = UrlFetchApp.fetch(DOCS_ + path, {
    method: method,
    contentType: 'application/json',
    payload: body ? JSON.stringify(body) : null,
    headers: { Authorization: 'Bearer ' + ScriptApp.getOAuthToken() },
    muteHttpExceptions: true,
  });
  var code = r.getResponseCode();
  if (code >= 300) throw new Error('Firestore ' + code + ': ' + r.getContentText().slice(0, 500));
  var t = r.getContentText();
  return t ? JSON.parse(t) : {};
}

/** Plain value → Firestore value. */
function fv_(v) {
  if (v === null || v === undefined) return { nullValue: null };
  if (v instanceof Date) return { timestampValue: v.toISOString() };
  if (typeof v === 'boolean') return { booleanValue: v };
  if (typeof v === 'number') return Number.isInteger(v) ? { integerValue: String(v) } : { doubleValue: v };
  if (Array.isArray(v)) return { arrayValue: { values: v.map(fv_) } };
  if (typeof v === 'object') {
    var f = {};
    Object.keys(v).forEach(function (k) { f[k] = fv_(v[k]); });
    return { mapValue: { fields: f } };
  }
  return { stringValue: String(v) };
}

/** Firestore value → plain value. */
function pv_(x) {
  if (!x) return null;
  if ('stringValue' in x) return x.stringValue;
  if ('doubleValue' in x) return Number(x.doubleValue);
  if ('integerValue' in x) return Number(x.integerValue);
  if ('booleanValue' in x) return x.booleanValue;
  if ('timestampValue' in x) return new Date(x.timestampValue);
  if ('nullValue' in x) return null;
  if ('arrayValue' in x) return (x.arrayValue.values || []).map(pv_);
  if ('mapValue' in x) {
    var o = {}, f = x.mapValue.fields || {};
    Object.keys(f).forEach(function (k) { o[k] = pv_(f[k]); });
    return o;
  }
  return null;
}

/** Writes up to 500 documents per call: [{path: 'ec_readings/abc', data: {...}}]. */
function fsWriteAll_(docs) {
  for (var i = 0; i < docs.length; i += 400) {
    var writes = docs.slice(i, i + 400).map(function (d) {
      var fields = {};
      Object.keys(d.data).forEach(function (k) { fields[k] = fv_(d.data[k]); });
      return { update: { name: 'projects/' + CFG.PROJECT + '/databases/(default)/documents/' + d.path, fields: fields } };
    });
    fsCall_('post', ':commit', { writes: writes });
  }
}

// ======================================================================== old EC sheet → Firebase

function importEcHistory() {
  var started = Date.now();
  var props = PropertiesService.getScriptProperties();
  var done = JSON.parse(props.getProperty('ec_import_done') || '{}');
  var ss = SpreadsheetApp.openById(CFG.EC_SHEET);
  var tz = ss.getSpreadsheetTimeZone() || CFG.TZ;
  var tabs = ss.getSheets().filter(function (s) { return /^\d{4}-\d{2}-\d{2}/.test(s.getName()); });
  var total = 0, skipped = 0;
  for (var t = 0; t < tabs.length; t++) {
    var sh = tabs[t], name = sh.getName();
    if (done[name] && done[name] === sh.getLastRow()) continue;   // unchanged since last import
    if (Date.now() - started > 4.5 * 60 * 1000) {
      Logger.log('Stopping for the time limit after ' + total + ' readings. Run importEcHistory again to carry on.');
      return;
    }
    var date = name.slice(0, 10);
    var who = name.slice(11).trim() || '(unnamed)';
    var last = sh.getLastRow();
    if (last < 2) { done[name] = last; continue; }
    var values = sh.getRange(1, 1, last, Math.min(28, sh.getMaxColumns())).getValues();
    var lim = function (r, p) { var v = Number((values[r] || [])[27]); return v > 0 ? v : CFG.FALLBACK_LIMITS[p]; };
    var limits = { Belt: lim(0, 'Belt'), Block: lim(1, 'Block'), Yard: lim(2, 'Yard') };
    var docs = [];
    for (var r = 1; r < values.length; r++) {
      var row = values[r];
      var point = String(row[3] || '').trim();
      var ec = Number(row[5]);
      if (['Belt', 'Block', 'Yard'].indexOf(point) < 0 || row[5] === '' || isNaN(ec)) { skipped++; continue; }
      var ts = row[0] instanceof Date ? row[0] : null;
      var time = ts ? Utilities.formatDate(ts, tz, 'HH:mm') : '00:00';
      var at = ts || new Date(date + 'T00:00:00+05:30');
      var id = 'sheet_' + Utilities.base64EncodeWebSafe(name).replace(/=+$/, '') + '_' + (r + 1);
      docs.push({
        path: 'ec_readings/' + id,
        data: {
          date: date, time: time,
          sampleNo: String(row[1] === '' ? '-' : row[1]).slice(0, 20),
          point: point,
          yard: point === 'Yard' ? String(row[4] || '').trim() : '',
          condition: point === 'Yard' ? String(row[6] || '').trim() : '',
          ec: ec, limit: limits[point],
          by: 'sheet', byName: String(row[2] || who).trim(),
          at: at, source: 'EC sheet ' + name + ' row ' + (r + 1),
        },
      });
    }
    fsWriteAll_(docs);
    total += docs.length;
    done[name] = last;
    props.setProperty('ec_import_done', JSON.stringify(done));
  }
  Logger.log('Import finished: ' + total + ' readings copied this run, ' + skipped + ' rows without a reading skipped.');
}

// ======================================================================== Firebase → Google Sheet

var EC_HEADER = ['Date', 'Time', 'Sample no', 'Point', 'Yard', 'Condition', 'EC', 'Limit', 'Over limit', 'Entered by', 'Saved at', 'Record id'];

function copySheet_() {
  var props = PropertiesService.getScriptProperties();
  var id = props.getProperty('copy_sheet');
  if (id) { try { return SpreadsheetApp.openById(id); } catch (e) { /* deleted: make a new one */ } }
  var ss = SpreadsheetApp.create(CFG.COPY_NAME);
  var sh = ss.getSheets()[0].setName('EC readings');
  sh.getRange(1, 1, 1, EC_HEADER.length).setValues([EC_HEADER]).setFontWeight('bold').setBackground('#E8F0FD');
  sh.setFrozenRows(1);
  props.setProperty('copy_sheet', ss.getId());
  return ss;
}

/** EC readings saved or edited after `since`, oldest first. */
function changedReadings_(field, since) {
  var out = [];
  var res = fsCall_('post', ':runQuery', {
    structuredQuery: {
      from: [{ collectionId: 'ec_readings' }],
      where: { fieldFilter: { field: { fieldPath: field }, op: 'GREATER_THAN', value: { timestampValue: since.toISOString() } } },
      orderBy: [{ field: { fieldPath: field }, direction: 'ASCENDING' }],
      limit: 2000,
    },
  });
  (res || []).forEach(function (x) {
    if (!x.document) return;
    var f = x.document.fields || {}, o = {};
    Object.keys(f).forEach(function (k) { o[k] = pv_(f[k]); });
    o.id = x.document.name.split('/').pop();
    out.push(o);
  });
  return out;
}

function copyToSheet() {
  var lock = LockService.getScriptLock();
  if (!lock.tryLock(1000)) return;
  try {
    var props = PropertiesService.getScriptProperties();
    var since = new Date(props.getProperty('copied_until') || '2000-01-01T00:00:00Z');
    var rows = changedReadings_('at', since).concat(changedReadings_('editedAt', since));
    if (!rows.length) return;
    var sh = copySheet_().getSheetByName('EC readings');
    var last = sh.getLastRow();
    var ids = last > 1 ? sh.getRange(2, EC_HEADER.length, last - 1, 1).getValues().map(function (r) { return r[0]; }) : [];
    var where = {};
    ids.forEach(function (id, i) { where[id] = i + 2; });
    var add = [], newest = since;
    rows.forEach(function (o) {
      var line = [o.date, o.time, o.sampleNo, o.point, o.yard, o.condition, o.ec, o.limit, o.ec > o.limit ? 'Yes' : '',
                  o.byName, o.at ? Utilities.formatDate(o.at, CFG.TZ, 'yyyy-MM-dd HH:mm') : '', o.id];
      if (where[o.id]) sh.getRange(where[o.id], 1, 1, line.length).setValues([line]);
      else { add.push(line); where[o.id] = -1; }
      [o.at, o.editedAt].forEach(function (d) { if (d instanceof Date && d > newest) newest = d; });
    });
    if (add.length) sh.getRange(sh.getLastRow() + 1, 1, add.length, EC_HEADER.length).setValues(add);
    props.setProperty('copied_until', newest.toISOString());
  } finally {
    lock.releaseLock();
  }
}

function startCopying() {
  ScriptApp.getProjectTriggers().forEach(function (t) {
    if (t.getHandlerFunction() === 'copyToSheet') ScriptApp.deleteTrigger(t);
  });
  ScriptApp.newTrigger('copyToSheet').timeBased().everyMinutes(10).create();
  copyToSheet();
  Logger.log('Copying every 10 minutes into: ' + copySheet_().getUrl());
}

// ======================================================================== morning message

var DAILY_TOPIC = /\b(work|working|job|quality|habit|habits|consisten\w*|effort|excellen\w*|enjoy\w*|fun|joy|craft\w*|practice|discipline|persever\w*|persist\w*|detail|improv\w*|daily|every day|team\w*|focus|patience|commit\w*|careful|diligen\w*|skill\w*|labou?r)\b/i;

/** Fetches a URL; any failure (blocked site, no answer, bad data) gives null instead of an error. */
function getJson_(url) {
  try {
    var r = UrlFetchApp.fetch(url, { muteHttpExceptions: true, followRedirects: true, headers: { 'User-Agent': 'FCP-Bridge/1.0 (Fibro Coir Products app)' } });
    if (r.getResponseCode() !== 200) return null;
    return JSON.parse(r.getContentText());
  } catch (e) {
    Logger.log('Could not reach ' + url.split('/')[2] + ': ' + e.message);
    return null;
  }
}

/** Source 1: DummyJSON's quote list (about 1,400 real quotes), filtered to the topic. */
function fromDummyJson_() {
  var j = getJson_('https://dummyjson.com/quotes?limit=0');
  return ((j && j.quotes) || []).map(function (x) { return { q: String(x.quote || ''), a: String(x.author || ''), src: 'DummyJSON quotes' }; });
}

/** Source 2: Wikiquote topic pages (Work, Quality, Habit ...), one page a day in turn. */
var WIKI_PAGES = ['Work', 'Quality', 'Habit', 'Excellence', 'Perseverance', 'Diligence', 'Craftsmanship', 'Hard work', 'Teamwork', 'Effort', 'Practice', 'Patience'];

function cleanWiki_(t) {
  return String(t)
    .replace(/<ref[^>]*\/>/g, '').replace(/<ref[^>]*>[\s\S]*?<\/ref>/g, '')
    .replace(/\{\{[^{}]*\}\}/g, '')
    .replace(/\[\[(?:[^\]|]*\|)?([^\]]*)\]\]/g, '$1')
    .replace(/\[https?:[^\s\]]+\s*([^\]]*)\]/g, '$1')
    .replace(/'{2,}/g, '').replace(/<br\s*\/?>/g, ' ').replace(/<[^>]+>/g, '')
    .replace(/&nbsp;/g, ' ').replace(/\s+/g, ' ').trim();
}

function fromWikiquote_(page) {
  var j = getJson_('https://en.wikiquote.org/w/api.php?action=parse&format=json&formatversion=2&prop=wikitext&redirects=1&page=' + encodeURIComponent(page));
  var text = j && j.parse && j.parse.wikitext;
  if (!text) return [];
  var lines = text.split('\n'), out = [];
  for (var i = 0; i < lines.length; i++) {
    if (!/^\*[^*:]/.test(lines[i])) continue;
    var q = cleanWiki_(lines[i].slice(1));
    var a = '';
    if (i + 1 < lines.length && /^\*\*/.test(lines[i + 1])) {
      a = cleanWiki_(lines[i + 1].replace(/^\*+/, '')).split(/[,(;]/)[0].trim();
      if (a.length > 40) a = '';
    }
    out.push({ q: q, a: a, src: 'Wikiquote' });
  }
  return out;
}

/** Source 3: zenquotes.io (often blocks Google's servers, so last). */
function fromZenQuotes_() {
  var j = getJson_('https://zenquotes.io/api/quotes');
  return (j || []).map(function (x) { return { q: String(x.q || ''), a: String(x.a || ''), src: 'ZenQuotes' }; });
}

function pickQuote_(list, used) {
  var good = list.filter(function (x) {
    var q = x.q.trim();
    return q.length >= 25 && q.length <= 220 && used.indexOf(q) < 0 && DAILY_TOPIC.test(q) && !/zenquotes/i.test(x.a);
  });
  if (!good.length) return null;
  var g = good[Math.floor(Math.random() * good.length)];
  return { q: g.q.trim(), a: g.a.trim(), src: g.src };
}

function dailyMessage() {
  var today = Utilities.formatDate(new Date(), CFG.TZ, 'yyyy-MM-dd');
  // an admin's own message for today stays
  try {
    var cur = fsCall_('get', '/config/daily');
    var f = cur.fields || {};
    if (pv_(f.custom) === true && pv_(f.date) === today) { Logger.log('Today already has your own message.'); return; }
  } catch (e) { /* no message yet */ }

  var props = PropertiesService.getScriptProperties();
  var used = JSON.parse(props.getProperty('daily_used') || '[]');
  var dayNo = Math.floor(Date.now() / 86400000);
  var tries = [
    function () { return fromDummyJson_(); },
    function () { return fromWikiquote_(WIKI_PAGES[dayNo % WIKI_PAGES.length]); },
    function () { return fromWikiquote_(WIKI_PAGES[(dayNo + 5) % WIKI_PAGES.length]); },
    function () { return fromZenQuotes_(); },
  ];
  var pick = null;
  for (var t = 0; t < tries.length && !pick; t++) pick = pickQuote_(tries[t](), used);
  if (!pick) { Logger.log('No quote found online today; the app shows one from its own list.'); return; }

  used.push(pick.q);
  props.setProperty('daily_used', JSON.stringify(used.slice(-200)));
  fsWriteAll_([{ path: 'config/daily', data: {
    date: today, text: pick.q, author: pick.a, source: pick.src, custom: false, at: new Date(),
  } }]);
  Logger.log('Today (' + pick.src + '): "' + pick.q + '" — ' + (pick.a || 'unknown'));
}

function startDaily() {
  ScriptApp.getProjectTriggers().forEach(function (t) {
    if (t.getHandlerFunction() === 'dailyMessage') ScriptApp.deleteTrigger(t);
  });
  ScriptApp.newTrigger('dailyMessage').timeBased().everyDays(1).atHour(5).inTimezone(CFG.TZ).create();
  dailyMessage();
}
