'use strict';

const assert = require('node:assert');

const {
  runMarkCallAttendees,
  parseChapterRef,
  parseChapterRefs,
  computeSummaryFromReadingDates,
  weekdayFromDateKey,
  BOOKS,
} = require('../call-checkin');
const { FakeFirestore } = require('./helpers/fake-firestore');

const NOW = new Date('2026-03-04T16:00:00Z'); // Wednesday, 08:00 UTC
const DATE = '2026-03-04';
const WEEKDAY = '3';

async function seedGroup(db, { callerUid = 'caller', weekday = WEEKDAY } = {}) {
  await db.seed('groups/g1', {
    name: 'Study',
    ownerUid: callerUid,
    callRemindersEnabled: true,
  });
  await db.seed('groups/g1/private/callSchedule', {
    [weekday]: { time: '19:00', callerUid },
  });
  await db.seed(`groups/g1/members/${callerUid}`, {
    uid: callerUid,
    role: 'owner',
    name: 'Caller',
  });
  await db.seed(`groups/g1/schedule/${DATE}`, {
    chapters: ['John 3', 'Psalm 23'],
  });
  await db.seed(`users/${callerUid}/private/profile`, { timeZone: 'UTC' });
}

async function seedMember(db, uid, { callerCheckIn = false, name = 'Ada Lovelace' } = {}) {
  await db.seed(`groups/g1/members/${uid}`, {
    uid,
    role: 'member',
    name,
    ...(callerCheckIn ? { callerCheckIn: true } : {}),
  });
  await db.seed(`users/${uid}`, { name });
}

function fullTestamentLap(books, missingBook, missingChapter) {
  const lap = {};
  for (const [name, count] of books) {
    if (name === missingBook) {
      lap[name] = Array.from({ length: count }, (_, i) => i + 1).filter(
        (chapter) => chapter !== missingChapter,
      );
    } else {
      lap[name] = Array.from({ length: count }, (_, i) => i + 1);
    }
  }
  return lap;
}

describe('call check-in chapter parsing', () => {
  it('parses canonical references and common abbreviations', () => {
    assert.deepStrictEqual(parseChapterRef('John 3'), { book: 'John', chapter: 3 });
    assert.deepStrictEqual(parseChapterRef('Jn 3:16'), { book: 'John', chapter: 3 });
    assert.deepStrictEqual(parseChapterRef('Gen 1'), { book: 'Genesis', chapter: 1 });
    assert.deepStrictEqual(parseChapterRef('1 Cor 3'), { book: '1 Corinthians', chapter: 3 });
    assert.deepStrictEqual(parseChapterRef('I Corinthians 4'), {
      book: '1 Corinthians',
      chapter: 4,
    });
    assert.deepStrictEqual(parseChapterRef('Song of Songs 2'), {
      book: 'Song of Songs',
      chapter: 2,
    });
  });

  it('drops references that do not resolve or are out of range', () => {
    assert.strictEqual(parseChapterRef('John 22'), null);
    assert.strictEqual(parseChapterRef('Not a Book 1'), null);
    assert.strictEqual(parseChapterRef('John'), null);
    const refs = parseChapterRefs(['John 3', 'John 3', 'bogus', 'Psalm 23']);
    assert.deepStrictEqual([...refs.get('John')], [3]);
    assert.deepStrictEqual([...refs.get('Psalm')], [23]);
    assert.strictEqual(refs.size, 2);
  });

  it('computes weekdays from date keys (1 = Monday .. 7 = Sunday)', () => {
    assert.strictEqual(weekdayFromDateKey('2026-03-04'), 3);
    assert.strictEqual(weekdayFromDateKey('2026-03-08'), 7);
  });
});

describe('runMarkCallAttendees', () => {
  it('marks the day\'s Reading and Shown up for opted-in attendees in one step', async () => {
    const db = new FakeFirestore();
    await seedGroup(db);
    await seedMember(db, 'u2', { callerCheckIn: true });
    await seedMember(db, 'u3', { callerCheckIn: false });
    await db.seed('groups/g2/members/u2', { uid: 'u2', role: 'member' });

    const result = await runMarkCallAttendees({
      db,
      now: NOW,
      callerUid: 'caller',
      groupId: 'g1',
      date: DATE,
      uids: ['u2', 'u3'],
    });

    assert.deepStrictEqual(result, {
      marked: ['u2'],
      alreadyMarked: [],
      skipped: ['u3'],
    });

    const entry = await db.read(`groups/g1/progress/${DATE}/entries/u2`);
    assert.strictEqual(entry.exists, true);
    assert.strictEqual(entry.data().count, 2);
    const item0 = await db.read(`groups/g1/progress/${DATE}/entries/u2/items/0`);
    const item1 = await db.read(`groups/g1/progress/${DATE}/entries/u2/items/1`);
    assert.strictEqual(item0.exists, true);
    assert.strictEqual(item1.exists, true);
    const summaryEntry = await db.read('groups/g1/progressSummary/data/entries/u2');
    assert.strictEqual(summaryEntry.data().completed, 2);

    const reading = await db.read(`users/u2/reading/${DATE}`);
    assert.strictEqual(reading.data().read, true);
    const summary = await db.read('users/u2/summary/data');
    assert.strictEqual(summary.data().streak, 1);
    assert.strictEqual(summary.data().totalReadDays, 1);

    for (const gid of ['g1', 'g2']) {
      const log = await db.read(`groups/${gid}/read_log/${DATE}/entries/u2`);
      assert.strictEqual(log.exists, true);
      assert.strictEqual(log.data().name, 'Ada');
      assert.strictEqual(log.data().reading, 'John 3, Psalm 23');
      assert.strictEqual(log.data().groupId, gid);
    }

    const lap = await db.read('users/u2/read_through_state/current');
    assert.deepStrictEqual(lap.data(), {
      ot: { Psalm: [23] },
      nt: { John: [3] },
    });
    const readThroughs = await db.read('users/u2/read_throughs/auto_1');
    assert.strictEqual(readThroughs.exists, false);
  });

  it('is idempotent: a second check-in skips an already marked member', async () => {
    const db = new FakeFirestore();
    await seedGroup(db);
    await seedMember(db, 'u2', { callerCheckIn: true });

    const first = await runMarkCallAttendees({
      db,
      now: NOW,
      callerUid: 'caller',
      groupId: 'g1',
      date: DATE,
      uids: ['u2'],
    });
    const second = await runMarkCallAttendees({
      db,
      now: NOW,
      callerUid: 'caller',
      groupId: 'g1',
      date: DATE,
      uids: ['u2'],
    });

    assert.deepStrictEqual(first.marked, ['u2']);
    assert.deepStrictEqual(second, {
      marked: [],
      alreadyMarked: ['u2'],
      skipped: [],
    });
    const summary = await db.read('users/u2/summary/data');
    assert.strictEqual(summary.data().totalReadDays, 1);
  });

  // A Reschedule moved `ticked` of today's chapters here from another date.
  async function seedMoved(db, ticked) {
    await seedGroup(db);
    await seedMember(db, 'u2', { callerCheckIn: true });
    const entry = `groups/g1/progress/${DATE}/entries/u2`;
    await db.seed(entry, {
      done: ticked.length === 2, count: ticked.length, uid: 'u2', groupId: 'g1', dateId: DATE, read: false,
    });
    for (const i of ticked) await db.seed(`${entry}/items/${i}`, { done: true });
    await db.seed('groups/g1/progressSummary/data/entries/u2', { uid: 'u2', completed: 10 });
    // The lap those chapters counted towards has since been finished.
    await db.seed('users/u2/read_through_state/current', { ot: {}, nt: {} });
  }
  const checkIn = (db) => runMarkCallAttendees({
    db,
    now: NOW,
    callerUid: 'caller',
    groupId: 'g1',
    date: DATE,
    uids: ['u2'],
  });

  it('shows up a member whose Reading was only moved to today, crediting no chapter twice', async () => {
    const db = new FakeFirestore();
    await seedMoved(db, [0, 1]);

    assert.deepStrictEqual((await checkIn(db)).marked, ['u2']);

    const entry = await db.read(`groups/g1/progress/${DATE}/entries/u2`);
    assert.strictEqual(entry.data().count, 2);
    assert.strictEqual('read' in entry.data(), false);
    assert.strictEqual((await db.read(`users/u2/reading/${DATE}`)).data().read, true);
    assert.strictEqual((await db.read(`groups/g1/read_log/${DATE}/entries/u2`)).exists, true);
    const total = await db.read('groups/g1/progressSummary/data/entries/u2');
    assert.strictEqual(total.data().completed, 10);
    const lap = await db.read('users/u2/read_through_state/current');
    assert.deepStrictEqual(lap.data(), { ot: {}, nt: {} });

    // From here on it is an ordinary marked day.
    assert.deepStrictEqual((await checkIn(db)).alreadyMarked, ['u2']);
  });

  it('credits only the chapters a partly moved day was missing', async () => {
    const db = new FakeFirestore();
    await seedMoved(db, [0]);

    assert.deepStrictEqual((await checkIn(db)).marked, ['u2']);

    const total = await db.read('groups/g1/progressSummary/data/entries/u2');
    assert.strictEqual(total.data().completed, 11);
    const lap = await db.read('users/u2/read_through_state/current');
    assert.deepStrictEqual(lap.data(), { ot: { Psalm: [23] }, nt: {} });
  });

  it('detects a completed testament, records it, and announces a Milestone', async () => {
    const db = new FakeFirestore();
    await seedGroup(db);
    await seedMember(db, 'u2', { callerCheckIn: true });
    const ntBooks = BOOKS.slice(39);
    await db.seed('users/u2/read_through_state/current', {
      ot: {},
      nt: fullTestamentLap(ntBooks, 'John', 3),
    });

    const result = await runMarkCallAttendees({
      db,
      now: NOW,
      callerUid: 'caller',
      groupId: 'g1',
      date: DATE,
      uids: ['u2'],
    });

    assert.deepStrictEqual(result.marked, ['u2']);
    const lap = await db.read('users/u2/read_through_state/current');
    assert.deepStrictEqual(lap.data().nt, {});
    const readThroughs = await db.read('users/u2/read_throughs/auto_1');
    assert.strictEqual(readThroughs.exists, true);
    assert.strictEqual(readThroughs.data().scope, 'nt');
    assert.strictEqual(readThroughs.data().source, 'detected');
    assert.strictEqual(readThroughs.data().celebrated, false);
    const log = await db.read(`groups/g1/read_log/${DATE}/entries/u2`);
    assert.deepStrictEqual(log.data().milestone, { scope: 'nt', lapNumber: 1 });
  });

  it('derives a whole-Bible read-through when a testament pairs off', async () => {
    const db = new FakeFirestore();
    await seedGroup(db);
    await seedMember(db, 'u2', { callerCheckIn: true });
    const ntBooks = BOOKS.slice(39);
    await db.seed('users/u2/read_through_state/current', {
      ot: {},
      nt: fullTestamentLap(ntBooks, 'John', 3),
    });
    await db.seed('users/u2/read_throughs/ot1', {
      scope: 'ot',
      completedAt: new Date('2026-01-01T00:00:00Z'),
      datePrecision: 'day',
      source: 'detected',
      celebrated: true,
    });

    await runMarkCallAttendees({
      db,
      now: NOW,
      callerUid: 'caller',
      groupId: 'g1',
      date: DATE,
      uids: ['u2'],
    });

    const nt = await db.read('users/u2/read_throughs/auto_1');
    const bible = await db.read('users/u2/read_throughs/auto_2');
    assert.strictEqual(nt.data().scope, 'nt');
    assert.strictEqual(bible.data().scope, 'bible');
    assert.strictEqual(bible.data().source, 'derived');
    assert.strictEqual(bible.data().pairedOtId, 'ot1');
    assert.strictEqual(bible.data().pairedNtId, nt.id);
    const log = await db.read(`groups/g1/read_log/${DATE}/entries/u2`);
    assert.deepStrictEqual(log.data().milestone, {
      scope: 'nt',
      lapNumber: 1,
      wholeBibleLap: 1,
    });
  });

  it('rejects callers who are not today\'s assigned caller', async () => {
    const db = new FakeFirestore();
    await seedGroup(db, { callerUid: 'someone-else' });
    await seedMember(db, 'u2', { callerCheckIn: true });

    await assert.rejects(
      runMarkCallAttendees({
        db,
        now: NOW,
        callerUid: 'caller',
        groupId: 'g1',
        date: DATE,
        uids: ['u2'],
      }),
      (err) => err.code === 'permission-denied',
    );
  });

  it('rejects a date that is not today in the caller\'s timezone', async () => {
    const db = new FakeFirestore();
    await seedGroup(db);
    await seedMember(db, 'u2', { callerCheckIn: true });

    await assert.rejects(
      runMarkCallAttendees({
        db,
        now: new Date('2026-03-05T16:00:00Z'),
        callerUid: 'caller',
        groupId: 'g1',
        date: DATE,
        uids: ['u2'],
      }),
      (err) => err.code === 'failed-precondition',
    );
  });

  it('rejects when the date has no scheduled Reading', async () => {
    const db = new FakeFirestore();
    await seedGroup(db);
    await seedMember(db, 'u2', { callerCheckIn: true });
    await db.seed(`groups/g1/schedule/${DATE}`, { chapters: [] });

    await assert.rejects(
      runMarkCallAttendees({
        db,
        now: NOW,
        callerUid: 'caller',
        groupId: 'g1',
        date: DATE,
        uids: ['u2'],
      }),
      (err) => err.code === 'failed-precondition',
    );
  });

  it('rejects unauthenticated callers and malformed input', async () => {
    const db = new FakeFirestore();
    await seedGroup(db);

    await assert.rejects(
      runMarkCallAttendees({
        db,
        now: NOW,
        callerUid: null,
        groupId: 'g1',
        date: DATE,
        uids: ['u2'],
      }),
      (err) => err.code === 'unauthenticated',
    );
    await assert.rejects(
      runMarkCallAttendees({
        db,
        now: NOW,
        callerUid: 'caller',
        groupId: 'g1',
        date: 'not-a-date',
        uids: ['u2'],
      }),
      (err) => err.code === 'invalid-argument',
    );
    await assert.rejects(
      runMarkCallAttendees({
        db,
        now: NOW,
        callerUid: 'caller',
        groupId: 'g1',
        date: DATE,
        uids: [],
      }),
      (err) => err.code === 'invalid-argument',
    );
  });

  it('skips requested uids who are not members', async () => {
    const db = new FakeFirestore();
    await seedGroup(db);

    const result = await runMarkCallAttendees({
      db,
      now: NOW,
      callerUid: 'caller',
      groupId: 'g1',
      date: DATE,
      uids: ['ghost'],
    });

    assert.deepStrictEqual(result, {
      marked: [],
      alreadyMarked: [],
      skipped: ['ghost'],
    });
  });
});

describe('computeSummaryFromReadingDates', () => {
  it('counts consecutive days as a streak', () => {
    const summary = computeSummaryFromReadingDates(
      new Set([
        '2026-03-01',
        '2026-03-02',
        '2026-03-03',
        '2026-03-04',
      ]),
      '2026-03-04',
      null,
    );
    assert.strictEqual(summary.streak, 4);
    assert.strictEqual(summary.totalReadDays, 4);
    assert.strictEqual(summary.longestStreak, 4);
  });

  it('spends a monthly grace credit for a missed day inside a streak', () => {
    const summary = computeSummaryFromReadingDates(
      new Set(['2026-03-01', '2026-03-03', '2026-03-04']),
      '2026-03-04',
      null,
    );
    assert.strictEqual(summary.streak, 4);
    assert.strictEqual(summary.totalReadDays, 3);
    assert.strictEqual(summary.graceCreditsUsed, 1);
    assert.strictEqual(summary.graceCreditsAvailable, 1);
  });

  it('increments totalReadDays only when today was not already in the summary', () => {
    const withoutToday = computeSummaryFromReadingDates(
      new Set(['2026-03-04']),
      '2026-03-04',
      { totalReadDays: 10, pastMonthReadDates: [], longestStreak: 4 },
    );
    assert.strictEqual(withoutToday.totalReadDays, 11);
    assert.strictEqual(withoutToday.longestStreak, 4);

    const withToday = computeSummaryFromReadingDates(
      new Set(['2026-03-04']),
      '2026-03-04',
      { totalReadDays: 10, pastMonthReadDates: ['2026-03-04'], longestStreak: 4 },
    );
    assert.strictEqual(withToday.totalReadDays, 10);
  });
});
