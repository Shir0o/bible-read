'use strict';

const assert = require('node:assert');

const {
  asUnauthenticated,
  asUser,
  assertFails,
  assertSucceeds,
  seed,
} = require('../helpers/env');

describe('users/{userId} profile', () => {
  before(async () => {
    await seed('users/alice', { displayName: 'Alice' });
    await seed('users/bob', { displayName: 'Bob' });
  });

  it('lets any signed-in user read a profile', async () => {
    const bob = await asUser('bob');
    await assertSucceeds(bob.doc('users/alice').get());
  });

  it('denies profile reads to unauthenticated clients', async () => {
    const anon = await asUnauthenticated();
    await assertFails(anon.doc('users/alice').get());
  });

  it('denies listing profiles so accounts cannot be enumerated', async () => {
    const bob = await asUser('bob');
    await assertFails(bob.collection('users').get());
  });

  it('hides legacy sensitive fields from other readers until migrated', async () => {
    await seed('users/legacy-user', {
      displayName: 'Legacy',
      email: 'legacy@example.com',
      fcmToken: 'legacy-token',
    });
    const bob = await asUser('bob');
    const owner = await asUser('legacy-user');
    await assertFails(bob.doc('users/legacy-user').get());
    await assertSucceeds(owner.doc('users/legacy-user').get());
  });

  it('lets the owner write their profile', async () => {
    const alice = await asUser('alice');
    await assertSucceeds(alice.doc('users/alice').set({ displayName: 'Alice' }));
  });

  it('denies profile writes by other users', async () => {
    const bob = await asUser('bob');
    await assertFails(bob.doc('users/alice').set({ displayName: 'Hacked' }));
  });

  const privilegedFields = {
    admin: true,
    isAdmin: true,
    role: 'admin',
    roles: ['admin'],
  };

  for (const [field, value] of Object.entries(privilegedFields)) {
    it(`denies an owner setting ${field} on create`, async () => {
      const mallory = await asUser('mallory');
      await assertFails(
        mallory
          .doc('users/mallory')
          .set({ displayName: 'Mallory', [field]: value }),
      );
    });

    it(`denies an owner setting ${field} on update`, async () => {
      const alice = await asUser('alice');
      await assertFails(alice.doc('users/alice').update({ [field]: value }));
    });
  }

  it('does not grant bug report access after attempted self-promotion', async () => {
    await seed('bugReports/alice-report', { uid: 'alice', title: 'Broken' });
    const bob = await asUser('bob');
    await assertFails(bob.doc('users/bob').update({ admin: true }));
    await assertFails(bob.doc('bugReports/alice-report').get());
    await assertFails(bob.doc('bugReports/alice-report').delete());
  });
});

describe('users/{userId}/private/profile metadata', () => {
  it('lets only the owner read and write valid private profile data', async () => {
    const alice = await asUser('alice');
    const bob = await asUser('bob');
    const anon = await asUnauthenticated();

    await assertSucceeds(
      alice.doc('users/alice/private/profile').set({
        email: 'alice@example.com',
        fcmToken: 'token-123',
        timeZone: 'America/Los_Angeles',
        language: 'es',
      }),
    );
    await assertSucceeds(alice.doc('users/alice/private/profile').get());
    await assertFails(bob.doc('users/alice/private/profile').get());
    await assertFails(anon.doc('users/alice/private/profile').get());
    await assertFails(
      bob
        .doc('users/alice/private/profile')
        .set({ email: 'bob@example.com' }),
    );
  });

  it('denies non-profile documents and invalid private profile shapes', async () => {
    const alice = await asUser('alice');
    await assertFails(
      alice.doc('users/alice/private/friendCode').set({ code: 'ABC12345' }),
    );
    await assertFails(
      alice.doc('users/alice/private/profile').set({ unexpected: 'value' }),
    );
    await assertFails(
      alice.doc('users/alice/private/profile').set({
        email: 'x'.repeat(321),
      }),
    );
    await assertFails(
      alice.doc('users/alice/private/profile').set({
        fcmToken: 'x'.repeat(4097),
      }),
    );
    await assertFails(
      alice.doc('users/alice/private/profile').set({
        timeZone: 'x'.repeat(65),
      }),
    );
    await assertFails(
      alice.doc('users/alice/private/profile').set({
        language: 'x'.repeat(17),
      }),
    );
  });

  it('lets the owner delete their private profile', async () => {
    const alice = await asUser('alice');
    await seed('users/alice/private/profile', { email: 'alice@example.com' });
    await assertFails(
      (await asUser('bob')).doc('users/alice/private/profile').delete(),
    );
    await assertSucceeds(alice.doc('users/alice/private/profile').delete());
  });
});

describe('legacy sensitive fields on users/{userId}', () => {
  it('denies creating a profile with email or fcmToken', async () => {
    const newUser = await asUser('new-user');
    await assertFails(
      newUser
        .doc('users/new-user')
        .set({ displayName: 'New', email: 'new@example.com' }),
    );
    await assertFails(
      newUser
        .doc('users/new-user')
        .set({ displayName: 'New', fcmToken: 'token-1' }),
    );
  });

  it('denies adding or changing email/fcmToken on update', async () => {
    await seed('users/plain', { displayName: 'Plain' });
    const plain = await asUser('plain');
    await assertFails(
      plain.doc('users/plain').update({ email: 'plain@example.com' }),
    );
    await assertFails(plain.doc('users/plain').update({ fcmToken: 'tok' }));

    await seed('users/legacy', {
      displayName: 'Legacy',
      email: 'legacy@example.com',
      fcmToken: 'legacy-token',
    });
    const legacy = await asUser('legacy');
    await assertFails(
      legacy.doc('users/legacy').update({ email: 'changed@example.com' }),
    );
    await assertFails(
      legacy.doc('users/legacy').update({ fcmToken: 'changed-token' }),
    );
  });

  it('allows unchanged legacy fields and their removal during migration', async () => {
    await seed('users/legacy-keep', {
      displayName: 'Keep',
      email: 'keep@example.com',
      fcmToken: 'keep-token',
    });
    const keep = await asUser('legacy-keep');
    await assertSucceeds(
      keep.doc('users/legacy-keep').update({ displayName: 'Kept' }),
    );
    await assertSucceeds(
      keep.doc('users/legacy-keep').set({ displayName: 'Kept' }),
    );
    await assertSucceeds(keep.doc('users/legacy-keep').get());
    await assertFails(
      keep.doc('users/legacy-keep').update({ email: 'new@example.com' }),
    );
  });
});

// Every collection gated by `read, write: if auth.uid == userId`.
describe('owner-only user collections', () => {
  const ownerOnlyDocs = [
    'nudges/bob',
    'notificationPrefs/likes',
    'settings/theme',
    'plan_progress/plan-1',
    'bible_books/Genesis',
    'read_throughs/rt-1',
    'read_through_state/old-testament',
    'summary/overall',
  ];

  before(async () => {
    for (const doc of ownerOnlyDocs) {
      await seed(`users/alice/${doc}`, { value: 1 });
    }
  });

  for (const doc of ownerOnlyDocs) {
    it(`lets the owner read and write users/alice/${doc}`, async () => {
      const alice = await asUser('alice');
      await assertSucceeds(alice.doc(`users/alice/${doc}`).get());
      await assertSucceeds(alice.doc(`users/alice/${doc}`).set({ value: 2 }));
    });

    it(`denies other users on users/alice/${doc}`, async () => {
      const bob = await asUser('bob');
      const anon = await asUnauthenticated();
      await assertFails(bob.doc(`users/alice/${doc}`).get());
      await assertFails(bob.doc(`users/alice/${doc}`).set({ value: 3 }));
      await assertFails(anon.doc(`users/alice/${doc}`).get());
    });
  }
});

// The friend graph is retired (ADR-0003): no rules block exists for these
// collections any more, so every path is denied outright — including to the
// owner, whose client no longer writes here either. ADR-0012 Friendships live
// at `friendships`, a fresh name, so a leftover pre-#833 `friends` doc can
// never resurrect; see friends.rules.test.js.
describe('retired friend collections', () => {
  const retiredDocs = [
    'friends/bob',
    'friendRequestsSent/bob',
    'friendRequestsReceived/bob',
    'friendStreakInvites/bob',
    'friendStreakLinks/bob',
  ];

  for (const doc of retiredDocs) {
    it(`denies everyone on users/alice/${doc}`, async () => {
      const alice = await asUser('alice');
      const bob = await asUser('bob');
      const anon = await asUnauthenticated();
      await assertFails(alice.doc(`users/alice/${doc}`).get());
      await assertFails(alice.doc(`users/alice/${doc}`).set({ value: 1 }));
      await assertFails(bob.doc(`users/alice/${doc}`).get());
      await assertFails(bob.doc(`users/alice/${doc}`).set({ value: 1 }));
      await assertFails(anon.doc(`users/alice/${doc}`).get());
    });
  }
});

describe('users/{userId}/reading likes', () => {
  before(async () => {
    await seed('users/alice/reading/2026-01-01', { chapters: 3 });
    await seed('users/alice/reading/2026-01-01/likes/bob', { liked: true });
  });

  it('lets only the owner write the reading entry', async () => {
    const alice = await asUser('alice');
    const bob = await asUser('bob');
    await assertSucceeds(
      alice.doc('users/alice/reading/2026-01-02').set({ chapters: 2 }),
    );
    await assertFails(bob.doc('users/alice/reading/2026-01-02').set({ chapters: 2 }));
  });

  it('lets the liker manage only their own like', async () => {
    const bob = await asUser('bob');
    await assertSucceeds(
      bob.doc('users/alice/reading/2026-01-01/likes/bob').set({ liked: true }),
    );
    await assertFails(
      bob.doc('users/alice/reading/2026-01-01/likes/carol').set({ liked: true }),
    );
  });

  it('lets only the entry owner or the liker read a like', async () => {
    const alice = await asUser('alice');
    const bob = await asUser('bob');
    const carol = await asUser('carol');
    await assertSucceeds(alice.doc('users/alice/reading/2026-01-01/likes/bob').get());
    await assertSucceeds(bob.doc('users/alice/reading/2026-01-01/likes/bob').get());
    await assertFails(carol.doc('users/alice/reading/2026-01-01/likes/bob').get());
  });
});

describe('users/{userId}/notifications', () => {
  before(async () => {
    await seed('users/alice/notifications/note-1', {
      senderUid: 'bob',
      body: 'hello',
    });
  });

  it('lets only the owner read their notifications', async () => {
    const alice = await asUser('alice');
    const bob = await asUser('bob');
    await assertSucceeds(alice.doc('users/alice/notifications/note-1').get());
    await assertFails(bob.doc('users/alice/notifications/note-1').get());
  });

  it('denies client creation of a notification', async () => {
    const bob = await asUser('bob');
    await assertFails(
      bob.doc('users/alice/notifications/note-2').set({ senderUid: 'bob', body: 'hi' }),
    );
    await assertFails(
      bob
        .doc('users/alice/notifications/note-3')
        .set({ senderUid: 'carol', body: 'hi' }),
    );
  });

  it('lets only the owner update or delete', async () => {
    const alice = await asUser('alice');
    const bob = await asUser('bob');
    await assertSucceeds(
      alice.doc('users/alice/notifications/note-1').update({ read: true }),
    );
    await assertFails(
      bob.doc('users/alice/notifications/note-1').update({ read: true }),
    );
    await assertSucceeds(alice.doc('users/alice/notifications/note-1').delete());
  });
});

describe('collection-group likes cleanup', () => {
  before(async () => {
    await seed('groups/g1/read_log/2026-01-01/entries/bob/likes/alice', {
      uid: 'alice',
      name: 'Alice',
    });
    await seed('groups/g1/read_log/2026-01-01/entries/bob/likes/carol', {
      uid: 'carol',
      name: 'Carol',
    });
  });

  it('lets a reader query and delete only their own likes', async () => {
    const alice = await asUser('alice');
    const bob = await asUser('bob');
    const aliceLikes = await assertSucceeds(
      alice.collectionGroup('likes').where('uid', '==', 'alice').get(),
    );
    assert.equal(aliceLikes.docs.length, 1);
    await assertFails(
      bob.collectionGroup('likes').where('uid', '==', 'alice').get(),
    );
    await assertFails(
      bob
        .doc('groups/g1/read_log/2026-01-01/entries/bob/likes/alice')
        .delete(),
    );
    await assertSucceeds(
      alice
        .doc('groups/g1/read_log/2026-01-01/entries/bob/likes/alice')
        .delete(),
    );
  });
});
