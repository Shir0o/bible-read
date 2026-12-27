'use strict';

const assert = require('node:assert');
const firebase = require('firebase/compat/app').default;

const {
  asUser,
  assertFails,
  assertSucceeds,
  getTestEnv,
  seed,
} = require('../helpers/env');

const { increment, serverTimestamp } = firebase.firestore.FieldValue;

// Joining and leaving, sent as GroupService sends them: one batch that writes
// the membership and steps the Group's memberCount.
let nextId = 0;

async function seedGroup(data = {}, { code, members = [] } = {}) {
  const id = `g-membership-${nextId++}`;
  await seed(`groups/${id}`, {
    name: id,
    ownerUid: 'owner',
    isPublic: false,
    memberCount: 1 + members.length,
    ...data,
  });
  await seed(`groups/${id}/members/owner`, { uid: 'owner', role: 'owner' });
  for (const uid of members) {
    await seed(`groups/${id}/members/${uid}`, { uid, role: 'member' });
  }
  if (code) await seedCode(id, code);
  return id;
}

async function seedCode(id, code) {
  await seed(`joinCodes/${code}`, { groupId: id });
  await seed(`groups/${id}/private/code`, { code });
}

function memberRef(db, id, uid) {
  return db.doc(`groups/${id}/members/${uid}`);
}

function stageMember(batch, db, id, uid, extra = {}) {
  batch.set(
    memberRef(db, id, uid),
    {
      uid,
      role: 'member',
      joinedAt: serverTimestamp(),
      name: 'Reader',
      photoUrl: 'https://example.com/p.png',
      ...extra,
    },
    { merge: true },
  );
}

async function join(id, uid, { extra, count = { memberCount: increment(1) } } = {}) {
  const db = await asUser(uid);
  const batch = db.batch();
  stageMember(batch, db, id, uid, extra);
  if (count) batch.update(db.doc(`groups/${id}`), count);
  batch.delete(db.doc(`groups/${id}/joinRequests/${uid}`));
  return batch.commit();
}

async function leave(id, uid, { as = uid, count = { memberCount: increment(-1) } } = {}) {
  const db = await asUser(as);
  const batch = db.batch();
  batch.delete(memberRef(db, id, uid));
  if (count) batch.update(db.doc(`groups/${id}`), count);
  return batch.commit();
}

async function read(path) {
  let data;
  await (await getTestEnv()).withSecurityRulesDisabled(async (context) => {
    data = (await context.firestore().doc(path).get()).data();
  });
  return data;
}

async function assertCount(id, expected) {
  assert.equal((await read(`groups/${id}`)).memberCount, expected);
}

describe('joining a Group', () => {
  it('lets a reader join a public Group', async () => {
    const id = await seedGroup({ isPublic: true });
    await assertSucceeds(join(id, 'bob'));
    await assertCount(id, 2);
  });

  it('works on a Group that still carries legacy root fields', async () => {
    const id = await seedGroup({
      isPublic: true,
      joinCode: 'LEGACY',
      callSchedule: { '1': { time: '07:00', callerUid: 'owner' } },
    });
    await assertSucceeds(join(id, 'bob'));
    await assertSucceeds(leave(id, 'bob'));
    await assertCount(id, 1);
  });

  it('lets an invited reader join a private Group', async () => {
    const id = await seedGroup();
    await seed(`groups/${id}/invites/bob`, { recipientUid: 'bob' });
    await assertSucceeds(join(id, 'bob'));
  });

  it('lets an owner approve a join request from an older app', async () => {
    const id = await seedGroup();
    await seed(`groups/${id}/joinRequests/bob`, { uid: 'bob' });
    const db = await asUser('owner');
    const batch = db.batch();
    stageMember(batch, db, id, 'bob');
    batch.update(db.doc(`groups/${id}`), { memberCount: increment(1) });
    batch.delete(db.doc(`groups/${id}/joinRequests/bob`));
    await assertSucceeds(batch.commit());
  });

  it('lets a reader join without the count when the Group has none', async () => {
    const id = await seedGroup({ isPublic: true });
    await (await getTestEnv()).withSecurityRulesDisabled((context) =>
      context.firestore().doc(`groups/${id}`).update({
        memberCount: firebase.firestore.FieldValue.delete(),
      }),
    );
    // A reader may not make a count up.
    await assertFails(join(id, 'bob'));
    await assertSucceeds(join(id, 'bob', { count: null }));
    const db = await asUser('bob');
    await assertFails(db.doc(`groups/${id}`).set({ memberCount: 9 }, { merge: true }));
    await assertSucceeds(leave(id, 'bob', { count: null }));
  });

  it('denies joining twice', async () => {
    const id = await seedGroup({ isPublic: true });
    await assertSucceeds(join(id, 'bob'));
    await assertFails(join(id, 'bob'));
    await assertCount(id, 2);
  });

  it('denies joining on someone else\'s behalf', async () => {
    const id = await seedGroup({ isPublic: true });
    const db = await asUser('mallory');
    const batch = db.batch();
    stageMember(batch, db, id, 'bob');
    batch.update(db.doc(`groups/${id}`), { memberCount: increment(1) });
    await assertFails(batch.commit());
  });

  it('denies joining as anything but a member', async () => {
    const id = await seedGroup({ isPublic: true }, { code: 'RAA222' });
    await assertFails(join(id, 'bob', { extra: { role: 'admin' } }));
    await assertFails(join(id, 'bob', { extra: { role: 'owner', joinCode: 'RAA222' } }));
  });

  it('denies joining without counting it', async () => {
    const id = await seedGroup({ isPublic: true });
    await assertFails(join(id, 'bob', { count: null }));
  });
});

describe('joining a private Group with its code', () => {
  const withCode = (joinCode) => ({ extra: { joinCode } });

  it('lets a reader who sends the code join', async () => {
    const id = await seedGroup({}, { code: 'CAA222' });
    await assertSucceeds(join(id, 'bob', withCode('CAA222')));
    await assertCount(id, 2);
    // Later changes to the membership still follow the usual rules.
    const bob = memberRef(await asUser('bob'), id, 'bob');
    const owner = memberRef(await asUser('owner'), id, 'bob');
    await assertSucceeds(bob.update({ callerCheckIn: true }));
    await assertFails(bob.update({ role: 'admin' }));
    await assertSucceeds(owner.update({ role: 'admin' }));
    await assertFails(owner.update({ callerCheckIn: false }));
  });

  it('lets a reader preview the Group from the code before joining', async () => {
    const id = await seedGroup({}, { code: 'CBB222' });
    const db = await asUser('bob');
    await assertSucceeds(db.doc('joinCodes/CBB222').get());
    await assertSucceeds(db.doc(`groups/${id}`).get());
    await assertSucceeds(memberRef(db, id, 'bob').get());
  });

  it('denies no code, a wrong code and another Group\'s code', async () => {
    const id = await seedGroup({}, { code: 'CCC222' });
    await seedGroup({}, { code: 'CDD222' });
    await assertFails(join(id, 'bob'));
    await assertFails(join(id, 'bob', withCode('ZZZ999')));
    await assertFails(join(id, 'bob', withCode('CDD222')));
    await assertFails(join(id, 'bob', withCode(null)));
    await assertFails(join(id, 'bob', withCode({ code: 'CCC222' })));
  });

  it('denies any code when the Group has none', async () => {
    const id = await seedGroup();
    await assertFails(join(id, 'bob', withCode('ZZZ999')));
    await assertFails(join(id, 'bob', withCode(null)));
  });

  it('denies a regenerated code, even while its lookup lingers', async () => {
    const id = await seedGroup({}, { code: 'CEE222' });
    await seedCode(id, 'CEE333');
    await assertFails(join(id, 'bob', withCode('CEE222')));
    await assertSucceeds(join(id, 'bob', withCode('CEE333')));
  });

  it('keeps a removed member out unless they hold the current code', async () => {
    const id = await seedGroup({}, { code: 'CFF222', members: ['bob'] });
    await assertSucceeds(leave(id, 'bob', { as: 'owner' }));
    await assertFails(join(id, 'bob'));
    await seedCode(id, 'CFF333');
    await assertFails(join(id, 'bob', withCode('CFF222')));
    await assertCount(id, 1);
  });

  it('denies a code for a deleted or archived Group', async () => {
    const deleted = await seedGroup({ deletedAt: new Date() }, { code: 'CGG222' });
    const archived = await seedGroup({ isArchived: true }, { code: 'CHH222' });
    await assertFails(join(deleted, 'bob', withCode('CGG222')));
    await assertFails(join(archived, 'bob', withCode('CHH222')));
    // Nothing but the code document is left.
    await seedCode('g-membership-gone', 'CJJ222');
    await assertFails(join('g-membership-gone', 'bob', withCode('CJJ222')));
    await assertFails(
      join('g-membership-gone', 'bob', { ...withCode('CJJ222'), count: null }),
    );
  });

  it('shows the code only to those who may already read it', async () => {
    const id = await seedGroup({}, { code: 'CKK222' });
    await assertSucceeds(join(id, 'bob', withCode('CKK222')));
    const carol = await asUser('carol');
    await assertFails(carol.doc(`groups/${id}/private/code`).get());
    await assertFails(memberRef(carol, id, 'bob').get());
  });
});

describe('leaving a Group', () => {
  it('lets a plain member and an admin leave', async () => {
    const id = await seedGroup({}, { members: ['bob', 'ann'] });
    await seed(`groups/${id}/members/ann`, { role: 'admin' });
    await assertSucceeds(leave(id, 'bob'));
    await assertSucceeds(leave(id, 'ann'));
    await assertCount(id, 1);
  });

  it('lets an owner remove a member, and no plain member do so', async () => {
    const id = await seedGroup({}, { members: ['bob', 'mallory'] });
    await assertFails(leave(id, 'bob', { as: 'mallory' }));
    await assertSucceeds(leave(id, 'bob', { as: 'owner' }));
    await assertCount(id, 2);
  });

  it('lets a member leave an archived or deleted Group', async () => {
    for (const state of [{ isArchived: true }, { deletedAt: new Date() }]) {
      const id = await seedGroup(state, { members: ['bob'] });
      await assertSucceeds(leave(id, 'bob'));
    }
  });

  it('denies leaving twice', async () => {
    const id = await seedGroup({}, { members: ['bob'] });
    await assertSucceeds(leave(id, 'bob'));
    await assertFails(leave(id, 'bob'));
    await assertCount(id, 1);
  });

  it('never takes the count below zero, yet lets the member leave', async () => {
    const id = await seedGroup({ memberCount: 0 }, { members: ['bob'] });
    await assertFails(leave(id, 'bob'));
    await assertSucceeds(leave(id, 'bob', { count: null }));
  });

  it('lets a member leave what is left of a removed Group', async () => {
    await seed('groups/g-membership-missing/members/bob', { uid: 'bob' });
    await assertSucceeds(leave('g-membership-missing', 'bob', { count: null }));
  });

  it('denies leaving without counting it', async () => {
    const id = await seedGroup({}, { members: ['bob'] });
    await assertFails(leave(id, 'bob', { count: null }));
  });

  it('lets a member, or the owner removing them, find their records first', async () => {
    const id = await seedGroup({}, { members: ['bob'] });
    const day = `groups/${id}/progress/2026-01-10`;
    await seed(day, {});
    await seed(`${day}/entries/bob`, { uid: 'bob', groupId: id });
    await seed(`${day}/entries/bob/items/0`, { done: true });
    await seed(`groups/${id}/read_log/2026-01-10/entries/bob`, { uid: 'bob', groupId: id });
    for (const uid of ['bob', 'owner']) {
      const db = await asUser(uid);
      const entries = await assertSucceeds(
        db
          .collectionGroup('entries')
          .where('uid', '==', 'bob')
          .where('groupId', '==', id)
          .get(),
      );
      assert.equal(entries.size, 2);
      await assertSucceeds(db.collection(`groups/${id}/progress`).get());
      await assertSucceeds(db.collection(`${day}/entries/bob/items`).get());
      // The feed entry has no items; looking for them is refused.
      await assertFails(
        db.collection(`groups/${id}/read_log/2026-01-10/entries/bob/items`).get(),
      );
    }
  });

  it('lets the leaver delete their own records afterwards', async () => {
    const id = await seedGroup({}, { members: ['bob'] });
    const paths = [`groups/${id}/progressSummary/data/entries/bob`];
    for (let day = 10; day < 20; day++) {
      const entry = `groups/${id}/progress/2026-01-${day}/entries/bob`;
      paths.push(entry, `${entry}/items/0`, `${entry}/items/1`);
      paths.push(`groups/${id}/read_log/2026-01-${day}/entries/bob`);
    }
    for (const path of paths) await seed(path, { uid: 'bob', groupId: id });
    await assertSucceeds(leave(id, 'bob'));
    const db = await asUser('bob');
    // Only a member may look for them, so the app does that before leaving.
    await assertFails(db.collection(`groups/${id}/progress`).get());
    const batch = db.batch();
    for (const path of paths) batch.delete(db.doc(path));
    await assertSucceeds(batch.commit());
  });
});

describe('memberCount', () => {
  it('denies a change without a membership change', async () => {
    const id = await seedGroup({ isPublic: true }, { members: ['alice'] });
    for (const uid of ['alice', 'bob']) {
      const ref = (await asUser(uid)).doc(`groups/${id}`);
      await assertFails(ref.update({ memberCount: increment(1) }));
      await assertFails(ref.update({ memberCount: increment(-1) }));
    }
  });

  it('denies any step but one', async () => {
    const id = await seedGroup({ isPublic: true }, { members: ['alice'] });
    for (const count of [increment(2), increment(-1), increment(0), 7]) {
      await assertFails(join(id, 'bob', { count: { memberCount: count } }));
    }
    for (const count of [increment(-2), increment(1), 0]) {
      await assertFails(leave(id, 'alice', { count: { memberCount: count } }));
    }
    await assertCount(id, 2);
  });

  it('denies stepping twice in one batch', async () => {
    const id = await seedGroup({ isPublic: true });
    const db = await asUser('bob');
    const batch = db.batch();
    stageMember(batch, db, id, 'bob');
    batch.update(db.doc(`groups/${id}`), { memberCount: increment(1) });
    batch.update(db.doc(`groups/${id}`), { memberCount: increment(1) });
    await assertFails(batch.commit());
  });

  it('denies changing any other field along with it', async () => {
    const id = await seedGroup({ isPublic: true }, { members: ['alice'] });
    for (const extra of [{ name: 'x' }, { ownerUid: 'bob' }, { isPublic: false }]) {
      await assertFails(
        join(id, 'bob', { count: { memberCount: increment(1), ...extra } }),
      );
      await assertFails(
        leave(id, 'alice', { count: { memberCount: increment(-1), ...extra } }),
      );
    }
  });

  it('ends where it started after joining and leaving repeatedly', async () => {
    const id = await seedGroup({ isPublic: true });
    for (let i = 0; i < 3; i++) {
      await assertSucceeds(join(id, 'bob'));
      await assertSucceeds(leave(id, 'bob'));
    }
    await assertCount(id, 1);
  });
});
