const admin = require('firebase-admin');

let db;

/**
 * Moves a legacy root `callSchedule` on a Group document into the member-only
 * `groups/{groupId}/private/callSchedule` document, then removes the root
 * field. A roster already present in `private/callSchedule` wins; the stale
 * root field is still removed. Safe to re-run.
 */
async function migrateGroup(groupId, firestore = db) {
  const groupRef = firestore.collection('groups').doc(groupId);
  const snap = await groupRef.get();
  const data = snap.data();
  if (!data || !Object.prototype.hasOwnProperty.call(data, 'callSchedule')) {
    return false;
  }

  const legacy = data.callSchedule;
  const hasSlots =
    legacy &&
    typeof legacy === 'object' &&
    !Array.isArray(legacy) &&
    Object.keys(legacy).length > 0;

  const batch = firestore.batch();
  if (hasSlots) {
    const scheduleRef = groupRef.collection('private').doc('callSchedule');
    const scheduleSnap = await scheduleRef.get();
    if (!scheduleSnap.exists) {
      batch.set(scheduleRef, legacy);
    }
  }

  batch.update(groupRef, {callSchedule: admin.firestore.FieldValue.delete()});
  await batch.commit();
  return true;
}

async function migrateAll({pageSize = 200, firestore = db} = {}) {
  let lastDoc = null;
  let migrated = 0;
  for (;;) {
    let query = firestore
      .collection('groups')
      .orderBy('__name__')
      .limit(pageSize);
    if (lastDoc) query = query.startAfter(lastDoc);
    const page = await query.get();
    if (page.empty) break;
    for (const doc of page.docs) {
      if (await migrateGroup(doc.id, firestore)) migrated += 1;
    }
    lastDoc = page.docs[page.docs.length - 1];
    if (page.docs.length < pageSize) break;
  }
  return migrated;
}

async function main() {
  admin.initializeApp();
  db = admin.firestore();
  const migrated = await migrateAll();
  console.log(`Migrated legacy group callSchedule for ${migrated} group(s)`);
}

if (require.main === module) {
  main().catch((err) => {
    console.error(err);
    process.exit(1);
  });
}

module.exports = {migrateGroup, migrateAll, main};
