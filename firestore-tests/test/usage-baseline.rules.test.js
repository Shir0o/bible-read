'use strict';

const {
  asAdmin,
  asUnauthenticated,
  asUser,
  assertFails,
  assertSucceeds,
  seed,
} = require('../helpers/env');

describe('usage baseline data', () => {
  before(async () => {
    await seed('metrics/usage_baseline', {
      generatedAt: '2026-03-09T03:00:00.000Z',
      throughWeek: '2026-03-02',
      appOpensSince: '2026-01-05',
      completedWeeks: 8,
      trackedWeeks: 8,
      baselineReady: true,
      weeks: [],
    });
  });

  it('lets a reader write and read only their own app-open events', async () => {
    const alice = await asUser('alice');
    const bob = await asUser('bob');
    const anon = await asUnauthenticated();

    await assertSucceeds(
      alice.doc('users/alice/app_opens/2026-03-04').set({
        opened: true,
        date: '2026-03-04',
      }),
    );
    await assertSucceeds(
      alice.doc('users/alice/app_opens/2026-03-04').get(),
    );
    await assertFails(bob.doc('users/alice/app_opens/2026-03-04').get());
    await assertFails(
      bob
        .doc('users/alice/app_opens/2026-03-04')
        .set({ opened: true, date: '2026-03-04' }),
    );
    await assertFails(anon.doc('users/alice/app_opens/2026-03-04').get());
    await assertSucceeds(
      alice.doc('users/alice/app_opens/2026-03-04').delete(),
    );
  });

  it('denies every client read and write of the usage baseline summary', async () => {
    const alice = await asUser('alice');
    const admin = await asAdmin('moderator');
    const anon = await asUnauthenticated();

    await assertFails(alice.doc('metrics/usage_baseline').get());
    await assertFails(admin.doc('metrics/usage_baseline').get());
    await assertFails(anon.doc('metrics/usage_baseline').get());
    await assertFails(
      alice.doc('metrics/usage_baseline').set({ baselineReady: true }),
    );
    await assertFails(
      admin.doc('metrics/usage_baseline').set({ baselineReady: true }),
    );
    await assertFails(alice.doc('metrics/usage_baseline').delete());
  });

  it('denies every client read and write of the website counts', async () => {
    await seed('webCounts/2026-03-04', { visits: 3 });
    for (const db of [
      await asUser('alice'),
      await asAdmin('moderator'),
      await asUnauthenticated(),
    ]) {
      await assertFails(db.doc('webCounts/2026-03-04').get());
      await assertFails(db.doc('webCounts/2026-03-04').set({ visits: 4 }));
    }
  });
});
