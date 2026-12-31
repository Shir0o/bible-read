'use strict';

const assert = require('node:assert');
const { FakeFirestore } = require('./helpers/fake-firestore');
const {
  computeUsageBaseline,
  computeAndStoreUsageBaseline,
} = require('../usage-baseline');
const { readUsageBaseline } = require('../read-usage-baseline');

const AS_OF = '2026-03-09'; // Monday: complete weeks end on 2026-03-08.
const NO_OPENS_YET = '2026-12-31';

function weekOf(summary, weekStart) {
  return summary.weeks.find((week) => week.weekStart === weekStart);
}

describe('usage baseline', () => {
  it('reports weekly openers, showing-up readers, days, and days per reader', () => {
    const summary = computeUsageBaseline({
      asOf: AS_OF,
      appOpensSince: '2026-01-05',
      readers: [
        {
          uid: 'a',
          readDates: ['2026-01-05', '2026-01-06', '2026-01-07'],
          openDates: ['2026-01-05', '2026-01-06'],
        },
        {
          uid: 'b',
          readDates: ['2026-01-05'],
          openDates: ['2026-01-05'],
        },
      ],
      generatedAt: '2026-03-09T03:00:00.000Z',
    });

    const week = weekOf(summary, '2026-01-05');
    assert.strictEqual(week.readersOpened, 2);
    assert.strictEqual(week.readersShownUp, 2);
    assert.strictEqual(week.daysShownUp, 4);
    assert.strictEqual(week.daysShownUpPerReader, 2);

    const quietWeek = weekOf(summary, '2026-01-12');
    assert.strictEqual(quietWeek.readersOpened, 0);
    assert.strictEqual(quietWeek.readersShownUp, 0);
    assert.strictEqual(quietWeek.daysShownUp, 0);
    assert.strictEqual(quietWeek.daysShownUpPerReader, 0);
  });

  it('excludes opted-out readers from every metric, including past reading weeks', () => {
    const summary = computeUsageBaseline({
      asOf: AS_OF,
      appOpensSince: '2026-01-05',
      readers: [
        {
          uid: 'opted-in',
          readDates: ['2026-01-05'],
          openDates: ['2026-01-05'],
          optedOut: false,
        },
        {
          uid: 'opted-out',
          createdAt: '2026-01-05T10:00:00Z',
          readDates: ['2026-01-05', '2026-01-06', '2026-01-07'],
          openDates: ['2026-01-05', '2026-01-06', '2026-01-07'],
          optedOut: true,
        },
      ],
    });

    const week = weekOf(summary, '2026-01-05');
    assert.strictEqual(week.readersOpened, 1);
    assert.strictEqual(week.readersShownUp, 1);
    assert.strictEqual(week.daysShownUp, 1);
    assert.strictEqual(week.daysShownUpPerReader, 1);
    assert.strictEqual(week.newReaders, 0);
  });

  it('reports new readers and 1/2/4/8-week retention', () => {
    const cohortWeek = '2026-01-05';
    const summary = computeUsageBaseline({
      asOf: AS_OF,
      appOpensSince: '2026-01-05',
      readers: [
        {
          uid: 'new-a',
          createdAt: '2026-01-05T10:00:00Z',
          readDates: ['2026-01-05', '2026-01-12', '2026-02-02'],
          openDates: ['2026-03-02'],
        },
        {
          uid: 'new-b',
          createdAt: '2026-01-07T10:00:00Z',
          openDates: ['2026-01-12', '2026-01-05'],
          readDates: ['2026-02-23'],
        },
        {
          uid: 'new-c',
          createdAt: '2026-01-06T10:00:00Z',
          readDates: ['2026-01-19', '2026-02-02'],
        },
      ],
    });

    const cohort = weekOf(summary, cohortWeek);
    assert.strictEqual(cohort.newReaders, 3);
    assert.strictEqual(cohort.retainedAfter1Week, 2);
    assert.strictEqual(cohort.retainedAfter2Weeks, 1);
    assert.strictEqual(cohort.retainedAfter4Weeks, 2);
    assert.strictEqual(cohort.retainedAfter8Weeks, 1);

    // A later cohort whose 8-week window has not closed yet.
    const laterCohort = weekOf(summary, '2026-01-12');
    assert.strictEqual(laterCohort.retainedAfter8Weeks, null);
    assert.strictEqual(laterCohort.retainedAfter1Week, 0);
  });

  it('works out past weeks from reading records and leaves untracked open counts null', () => {
    const summary = computeUsageBaseline({
      asOf: '2026-01-26', // Monday; complete weeks through 2026-01-19.
      appOpensSince: '2026-01-07', // First tracked open mid-week.
      readers: [
        {
          uid: 'reader',
          createdAt: '2025-12-20T10:00:00Z',
          readDates: ['2025-12-29', '2026-01-07'],
          openDates: ['2026-01-07', '2026-01-12', '2026-01-19'],
        },
      ],
    });

    const historical = weekOf(summary, '2025-12-29');
    assert.strictEqual(historical.readersOpened, null);
    assert.strictEqual(historical.readersShownUp, 1);

    const partialTrackedWeek = weekOf(summary, '2026-01-05');
    assert.strictEqual(partialTrackedWeek.readersOpened, null);
    assert.strictEqual(partialTrackedWeek.readersShownUp, 1);

    assert.strictEqual(weekOf(summary, '2026-01-12').readersOpened, 1);
    assert.strictEqual(weekOf(summary, '2026-01-19').readersOpened, 1);
    assert.strictEqual(summary.appOpensSince, '2026-01-07');
    assert.strictEqual(summary.trackedWeeks, 2);
    assert.strictEqual(summary.baselineReady, true);
  });

  it('requires two complete tracked weeks before the baseline is ready', () => {
    const readers = [
      {
        uid: 'reader',
        openDates: ['2026-01-05', '2026-01-06'],
        readDates: ['2026-01-05', '2026-01-06'],
      },
    ];

    const oneWeek = computeUsageBaseline({
      asOf: '2026-01-12', // Monday; only 2026-01-05..11 is complete.
      appOpensSince: '2026-01-05',
      readers,
    });
    assert.strictEqual(oneWeek.completedWeeks, 1);
    assert.strictEqual(oneWeek.trackedWeeks, 1);
    assert.strictEqual(oneWeek.baselineReady, false);

    const twoWeeks = computeUsageBaseline({
      asOf: '2026-01-19', // Monday; 2026-01-05 and 2026-01-12 complete.
      appOpensSince: '2026-01-05',
      readers,
    });
    assert.strictEqual(twoWeeks.completedWeeks, 2);
    assert.strictEqual(twoWeeks.trackedWeeks, 2);
    assert.strictEqual(twoWeeks.baselineReady, true);
    assert.strictEqual(twoWeeks.throughWeek, '2026-01-12');
  });

  it('derives the app-open tracking start from the earliest open event', () => {
    const summary = computeUsageBaseline({
      asOf: '2026-01-19',
      readers: [
        {
          uid: 'reader',
          readDates: ['2025-12-29'],
          openDates: ['2026-01-05'],
        },
      ],
    });
    assert.strictEqual(summary.appOpensSince, '2026-01-05');
    assert.strictEqual(weekOf(summary, '2025-12-29').readersOpened, null);
    assert.strictEqual(weekOf(summary, '2026-01-05').readersOpened, 1);
  });

  it('excludes the in-progress week and handles no data', () => {
    const summary = computeUsageBaseline({
      asOf: AS_OF,
      appOpensSince: '2026-01-05',
      readers: [
        {
          uid: 'reader',
          readDates: ['2026-03-09'], // Current week, not complete yet.
          openDates: ['2026-03-09'],
        },
      ],
    });
    assert.strictEqual(summary.completedWeeks, 0);
    assert.strictEqual(summary.throughWeek, null);
    assert.strictEqual(summary.baselineReady, false);

    const empty = computeUsageBaseline({ asOf: AS_OF, appOpensSince: NO_OPENS_YET });
    assert.deepStrictEqual(empty.weeks, []);
    assert.strictEqual(empty.baselineReady, false);
  });

  it('adds up the website counts from its first full week', () => {
    const summary = computeUsageBaseline({
      asOf: '2026-01-26',
      appOpensSince: '2026-01-05',
      readers: [
        {
          uid: 'both',
          openDates: ['2026-01-12', '2026-01-13'],
          webOpenDates: ['2026-01-13'],
        },
        { uid: 'phone', openDates: ['2026-01-12'] },
        {
          uid: 'opted-out',
          openDates: ['2026-01-12'],
          webOpenDates: ['2026-01-12'],
          optedOut: true,
        },
      ],
      webCounts: {
        '2026-01-07': { visits: 4 },
        '2026-01-12': { visits: 2, guestStarts: 1 },
        '2026-01-18': { visits: 3, inviteVisits: 1, accounts: 1 },
      },
    });

    assert.strictEqual(summary.websiteSince, '2026-01-07');
    assert.strictEqual(weekOf(summary, '2026-01-05').website, null);
    assert.deepStrictEqual(weekOf(summary, '2026-01-12').website, {
      visits: 5,
      inviteVisits: 1,
      guestStarts: 1,
      accounts: 1,
      readersOpened: 1,
    });
    assert.deepStrictEqual(weekOf(summary, '2026-01-19').website, {
      visits: 0,
      inviteVisits: 0,
      guestStarts: 0,
      accounts: 0,
      readersOpened: 0,
    });
    assert.strictEqual(summary.websiteTrackedWeeks, 2);
  });

  it('stores totals only, with no identifiers or reader content', () => {
    const summary = computeUsageBaseline({
      asOf: AS_OF,
      appOpensSince: '2026-01-05',
      readers: [
        {
          uid: 'secret-uid-alice',
          createdAt: '2026-01-05T10:00:00Z',
          readDates: ['2026-01-05'],
          openDates: ['2026-01-05'],
        },
        {
          uid: 'secret-uid-bob',
          createdAt: '2026-01-06T10:00:00Z',
          readDates: ['2026-01-06'],
          openDates: ['2026-01-06'],
        },
      ],
    });

    const serialized = JSON.stringify(summary);
    assert.strictEqual(serialized.includes('uid'), false);
    assert.strictEqual(serialized.includes('secret-uid'), false);
    assert.strictEqual(serialized.includes('alice'), false);
    assert.strictEqual(serialized.includes('bob'), false);
    for (const week of summary.weeks) {
      assert.deepStrictEqual(Object.keys(week).sort(), [
        'daysShownUp',
        'daysShownUpPerReader',
        'newReaders',
        'readersOpened',
        'readersShownUp',
        'retainedAfter1Week',
        'retainedAfter2Weeks',
        'retainedAfter4Weeks',
        'retainedAfter8Weeks',
        'website',
        'weekStart',
      ]);
    }
  });
});

describe('usage baseline storage', () => {
  it('reads reading history, app opens, opt-outs, and account creation dates', async () => {
    const db = new FakeFirestore();
    await db.seed('users/u1', { name: 'Alice' });
    await db.seed('users/u1/reading/2026-01-05', { read: true });
    await db.seed('users/u1/reading/2026-01-06', { read: false });
    await db.seed('users/u1/app_opens/2026-01-05', { opened: true });
    await db.seed('users/u1/app_opens/2026-01-06', { opened: false });
    await db.seed('users/u2', { name: 'Bob' });
    await db.seed('users/u2/reading/2026-01-05', { read: true });
    await db.seed('users/u2/app_opens/2026-01-05', { opened: true });
    await db.seed('users/u2/settings/general', { usageMeasurementEnabled: false });
    await db.seed('users/u3', { name: 'Carol', createdAt: '2026-01-07T10:00:00Z' });
    // An anonymous guest reader has Auth data and subcollections but no root
    // users/{uid} profile document.
    await db.seed('users/u4/reading/2026-01-05', { read: true });
    await db.seed('users/u4/app_opens/2026-01-05', { opened: true, web: true });
    await db.seed('webCounts/2026-01-05', { visits: 3, guestStarts: 1 });

    const auth = {
      listUsers: async () => ({
        users: [
          { uid: 'u1', metadata: { creationTime: '2026-01-05T10:00:00Z' } },
          { uid: 'u2', metadata: { creationTime: '2026-01-05T10:00:00Z' } },
          { uid: 'u4', metadata: { creationTime: '2026-01-06T10:00:00Z' } },
        ],
      }),
    };

    const summary = await computeAndStoreUsageBaseline(db, {
      auth,
      now: new Date('2026-01-19T03:00:00Z'),
      appOpensSince: '2026-01-05',
    });

    const week = weekOf(summary, '2026-01-05');
    assert.strictEqual(week.readersShownUp, 2); // u1 and anonymous guest u4.
    assert.strictEqual(week.daysShownUp, 2);
    assert.strictEqual(week.readersOpened, 2);
    assert.strictEqual(week.website.visits, 3);
    assert.strictEqual(week.website.readersOpened, 1);
    // u1 and u4 from Auth, u3 from the profile; opted-out u2 excluded.
    assert.strictEqual(week.newReaders, 3);

    const stored = await readUsageBaseline(db);
    assert.deepStrictEqual(stored, summary);
    const storedWeek = weekOf(stored, '2026-01-05');
    assert.strictEqual(storedWeek.readersShownUp, 2);
    assert.strictEqual(JSON.stringify(stored).includes('Alice'), false);
  });
});
