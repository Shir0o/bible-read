'use strict';

const assert = require('node:assert');

const {
  asUnauthenticated,
  asUser,
  assertFails,
  assertSucceeds,
  seed,
} = require('../helpers/env');

const PRIVATE_GROUP = 'g-private';
const PUBLIC_GROUP = 'g-public';
const JOIN_GROUP = 'g-join';

async function seedGroup(groupId, ownerUid, isPublic) {
  await seed(`groups/${groupId}`, { ownerUid, isPublic, name: groupId });
  await seed(`groups/${groupId}/members/${ownerUid}`, { uid: ownerUid, role: 'owner' });
}

describe('groups/{groupId} document', () => {
  before(async () => {
    await seedGroup(PRIVATE_GROUP, 'owner', false);
    await seedGroup(PUBLIC_GROUP, 'owner', true);
    await seed(`groups/${PRIVATE_GROUP}/members/alice`, { uid: 'alice', role: 'member' });
    await seed(`groups/${PRIVATE_GROUP}/members/admin-user`, { uid: 'admin-user', role: 'admin' });
  });

  it('lets any signed-in user read a group by id as a preview', async () => {
    const anon = await asUnauthenticated();
    const bob = await asUser('bob');
    await assertFails(anon.doc(`groups/${PRIVATE_GROUP}`).get());
    await assertSucceeds(bob.doc(`groups/${PRIVATE_GROUP}`).get());
  });

  it('limits group listing to public groups and owned groups', async () => {
    const bob = await asUser('bob');
    const owner = await asUser('owner');
    await assertFails(bob.collection('groups').get());
    const publicGroups = await assertSucceeds(
      bob.collection('groups').where('isPublic', '==', true).get(),
    );
    assert.ok(publicGroups.docs.map((d) => d.id).includes(PUBLIC_GROUP));
    assert.ok(!publicGroups.docs.map((d) => d.id).includes(PRIVATE_GROUP));
    const ownedGroups = await assertSucceeds(
      owner.collection('groups').where('ownerUid', '==', 'owner').get(),
    );
    assert.ok(ownedGroups.docs.map((d) => d.id).includes(PRIVATE_GROUP));
  });

  it('lets any signed-in user create a group', async () => {
    const dave = await asUser('dave');
    await assertSucceeds(
      dave.doc('groups/g-dave').set({ ownerUid: 'dave', isPublic: false }),
    );
  });

  it('denies creating a group that carries a callSchedule', async () => {
    const dave = await asUser('dave');
    await assertFails(
      dave.doc('groups/g-dave-schedule').set({
        ownerUid: 'dave',
        isPublic: false,
        callSchedule: {
          '3': { time: '19:00', callerUid: 'dave' },
        },
      }),
    );
  });

  it('denies creating a group that carries a joinCode', async () => {
    const dave = await asUser('dave');
    await assertFails(
      dave.doc('groups/g-dave-code').set({
        ownerUid: 'dave',
        isPublic: true,
        joinCode: 'ABC234',
      }),
    );
  });

  it('lets the owner update, and denies other members', async () => {
    const owner = await asUser('owner');
    const alice = await asUser('alice');
    await assertSucceeds(
      owner.doc(`groups/${PRIVATE_GROUP}`).update({ name: 'renamed' }),
    );
    await assertFails(
      alice.doc(`groups/${PRIVATE_GROUP}`).update({ name: 'renamed' }),
    );
    await assertFails(
      alice.doc(`groups/${PRIVATE_GROUP}`).update({ name: 'alice-renamed' }),
    );
  });

  it('lets admins update, but not plain members', async () => {
    const admin = await asUser('admin-user');
    const alice = await asUser('alice');
    await assertSucceeds(
      admin.doc(`groups/${PRIVATE_GROUP}`).update({ name: 'admin-renamed' }),
    );
    await assertFails(alice.doc(`groups/${PRIVATE_GROUP}`).update({ name: 'nope' }));
  });

  it('denies deletes by users who are not owner or admin', async () => {
    const alice = await asUser('alice');
    await assertFails(alice.doc(`groups/${PRIVATE_GROUP}`).delete());
  });
});

describe('groups/{groupId}/members', () => {
  before(async () => {
    await seedGroup(PRIVATE_GROUP, 'owner', false);
    await seedGroup(PUBLIC_GROUP, 'owner', true);
    await seed(`groups/${PRIVATE_GROUP}/members/alice`, { uid: 'alice', role: 'member' });
    await seed(`groups/${PRIVATE_GROUP}/members/admin-user`, {
      uid: 'admin-user',
      role: 'admin',
    });
    // isOwner() resolves through the group document, so it must exist.
    await seed('groups/g-dave', { ownerUid: 'dave', isPublic: false });
    // Dedicated group for tests that mint memberships, so carol never becomes
    // a member of the group other describes rely on treating her as an outsider.
    await seedGroup(JOIN_GROUP, 'owner', false);
    await seed(`groups/${JOIN_GROUP}/members/admin-user`, {
      uid: 'admin-user',
      role: 'admin',
    });
  });

  it('denies roster reads to non-members and allows members', async () => {
    const alice = await asUser('alice');
    const carol = await asUser('carol');
    await assertSucceeds(alice.doc(`groups/${PRIVATE_GROUP}/members/owner`).get());
    await assertFails(carol.doc(`groups/${PRIVATE_GROUP}/members/alice`).get());
    await assertSucceeds(carol.doc(`groups/${PRIVATE_GROUP}/members/carol`).get());
  });

  it('lets the owner create their own member record', async () => {
    const dave = await asUser('dave');
    await assertSucceeds(
      dave.doc('groups/g-dave/members/dave').set({ uid: 'dave', role: 'owner' }),
    );
  });

  it('lets a user join a public group', async () => {
    const alice = await asUser('alice');
    await assertSucceeds(
      alice.doc(`groups/${PUBLIC_GROUP}/members/alice`).set({ uid: 'alice', role: 'member' }),
    );
  });

  it('denies joining a private group without an invitation', async () => {
    const carol = await asUser('carol');
    await assertFails(
      carol.doc(`groups/${PRIVATE_GROUP}/members/carol`).set({ uid: 'carol', role: 'member' }),
    );
  });

  it('lets a user join a private group holding an invitation', async () => {
    const carol = await asUser('carol');
    await seed(`groups/${JOIN_GROUP}/invites/carol`, { invitedBy: 'owner' });
    await assertSucceeds(
      carol.doc(`groups/${JOIN_GROUP}/members/carol`).set({ uid: 'carol', role: 'member' }),
    );
  });

  it('denies a member promoting themselves', async () => {
    const alice = await asUser('alice');
    await assertFails(
      alice.doc(`groups/${PRIVATE_GROUP}/members/alice`).set({ uid: 'alice', role: 'admin' }),
    );
  });

  it('denies member deletes by non-admins', async () => {
    const alice = await asUser('alice');
    await assertFails(alice.doc(`groups/${PRIVATE_GROUP}/members/admin-user`).delete());
  });

  it('lets a member set their own caller check-in agreement', async () => {
    const alice = await asUser('alice');
    const path = `groups/${PRIVATE_GROUP}/members/alice`;
    await assertSucceeds(alice.doc(path).update({ callerCheckIn: true }));
    await assertFails(alice.doc(path).update({ callerCheckIn: 'yes' }));
  });

  it('denies owners and admins changing another member\'s caller check-in agreement', async () => {
    const owner = await asUser('owner');
    const admin = await asUser('admin-user');
    const alice = await asUser('alice');
    const path = `groups/${PRIVATE_GROUP}/members/alice`;
    await assertSucceeds(alice.doc(path).update({ callerCheckIn: true }));
    await assertFails(owner.doc(path).update({ callerCheckIn: false }));
    await assertFails(admin.doc(path).update({ callerCheckIn: false }));
    await assertSucceeds(alice.doc(path).update({ callerCheckIn: false }));
    await assertFails(owner.doc(path).update({ callerCheckIn: true }));
    await assertFails(admin.doc(path).update({ callerCheckIn: true }));
  });
});

describe('groups/{groupId}/invites', () => {
  before(async () => {
    await seedGroup(PRIVATE_GROUP, 'owner', false);
    await seed(`groups/${PRIVATE_GROUP}/members/alice`, { uid: 'alice', role: 'member' });
  });

  it('lets owners and admins send invites, and denies members', async () => {
    const owner = await asUser('owner');
    const alice = await asUser('alice');
    await assertSucceeds(
      owner.doc(`groups/${PRIVATE_GROUP}/invites/carol`).set({ invitedBy: 'owner' }),
    );
    await assertFails(
      alice.doc(`groups/${PRIVATE_GROUP}/invites/dave`).set({ invitedBy: 'alice' }),
    );
  });

  it('lets the recipient read and delete their own invite', async () => {
    const carol = await asUser('carol');
    await assertSucceeds(carol.doc(`groups/${PRIVATE_GROUP}/invites/carol`).get());
    await assertSucceeds(carol.doc(`groups/${PRIVATE_GROUP}/invites/carol`).delete());
  });

  it('denies reading invites to unrelated members', async () => {
    const alice = await asUser('alice');
    await seed(`groups/${PRIVATE_GROUP}/invites/dave`, { invitedBy: 'owner' });
    await assertFails(alice.doc(`groups/${PRIVATE_GROUP}/invites/dave`).get());
  });
});

describe('groups/{groupId}/schedule', () => {
  before(async () => {
    await seedGroup(PRIVATE_GROUP, 'owner', false);
    await seed(`groups/${PRIVATE_GROUP}/members/alice`, { uid: 'alice', role: 'member' });
    await seed(`groups/${PRIVATE_GROUP}/schedule/2026-01-01`, { chapters: [] });
  });

  it('lets members read the schedule and denies outsiders', async () => {
    const alice = await asUser('alice');
    const carol = await asUser('carol');
    await assertSucceeds(alice.doc(`groups/${PRIVATE_GROUP}/schedule/2026-01-01`).get());
    await assertFails(carol.doc(`groups/${PRIVATE_GROUP}/schedule/2026-01-01`).get());
  });

  it('lets only owners and admins write the schedule', async () => {
    const owner = await asUser('owner');
    const alice = await asUser('alice');
    await assertSucceeds(
      owner.doc(`groups/${PRIVATE_GROUP}/schedule/2026-01-01`).set({ chapters: [1] }),
    );
    await assertFails(
      alice.doc(`groups/${PRIVATE_GROUP}/schedule/2026-01-01`).set({ chapters: [2] }),
    );
  });
});

describe('groups/{groupId}/progress', () => {
  before(async () => {
    await seedGroup(PRIVATE_GROUP, 'owner', false);
    await seed(`groups/${PRIVATE_GROUP}/members/alice`, { uid: 'alice', role: 'member' });
    await seed(`groups/${PRIVATE_GROUP}/members/admin-user`, {
      uid: 'admin-user',
      role: 'admin',
    });
  });

  it('lets a member write only their own entry', async () => {
    const alice = await asUser('alice');
    await assertSucceeds(
      alice
        .doc(`groups/${PRIVATE_GROUP}/progress/2026-01-01/entries/alice`)
        .set({ uid: 'alice', done: true }),
    );
    await assertFails(
      alice
        .doc(`groups/${PRIVATE_GROUP}/progress/2026-01-01/entries/admin-user`)
        .set({ uid: 'admin-user', done: true }),
    );
  });

  it('denies writes by non-members', async () => {
    const carol = await asUser('carol');
    await assertFails(
      carol
        .doc(`groups/${PRIVATE_GROUP}/progress/2026-01-01/entries/carol`)
        .set({ uid: 'carol', done: true }),
    );
  });

  it('lets members read entries and denies non-members', async () => {
    const alice = await asUser('alice');
    const carol = await asUser('carol');
    await assertSucceeds(
      alice.doc(`groups/${PRIVATE_GROUP}/progress/2026-01-01/entries/alice`).get(),
    );
    await assertFails(
      carol.doc(`groups/${PRIVATE_GROUP}/progress/2026-01-01/entries/alice`).get(),
    );
  });

  it('lets users delete their own entries and admins any entry', async () => {
    const admin = await asUser('admin-user');
    const carol = await asUser('carol');
    await seed(`groups/${PRIVATE_GROUP}/progress/2026-01-02/entries/alice`, {
      uid: 'alice',
      done: true,
    });
    await assertFails(carol.doc(`groups/${PRIVATE_GROUP}/progress/2026-01-02/entries/alice`).delete());
    await assertSucceeds(
      admin.doc(`groups/${PRIVATE_GROUP}/progress/2026-01-02/entries/alice`).delete(),
    );
  });

  it('lets members manage per-item progress under their entry', async () => {
    const alice = await asUser('alice');
    await assertSucceeds(
      alice
        .doc(`groups/${PRIVATE_GROUP}/progress/2026-01-01/entries/alice/items/chapter-1`)
        .set({ done: true }),
    );
    await assertFails(
      alice
        .doc(`groups/${PRIVATE_GROUP}/progress/2026-01-01/entries/admin-user/items/chapter-1`)
        .set({ done: true }),
    );
  });
});

describe('groups/{groupId}/progressSummary', () => {
  before(async () => {
    await seedGroup(PRIVATE_GROUP, 'owner', false);
    await seed(`groups/${PRIVATE_GROUP}/members/alice`, { uid: 'alice', role: 'member' });
    await seed(`groups/${PRIVATE_GROUP}/progressSummary/overall/entries/alice`, {
      uid: 'alice',
      completed: 4,
    });
  });

  it('lets members read and denies non-members', async () => {
    const alice = await asUser('alice');
    const carol = await asUser('carol');
    await assertSucceeds(
      alice.doc(`groups/${PRIVATE_GROUP}/progressSummary/overall/entries/alice`).get(),
    );
    await assertFails(
      carol.doc(`groups/${PRIVATE_GROUP}/progressSummary/overall/entries/alice`).get(),
    );
  });

  it('denies non-members and lets members write their own entry', async () => {
    const carol = await asUser('carol');
    const alice = await asUser('alice');
    await assertFails(
      carol
        .doc(`groups/${PRIVATE_GROUP}/progressSummary/overall/entries/carol`)
        .set({ uid: 'carol', completed: 1 }),
    );
    await assertSucceeds(
      alice
        .doc(`groups/${PRIVATE_GROUP}/progressSummary/overall/entries/alice`)
        .set({ uid: 'alice', completed: 4 }),
    );
  });
});

describe('groups/{groupId}/callerActivity', () => {
  const CALL_GROUP = 'g-call';
  const OPEN_EVENT = `groups/${CALL_GROUP}/callerActivity/2026-03-04_alice_open`;

  before(async () => {
    await seedGroup(CALL_GROUP, 'owner', false);
    await seed(`groups/${CALL_GROUP}/members/alice`, { uid: 'alice', role: 'member' });
    await seed(`groups/${CALL_GROUP}/members/admin-user`, { uid: 'admin-user', role: 'admin' });
  });

  it('lets a member record their own open and share events', async () => {
    const alice = await asUser('alice');
    await assertSucceeds(
      alice.doc(OPEN_EVENT).set({
        uid: 'alice',
        type: 'open',
        date: '2026-03-04',
        createdAt: new Date(),
      }),
    );
    await assertSucceeds(
      alice.doc(`groups/${CALL_GROUP}/callerActivity/share-1`).set({
        uid: 'alice',
        type: 'share',
        date: '2026-03-04',
        createdAt: new Date(),
      }),
    );
    await assertSucceeds(
      alice.doc(`groups/${CALL_GROUP}/callerActivity/copy-1`).set({
        uid: 'alice',
        type: 'copy',
        date: '2026-03-04',
        createdAt: new Date(),
      }),
    );
  });

  it('denies spoofed, malformed, and outsider events', async () => {
    const alice = await asUser('alice');
    const carol = await asUser('carol');
    await assertFails(
      alice.doc(`groups/${CALL_GROUP}/callerActivity/2026-03-04_owner_open`).set({
        uid: 'owner',
        type: 'open',
        date: '2026-03-04',
      }),
    );
    await assertFails(
      alice.doc(`groups/${CALL_GROUP}/callerActivity/bad-type`).set({
        uid: 'alice',
        type: 'other',
        date: '2026-03-04',
      }),
    );
    await assertFails(
      alice.doc(`groups/${CALL_GROUP}/callerActivity/extra-field`).set({
        uid: 'alice',
        type: 'share',
        date: '2026-03-04',
        email: 'alice@example.com',
      }),
    );
    await assertFails(
      carol.doc(`groups/${CALL_GROUP}/callerActivity/carol-event`).set({
        uid: 'carol',
        type: 'share',
        date: '2026-03-04',
      }),
    );
  });

  it('lets only the owner or an admin read activity, and denies deletes', async () => {
    const alice = await asUser('alice');
    const owner = await asUser('owner');
    const admin = await asUser('admin-user');
    const carol = await asUser('carol');

    await seed(OPEN_EVENT, {
      uid: 'alice',
      type: 'open',
      date: '2026-03-04',
    });
    await assertSucceeds(owner.doc(OPEN_EVENT).get());
    await assertSucceeds(admin.doc(OPEN_EVENT).get());
    await assertFails(alice.doc(OPEN_EVENT).get());
    await assertFails(carol.doc(OPEN_EVENT).get());
    await assertFails(alice.doc(OPEN_EVENT).delete());
  });

  it('denies writing a callSchedule onto the root group document', async () => {
    const owner = await asUser('owner');
    const admin = await asUser('admin-user');
    const alice = await asUser('alice');
    const schedule = {
      '3': { time: '19:00', callerUid: 'alice' },
    };
    await assertFails(
      owner.doc(`groups/${CALL_GROUP}`).update({ callSchedule: schedule }),
    );
    await assertFails(
      admin.doc(`groups/${CALL_GROUP}`).update({
        callSchedule: schedule,
        callRemindersEnabled: true,
      }),
    );
    await assertSucceeds(
      owner.doc(`groups/${CALL_GROUP}`).update({ callRemindersEnabled: true }),
    );
    await assertFails(
      alice.doc(`groups/${CALL_GROUP}`).update({ callSchedule: schedule }),
    );
  });
});

describe('groups/{groupId}/private/callSchedule and legacy root callSchedule', () => {
  const GROUP = 'g-call-schedule';
  const NO_LEGACY = 'g-call-nolegacy';
  const LEGACY = 'g-legacy-call';
  const roster = {
    '3': { time: '19:00', callerUid: 'alice' },
  };

  before(async () => {
    await seedGroup(GROUP, 'owner', false);
    await seed(`groups/${GROUP}/members/alice`, { uid: 'alice', role: 'member' });
    await seed(`groups/${GROUP}/members/admin-user`, {
      uid: 'admin-user',
      role: 'admin',
    });
    await seedGroup(NO_LEGACY, 'owner', false);
    await seed(`groups/${NO_LEGACY}/members/alice`, {
      uid: 'alice',
      role: 'member',
    });
    await seedGroup(LEGACY, 'owner', true);
    await seed(`groups/${LEGACY}/members/alice`, {
      uid: 'alice',
      role: 'member',
    });
  });

  it('lets owners and admins write the roster and members read it', async () => {
    const owner = await asUser('owner');
    const admin = await asUser('admin-user');
    const alice = await asUser('alice');
    const bob = await asUser('bob');
    const path = `groups/${GROUP}/private/callSchedule`;

    await assertSucceeds(owner.doc(path).set(roster));
    await assertSucceeds(alice.doc(path).get());
    await assertSucceeds(
      admin.doc(path).set({ '4': { time: '20:00', callerUid: 'admin-user' } }),
    );
    await assertFails(bob.doc(path).get());
    await assertFails(bob.doc(path).set(roster));
    await assertFails(alice.doc(path).set(roster));
  });

  it('rejects malformed rosters and malformed slots', async () => {
    const owner = await asUser('owner');
    const path = `groups/${GROUP}/private/callSchedule`;

    await assertFails(owner.doc(path).set({ '8': { time: '19:00', callerUid: 'a' } }));
    await assertFails(
      owner.doc(path).set({ '3': { time: '25:00', callerUid: 'a' } }),
    );
    await assertFails(
      owner.doc(path).set({ '3': { time: '19:00', callerUid: '' } }),
    );
    await assertFails(
      owner.doc(path).set({
        '3': { time: '19:00', callerUid: 'a', extra: true },
      }),
    );
    await assertFails(
      owner.doc(path).set({
        '3': { time: '19:00', callerUid: 'a' },
        extra: true,
      }),
    );
  });

  it('denies a plain member creating a roster without a legacy root value', async () => {
    const alice = await asUser('alice');
    await assertFails(
      alice.doc(`groups/${NO_LEGACY}/private/callSchedule`).set(roster),
    );
  });

  it('denies non-members reading a group document carrying a legacy root callSchedule', async () => {
    await seed(`groups/${LEGACY}`, { callSchedule: roster });
    const bob = await asUser('bob');
    const alice = await asUser('alice');
    const owner = await asUser('owner');

    await assertFails(bob.doc(`groups/${LEGACY}`).get());
    await assertSucceeds(alice.doc(`groups/${LEGACY}`).get());
    await assertSucceeds(owner.doc(`groups/${LEGACY}`).get());
  });

  it('lets a member migrate the legacy root roster in one atomic batch', async () => {
    await seed(`groups/${LEGACY}`, {
      ownerUid: 'owner',
      isPublic: true,
      name: LEGACY,
      callSchedule: roster,
    });
    const alice = await asUser('alice');
    const batch = alice.batch();
    batch.set(alice.doc(`groups/${LEGACY}/private/callSchedule`), roster);
    batch.set(alice.doc(`groups/${LEGACY}`), {
      ownerUid: 'owner',
      isPublic: true,
      name: LEGACY,
    });
    await assertSucceeds(batch.commit());

    const bob = await asUser('bob');
    await assertSucceeds(bob.doc(`groups/${LEGACY}`).get());
    await assertFails(bob.doc(`groups/${LEGACY}/private/callSchedule`).get());
  });

  it('denies a member copying a value that differs from the legacy root roster', async () => {
    const OTHER = 'g-legacy-call-other';
    await seedGroup(OTHER, 'owner', true);
    await seed(`groups/${OTHER}/members/alice`, { uid: 'alice', role: 'member' });
    await seed(`groups/${OTHER}`, { callSchedule: roster });
    const alice = await asUser('alice');
    const batch = alice.batch();
    batch.set(alice.doc(`groups/${OTHER}/private/callSchedule`), {
      '4': { time: '20:00', callerUid: 'alice' },
    });
    batch.set(alice.doc(`groups/${OTHER}`), {
      ownerUid: 'owner',
      isPublic: true,
      name: OTHER,
    });
    await assertFails(batch.commit());
  });
});

describe('public Groups and legacy root fields', () => {
  const LEGACY_PUBLIC = 'g-public-legacy';
  const LEGACY_PRIVATE = 'g-private-legacy';
  const roster = {
    '3': { time: '19:00', callerUid: 'alice' },
  };

  before(async () => {
    await seed(`groups/${LEGACY_PUBLIC}`, {
      ownerUid: 'owner',
      isPublic: true,
      name: LEGACY_PUBLIC,
      joinCode: 'LEGACY',
      callSchedule: roster,
    });
    await seed(`groups/${LEGACY_PUBLIC}/members/owner`, {
      uid: 'owner',
      role: 'owner',
    });
    await seed(`groups/${LEGACY_PUBLIC}/members/alice`, {
      uid: 'alice',
      role: 'member',
    });
    await seed(`groups/${LEGACY_PRIVATE}`, {
      ownerUid: 'owner',
      isPublic: false,
      name: LEGACY_PRIVATE,
      joinCode: 'LEGACY',
    });
    await seed(`groups/${LEGACY_PRIVATE}/members/owner`, {
      uid: 'owner',
      role: 'owner',
    });
  });

  it('denies publishing a private group that still carries legacy root fields', async () => {
    const owner = await asUser('owner');
    await assertFails(
      owner.doc(`groups/${LEGACY_PRIVATE}`).update({ isPublic: true }),
    );
  });

  it('denies updating a public group while it still carries legacy root fields', async () => {
    const owner = await asUser('owner');
    await assertFails(
      owner.doc(`groups/${LEGACY_PUBLIC}`).update({ name: 'Renamed' }),
    );
  });

  it('lets the owner remove the legacy fields and publish in one write', async () => {
    const owner = await asUser('owner');
    await assertSucceeds(
      owner.doc(`groups/${LEGACY_PRIVATE}`).set({
        ownerUid: 'owner',
        isPublic: true,
        name: LEGACY_PRIVATE,
      }),
    );
    const bob = await asUser('bob');
    await assertSucceeds(bob.doc(`groups/${LEGACY_PRIVATE}`).get());
  });

  it('lets a member clear legacy root fields from a public group', async () => {
    const alice = await asUser('alice');
    await assertSucceeds(
      alice.doc(`groups/${LEGACY_PUBLIC}`).set({
        ownerUid: 'owner',
        isPublic: true,
        name: LEGACY_PUBLIC,
      }),
    );
    const owner = await asUser('owner');
    await assertSucceeds(
      owner.doc(`groups/${LEGACY_PUBLIC}`).update({ name: 'Renamed' }),
    );
  });
});
