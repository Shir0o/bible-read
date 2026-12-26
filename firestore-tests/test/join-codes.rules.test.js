'use strict';

const assert = require('node:assert');

const {
  asUnauthenticated,
  asUser,
  assertFails,
  assertSucceeds,
  seed,
} = require('../helpers/env');

const CODED = 'g-coded';

async function seedGroupWithCode(groupId, ownerUid, code) {
  await seed(`groups/${groupId}`, { ownerUid, isPublic: true, name: groupId });
  await seed(`groups/${groupId}/members/${ownerUid}`, { uid: ownerUid, role: 'owner' });
  await seed(`groups/${groupId}/members/alice`, { uid: 'alice', role: 'member' });
  await seed(`joinCodes/${code}`, { groupId });
}

describe('joinCodes/{code}', () => {
  before(async () => {
    await seedGroupWithCode(CODED, 'owner', 'ABC234');
  });

  it('lets any signed-in user resolve a code for redemption', async () => {
    const carol = await asUser('carol');
    await assertSucceeds(carol.doc('joinCodes/ABC234').get());
  });

  it('denies code reads to unauthenticated clients', async () => {
    const anon = await asUnauthenticated();
    await assertFails(anon.doc('joinCodes/ABC234').get());
  });

  it('denies listing codes, even to a member', async () => {
    const owner = await asUser('owner');
    await assertFails(owner.collection('joinCodes').get());
  });

  it('lets a member mint a code for a group they belong to', async () => {
    const alice = await asUser('alice');
    await assertSucceeds(
      alice.doc('joinCodes/DEF567').set({ groupId: CODED }),
    );
  });

  it('denies minting a code naming a group the caller is not in', async () => {
    const carol = await asUser('carol');
    await assertFails(carol.doc('joinCodes/GHI89X').set({ groupId: CODED }));
  });

  it('rejects lookup documents that carry more than the group id', async () => {
    const alice = await asUser('alice');
    await assertFails(
      alice.doc('joinCodes/JKL12X').set({ groupId: CODED, extra: true }),
    );
  });

  it('lets a member retire their group code when regenerating', async () => {
    const alice = await asUser('alice');
    await assertSucceeds(alice.doc('joinCodes/ABC234').delete());
    // Restore for the later describes.
    await seed(`joinCodes/ABC234`, { groupId: CODED });
  });

  it('denies deleting a code pointing at a group the caller is not in', async () => {
    const carol = await asUser('carol');
    await assertFails(carol.doc('joinCodes/ABC234').delete());
  });

  it('denies updating a code document outright', async () => {
    const owner = await asUser('owner');
    await assertFails(
      owner.doc('joinCodes/ABC234').update({ groupId: 'other-group' }),
    );
  });
});

describe('groups/{groupId}/private/code and legacy joinCode', () => {
  before(async () => {
    await seedGroupWithCode(CODED, 'owner', 'ABC234');
    await seed(`groups/${CODED}`, { joinCode: 'LEGACY' });
    // Committed lookups for codes members will legitimately set.
    await seed('joinCodes/MNO345', { groupId: CODED });
    await seed('joinCodes/ZZZ999', { groupId: CODED });
  });

  it('denies non-members reading a group document that carries a legacy joinCode', async () => {
    await seed(`groups/${CODED}`, { joinCode: 'LEGACY' });
    const carol = await asUser('carol');
    const alice = await asUser('alice');
    const owner = await asUser('owner');
    await assertFails(carol.doc(`groups/${CODED}`).get());
    await assertSucceeds(alice.doc(`groups/${CODED}`).get());
    await assertSucceeds(owner.doc(`groups/${CODED}`).get());
  });

  it('lets non-members preview a group after the legacy joinCode is removed', async () => {
    const owner = await asUser('owner');
    await assertSucceeds(
      owner.doc(`groups/${CODED}`).set({
        ownerUid: 'owner',
        isPublic: true,
        name: CODED,
      }),
    );
    const carol = await asUser('carol');
    await assertSucceeds(carol.doc(`groups/${CODED}`).get());
  });

  it('lets members read and write a valid code document', async () => {
    const alice = await asUser('alice');
    const carol = await asUser('carol');
    await assertSucceeds(
      alice.doc(`groups/${CODED}/private/code`).set({ code: 'MNO345' }),
    );
    await assertSucceeds(alice.doc(`groups/${CODED}/private/code`).get());
    await assertFails(carol.doc(`groups/${CODED}/private/code`).get());
    await assertFails(
      carol.doc(`groups/${CODED}/private/code`).set({ code: 'ZZZ999' }),
    );
  });

  it('denies a code without a lookup or with extra fields', async () => {
    const alice = await asUser('alice');
    await assertFails(
      alice.doc(`groups/${CODED}/private/code`).set({ code: 'ZZZ999', extra: true }),
    );
    await seed('joinCodes/NOPE23', { groupId: 'another-group' });
    await assertFails(
      alice.doc(`groups/${CODED}/private/code`).set({ code: 'NOPE23' }),
    );
    await assertFails(
      alice.doc(`groups/${CODED}/private/code`).set({ code: 'QQQ777' }),
    );
  });

  it('denies members writing a joinCode on the group document', async () => {
    const alice = await asUser('alice');
    await assertFails(alice.doc(`groups/${CODED}`).update({ joinCode: 'MNO345' }));
    await assertFails(
      alice.doc(`groups/${CODED}`).update({ joinCode: 'PQR678', name: 'Hijacked' }),
    );
    await assertFails(alice.doc(`groups/${CODED}`).update({ joinCode: 'QRT901' }));
  });

  it('lets a member remove the legacy joinCode during migration', async () => {
    await seed(`groups/${CODED}`, { joinCode: 'LEGACY' });
    const alice = await asUser('alice');
    await assertSucceeds(
      alice.doc(`groups/${CODED}`).set({
        ownerUid: 'owner',
        isPublic: true,
        name: CODED,
      }),
    );
    const doc = await (await asUser('alice')).doc(`groups/${CODED}`).get();
    assert.equal(doc.data().joinCode, undefined);
  });

  it('still lets the owner update other fields but not the legacy joinCode', async () => {
    const owner = await asUser('owner');
    await assertSucceeds(owner.doc(`groups/${CODED}`).update({ name: 'Renamed' }));
    await assertFails(owner.doc(`groups/${CODED}`).update({ joinCode: 'MNO345' }));
  });
});
