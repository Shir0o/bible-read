'use strict';

/**
 * One-off, re-runnable cleanup: finds data in Firestore that belongs to
 * accounts which no longer exist in Firebase Auth, and removes it with the same
 * code as the `cleanupDeletedUser` trigger.
 *
 * It also stamps the missing `uid` on Amens (`likes`) of existing accounts.
 * Apps released before December 2026 did not store it, and without it deleting
 * the account later cannot find the Amen.
 *
 * Usage, from the repository root (prints counts only, never names or ids):
 *   node functions/delete-orphaned-user-data.js             # changes nothing
 *   node functions/delete-orphaned-user-data.js --apply=N   # N = the count the
 *                                                           # dry run printed
 */

const admin = require('firebase-admin');
const { cleanupUserData, ROOT_COLLECTIONS } = require('./account-cleanup');

const AUTH_BATCH = 100;

// Collections whose documents describe one account each. `id: true` means the
// document id is the account id when no `uid` is stored.
const ACCOUNT_DOCS = [
  { name: 'entries', id: true },
  { name: 'likes', id: true },
  { name: 'members', id: true },
  { name: 'joinRequests', id: true },
  { name: 'invites', id: true, field: 'senderUid' },
  { name: 'badges', id: true },
  { name: 'friendships', id: true },
  { name: 'comments' },
  { name: 'badge_log' },
  { name: 'callerActivity' },
  { name: 'callerReminders' },
];

/**
 * Lists every account id Firestore mentions, without judging whether it exists.
 * `unreachable` holds, per id, the documents cleanupUserData cannot find itself.
 */
async function collectAccounts(db) {
  const uids = new Set();
  const unreachable = new Map();
  const likesWithoutUid = [];
  const add = (uid) => {
    if (typeof uid !== 'string' || !uid || uid.length > 128) return false;
    uids.add(uid);
    return true;
  };
  const addRoster = (schedule) => {
    for (const slot of Object.values(schedule || {})) add(slot?.callerUid);
  };

  for (const ref of await db.collection('users').listDocuments()) add(ref.id);

  const groups = db.collection('groups').select('ownerUid', 'callSchedule');
  for await (const doc of groups.stream()) {
    add(doc.data().ownerUid);
    addRoster(doc.data().callSchedule);
  }
  for await (const doc of db.collectionGroup('private').stream()) {
    if (doc.id === 'callSchedule') addRoster(doc.data());
  }
  for await (const doc of db.collectionGroup('nudges').stream()) {
    // users/{sender}/nudges/{recipient}: both ends belong to the ledger.
    add(doc.id);
    add(doc.ref.parent?.parent?.id);
  }
  for (const [name, field] of ROOT_COLLECTIONS) {
    for await (const doc of db.collection(name).select(field).stream()) {
      add(doc.data()[field]);
    }
  }

  for (const { name, id, field } of ACCOUNT_DOCS) {
    const query = db.collectionGroup(name).select('uid', 'senderUid');
    for await (const doc of query.stream()) {
      const data = doc.data();
      if (field) add(data[field]);
      const uid = data.uid || (id ? doc.id : null);
      if (!add(uid)) continue;

      const lacksUid = !data.uid && (name === 'entries' || name === 'likes');
      if (lacksUid || name === 'friendships') {
        if (!unreachable.has(uid)) unreachable.set(uid, []);
        unreachable.get(uid).push(doc.ref);
      }
      if (lacksUid && name === 'likes') likesWithoutUid.push(doc.ref);
    }
  }
  return { uids: [...uids], unreachable, likesWithoutUid };
}

/**
 * Splits [uids] by whether Auth has the account. Guests are ordinary Auth
 * accounts. Only an explicit "not found" counts as deleted: a failed lookup
 * throws, and so does an id Auth gave no answer for.
 */
async function lookUpAccounts(auth, uids) {
  const existing = new Set();
  const deleted = [];
  for (let i = 0; i < uids.length; i += AUTH_BATCH) {
    const chunk = uids.slice(i, i + AUTH_BATCH);
    const result = await auth.getUsers(chunk.map((uid) => ({ uid })));
    const found = new Set(result.users.map((user) => user.uid));
    const missing = new Set(result.notFound.map((entry) => entry.uid));
    for (const uid of chunk) {
      if (found.has(uid)) existing.add(uid);
      else if (missing.has(uid)) deleted.push(uid);
      else throw new Error('Firebase Auth gave no answer for an account.');
    }
  }
  return { existing, deleted };
}

async function isDeleted(auth, uid) {
  try {
    await auth.getUser(uid);
    return false;
  } catch (err) {
    if (err.code === 'auth/user-not-found') return true;
    throw err;
  }
}

/**
 * [expected] is null for a dry run, otherwise the number of deleted accounts
 * the dry run reported; any other number found now stops the run.
 */
async function run({ db, auth, expected = null, log = console.log }) {
  const { uids, unreachable, likesWithoutUid } = await collectAccounts(db);
  const { existing, deleted } = await lookUpAccounts(auth, uids);
  const unstamped = likesWithoutUid.filter((ref) => existing.has(ref.id));
  const entriesWithoutUid = [...unreachable]
    .filter(([uid]) => existing.has(uid))
    .flatMap(([, refs]) => refs)
    .filter((ref) => ref.parent.id === 'entries');

  log(`Existing accounts with data (never deleted): ${existing.size}`);
  log(`Deleted accounts that left data behind: ${deleted.length}`);
  log(`Amens of existing accounts without a uid: ${unstamped.length}`);
  log(`Entries of existing accounts without a uid (left alone): ${entriesWithoutUid.length}`);

  if (uids.length > 0 && existing.size === 0) {
    throw new Error(
      'Firebase Auth knows none of these accounts, so this is probably the wrong project. Nothing was changed.',
    );
  }
  if (expected === null) {
    log(`Dry run: nothing was changed. To apply: --apply=${deleted.length}`);
    return { deleted: deleted.length, cleaned: 0, stamped: 0, failed: 0 };
  }
  if (expected !== deleted.length) {
    throw new Error(
      `Expected ${expected} deleted accounts but found ${deleted.length}. Nothing was changed; do a new dry run.`,
    );
  }

  let cleaned = 0;
  let failed = 0;
  for (const uid of deleted) {
    // Asked again right before deleting. An error here stops the whole run.
    if (!(await isDeleted(auth, uid))) continue;
    try {
      for (const ref of unreachable.get(uid) || []) await db.recursiveDelete(ref);
      await cleanupUserData({ db, uid, logger: { error: () => {} } });
      cleaned += 1;
    } catch (err) {
      failed += 1;
      // Firestore's own messages can name documents; print only code or name.
      log(
        `One account could not be fully cleaned: ${err?.code ?? err?.name ?? 'unknown'}`,
      );
    }
  }

  let stamped = 0;
  for (const ref of unstamped) {
    // The reader may have taken the Amen back since it was listed.
    try {
      await ref.update({ uid: ref.id });
      stamped += 1;
    } catch (err) {
      failed += 1;
    }
  }
  log(`Cleaned ${cleaned} deleted accounts, stamped ${stamped} Amens, ${failed} failures.`);
  return { deleted: deleted.length, cleaned, stamped, failed };
}

function parseExpected(args) {
  if (args.length === 0) return null;
  const match = args.length === 1 && /^--apply=(\d+)$/.exec(args[0]);
  if (!match) throw new Error('Usage: delete-orphaned-user-data.js [--apply=N]');
  return Number(match[1]);
}

// With only one of the two emulators set, real data would be checked against
// an empty list of accounts.
function assertSameBackend(env) {
  if (Boolean(env.FIRESTORE_EMULATOR_HOST) !== Boolean(env.FIREBASE_AUTH_EMULATOR_HOST)) {
    throw new Error(
      'Set both FIRESTORE_EMULATOR_HOST and FIREBASE_AUTH_EMULATOR_HOST, or neither.',
    );
  }
}

async function main() {
  const expected = parseExpected(process.argv.slice(2));
  assertSameBackend(process.env);
  admin.initializeApp();
  const db = admin.firestore();
  const { failed } = await run({ db, auth: admin.auth(), expected });
  if (failed > 0) process.exitCode = 1;
}

if (require.main === module) {
  main().catch((err) => {
    console.error(err.message);
    process.exit(1);
  });
}

module.exports = { assertSameBackend, collectAccounts, main, parseExpected, run };
