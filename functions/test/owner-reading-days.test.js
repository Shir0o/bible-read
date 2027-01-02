'use strict';

const assert = require('node:assert');

const { runOwnerReadingDays } = require('../owner-reading-days');
const { FakeFirestore } = require('./helpers/fake-firestore');

const OWNER_UID = 'owner-uid-example';
const MEMBER_UID = 'member-uid-example';
const STRANGER_UID = 'stranger-uid-example';
const OWNER_GROUP = 'secret-group-id-xyz';
const OTHER_GROUP = 'other-secret-group-id';
const TOKEN = 'example-owner-reading-token-0123456789';

const stamp = (iso) => ({ toDate: () => new Date(iso) });

async function seedReaders(db) {
  await db.seed(`groups/${OWNER_GROUP}`, { name: 'Secret Group Name' });
  await db.seed(`groups/${OTHER_GROUP}`, { name: 'Other Secret Group Name' });
  await db.seed(`groups/${OWNER_GROUP}/members/${OWNER_UID}`, { uid: OWNER_UID });
  await db.seed(`groups/${OWNER_GROUP}/members/${MEMBER_UID}`, { uid: MEMBER_UID });
  await db.seed(`groups/${OWNER_GROUP}/members/${STRANGER_UID}`, { uid: STRANGER_UID });
  await db.seed(`groups/${OTHER_GROUP}/members/${STRANGER_UID}`, { uid: STRANGER_UID });

  // Owner: an out-of-range day, a day with readAt, a day only with older group
  // times, an unmarked day with a stale entry, and a day found only in a group.
  await db.seed(`users/${OWNER_UID}/reading/2025-12-31`, {
    read: true,
    readAt: stamp('2025-12-31T15:00:00Z'),
  });
  await db.seed(`users/${OWNER_UID}/reading/2026-01-01`, {
    read: true,
    readAt: stamp('2026-01-01T15:00:00Z'),
  });
  await db.seed(`users/${OWNER_UID}/reading/2026-01-03`, { read: true });
  await db.seed(`groups/${OWNER_GROUP}/read_log/2026-01-03/entries/${OWNER_UID}`, {
    uid: OWNER_UID,
    dateId: '2026-01-03',
    timestamp: stamp('2026-01-03T18:00:00Z'),
    name: 'Secret Owner Name',
    reading: 'Secret Reading Chapter',
    groupId: OWNER_GROUP,
  });
  await db.seed('groups/another-group/read_log/2026-01-03/entries/owner-uid-example', {
    uid: OWNER_UID,
    dateId: '2026-01-03',
    timestamp: stamp('2026-01-03T16:00:00Z'),
    name: 'Secret Owner Name',
    reading: 'Secret Reading Chapter',
    groupId: 'another-group',
  });
  await db.seed(`users/${OWNER_UID}/reading/2026-01-04`, { read: true });
  await db.seed(`groups/${OWNER_GROUP}/read_log/2026-01-04/entries/${OWNER_UID}`, {
    uid: OWNER_UID,
    dateId: '2026-01-04',
    timestamp: stamp('2026-01-04T13:15:00Z'),
    name: 'Secret Owner Name',
    reading: 'Secret Reading Chapter',
    groupId: OWNER_GROUP,
  });
  await db.seed(`users/${OWNER_UID}/reading/2026-01-05`, { read: false });
  await db.seed(`groups/${OWNER_GROUP}/read_log/2026-01-05/entries/${OWNER_UID}`, {
    uid: OWNER_UID,
    dateId: '2026-01-05',
    timestamp: stamp('2026-01-05T12:00:00Z'),
  });
  await db.seed(`groups/${OWNER_GROUP}/read_log/2026-01-06/entries/${OWNER_UID}`, {
    uid: OWNER_UID,
    dateId: '2026-01-06',
    timestamp: stamp('2026-01-06T19:00:00Z'),
    name: 'Secret Owner Name',
    reading: 'Secret Reading Chapter',
    groupId: OWNER_GROUP,
  });
  await db.seed(`groups/${OTHER_GROUP}/read_log/2026-01-06/entries/${OWNER_UID}`, {
    uid: OWNER_UID,
    dateId: '2026-01-06',
    timestamp: stamp('2026-01-06T15:30:00Z'),
    name: 'Secret Owner Name',
    reading: 'Secret Reading Chapter',
    groupId: OTHER_GROUP,
  });

  // Member of the owner's Group: a different day.
  await db.seed(`users/${MEMBER_UID}`, { name: 'Secret Member Name' });
  await db.seed(`users/${MEMBER_UID}/reading/2026-01-02`, {
    read: true,
    readAt: stamp('2026-01-02T09:00:00Z'),
  });
  await db.seed(`groups/${OWNER_GROUP}/read_log/2026-01-02/entries/${MEMBER_UID}`, {
    uid: MEMBER_UID,
    dateId: '2026-01-02',
    timestamp: stamp('2026-01-02T09:00:00Z'),
    name: 'Secret Member Name',
    reading: 'Secret Member Reading',
    groupId: OWNER_GROUP,
  });

  // Stranger outside the owner's Group: another different day.
  await db.seed(`users/${STRANGER_UID}`, { name: 'Secret Stranger Name' });
  await db.seed(`users/${STRANGER_UID}/reading/2026-01-05`, {
    read: true,
    readAt: stamp('2026-01-05T11:00:00Z'),
  });
  await db.seed(`groups/${OTHER_GROUP}/read_log/2026-01-05/entries/${STRANGER_UID}`, {
    uid: STRANGER_UID,
    dateId: '2026-01-05',
    timestamp: stamp('2026-01-05T11:00:00Z'),
    name: 'Secret Stranger Name',
    reading: 'Secret Stranger Reading',
    groupId: OTHER_GROUP,
  });
}

function makeRequest(db, overrides = {}) {
  const params = new URLSearchParams(overrides.params ?? {
    from: '2026-01-01',
    to: '2026-01-05',
  });
  return {
    method: overrides.method ?? 'GET',
    authorization: 'authorization' in overrides
      ? overrides.authorization
      : `Bearer ${TOKEN}`,
    searchParams: params,
    db,
    adminUid: 'adminUid' in overrides ? overrides.adminUid : OWNER_UID,
    ownerToken: 'ownerToken' in overrides ? overrides.ownerToken : TOKEN,
    logger: overrides.logger ?? { error() {} },
  };
}

function noReadDb() {
  return new Proxy({}, {
    get() {
      throw new Error('Firestore should not be read');
    },
  });
}

describe('ownerReadingDays', () => {
  it('returns only the owner\'s days, and nothing about any other reader', async () => {
    const db = new FakeFirestore();
    await seedReaders(db);

    const result = await runOwnerReadingDays(makeRequest(db));

    assert.strictEqual(result.status, 200);
    assert.deepStrictEqual(result.body, {
      days: [
        { date: '2026-01-01', marked_at: '2026-01-01T15:00:00.000Z' },
        { date: '2026-01-03', marked_at: '2026-01-03T16:00:00.000Z' },
        { date: '2026-01-04', marked_at: '2026-01-04T13:15:00.000Z' },
      ],
    });
    const text = JSON.stringify(result.body);
    for (const hidden of [
      OWNER_UID,
      MEMBER_UID,
      STRANGER_UID,
      '2026-01-02',
      '2026-01-05',
      'Secret Member Name',
      'Secret Stranger Name',
      'Secret Member Reading',
      'Secret Stranger Reading',
    ]) {
      assert.ok(!text.includes(hidden), `body contains ${hidden}`);
    }
  });

  it('refuses a uid query parameter with 400 and no Firestore read', async () => {
    const result = await runOwnerReadingDays(makeRequest(noReadDb(), {
      params: {
        from: '2026-01-01',
        to: '2026-01-05',
        uid: MEMBER_UID,
      },
    }));
    assert.strictEqual(result.status, 400);
  });

  it('refuses a missing, wrong, or longer token with 401 and no Firestore read', async () => {
    for (const authorization of [
      undefined,
      '',
      `Bearer ${TOKEN}-extra`,
      `Bearer ${'x'.repeat(TOKEN.length)}`,
      TOKEN,
    ]) {
      const result = await runOwnerReadingDays(
        makeRequest(noReadDb(), { authorization }),
      );
      assert.strictEqual(result.status, 401, String(authorization));
    }
  });

  it('answers 503 when the token or ADMIN_UID is missing or the token is short', async () => {
    const requests = [
      { adminUid: undefined },
      { adminUid: '' },
      { ownerToken: undefined },
      { ownerToken: '' },
      { ownerToken: 'short-token' },
      { ownerToken: 'x', authorization: 'Bearer ' },
    ];
    for (const overrides of requests) {
      const result = await runOwnerReadingDays(makeRequest(noReadDb(), overrides));
      assert.strictEqual(result.status, 503, JSON.stringify(overrides));
    }
  });

  it('includes a day found only in the owner\'s Group entries once, at the earliest time', async () => {
    const db = new FakeFirestore();
    await seedReaders(db);

    const result = await runOwnerReadingDays(makeRequest(db, {
      params: { from: '2026-01-03', to: '2026-01-06' },
    }));

    assert.strictEqual(result.status, 200);
    assert.deepStrictEqual(result.body, {
      days: [
        { date: '2026-01-03', marked_at: '2026-01-03T16:00:00.000Z' },
        { date: '2026-01-04', marked_at: '2026-01-04T13:15:00.000Z' },
        { date: '2026-01-06', marked_at: '2026-01-06T15:30:00.000Z' },
      ],
    });
  });

  it('leaves out a day unmarked in the owner\'s record, even with an old Group entry', async () => {
    const db = new FakeFirestore();
    await seedReaders(db);

    const result = await runOwnerReadingDays(makeRequest(db));

    assert.strictEqual(result.status, 200);
    assert.deepStrictEqual(
      result.body.days.map((day) => day.date),
      ['2026-01-01', '2026-01-03', '2026-01-04'],
    );
  });

  it('never returns Group ids, Group names, names or readings from entries', async () => {
    const db = new FakeFirestore();
    await seedReaders(db);

    const result = await runOwnerReadingDays(makeRequest(db));

    assert.strictEqual(result.status, 200);
    const text = JSON.stringify(result.body);
    for (const hidden of [
      OWNER_GROUP,
      OTHER_GROUP,
      'another-group',
      'Secret Group Name',
      'Other Secret Group Name',
      'Secret Owner Name',
      'Secret Reading Chapter',
      'name',
      'reading',
    ]) {
      assert.ok(!text.includes(hidden), `body contains ${hidden}`);
    }
  });

  it('refuses POST, malformed dates, reversed ranges and ranges over 400 days', async () => {
    const cases = [
      [{ method: 'POST' }, 405],
      [{ params: { from: '2026-02-30', to: '2026-03-01' } }, 400],
      [{ params: { from: '2026-1-1', to: '2026-01-02' } }, 400],
      [{ params: { from: 'not-a-date', to: '2026-01-02' } }, 400],
      [{ params: { to: '2026-01-02' } }, 400],
      [{ params: { from: '2026-01-05', to: '2026-01-01' } }, 400],
      [{ params: { from: '2025-01-01', to: '2026-02-05' } }, 400],
    ];
    for (const [overrides, status] of cases) {
      const result = await runOwnerReadingDays(
        makeRequest(noReadDb(), overrides),
      );
      assert.strictEqual(result.status, status, JSON.stringify(overrides));
    }
  });
});
