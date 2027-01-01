'use strict';

/**
 * Removes what Firestore still holds about a deleted account. Shared by the
 * `cleanupDeletedUser` trigger and the `delete-orphaned-user-data.js` script.
 *
 * Every step may be repeated: each one works from what is stored now, never
 * from a count of earlier runs.
 */

const CONCURRENCY = 25;

// Documents nested too deep to reach through their Group, found by their `uid`
// field. Each needs a COLLECTION_GROUP index on `uid`.
const UID_COLLECTION_GROUPS = ['entries', 'likes', 'comments'];

const ROOT_COLLECTIONS = [
  ['custom_plans', 'userId'],
  ['bugReports', 'uid'],
  ['featureRequests', 'uid'],
  ['friendCodes', 'ownerUid'],
  ['daily_rewards', 'uid'],
];

// Handles every item even when some fail, then rethrows the first failure.
async function forEachLimited(items, fn) {
  const errors = [];
  for (let i = 0; i < items.length; i += CONCURRENCY) {
    const results = await Promise.allSettled(
      items.slice(i, i + CONCURRENCY).map(fn),
    );
    errors.push(...results.filter((r) => r.status === 'rejected'));
  }
  if (errors.length > 0) throw errors[0].reason;
}

async function deleteMatches(db, query) {
  const snap = await query.get();
  await forEachLimited(snap.docs, (doc) => db.recursiveDelete(doc.ref));
}

function withoutCaller(schedule, uid) {
  return Object.fromEntries(
    Object.entries(schedule || {}).filter(([, slot]) => slot?.callerUid !== uid),
  );
}

function hasCaller(schedule, uid) {
  return Object.values(schedule || {}).some((slot) => slot?.callerUid === uid);
}

/**
 * Takes [uid] out of the Group's shared state: membership, ownership and
 * caller roster. `memberCount` is set from the members that remain rather than
 * decremented, so it is right whether or not the app already removed the
 * membership. Returns true when [uid] owned the Group and nobody else is left.
 */
async function leaveGroup(db, groupRef, uid) {
  const rosterRef = groupRef.collection('private').doc('callSchedule');
  return db.runTransaction(async (tx) => {
    const [group, roster, members] = await Promise.all([
      tx.get(groupRef),
      tx.get(rosterRef),
      tx.get(groupRef.collection('members')),
    ]);
    const data = group.data() || {};
    const others = members.docs.filter((member) => member.id !== uid);
    const isOwner = data.ownerUid === uid;
    if (isOwner && others.length === 0) return true;

    if (others.length < members.docs.length) {
      tx.delete(groupRef.collection('members').doc(uid));
    }

    const changes = {};
    if (data.memberCount !== others.length) changes.memberCount = others.length;
    if (isOwner) {
      const newOwner =
        others.find((member) => member.data().role === 'admin') || others[0];
      tx.update(newOwner.ref, { role: 'owner' });
      changes.ownerUid = newOwner.id;
    }

    // The private roster is the live one; a legacy root roster only counts
    // while there is no private one.
    const live = roster.exists ? roster.data() : data.callSchedule;
    if (hasCaller(roster.data(), uid)) {
      tx.set(rosterRef, withoutCaller(roster.data(), uid));
    }
    if (hasCaller(data.callSchedule, uid)) {
      changes.callSchedule = withoutCaller(data.callSchedule, uid);
    }
    if (
      hasCaller(live, uid) &&
      Object.keys(withoutCaller(live, uid)).length === 0
    ) {
      changes.callRemindersEnabled = false;
    }

    if (group.exists && Object.keys(changes).length > 0) {
      tx.update(groupRef, changes);
    }
    return false;
  });
}

async function cleanGroup(db, groupRef, uid) {
  const [group, member, roster, ...ownDocs] = await db.getAll(
    groupRef,
    groupRef.collection('members').doc(uid),
    groupRef.collection('private').doc('callSchedule'),
    groupRef.collection('joinRequests').doc(uid),
    groupRef.collection('invites').doc(uid),
    groupRef.collection('badges').doc(uid),
    groupRef
      .collection('progressSummary')
      .doc('data')
      .collection('entries')
      .doc(uid),
  );
  for (const doc of ownDocs) {
    if (doc.exists) await doc.ref.delete();
  }
  for (const name of ['callerActivity', 'callerReminders', 'badge_log']) {
    await deleteMatches(db, groupRef.collection(name).where('uid', '==', uid));
  }
  // An invitation still belongs to the person invited; only its sender goes.
  const sent = await groupRef
    .collection('invites')
    .where('senderUid', '==', uid)
    .get();
  for (const invite of sent.docs) {
    await invite.ref.update({ senderUid: '', senderName: '' });
  }

  const data = group.data() || {};
  // The app may already have removed the membership without correcting
  // memberCount. Only the count shows that this happened.
  const memberCount = (
    await groupRef.collection('members').count().get()
  ).data().count;
  if (
    member.exists ||
    data.ownerUid === uid ||
    hasCaller(roster.data(), uid) ||
    hasCaller(data.callSchedule, uid) ||
    (typeof data.memberCount === 'number' && data.memberCount !== memberCount)
  ) {
    const isAbandoned = await leaveGroup(db, groupRef, uid);
    if (isAbandoned) await db.recursiveDelete(groupRef);
  }
}

async function cleanGroups(db, uid) {
  // listDocuments(), not get(): the app cannot delete everything under a Group
  // it deletes, and only listDocuments() returns such missing parents.
  const groupRefs = await db.collection('groups').listDocuments();
  await forEachLimited(groupRefs, (ref) => cleanGroup(db, ref, uid));
}

async function deleteUserTree(db, uid) {
  const users = db.collection('users');
  // The friends' copies first: this list is the only way to find them.
  const friends = await users.doc(uid).collection('friendships').get();
  await forEachLimited(friends.docs, (friend) =>
    users.doc(friend.id).collection('friendships').doc(uid).delete(),
  );
  await db.recursiveDelete(users.doc(uid));
}

async function deleteNudgesTo(db, uid) {
  // Nudges are stored as users/{sender}/nudges/{recipient}, with no recipient
  // field. A collection-group documentId filter cannot match just the last id,
  // so scan the ledger and match document ids.
  const snap = await db.collectionGroup('nudges').get();
  await forEachLimited(
    snap.docs.filter((doc) => doc.id === uid),
    (doc) => db.recursiveDelete(doc.ref),
  );
}

async function removeTrackedGuest(db, uid) {
  const ref = db.collection('signupAlerts').doc('guests');
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const uids = snap.exists ? snap.data().uids : null;
    if (!Array.isArray(uids) || !uids.includes(uid)) return;
    tx.update(ref, { uids: uids.filter((id) => id !== uid) });
  });
}

/**
 * Runs every step even when one fails, then throws if any did, so a partial
 * cleanup shows up as a failed run instead of passing silently.
 */
async function cleanupUserData({ db, uid, logger = console }) {
  if (typeof uid !== 'string' || !uid) throw new Error('uid required');

  const steps = [
    ['user tree', () => deleteUserTree(db, uid)],
    ['signupAlerts/guests', () => removeTrackedGuest(db, uid)],
    ['nudges', () => deleteNudgesTo(db, uid)],
    ['groups', () => cleanGroups(db, uid)],
    ...UID_COLLECTION_GROUPS.map((name) => [
      name,
      () => deleteMatches(db, db.collectionGroup(name).where('uid', '==', uid)),
    ]),
    ...ROOT_COLLECTIONS.map(([name, field]) => [
      name,
      () => deleteMatches(db, db.collection(name).where(field, '==', uid)),
    ]),
  ];
  const failed = [];
  for (const [name, run] of steps) {
    try {
      await run();
    } catch (err) {
      failed.push(name);
      logger.error(
        `Account cleanup step failed: ${name}`,
        err?.code ?? err?.name ?? 'unknown',
      );
    }
  }
  if (failed.length > 0) {
    throw new Error(`Account cleanup incomplete: ${failed.join(', ')}`);
  }
}

module.exports = { cleanupUserData, UID_COLLECTION_GROUPS, ROOT_COLLECTIONS };
