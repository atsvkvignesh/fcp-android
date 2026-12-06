// Checks firebase/firestore.rules against the Firestore emulator.
// Run: firebase emulators:exec --only firestore "node tools/rules-test/test.mjs"
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, getDoc, getDocs, setDoc, updateDoc, deleteDoc, writeBatch, serverTimestamp, Timestamp, collection, query, where } from 'firebase/firestore';

const env = await initializeTestEnvironment({
  projectId: 'demo-fcp',
  firestore: { rules: readFileSync(new URL('../../firebase/firestore.rules', import.meta.url), 'utf8'), host: '127.0.0.1', port: 8080 },
});

let failed = 0;
async function check(name, p) {
  try { await p; console.log('ok   ', name); } catch (e) { failed++; console.log('FAIL ', name, '\n      ', e.message.split('\n')[0]); }
}
const db = (uid) => (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).firestore();
const user = (name, role, perms = {}, active = true, username = name.toLowerCase()) => ({ name, username, role, active, perms });
const reading = (by, byName, extra = {}) => ({
  date: '2026-12-06', time: '10:15', sampleNo: '12', point: 'Belt', yard: '', condition: '',
  ec: 0.65, limit: 0.7, by, byName, at: serverTimestamp(), ...extra,
});

// ------------------------------------------------------------ first run
await check('anyone can read whether set-up is done', assertSucceeds(getDoc(doc(db(null), 'config/setup'))));
await check('signed-out people read no users', assertFails(getDoc(doc(db(null), 'users/x'))));
{
  const a = db('boss');
  const b = writeBatch(a);
  b.set(doc(a, 'users/boss'), { ...user('Boss', 'admin'), createdAt: serverTimestamp() });
  b.set(doc(a, 'config/setup'), { done: true, at: serverTimestamp(), by: 'boss' });
  await check('first person becomes admin', assertSucceeds(b.commit()));
}
{
  const x = db('sneak');
  const b = writeBatch(x);
  b.set(doc(x, 'users/sneak'), user('Sneak', 'admin'));
  b.set(doc(x, 'config/setup'), { done: true });
  await check('nobody else can become admin that way', assertFails(b.commit()));
  await check('nobody can give themselves a profile', assertFails(setDoc(doc(x, 'users/sneak'), user('Sneak', 'user', { ec: 'manage' }))));
}

// ------------------------------------------------------------ users
const admin = db('boss');
await check('admin adds an EC operator', assertSucceeds(setDoc(doc(admin, 'users/op'), user('Selvi', 'user', { ec: 'enter' }))));
await check('admin adds a viewer', assertSucceeds(setDoc(doc(admin, 'users/viewer'), user('Appa', 'user', { ec: 'view', stock: 'view' }))));
await check('admin adds an enter-and-view user', assertSucceeds(setDoc(doc(admin, 'users/sup'), user('Supervisor', 'user', { ec: 'both' }))));
await check('admin adds an EC manager', assertSucceeds(setDoc(doc(admin, 'users/qc'), user('Head QC', 'user', { ec: 'manage' }, true, 'headqc'))));
await check('admin adds someone with no EC', assertSucceeds(setDoc(doc(admin, 'users/driver'), user('Driver', 'user', { fuel: 'enter' }))));
await check('admin adds a switched-off user', assertSucceeds(setDoc(doc(admin, 'users/gone'), user('Gone', 'user', { ec: 'manage' }, false))));
await check('bad access level refused', assertFails(setDoc(doc(admin, 'users/bad'), user('Bad', 'user', { ec: 'owner' }))));
await check('old numeric levels refused', assertFails(setDoc(doc(admin, 'users/bad3'), user('Bad', 'user', { ec: 3 }))));
await check('unknown module refused', assertFails(setDoc(doc(admin, 'users/bad2'), user('Bad', 'user', { bank: 'view' }))));
await check('user reads own profile', assertSucceeds(getDoc(doc(db('op'), 'users/op'))));
await check('user cannot read others', assertFails(getDoc(doc(db('op'), 'users/viewer'))));
await check('user cannot raise own access', assertFails(updateDoc(doc(db('op'), 'users/op'), { perms: { ec: 'manage' } })));
await check('admin changes access', assertSucceeds(updateDoc(doc(admin, 'users/viewer'), { perms: { ec: 'view', stock: 'view', fuel: 'view' } })));
await check('admin cannot change a user name', assertFails(updateDoc(doc(admin, 'users/op'), { username: 'other' })));
await check('admin cannot switch themselves off', assertFails(updateDoc(doc(admin, 'users/boss'), { active: false })));
await check('nobody deletes users', assertFails(deleteDoc(doc(admin, 'users/op'))));

// ------------------------------------------------------------ EC readings
const op = db('op');
await check('operator saves a reading', assertSucceeds(setDoc(doc(op, 'ec_readings/r1'), reading('op', 'Selvi'))));
await check('operator cannot save as someone else', assertFails(setDoc(doc(op, 'ec_readings/r2'), reading('qc', 'Selvi'))));
await check('operator cannot use another name', assertFails(setDoc(doc(op, 'ec_readings/r3'), reading('op', 'Head QC'))));
await check('reading must have a real point', assertFails(setDoc(doc(op, 'ec_readings/r4'), reading('op', 'Selvi', { point: 'Roof' }))));
await check('EC value must be a number', assertFails(setDoc(doc(op, 'ec_readings/r5'), reading('op', 'Selvi', { ec: 'high' }))));
await check('time must be the server time', assertFails(setDoc(doc(op, 'ec_readings/r6'), reading('op', 'Selvi', { at: Timestamp.fromMillis(0) }))));
await check('reading with round, square and note', assertSucceeds(setDoc(doc(op, 'ec_readings/y1'), reading('op', 'Selvi', { point: 'Yard', yard: 'Balan L Bed', condition: 'Dry', round: 2, section: 'C4', note: 'after 2nd water spray' }))));
await check('round must be 1 to 99', assertFails(setDoc(doc(op, 'ec_readings/y2'), reading('op', 'Selvi', { point: 'Yard', round: 0 }))));
await check('note can\'t be huge', assertFails(setDoc(doc(op, 'ec_readings/y3'), reading('op', 'Selvi', { note: 'x'.repeat(300) }))));
await check('operator moves a yard to round 2', assertSucceeds(setDoc(doc(op, 'ec_yards/Balan L Bed'), { yard: 'Balan L Bed', round: 2, note: 'sprayed water', by: 'op', byName: 'Selvi', at: serverTimestamp() })));
await check('viewer cannot change a yard round', assertFails(setDoc(doc(db('viewer'), 'ec_yards/Balan L Bed'), { yard: 'Balan L Bed', round: 3, by: 'viewer', byName: 'Appa' })));
await check('viewer reads yard rounds', assertSucceeds(getDoc(doc(db('viewer'), 'ec_yards/Balan L Bed'))));
await check('operator fixes own reading', assertSucceeds(updateDoc(doc(op, 'ec_readings/r1'), { ec: 0.66 })));
await check('operator cannot move it to another day', assertFails(updateDoc(doc(op, 'ec_readings/r1'), { date: '2026-12-01' })));
await check('operator reads own reading', assertSucceeds(getDoc(doc(op, 'ec_readings/r1'))));
await check('enter-and-view user reads others\' readings', assertSucceeds(getDoc(doc(db('sup'), 'ec_readings/r1'))));
await check('enter-and-view user saves a reading', assertSucceeds(setDoc(doc(db('sup'), 'ec_readings/s1'), reading('sup', 'Supervisor'))));
await check('viewer reads readings', assertSucceeds(getDoc(doc(db('viewer'), 'ec_readings/r1'))));
await check('viewer cannot add readings', assertFails(setDoc(doc(db('viewer'), 'ec_readings/v1'), reading('viewer', 'Appa'))));
await check('no-EC user cannot read readings', assertFails(getDoc(doc(db('driver'), 'ec_readings/r1'))));
await check('switched-off user cannot read', assertFails(getDoc(doc(db('gone'), 'ec_readings/r1'))));
await check('signed-out cannot read', assertFails(getDoc(doc(db(null), 'ec_readings/r1'))));
await env.withSecurityRulesDisabled(async (c) => {
  await setDoc(doc(c.firestore(), 'ec_readings/old'), { ...reading('op', 'Selvi'), at: Timestamp.fromMillis(Date.now() - 13 * 3600e3) });
  await setDoc(doc(c.firestore(), 'ec_readings/qcs'), { ...reading('qc', 'Head QC'), at: Timestamp.now() });
});
await check('operator cannot fix after 12 hours', assertFails(updateDoc(doc(op, 'ec_readings/old'), { ec: 0.5 })));
await check('operator cannot delete after 12 hours', assertFails(deleteDoc(doc(op, 'ec_readings/old'))));
await check('operator cannot fix someone else\'s', assertFails(updateDoc(doc(op, 'ec_readings/qcs'), { ec: 0.5 })));
await check('enter-only operator cannot see others\' readings', assertFails(getDoc(doc(op, 'ec_readings/qcs'))));
await check('enter-only operator lists only own readings', assertSucceeds(getDocs(query(collection(op, 'ec_readings'), where('by', '==', 'op'), where('date', '==', '2026-12-06')))));
await check('enter-only operator cannot list everything', assertFails(getDocs(query(collection(op, 'ec_readings'), where('date', '==', '2026-12-06')))));
await check('viewer lists everything', assertSucceeds(getDocs(query(collection(db('viewer'), 'ec_readings'), where('date', '==', '2026-12-06')))));
await check('manager fixes any reading', assertSucceeds(updateDoc(doc(db('qc'), 'ec_readings/old'), { ec: 0.55 })));
await check('manager deletes any reading', assertSucceeds(deleteDoc(doc(db('qc'), 'ec_readings/old'))));
await check('operator deletes own fresh reading', assertSucceeds(deleteDoc(doc(op, 'ec_readings/r1'))));

// ------------------------------------------------------------ EC settings
const cfg = { limits: { Belt: 0.7, Block: 1.1, Yard: 0.3 }, yards: ['A'], conditions: ['Dry'] };
await check('operator cannot change limits', assertFails(setDoc(doc(op, 'config/ec'), cfg)));
await check('manager changes limits', assertSucceeds(setDoc(doc(db('qc'), 'config/ec'), cfg)));
await check('operator reads settings', assertSucceeds(getDoc(doc(op, 'config/ec'))));
await check('no-EC user cannot read settings', assertFails(getDoc(doc(db('driver'), 'config/ec'))));
await check('staff read today\'s message', assertSucceeds(getDoc(doc(op, 'config/daily'))));
await check('signed-out cannot read today\'s message', assertFails(getDoc(doc(db(null), 'config/daily'))));
await check('staff cannot change today\'s message', assertFails(setDoc(doc(op, 'config/daily'), { date: '2026-12-06', text: 'hi' })));
await check('admin writes today\'s message', assertSucceeds(setDoc(doc(admin, 'config/daily'), { date: '2026-12-06', text: 'Work well, enjoy it.', author: 'Shree' })));
await check('nothing else is open', assertFails(setDoc(doc(admin, 'random/x'), { a: 1 })));

await env.cleanup();
console.log(failed ? `\n${failed} rule check(s) failed` : '\nAll rule checks passed');
process.exit(failed ? 1 : 0);
