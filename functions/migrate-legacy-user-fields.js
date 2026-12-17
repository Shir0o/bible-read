const admin = require('firebase-admin');

let db;

/**
 * Moves legacy `email` / `fcmToken` fields from `users/{uid}` into the
 * owner-only `users/{uid}/private/profile` document, then removes them from
 * the root profile. Values already present in the private profile win (they
 * are newer); only missing fields are copied. Safe to re-run.
 */
async function migrateUser(uid, firestore = db) {
  const userRef = firestore.collection('users').doc(uid);
  const snap = await userRef.get();
  const data = snap.data();
  if (!data) return false;

  const hasEmail = Object.prototype.hasOwnProperty.call(data, 'email');
  const hasToken = Object.prototype.hasOwnProperty.call(data, 'fcmToken');
  if (!hasEmail && !hasToken) return false;

  const profileRef = userRef.collection('private').doc('profile');
  const profileSnap = await profileRef.get();
  const profile = profileSnap.data() || {};
  const updates = {};
  const now = admin.firestore.Timestamp.now();
  const deleteValue = () => admin.firestore.FieldValue.delete();

  const legacyEmail =
    typeof data.email === 'string' ? data.email.trim().toLowerCase() : '';
  if (
    legacyEmail &&
    !(typeof profile.email === 'string' && profile.email.trim())
  ) {
    updates.email = legacyEmail;
    updates.emailUpdatedAt = now;
  }

  const legacyToken =
    typeof data.fcmToken === 'string' ? data.fcmToken.trim() : '';
  if (
    legacyToken &&
    !(typeof profile.fcmToken === 'string' && profile.fcmToken.trim())
  ) {
    updates.fcmToken = legacyToken;
    updates.fcmTokenUpdatedAt = now;
  }

  if (Object.keys(updates).length > 0) {
    updates.updatedAt = now;
    await profileRef.set(updates, { merge: true });
  }

  const deletes = {};
  if (hasEmail) deletes.email = deleteValue();
  if (hasToken) deletes.fcmToken = deleteValue();
  if (Object.keys(deletes).length > 0) {
    await userRef.update(deletes);
  }
  return true;
}

async function migrateAll({ pageSize = 200, firestore = db } = {}) {
  let lastDoc = null;
  let migrated = 0;
  for (;;) {
    let query = firestore
      .collection('users')
      .orderBy('__name__')
      .limit(pageSize);
    if (lastDoc) query = query.startAfter(lastDoc);
    const page = await query.get();
    if (page.empty) break;
    for (const doc of page.docs) {
      if (await migrateUser(doc.id, firestore)) migrated += 1;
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
  console.log(`Migrated legacy user fields for ${migrated} user(s)`);
}

if (require.main === module) {
  main().catch((err) => {
    console.error(err);
    process.exit(1);
  });
}

module.exports = { migrateUser, migrateAll, main };
