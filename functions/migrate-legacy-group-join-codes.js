const admin = require('firebase-admin');

let db;

/**
 * Moves a legacy root `joinCode` on a Group document into the member-only
 * `groups/{groupId}/private/code` document and its `joinCodes/{code}`
 * lookup, then removes the root field. A code already present in
 * `private/code` wins; the stale root field is still removed. Safe to re-run.
 */
async function migrateGroup(groupId, firestore = db) {
  const groupRef = firestore.collection('groups').doc(groupId);
  const snap = await groupRef.get();
  const data = snap.data();
  if (!data || !Object.prototype.hasOwnProperty.call(data, 'joinCode')) {
    return false;
  }

  const legacy =
    typeof data.joinCode === 'string' ? data.joinCode.trim() : '';
  const codeRef = groupRef.collection('private').doc('code');
  const codeSnap = await codeRef.get();
  const current = codeSnap.data();
  const currentCode =
    current && typeof current.code === 'string' ? current.code.trim() : '';

  const batch = firestore.batch();

  if (!currentCode && legacy) {
    const lookupRef = firestore.collection('joinCodes').doc(legacy);
    const lookupSnap = await lookupRef.get();
    const existingGroupId = lookupSnap.exists
      ? (lookupSnap.data() || {}).groupId
      : null;
    if (!lookupSnap.exists || existingGroupId === groupId) {
      if (!lookupSnap.exists) {
        batch.set(lookupRef, {groupId});
      }
      batch.set(codeRef, {code: legacy});
    } else {
      console.warn(
        `Group ${groupId}: legacy code ${legacy} already resolves to ` +
          `group ${existingGroupId}; removing the stale root field only`
      );
    }
  }

  batch.update(groupRef, {joinCode: admin.firestore.FieldValue.delete()});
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
  console.log(`Migrated legacy group joinCode for ${migrated} group(s)`);
}

if (require.main === module) {
  main().catch((err) => {
    console.error(err);
    process.exit(1);
  });
}

module.exports = {migrateGroup, migrateAll, main};
