// ─────────────────────────────────────────────────────────────────────────────
// rules_test/anon-read.test.js — the anonymous-guest read gap (BuildSmart
// rules). The app gives every visitor an ANONYMOUS session at start-up; five
// collections were readable with `isSignedIn()`, which includes anonymous:
// stock · siteNodes · projects · material_requests · siteStageProgress.
// The fix reads them with `isRealUser()` (signed in, not anonymous). These
// tests: an anonymous guest can neither get nor list any of the five; every
// real account — no role, each BuildSmart role, Google or mail — still reads.
// The collections a guest is MEANT to read (the catalog, the published
// studio/org config) are checked to stay open, so the fix is no wider than
// the gap. Emulator only; fictional data.
//   RULES_FILE=<path> overrides ../firestore.rules (to run the "before").
// ─────────────────────────────────────────────────────────────────────────────
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import { after, before, describe, it } from 'node:test';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { collection, doc, getDoc, getDocs, setDoc } from 'firebase/firestore';

const __dirname = dirname(fileURLToPath(import.meta.url));
const RULES = process.env.RULES_FILE ?? join(__dirname, '..', 'firestore.rules');
const CLOSED = ['stock', 'siteNodes', 'projects', 'material_requests', 'siteStageProgress'];
const STILL_OPEN_TO_GUESTS = ['catalogProducts', 'catalogTrades', 'catalogCategories', 'studioConfigLive', 'orgConfigLive'];

let env;
const anon = () => env.authenticatedContext('guest-1', { firebase: { sign_in_provider: 'anonymous' } }).firestore();
const real = (uid, provider, claims = {}) =>
  env.authenticatedContext(uid, { firebase: { sign_in_provider: provider }, ...claims }).firestore();
const REAL = [
  ['a registered account with no role (mail)', () => real('u-plain', 'password')],
  ['a Google account with no role', () => real('u-google', 'google.com')],
  ['a phone account with no role', () => real('u-phone', 'phone')],
  ['contractor', () => real('u-con', 'password', { role: 'contractor' })],
  ['worker', () => real('u-wrk', 'password', { role: 'worker' })],
  ['store', () => real('u-sto', 'password', { role: 'store' })],
  ['manager', () => real('u-mgr', 'password', { role: 'manager' })],
];

before(async () => {
  env = await initializeTestEnvironment({ projectId: 'demo-anon-read', firestore: { rules: readFileSync(RULES, 'utf8') } });
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (c) => {
    const f = c.firestore();
    for (const col of [...CLOSED, ...STILL_OPEN_TO_GUESTS]) await setDoc(doc(f, `${col}/d1`), { t: 'בדיקה' });
  });
});
after(async () => env.cleanup());

for (const col of CLOSED) {
  describe(`${col}`, () => {
    it('anonymous guest: get ⇒ denied', async () => assertFails(getDoc(doc(anon(), `${col}/d1`))));
    it('anonymous guest: list ⇒ denied', async () => assertFails(getDocs(collection(anon(), col))));
    it('signed out: list ⇒ denied (unchanged)', async () =>
      assertFails(getDocs(collection(env.unauthenticatedContext().firestore(), col))));
    for (const [who, fs] of REAL) {
      it(`${who}: get + list ⇒ allowed (unchanged)`, async () => {
        await assertSucceeds(getDoc(doc(fs(), `${col}/d1`)));
        await assertSucceeds(getDocs(collection(fs(), col)));
      });
    }
  });
}

describe('what a guest is meant to read stays open (the fix is no wider)', () => {
  for (const col of STILL_OPEN_TO_GUESTS) {
    it(`anonymous guest: ${col} list ⇒ allowed`, async () => assertSucceeds(getDocs(collection(anon(), col))));
  }
});
