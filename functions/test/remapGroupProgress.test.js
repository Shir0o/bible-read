// Tests the cross-member remap Cloud Function.
//
// In one transaction it moves every member's ticks to wherever their chapters
// land on the new schedule, and rewrites:
//   * groups/{gid}/schedule/{dateId}
//   * groups/{gid}/progress/{dateId}/entries/{uid}/items/{index}
//   * groups/{gid}/progressSummary/data/entries/{uid}.completed (absolutely)
//   * groups/{gid}/planConfig.revision (bumped)
const {after, describe, it} = require('mocha');
const assert = require('node:assert');
const admin = require('firebase-admin');

const originalInit = admin.initializeApp;
const originalApp = admin.app;
admin.initializeApp = () => {};
admin.app = () => ({ options: { projectId: 'demo' } });

const functionsTest = require('firebase-functions-test')({projectId: 'demo'});
const myFunctions = require('../index');

process.env.NODE_ENV = 'test';

// A small in-memory Firestore double shaped exactly like the surface the
// callable uses. Like the real one, a transaction reads before it writes and
// its writes land together or not at all.
class FakeTransaction {
  constructor() {
    this.ops = [];
  }
  async get(ref) {
    assert.equal(this.ops.length, 0, 'transactions must read before they write');
    return ref.get();
  }
  set(ref, data, options) {
    this.ops.push(() => ref.set(data, options));
  }
  update(ref, data) {
    this.ops.push(() => ref.update(data));
  }
  delete(ref) {
    this.ops.push(() => ref.delete());
  }
}

class FakeFirestore {
  constructor() {
    this._docs = new Map();
    this._auto = 0;
  }
  collection(name) {
    return new FakeCollectionRef(this, name, '');
  }
  async runTransaction(fn) {
    const tx = new FakeTransaction();
    const result = await fn(tx);
    if (this.failCommit) throw new Error('commit failed');
    for (const op of tx.ops) await op();
    return result;
  }
}

class FakeCollectionRef {
  constructor(db, path, parentPath) {
    this.db = db;
    this.path = path; // absolute path
    this.parentPath = parentPath || '';
  }
  doc(id) {
    const docId = id || `auto_${++this.db._auto}`;
    const fullPath = this.path ? `${this.path}/${docId}` : docId;
    return new FakeDocumentRef(this.db, fullPath, docId);
  }
  // Like the admin SDK: also returns "missing" docs that exist only because
  // they have subcollection documents beneath them.
  async listDocuments() {
    const prefix = this.path ? `${this.path}/` : '';
    const ids = new Set();
    for (const key of this.db._docs.keys()) {
      if (key.startsWith(prefix)) ids.add(key.substring(prefix.length).split('/')[0]);
    }
    return [...ids].map((id) => new FakeDocumentRef(this.db, `${prefix}${id}`, id));
  }
  async get() {
    const prefix = this.path ? `${this.path}/` : '';
    const docs = [];
    for (const [key, value] of this.db._docs.entries()) {
      if (key.startsWith(prefix)) {
        const remainder = key.substring(prefix.length);
        if (!remainder.includes('/')) {
          const data = value;
          docs.push({
            id: remainder,
            ref: new FakeDocumentRef(this.db, key, remainder),
            data: () => JSON.parse(JSON.stringify(data)),
            exists: true,
          });
        }
      }
    }
    return {
      docs,
      size: docs.length,
      empty: docs.length === 0,
      forEach(cb) { docs.forEach(cb); },
    };
  }
}

class FakeDocumentRef {
  constructor(db, path, id) {
    this.db = db;
    this.path = path;
    this.id = id;
  }
  doc(id) {
    return new FakeDocumentRef(this.db, `${this.path}/${id}`, id);
  }
  collection(name) {
    const subPath = `${this.path}/${name}`;
    return new FakeCollectionRef(this.db, subPath, this.path);
  }
  async get() {
    if (!this.db._docs.has(this.path)) {
      return { exists: false, id: this.id, data: () => undefined };
    }
    const data = this.db._docs.get(this.path);
    return { exists: true, id: this.id, data: () => JSON.parse(JSON.stringify(data)) };
  }
  async set(data, options) {
    if (options && options.merge && this.db._docs.has(this.path)) {
      const existing = this.db._docs.get(this.path) || {};
      this.db._docs.set(this.path, { ...existing, ...JSON.parse(JSON.stringify(data)) });
      return;
    }
    this.db._docs.set(this.path, JSON.parse(JSON.stringify(data)));
  }
  // Dotted keys reach into maps, as in the admin SDK.
  async update(data) {
    const doc = this.db._docs.get(this.path);
    for (const [key, value] of Object.entries(data)) {
      const [field, nested] = key.split('.');
      doc[field] = nested ? { ...doc[field], [nested]: value } : value;
    }
  }
  async delete() {
    this.db._docs.delete(this.path);
  }
}

function navigate(db, path) {
  // Paths are collection/doc(/collection/doc)* — they may also describe a
  // sub-collection alone (e.g. "groups/g1/planConfig" reads as
  // collection(doc(planConfig)) for our tests). Walk pairs of
  // (collection, doc); if a trailing collection is left over, treat it as
  // a doc name so setDoc/getDoc always end on a document.
  const parts = path.split('/');
  let ref = db;
  for (let i = 0; i < parts.length; i += 2) {
    ref = ref.collection(parts[i]);
    if (i + 1 < parts.length) {
      ref = ref.doc(parts[i + 1]);
    } else {
      return ref;
    }
  }
  return ref;
}

async function setDoc(db, path, data) {
  await navigate(db, path).set(data);
}

async function getDoc(db, path) {
  return navigate(db, path).get();
}

function withFirestore(db, fn) {
  const originalFirestore = admin.firestore;
  const fakeFirestore = () => db;
  fakeFirestore.FieldValue = { serverTimestamp: () => 'ts' };
  fakeFirestore.Timestamp = admin.firestore.Timestamp;
  Object.defineProperty(admin, 'firestore', {
    value: fakeFirestore,
    configurable: true,
    writable: true,
  });
  try {
    return fn();
  } finally {
    Object.defineProperty(admin, 'firestore', {
      value: originalFirestore,
      configurable: true,
      writable: true,
    });
  }
}

describe('remapGroupProgress', () => {
  it('moves a tick from the old position to the new day that means the same chapter', async () => {
    const db = new FakeFirestore();
    await setDoc(db, 'groups/g1', { ownerUid: 'owner', planConfig: { revision: 1 } });
    await setDoc(db, 'groups/g1/members/owner', { role: 'owner' });

    // Old schedule: day 1 = Jeremiah 1-2, day 2 = Jeremiah 3-4.
    await setDoc(db, 'groups/g1/schedule/2026-09-01', {
      chapters: ['Jeremiah 1', 'Jeremiah 2'],
    });
    await setDoc(db, 'groups/g1/schedule/2026-09-02', {
      chapters: ['Jeremiah 3', 'Jeremiah 4'],
    });

    // Alice ticked day 2 = 0 ("Jeremiah 3"). Production never writes the
    // progress/{dateId} parent doc, so only entries are seeded.
    await setDoc(db, 'groups/g1/progress/2026-09-02/entries/alice', {
      count: 1,
      uid: 'alice',
      groupId: 'g1',
      dateId: '2026-09-02',
    });
    await setDoc(db, 'groups/g1/progress/2026-09-02/entries/alice/items/0', {
      done: true,
    });
    await setDoc(db, 'groups/g1/progressSummary/data/entries/alice', {
      uid: 'alice',
      completed: 1,
    });

    await withFirestore(db, async () => {
      const wrapped = functionsTest.wrap(myFunctions.remapGroupProgress);
      await wrapped({
        data: {
          groupId: 'g1',
          expectedRevision: 1,
          days: [
            { dateId: '2026-09-01', chapters: ['Jeremiah 1'] },
            { dateId: '2026-09-02', chapters: ['Jeremiah 2'] },
            { dateId: '2026-09-03', chapters: ['Jeremiah 3', 'Jeremiah 4'] },
          ],
        },
        auth: { uid: 'owner' },
      });
    });

    // The new schedule has been written.
    const day1 = await getDoc(db, 'groups/g1/schedule/2026-09-01');
    assert.deepStrictEqual(day1.data().chapters, ['Jeremiah 1']);
    const day3 = await getDoc(db, 'groups/g1/schedule/2026-09-03');
    assert.deepStrictEqual(day3.data().chapters, ['Jeremiah 3', 'Jeremiah 4']);

    // Jeremiah 3 is still ticked for alice, but now on day 3 at index 0.
    const moved = await getDoc(
      db,
      'groups/g1/progress/2026-09-03/entries/alice/items/0',
    );
    assert.equal(moved.exists, true);
    const old = await getDoc(
      db,
      'groups/g1/progress/2026-09-02/entries/alice',
    );
    assert.equal(old.data().count, 0);
    const oldItem = await getDoc(
      db,
      'groups/g1/progress/2026-09-02/entries/alice/items/0',
    );
    assert.equal(oldItem.exists, false);

    // Summary is repaired absolutely — still 1.
    const summary = await getDoc(
      db,
      'groups/g1/progressSummary/data/entries/alice',
    );
    assert.equal(summary.data().completed, 1);

    const group = await getDoc(db, 'groups/g1');
    assert.equal(group.data().planConfig.revision, 2);
  });

  it('rejects a caller who is not the owner or an admin', async () => {
    const db = new FakeFirestore();
    await setDoc(db, 'groups/g1', { ownerUid: 'owner' });
    await setDoc(db, 'groups/g1/members/eve', { role: 'member' });

    await withFirestore(db, async () => {
      const wrapped = functionsTest.wrap(myFunctions.remapGroupProgress);
      await assert.rejects(
        wrapped({ data: { groupId: 'g1', days: [] }, auth: { uid: 'eve' } }),
        (err) => err.code === 'permission-denied',
      );
    });
  });

  it('rejects unauthenticated callers', async () => {
    const db = new FakeFirestore();
    await setDoc(db, 'groups/g1', { ownerUid: 'owner' });

    await withFirestore(db, async () => {
      const wrapped = functionsTest.wrap(myFunctions.remapGroupProgress);
      await assert.rejects(
        wrapped({ data: { groupId: 'g1', days: [] }, auth: null }),
        (err) => err.code === 'unauthenticated',
      );
    });
  });

  it('deletes schedule days that no longer belong to the plan', async () => {
    const db = new FakeFirestore();
    await setDoc(db, 'groups/g1', { ownerUid: 'owner', planConfig: { revision: 1 } });
    await setDoc(db, 'groups/g1/members/owner', { role: 'owner' });
    await setDoc(db, 'groups/g1/schedule/2026-09-01', { chapters: ['Isaiah 1'] });
    await setDoc(db, 'groups/g1/schedule/2026-09-02', { chapters: ['Isaiah 2'] });
    await setDoc(db, 'groups/g1/schedule/2026-09-03', { chapters: ['Jeremiah 1'] });

    await withFirestore(db, async () => {
      const wrapped = functionsTest.wrap(myFunctions.remapGroupProgress);
      await wrapped({
        data: {
          groupId: 'g1',
          expectedRevision: 1,
          days: [{ dateId: '2026-09-03', chapters: ['Jeremiah 1'] }],
        },
        auth: { uid: 'owner' },
      });
    });

    // The Isaiah days are gone.
    const dropped1 = await getDoc(db, 'groups/g1/schedule/2026-09-01');
    assert.equal(dropped1.exists, false);
    const dropped2 = await getDoc(db, 'groups/g1/schedule/2026-09-02');
    assert.equal(dropped2.exists, false);
    const kept = await getDoc(db, 'groups/g1/schedule/2026-09-03');
    assert.equal(kept.exists, true);
  });

  it('rejects a day whose dateId is missing or whose chapters are not strings', async () => {
    const db = new FakeFirestore();
    await setDoc(db, 'groups/g1', { ownerUid: 'owner' });

    const malformed = [
      { dateId: '', chapters: ['Jeremiah 1'] },          // empty dateId
      { dateId: '2026-09-01', chapters: 'not-an-array' }, // chapters not array
      { dateId: '2026-09-01', chapters: [1, 2, 3] },      // non-string chapters
      null,                                                // null entry
      'a string',                                          // wrong type
    ];

    await withFirestore(db, async () => {
      const wrapped = functionsTest.wrap(myFunctions.remapGroupProgress);
      for (const bad of malformed) {
        await assert.rejects(
          wrapped({
            data: { groupId: 'g1', days: [bad] },
            auth: { uid: 'owner' },
          }),
          (err) => err.code === 'invalid-argument',
          'should reject malformed day: ' + JSON.stringify(bad),
        );
      }
    });
  });

  // Seeds a Group with the `stored` schedule and another member's `ticks`
  // ([dateId, index]).
  async function seedGroup(db, { stored, revision, ticks }) {
    await setDoc(db, 'groups/g1', { ownerUid: 'owner', planConfig: { revision } });
    await setDoc(db, 'groups/g1/members/owner', { role: 'owner' });
    await setDoc(db, 'groups/g1/members/alice', { role: 'member' });
    for (const [dateId, chapters] of stored) {
      await setDoc(db, `groups/g1/schedule/${dateId}`, { chapters });
    }
    for (const [dateId, index] of ticks) {
      const entry = `groups/g1/progress/${dateId}/entries/alice`;
      await setDoc(db, entry, { done: true, count: 1, uid: 'alice', dateId });
      await setDoc(db, `${entry}/items/${index}`, { done: true });
    }
    await setDoc(db, 'groups/g1/progressSummary/data/entries/alice', {
      uid: 'alice',
      completed: ticks.length,
    });
  }

  async function assertRefusedUntouched(db, data) {
    const before = structuredClone([...db._docs.entries()]);
    await withFirestore(db, async () => {
      const wrapped = functionsTest.wrap(myFunctions.remapGroupProgress);
      await assert.rejects(
        wrapped({ data: { groupId: 'g1', ...data }, auth: { uid: 'owner' } }),
        (err) => err.code === 'failed-precondition',
      );
    });
    assert.deepStrictEqual([...db._docs.entries()], before);
  }

  // Shipped apps rewrite the schedule, then call without expectedRevision.
  const shippedCalls = {
    'the schedule is already the requested one': {
      stored: [['2026-09-03', ['Isaiah 1']], ['2026-09-04', ['Isaiah 2']]],
      days: [
        { dateId: '2026-09-03', chapters: ['Isaiah 1'] },
        { dateId: '2026-09-04', chapters: ['Isaiah 2'] },
      ],
    },
    'the request repeats a dateId (the last write won)': {
      stored: [['2026-09-03', ['Isaiah 2']]],
      days: [
        { dateId: '2026-09-03', chapters: ['Isaiah 1'] },
        { dateId: '2026-09-03', chapters: ['Isaiah 2'] },
      ],
    },
    'the new schedule has a day without chapters': {
      stored: [['2026-09-03', []], ['2026-09-04', ['Isaiah 1']]],
      days: [
        { dateId: '2026-09-03', chapters: [] },
        { dateId: '2026-09-04', chapters: ['Isaiah 1'] },
      ],
    },
    'leftover days remain beside the new ones': {
      stored: [['2026-08-20', ['Micah 1']], ['2026-09-03', ['Isaiah 1']]],
      days: [{ dateId: '2026-09-03', chapters: ['Isaiah 1'] }],
    },
    'a later reschedule already replaced the requested one': {
      stored: [['2026-09-10', ['Isaiah 1']]],
      days: [{ dateId: '2026-09-03', chapters: ['Isaiah 1'] }],
    },
  };
  for (const [name, { stored, days }] of Object.entries(shippedCalls)) {
    it(`refuses a shipped app's call and changes nothing when ${name}`, async () => {
      const db = new FakeFirestore();
      // Alice's tick is on a date the reschedule dropped.
      await seedGroup(db, { stored, revision: 2, ticks: [['2026-09-01', 0]] });
      await assertRefusedUntouched(db, { days });
    });
  }

  it('refuses an expectedRevision that a finished reschedule has overtaken', async () => {
    const db = new FakeFirestore();
    await seedGroup(db, {
      stored: [['2026-09-01', ['Isaiah 2']], ['2026-09-02', ['Isaiah 1']]],
      revision: 2,
      ticks: [['2026-09-01', 0]],
    });
    await assertRefusedUntouched(db, {
      expectedRevision: 1,
      days: [{ dateId: '2026-09-03', chapters: ['Isaiah 1'] }],
    });
  });

  it('accepts expectedRevision 0 for a Group that has never been rescheduled', async () => {
    const db = new FakeFirestore();
    await setDoc(db, 'groups/g1', { ownerUid: 'owner' });
    await setDoc(db, 'groups/g1/members/owner', { role: 'owner' });
    await setDoc(db, 'groups/g1/schedule/2026-09-01', { chapters: ['Isaiah 1'] });
    await withFirestore(db, async () => {
      const wrapped = functionsTest.wrap(myFunctions.remapGroupProgress);
      const result = await wrapped({
        data: {
          groupId: 'g1',
          expectedRevision: 0,
          days: [{ dateId: '2026-09-02', chapters: ['Isaiah 1'] }],
        },
        auth: { uid: 'owner' },
      });
      assert.equal(result.revision, 1);
    });
  });

  const DAY = (n) => `2026-09-${String(n).padStart(2, '0')}`;

  // A Group whose stored schedule is `stored` ({dateId: chapters}) and whose
  // members have ticked `marks` ({uid: {dateId: [index]}}). An entry given as
  // an object is stored as is, with no items.
  async function seedMarks(db, stored, marks) {
    await setDoc(db, 'groups/g1', {
      ownerUid: 'owner',
      planConfig: { revision: 4, books: ['Luke'] },
    });
    for (const [dateId, chapters] of Object.entries(stored)) {
      await setDoc(db, `groups/g1/schedule/${dateId}`, { chapters });
    }
    for (const [uid, byDate] of Object.entries(marks)) {
      for (const [dateId, ticks] of Object.entries(byDate)) {
        const entry = `groups/g1/progress/${dateId}/entries/${uid}`;
        if (!Array.isArray(ticks)) {
          await setDoc(db, entry, ticks);
          continue;
        }
        const ts = `read ${dateId}`;
        await setDoc(db, entry, {
          done: true, count: ticks.length, uid, groupId: 'g1', dateId, ts,
        });
        for (const i of ticks) await setDoc(db, `${entry}/items/${i}`, { done: true, ts });
      }
      await setDoc(db, `groups/g1/progressSummary/data/entries/${uid}`, {
        uid,
        completed: 99,
      });
    }
  }

  async function reschedule(db, days, expectedRevision = 4) {
    return withFirestore(db, () =>
      functionsTest.wrap(myFunctions.remapGroupProgress)({
        data: {
          groupId: 'g1',
          expectedRevision,
          days: Object.entries(days).map(([dateId, chapters]) => ({ dateId, chapters })),
        },
        auth: { uid: 'owner' },
      }));
  }

  // Everything `uid` has marked, as {dateId: [chapter]} on the stored schedule.
  // Every entry must agree with its own items. An entry kept only because its
  // date was read on marks nothing.
  function marksOf(db, uid) {
    const marks = {};
    for (const [path, data] of db._docs) {
      const m = path.match(/^groups\/g1\/progress\/([^/]+)\/entries\/([^/]+)$/);
      if (!m || m[2] !== uid) continue;
      const items = [...db._docs.keys()]
        .filter((k) => k.startsWith(`${path}/items/`))
        .map((k) => Number(k.split('/').pop()))
        .sort((a, b) => a - b);
      assert.equal(data.count, items.length, `${path} count`);
      if (items.length === 0) {
        assert.equal(data.done, false, `${path} done`);
        continue;
      }
      const chapters = db._docs.get(`groups/g1/schedule/${m[1]}`).chapters;
      assert.equal(data.done, items.length === chapters.length, `${path} done`);
      assert.equal(data.dateId, m[1]);
      assert.equal(data.groupId, 'g1');
      assert.equal(data.uid, uid);
      marks[m[1]] = items.map((i) => chapters[i]);
    }
    return marks;
  }
  const summaryOf = (db, uid) =>
    db._docs.get(`groups/g1/progressSummary/data/entries/${uid}`).completed;
  const itemPaths = (db, dateId, uid) =>
    [...db._docs.keys()].filter((k) =>
      k.startsWith(`groups/g1/progress/${dateId}/entries/${uid}/items/`));
  // The dates the app counts `uid` as having shown up on because of a mark.
  const shownUp = (db, uid) =>
    [...db._docs]
      .filter(([k, data]) =>
        k.startsWith('groups/g1/progress/') && k.endsWith(`/entries/${uid}`) &&
        data.read !== false)
      .map(([k]) => k.split('/')[3])
      .sort();

  // Four days of two chapters. The owner finished day 1; Alice is ahead, with
  // days 1-2 finished and half of day 3.
  const luke = {
    [DAY(1)]: ['Luke 1', 'Luke 2'],
    [DAY(2)]: ['Luke 3', 'Luke 4'],
    [DAY(3)]: ['Luke 5', 'Luke 6'],
    [DAY(4)]: ['Luke 7', 'Luke 8'],
  };
  const ahead = {
    owner: { [DAY(1)]: [0, 1] },
    alice: { [DAY(1)]: [0, 1], [DAY(2)]: [0, 1], [DAY(3)]: [0] },
  };
  const options = {
    stretch: {
      days: {
        [DAY(1)]: ['Luke 1', 'Luke 2'],
        [DAY(4)]: ['Luke 3', 'Luke 4'],
        [DAY(5)]: ['Luke 5', 'Luke 6'],
        [DAY(6)]: ['Luke 7', 'Luke 8'],
      },
      owner: { [DAY(1)]: ['Luke 1', 'Luke 2'] },
      alice: {
        [DAY(1)]: ['Luke 1', 'Luke 2'],
        [DAY(4)]: ['Luke 3', 'Luke 4'],
        [DAY(5)]: ['Luke 5'],
      },
    },
    'keep the finish': {
      days: {
        [DAY(1)]: ['Luke 1', 'Luke 2'],
        [DAY(3)]: ['Luke 3', 'Luke 4', 'Luke 5'],
        [DAY(4)]: ['Luke 6', 'Luke 7', 'Luke 8'],
      },
      owner: { [DAY(1)]: ['Luke 1', 'Luke 2'] },
      alice: {
        [DAY(1)]: ['Luke 1', 'Luke 2'],
        [DAY(3)]: ['Luke 3', 'Luke 4', 'Luke 5'],
      },
    },
    'chapters a day': {
      days: {
        [DAY(1)]: ['Luke 1', 'Luke 2'],
        [DAY(3)]: ['Luke 3'],
        [DAY(4)]: ['Luke 4'],
        [DAY(5)]: ['Luke 5'],
        [DAY(6)]: ['Luke 6'],
        [DAY(7)]: ['Luke 7'],
        [DAY(8)]: ['Luke 8'],
      },
      owner: { [DAY(1)]: ['Luke 1', 'Luke 2'] },
      alice: {
        [DAY(1)]: ['Luke 1', 'Luke 2'],
        [DAY(3)]: ['Luke 3'],
        [DAY(4)]: ['Luke 4'],
        [DAY(5)]: ['Luke 5'],
      },
    },
    'begin again': {
      days: {
        [DAY(3)]: ['Luke 1', 'Luke 2'],
        [DAY(4)]: ['Luke 3', 'Luke 4'],
        [DAY(5)]: ['Luke 5', 'Luke 6'],
        [DAY(6)]: ['Luke 7', 'Luke 8'],
      },
      owner: { [DAY(3)]: ['Luke 1', 'Luke 2'] },
      alice: {
        [DAY(3)]: ['Luke 1', 'Luke 2'],
        [DAY(4)]: ['Luke 3', 'Luke 4'],
        [DAY(5)]: ['Luke 5'],
      },
    },
  };
  for (const [name, { days, owner, alice }] of Object.entries(options)) {
    it(`${name}: every member's marks follow their chapters`, async () => {
      const db = new FakeFirestore();
      await seedMarks(db, luke, ahead);
      await reschedule(db, days);

      assert.deepStrictEqual(marksOf(db, 'owner'), owner);
      assert.deepStrictEqual(marksOf(db, 'alice'), alice);
      assert.equal(summaryOf(db, 'owner'), 2);
      assert.equal(summaryOf(db, 'alice'), 5);
      assert.deepStrictEqual(
        db._docs.get('groups/g1').planConfig,
        { revision: 5, books: ['Luke'] },
      );
      // Nothing is left under a date whose marks moved away.
      assert.deepStrictEqual(itemPaths(db, DAY(2), 'alice'), []);
    });
  }

  it('keeps every mark through two reschedules in a row', async () => {
    const db = new FakeFirestore();
    await seedMarks(db, luke, ahead);
    await reschedule(db, options['chapters a day'].days);
    await reschedule(db, options['begin again'].days, 5);

    assert.deepStrictEqual(marksOf(db, 'owner'), options['begin again'].owner);
    assert.deepStrictEqual(marksOf(db, 'alice'), options['begin again'].alice);
    assert.equal(summaryOf(db, 'alice'), 5);
  });

  it('moves a legacy whole-day mark as every chapter of that day', async () => {
    const db = new FakeFirestore();
    await seedMarks(db, luke, {
      alice: { [DAY(2)]: { done: true, uid: 'alice' } },
      ben: { [DAY(1)]: { done: true, count: 0 } },
    });
    await reschedule(db, options['chapters a day'].days);

    assert.deepStrictEqual(marksOf(db, 'alice'), {
      [DAY(3)]: ['Luke 3'],
      [DAY(4)]: ['Luke 4'],
    });
    assert.equal(summaryOf(db, 'alice'), 2);
    assert.deepStrictEqual(marksOf(db, 'ben'), { [DAY(1)]: ['Luke 1', 'Luke 2'] });
  });

  it('clears leftover items from a date it marks, and old items when a day shrinks', async () => {
    const db = new FakeFirestore();
    await seedMarks(db, luke, { alice: { [DAY(2)]: [0], [DAY(3)]: [0, 1] } });
    // Left under day 4 by a deleted entry: Firestore does not cascade.
    await setDoc(db, `groups/g1/progress/${DAY(4)}/entries/alice/items/1`, { done: true });
    await reschedule(db, {
      [DAY(3)]: ['Luke 6'],
      [DAY(4)]: ['Luke 3', 'Luke 4', 'Luke 5'],
    });

    assert.deepStrictEqual(marksOf(db, 'alice'), {
      [DAY(3)]: ['Luke 6'],
      [DAY(4)]: ['Luke 3', 'Luke 5'],
    });
  });

  it('gives each reading of a repeated chapter its own mark', async () => {
    const db = new FakeFirestore();
    await seedMarks(
      db,
      { [DAY(1)]: ['Psalms 1'], [DAY(2)]: ['Luke 1'], [DAY(3)]: ['Psalms 1'] },
      { alice: { [DAY(1)]: [0] }, ben: { [DAY(1)]: [0], [DAY(3)]: [0] } },
    );
    await reschedule(db, {
      [DAY(4)]: ['Psalms 1'],
      [DAY(5)]: ['Luke 1'],
      [DAY(6)]: ['Psalms 1'],
    });

    assert.deepStrictEqual(marksOf(db, 'alice'), { [DAY(4)]: ['Psalms 1'] });
    assert.deepStrictEqual(marksOf(db, 'ben'), {
      [DAY(4)]: ['Psalms 1'],
      [DAY(6)]: ['Psalms 1'],
    });
  });

  describe('marks an earlier reschedule orphaned', () => {
    it('are left alone while the rest still move', async () => {
      const db = new FakeFirestore();
      await seedMarks(db, luke, {
        alice: { '2026-08-01': [0], [DAY(2)]: [0, 1] },
        ben: { '2026-08-01': [0, 1] },
      });
      const orphans = () => [...db._docs].filter(([k]) => k.includes('2026-08-01'));
      const before = structuredClone(orphans());
      await reschedule(db, options.stretch.days);

      assert.deepStrictEqual(orphans(), before);
      assert.equal(
        db._docs.get(`groups/g1/progress/${DAY(4)}/entries/alice`).count, 2);
      assert.equal(summaryOf(db, 'alice'), 2);
      // Nothing of Ben's could be named, so his total is not zeroed.
      assert.equal(summaryOf(db, 'ben'), 99);
    });

    it('are cleared from a date the new schedule reuses, not passed off as its chapters', async () => {
      const db = new FakeFirestore();
      await seedMarks(db, luke, {
        alice: { [DAY(5)]: [0, 1], [DAY(6)]: [1], [DAY(3)]: [0] },
      });
      await reschedule(db, options.stretch.days);

      assert.deepStrictEqual(marksOf(db, 'alice'), { [DAY(5)]: ['Luke 5'] });
      assert.deepStrictEqual(itemPaths(db, DAY(6), 'alice'), []);
    });

    it('include a chapter position the day does not have', async () => {
      const db = new FakeFirestore();
      await seedMarks(db, luke, { alice: { [DAY(2)]: [0, 7], [DAY(3)]: [7] } });
      await reschedule(db, options.stretch.days);

      assert.equal(summaryOf(db, 'alice'), 1);
      assert.equal(
        db._docs.get(`groups/g1/progress/${DAY(4)}/entries/alice`).count, 1);
      assert.equal(itemPaths(db, DAY(3), 'alice').length, 1);
    });
  });

  it('dates moved marks when they were read and never as showing up that day', async () => {
    const db = new FakeFirestore();
    await seedMarks(db, luke, ahead);
    await reschedule(db, options.stretch.days);

    const entry = (n) => db._docs.get(`groups/g1/progress/${DAY(n)}/entries/alice`);
    assert.equal(entry(4).ts, `read ${DAY(2)}`);
    assert.equal(entry(4).read, false);
    // Day 1 did not move, so it still counts as the day it was read.
    assert.equal('read' in entry(1), false);
    assert.equal(entry(1).ts, `read ${DAY(1)}`);
  });

  it('never changes which past days a member showed up on', async () => {
    const db = new FakeFirestore();
    await seedMarks(db, luke, ahead);
    const before = shownUp(db, 'alice');
    assert.deepStrictEqual(before, [DAY(1), DAY(2), DAY(3)]);

    // Away from those dates, back onto some of them, and away again.
    const later = { [DAY(7)]: luke[DAY(1)], [DAY(8)]: luke[DAY(2)], [DAY(9)]: luke[DAY(3)] };
    for (const [i, days] of [later, options['begin again'].days, later].entries()) {
      await reschedule(db, days, 4 + i);
      assert.deepStrictEqual(shownUp(db, 'alice'), before);
      assert.equal(summaryOf(db, 'alice'), 5);
    }
    // What is left on such a date is the day itself, not its chapters.
    assert.deepStrictEqual(db._docs.get(`groups/g1/progress/${DAY(2)}/entries/alice`), {
      done: false, count: 0, uid: 'alice', groupId: 'g1', dateId: DAY(2), ts: `read ${DAY(2)}`,
    });
    assert.deepStrictEqual(itemPaths(db, DAY(2), 'alice'), []);
  });

  it('leaves nothing on a future date or a date only a move put a mark on', async () => {
    const db = new FakeFirestore();
    const future = { '2999-01-01': ['Luke 1'], '2999-01-02': ['Luke 2'] };
    await seedMarks(db, future, { alice: { '2999-01-01': [0] } });
    await reschedule(db, { [DAY(1)]: ['Luke 1'], [DAY(2)]: ['Luke 2'] });
    assert.equal(db._docs.has('groups/g1/progress/2999-01-01/entries/alice'), false);
    await reschedule(db, { [DAY(3)]: ['Luke 1'], [DAY(4)]: ['Luke 2'] }, 5);

    assert.equal(db._docs.has(`groups/g1/progress/${DAY(1)}/entries/alice`), false);
    assert.deepStrictEqual(marksOf(db, 'alice'), { [DAY(3)]: ['Luke 1'] });
    assert.deepStrictEqual(shownUp(db, 'alice'), []);
  });

  it('writes nothing at all when the commit fails', async () => {
    const db = new FakeFirestore();
    await seedMarks(db, luke, ahead);
    const before = structuredClone([...db._docs]);
    db.failCommit = true;
    await assert.rejects(reschedule(db, options.stretch.days), /commit failed/);
    assert.deepStrictEqual([...db._docs], before);

    // Nothing moved, so the same request can simply be sent again...
    db.failCommit = false;
    await reschedule(db, options.stretch.days);
    assert.deepStrictEqual(marksOf(db, 'alice'), options.stretch.alice);

    // ...and once it has worked, it is refused.
    const after = structuredClone([...db._docs]);
    await assert.rejects(
      reschedule(db, options.stretch.days),
      (err) => err.code === 'failed-precondition',
    );
    assert.deepStrictEqual([...db._docs], after);
  });

  it('rejects a new schedule that names a date twice, since one would be lost', async () => {
    const db = new FakeFirestore();
    await seedMarks(db, luke, ahead);
    const before = structuredClone([...db._docs]);
    await withFirestore(db, () =>
      assert.rejects(
        functionsTest.wrap(myFunctions.remapGroupProgress)({
          data: {
            groupId: 'g1',
            expectedRevision: 4,
            days: [
              { dateId: DAY(3), chapters: ['Luke 1'] },
              { dateId: DAY(3), chapters: ['Luke 2'] },
            ],
          },
          auth: { uid: 'owner' },
        }),
        (err) => err.code === 'invalid-argument',
      ));
    assert.deepStrictEqual([...db._docs], before);
  });
});

after(() => {
  admin.initializeApp = originalInit;
  admin.app = originalApp;
  functionsTest.cleanup();
});
