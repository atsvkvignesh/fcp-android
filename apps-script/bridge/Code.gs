/**
 * FCP Bridge — links the new app's Firebase database with Google Sheets. Free: it runs as the
 * Fibro Coir Google account, so the Firebase paid plan is not needed.
 *
 *   importEcHistory()  copies every reading from the old EC sheet into Firebase. Safe to run
 *                      again: each sheet row always lands on the same record, so nothing doubles.
 *   copyToSheet()      copies new and edited EC readings from Firebase into a Google Sheet, so
 *                      the data can still be opened as a sheet. startCopying() runs it every 10 min.
 *   dailyMessage()     fetches a new quote about work, quality and consistency from the internet
 *                      (zenquotes.io) for the app's morning message. startDaily() runs it every day.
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

var DAILY_TOPIC = /\b(work|working|job|quality|habit|habits|consisten\w*|effort|excellen\w*|enjoy\w*|fun|joy|craft|practice|discipline|persever\w*|persist\w*|detail|improv\w*|daily|every day|team|focus|patience|commit\w*|careful|done|doing|build|skill)\b/i;

function fetchQuotes_(url) {
  var r = UrlFetchApp.fetch(url, { muteHttpExceptions: true, headers: { 'User-Agent': 'FCP-Bridge' } });
  if (r.getResponseCode() !== 200) return [];
  try {
    return (JSON.parse(r.getContentText()) || []).filter(function (x) { return x && x.q && x.a; });
  } catch (e) {
    return [];
  }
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
  var pick = null;
  for (var round = 0; round < 3 && !pick; round++) {
    var list = fetchQuotes_('https://zenquotes.io/api/quotes');
    for (var i = 0; i < list.length && !pick; i++) {
      var q = String(list[i].q).trim(), a = String(list[i].a).trim();
      if (q.length > 220 || a === 'zenquotes.io' || used.indexOf(q) >= 0) continue;
      if (DAILY_TOPIC.test(q)) pick = { q: q, a: a };
    }
    if (!pick) Utilities.sleep(8000);   // the free service allows a few calls a minute
  }
  if (!pick) {
    var t = fetchQuotes_('https://zenquotes.io/api/today');
    if (t.length) pick = { q: String(t[0].q).trim(), a: String(t[0].a).trim() };
  }
  if (!pick) { Logger.log('No quote today; the app shows one from its own list.'); return; }

  used.push(pick.q);
  props.setProperty('daily_used', JSON.stringify(used.slice(-120)));
  fsWriteAll_([{ path: 'config/daily', data: {
    date: today, text: pick.q, author: pick.a, source: 'ZenQuotes', custom: false, at: new Date(),
  } }]);
  Logger.log('Today: "' + pick.q + '" — ' + pick.a);
}

function startDaily() {
  ScriptApp.getProjectTriggers().forEach(function (t) {
    if (t.getHandlerFunction() === 'dailyMessage') ScriptApp.deleteTrigger(t);
  });
  ScriptApp.newTrigger('dailyMessage').timeBased().everyDays(1).atHour(5).inTimezone(CFG.TZ).create();
  dailyMessage();
}
