'use strict';

const {
  asAdmin,
  asUnauthenticated,
  asUser,
  assertFails,
  assertSucceeds,
  seed,
} = require('../helpers/env');

describe('experiment switches', () => {
  before(async () => {
    await seed('experiments/test_experiment', {
      enabled: true,
      startDate: '2026-03-02',
      endDate: '2026-03-15',
    });
  });

  it('lets any authenticated reader read the switch', async () => {
    const alice = await asUser('alice');
    const bob = await asUser('bob');
    const guest = await asUser('guest-1', {
      firebase: { sign_in_provider: 'anonymous' },
    });
    await assertSucceeds(alice.doc('experiments/test_experiment').get());
    await assertSucceeds(bob.doc('experiments/test_experiment').get());
    await assertSucceeds(guest.doc('experiments/test_experiment').get());
  });

  it('denies reading a switch while unauthenticated', async () => {
    const anon = await asUnauthenticated();
    await assertFails(anon.doc('experiments/test_experiment').get());
  });

  it('denies client writes even for admins', async () => {
    const alice = await asUser('alice');
    const admin = await asAdmin('moderator');
    await assertFails(
      alice.doc('experiments/another_experiment').set({ enabled: true }),
    );
    await assertFails(
      alice.doc('experiments/test_experiment').update({ enabled: false }),
    );
    await assertFails(alice.doc('experiments/test_experiment').delete());
    await assertFails(
      admin.doc('experiments/test_experiment').update({ enabled: false }),
    );
  });
});
