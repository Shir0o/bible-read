const {describe, it, afterEach} = require('mocha');
const assert = require('node:assert');
const admin = require('firebase-admin');

admin.initializeApp = () => {};
admin.app = () => ({ options: { projectId: 'demo' } });

const functionsTest = require('firebase-functions-test')({projectId: 'demo'});
const myFunctions = require('../index');
const {cleanupUserData} = require('../account-cleanup');
const {FakeFirestore} = require('./helpers/fake-firestore');

const originalFirestore = admin.firestore;

afterEach(() => {
  Object.defineProperty(admin, 'firestore', {
    value: originalFirestore,
    writable: true,
    configurable: true,
  });
});

async function seeded(docs) {
  const db = new FakeFirestore();
  for (const [path, data] of Object.entries(docs)) await db.seed(path, data);
  return db;
}

const silent = {error: () => {}};
const clean = (db, uid = 'u1') => cleanupUserData({db, uid, logger: silent});
const data = async (db, path) => (await db.read(path)).data();

/** A Group owned by `boss`, with u1 as a plain member. */
const group = (extra = {}) => ({
  'groups/g1': {ownerUid: 'boss', memberCount: 3, ...extra},
  'groups/g1/members/boss': {uid: 'boss', role: 'owner'},
  'groups/g1/members/u1': {uid: 'u1', role: 'member'},
  'groups/g1/members/u2': {uid: 'u2', role: 'member'},
});

describe('cleanupDeletedUser', () => {
  it('runs the cleanup and reports a partial one as a failed run', async () => {
    const db = await seeded({
      'users/u1/private/profile': {email: 'a@b.c'},
      'custom_plans/p1': {userId: 'u1'},
    });
    db.failing.add('likes');
    Object.defineProperty(admin, 'firestore', {
      value: () => db,
      writable: true,
      configurable: true,
    });
    const wrapped = functionsTest.wrap(myFunctions.cleanupDeletedUser);

    await assert.rejects(wrapped({uid: 'u1'}), /incomplete: likes/);
    // The steps after the failed one still ran.
    assert.deepEqual([...db._docs.keys()], []);

    db.failing.clear();
    await wrapped({uid: 'u1'});
  });
});

describe('cleanupUserData', () => {
  it('removes everything about the person and nothing about others', async () => {
    const about = {
      'users/u1': {name: 'Ann'},
      'users/u1/private/profile': {email: 'a@b.c'},
      'users/u1/catchUpReminders/2026-01-01': {uid: 'u1'},
      'users/u1/reading/2026-01-01/likes/u2': {uid: 'u2'},
      'users/u1/friendships/u2': {uid: 'u2'},
      'users/u2/friendships/u1': {uid: 'u1', name: 'Ann'},
      'custom_plans/p1': {userId: 'u1'},
      'bugReports/b1': {uid: 'u1'},
      'featureRequests/f1': {uid: 'u1'},
      'friendCodes/ABCD': {ownerUid: 'u1'},
      'daily_rewards/2025-08-01': {uid: 'u1'},
      'groups/g1/members/u1': {uid: 'u1', role: 'member'},
      'groups/g1/joinRequests/u1': {name: 'Ann'},
      'groups/g1/invites/u1': {recipientUid: 'u1', senderUid: 'boss'},
      'groups/g1/badges/u1': {badgeId: 'days_7'},
      'groups/g1/badge_log/u1_days_7': {uid: 'u1'},
      'groups/g1/callerActivity/a1': {uid: 'u1', type: 'share'},
      'groups/g1/callerReminders/2026-01-01_u1': {uid: 'u1'},
      'groups/g1/progressSummary/data/entries/u1': {completed: 3},
      'groups/g1/progress/2026-01-01/entries/u1': {uid: 'u1'},
      'groups/g1/progress/2026-01-01/entries/u1/items/0': {done: true},
      'groups/g1/read_log/2026-01-01/entries/u1': {uid: 'u1', name: 'Ann'},
      'groups/g1/read_log/2026-01-01/entries/u1/likes/u2': {uid: 'u2'},
      'groups/g1/read_log/2026-01-01/entries/u2/likes/u1': {uid: 'u1'},
      'read_logs/2025-08-01/entries/u2/comments/c1': {uid: 'u1', text: 'Hi'},
      // The app deleted this Group but may not delete what is under it.
      'groups/gone/callerActivity/a2': {uid: 'u1'},
    };
    const others = {
      'users/u2': {name: 'Bob'},
      'users/u2/friendships/u3': {uid: 'u3'},
      'custom_plans/p2': {userId: 'u2'},
      'groups/g1/badges/u2': {badgeId: 'days_7'},
      'groups/g1/callerActivity/a3': {uid: 'u2'},
      'groups/g1/callerReminders/2026-01-02_u2': {uid: 'u2'},
      'groups/g1/read_log/2026-01-01/entries/u2': {uid: 'u2'},
      'groups/g1/read_log/2026-01-01/entries/u2/likes/boss': {uid: 'boss'},
    };
    const db = await seeded({...group(), ...others, ...about});

    await clean(db);

    for (const path of Object.keys(about)) {
      assert.equal((await db.read(path)).exists, false, path);
    }
    for (const [path, value] of Object.entries(others)) {
      assert.deepEqual(await data(db, path), value, path);
    }
  });

  it('removes a deleted guest from the signup alert list', async () => {
    const db = await seeded({
      'signupAlerts/guests': {uids: ['u1', 'u2']},
    });

    await clean(db);

    assert.deepEqual(await data(db, 'signupAlerts/guests'), {uids: ['u2']});
  });

  it('leaves the signup alert list alone when the guest is not listed', async () => {
    const db = await seeded({
      'signupAlerts/guests': {uids: ['u2']},
    });

    await clean(db);

    assert.deepEqual(await data(db, 'signupAlerts/guests'), {uids: ['u2']});
  });

  it('keeps an invitation the person sent, without its sender', async () => {
    const db = await seeded({
      'groups/g1/invites/u9': {recipientUid: 'u9', senderUid: 'u1', senderName: 'Ann'},
    });
    await clean(db);
    assert.deepEqual(await data(db, 'groups/g1/invites/u9'), {
      recipientUid: 'u9',
      senderUid: '',
      senderName: '',
    });
  });

  describe('memberCount', () => {
    it('drops by one when only the function runs, however often', async () => {
      const db = await seeded(group());
      await clean(db);
      await clean(db);
      assert.equal((await data(db, 'groups/g1')).memberCount, 2);
    });

    it('does not drop twice when the app already decremented it', async () => {
      const db = await seeded({...group(), 'groups/g1': {ownerUid: 'boss', memberCount: 2}});
      await db.collection('groups').doc('g1').collection('members').doc('u1').delete();
      await clean(db);
      assert.equal((await data(db, 'groups/g1')).memberCount, 2);
    });

    it('is corrected when the app could only remove the membership', async () => {
      const db = await seeded(group());
      await db.collection('groups').doc('g1').collection('members').doc('u1').delete();
      await clean(db);
      assert.equal((await data(db, 'groups/g1')).memberCount, 2);
    });
  });

  describe('owned Groups', () => {
    it('hands the Group to an admin first', async () => {
      const db = await seeded({
        ...group(),
        'groups/g1/members/u2': {uid: 'u2', role: 'admin'},
      });
      await clean(db, 'boss');
      assert.deepEqual(await data(db, 'groups/g1'), {ownerUid: 'u2', memberCount: 2});
      assert.equal((await data(db, 'groups/g1/members/u2')).role, 'owner');
      assert.equal((await db.read('groups/g1/members/boss')).exists, false);
    });

    it('deletes the Group when nobody else is left', async () => {
      const db = await seeded({
        'groups/g1': {ownerUid: 'u1', memberCount: 1},
        'groups/g1/members/u1': {uid: 'u1', role: 'owner'},
        'groups/g1/schedule/2026-01-01': {chapters: ['Gen 1']},
      });
      await clean(db);
      assert.deepEqual([...db._docs.keys()], []);
    });
  });

  describe('caller roster', () => {
    const slot = (callerUid) => ({time: '07:00', callerUid});

    it('clears only the slots of the person', async () => {
      const db = await seeded({
        ...group({callRemindersEnabled: true}),
        'groups/g1/private/callSchedule': {1: slot('u1'), 3: slot('u2')},
      });
      await clean(db);
      assert.deepEqual(await data(db, 'groups/g1/private/callSchedule'), {3: slot('u2')});
      assert.equal((await data(db, 'groups/g1')).callRemindersEnabled, true);
    });

    it('turns reminders off when no caller is left, even after they left the Group', async () => {
      const db = await seeded({
        'groups/g1': {ownerUid: 'boss', memberCount: 1, callRemindersEnabled: true},
        'groups/g1/members/boss': {uid: 'boss', role: 'owner'},
        'groups/g1/private/callSchedule': {1: slot('u1')},
      });
      await clean(db);
      assert.deepEqual(await data(db, 'groups/g1/private/callSchedule'), {});
      assert.equal((await data(db, 'groups/g1')).callRemindersEnabled, false);
    });

    it('clears a legacy root roster', async () => {
      const db = await seeded(
        group({callRemindersEnabled: true, callSchedule: {1: slot('u1'), 2: slot('boss')}}),
      );
      await clean(db);
      const after = await data(db, 'groups/g1');
      assert.deepEqual(after.callSchedule, {2: slot('boss')});
      assert.equal(after.callRemindersEnabled, true);
    });

    it('ignores a stale root roster when a private one has callers', async () => {
      const db = await seeded({
        ...group({callRemindersEnabled: true, callSchedule: {1: slot('u1')}}),
        'groups/g1/private/callSchedule': {2: slot('u2')},
      });
      await clean(db);
      const after = await data(db, 'groups/g1');
      assert.deepEqual(after.callSchedule, {});
      assert.equal(after.callRemindersEnabled, true);
    });
  });
});
