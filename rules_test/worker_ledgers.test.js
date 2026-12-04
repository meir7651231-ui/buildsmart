// ─────────────────────────────────────────────────────────────────────────────
// rules_test/worker_ledgers.test.js — the worker SELF-LEDGER read the app does
// (workerAttendance / workerCerts / workerTrainings). The repos read their own
// doc with a LIST query `where(documentId() == uid)` (FirestoreCollectionSource
// scope), not a single get. Since the RemoteLedgerGate (remote_ledger_gate.dart)
// a FAILED read blocks every whole-list server write (unknown ≠ empty), so this
// query shape MUST be provable by the rules — pinned here, for a present AND an
// absent doc, plus the denial for another worker's doc.
// ─────────────────────────────────────────────────────────────────────────────

import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import { after, before, beforeEach, describe, it } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  collection,
  doc,
  documentId,
  getDocs,
  query,
  setDoc,
  where,
} from 'firebase/firestore';

const __dirname = dirname(fileURLToPath(import.meta.url));
let testEnv;

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: 'demo-buildsmart',
    firestore: {
      rules: readFileSync(join(__dirname, '..', 'firestore.rules'), 'utf8'),
    },
  });
});
after(async () => {
  await testEnv.cleanup();
});
beforeEach(async () => {
  await testEnv.clearFirestore();
});

async function seed(path, data) {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), path), data);
  });
}
const worker = (uid) =>
  testEnv.authenticatedContext(uid, { role: 'worker' }).firestore();
const selfQuery = (fs, coll, uid) =>
  query(collection(fs, coll), where(documentId(), '==', uid));

for (const coll of ['workerAttendance', 'workerCerts', 'workerTrainings']) {
  describe(`${coll} · the self-ledger documentId query`, () => {
    it('a worker READS their own doc through the documentId query', async () => {
      await seed(`${coll}/w-1`, { employerId: 'c-9', updatedAt: 1 });
      const snap = await assertSucceeds(getDocs(selfQuery(worker('w-1'), coll, 'w-1')));
      assert.deepEqual(snap.docs.map((d) => d.id), ['w-1']);
    });

    it('an ABSENT own doc reads as empty (not denied) — a fresh worker', async () => {
      const snap = await assertSucceeds(getDocs(selfQuery(worker('w-1'), coll, 'w-1')));
      assert.equal(snap.size, 0);
    });

    it("another worker's doc is DENIED through the same query shape", async () => {
      await seed(`${coll}/w-1`, { employerId: 'c-9', updatedAt: 1 });
      await assertFails(getDocs(selfQuery(worker('w-2'), coll, 'w-1')));
    });
  });
}
