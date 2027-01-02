/****
 * Import function triggers from their respective submodules:
 *
 * const {onCall} = require("firebase-functions/v2/https");
 * const {onDocumentWritten} = require("firebase-functions/v2/firestore");
 *
 * See a full list of supported triggers at https://firebase.google.com/docs/functions
 */

const { isDeepStrictEqual } = require("node:util");
const { onCall, onRequest } = require("firebase-functions/v2/https");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { cleanupUserData } = require("./account-cleanup");
const { runOwnerReadingDays } = require("./owner-reading-days");
const { runCleanupLegacyGroupFields } = require("./cleanup-legacy-group-fields");
const { runCallerReminders } = require("./caller-reminders");
const { runMarkCallAttendees } = require("./call-checkin");
const { runCallCatchUps } = require("./call-catch-ups");
const { runGuestSignupAlerts, runSignupAlert } = require("./signup-alerts");
const { computeAndStoreUsageBaseline } = require("./usage-baseline");
const { recordWebCount } = require("./web-counts");
const { setGlobalOptions } = require("firebase-functions/v2");
const functions = require("firebase-functions/v1");
const admin = require("firebase-admin");
const { messagesFor } = require("./messages");
const {
  getFcmToken,
  getLanguage,
  invalidateUserCache,
  isNotificationEnabled,
  sendNotification,
} = require("./notification-utils");


admin.initializeApp();



// For cost control, you can set the maximum number of containers that can be
// running at the same time. This helps mitigate the impact of unexpected
// traffic spikes by instead downgrading performance. This limit is a
// per-function limit. You can override the limit for each function using the
// `maxInstances` option in the function's options, e.g.
// `onRequest({ maxInstances: 5 }, (req, res) => { ... })`.
// NOTE: setGlobalOptions does not apply to functions using the v1 API. V1
// functions should each use functions.runWith({ maxInstances: 10 }) instead.
// In the v1 API, each function can only serve one request per container, so
// this will be the maximum concurrent request count.
setGlobalOptions({ maxInstances: 10 });

exports.sendLikeNotification = onCall({ region: "us-central1", enforceAppCheck: true }, async (req) => {
  if (process.env.NODE_ENV !== 'production') {
    console.log('🔥 Admin project ID:', admin.app().options.projectId);
  }
  if (!req.auth) {
    throw new functions.https.HttpsError(
      "unauthenticated",
      "The function must be called while authenticated."
    );
  }

  const actorUid = req.auth.uid;
  const { ownerUid } = req.data || {};

  if (!ownerUid || typeof ownerUid !== 'string') {
    throw new functions.https.HttpsError("invalid-argument", "Missing data");
  }

  const db = admin.firestore();

  // Only someone in the owner's Circle may notify them. Every non-eligible
  // target gets the same non-enumerating answer as a disabled preference or
  // missing token, so the callable reveals nothing about other accounts.
  if (!(await isCircleMember(db, actorUid, ownerUid))) {
    return { sent: false };
  }

  // Settings write the 'amen' pref; keep honoring a legacy 'like' opt-out too.
  const [amenEnabled, legacyLikeEnabled, token] = await Promise.all([
    isNotificationEnabled(ownerUid, 'amen'),
    isNotificationEnabled(ownerUid, 'like'),
    getFcmToken(ownerUid),
  ]);

  if (!amenEnabled || !legacyLikeEnabled || !token) {
    return { sent: false };
  }

  // The liker's name is always derived server-side from their own profile.
  const text = messagesFor(await getLanguage(ownerUid));
  const likerName = await getUserDisplayName(db, actorUid, text.someone);

  try {
    await sendNotification(token, {
      title: text.amenTitle,
      body: text.amenBody(likerName),
      data: {
        type: 'like',
        ownerUid,
        fromUid: actorUid,
      },
    });
    return { sent: true };
  } catch (err) {
    functions.logger.error('Failed to send Amen notification', err);
    throw new functions.https.HttpsError(
      'internal',
      'Failed to send Amen notification'
    );
  }
});

async function getUserDisplayName(db, uid, fallback) {
  try {
    const snap = await db.collection('users').doc(uid).get();
    const data = snap.data ? snap.data() : undefined;
    if (data) {
      for (const key of ['name', 'displayName', 'username']) {
        const value = data[key];
        if (typeof value === 'string' && value.trim().length > 0) {
          return value.trim();
        }
      }
    }
  } catch (err) {
    functions.logger.error('Failed to load liker display name', err);
  }
  return fallback;
}

async function isCircleMember(db, fromUid, toUid) {
  if (!fromUid || !toUid || fromUid === toUid) return false;

  const memberships = await db
    .collectionGroup('members')
    .where('uid', '==', fromUid)
    .get();
  for (const membership of memberships.docs) {
    const group = membership.ref.parent.parent;
    if (!group) continue;
    const coMember = await group.collection('members').doc(toUid).get();
    if (coMember.exists) return true;
  }
  return false;
}

exports.sendNudgeNotification = onCall({ region: "us-central1", enforceAppCheck: true }, async (req) => {
  if (!req.auth) {
    throw new functions.https.HttpsError(
      "unauthenticated",
      "User must be authenticated."
    );
  }

  // Ignore client-supplied fromName (kept optional for older clients); the
  // sender's display name is always derived server-side.
  const { toUid } = req.data || {};
  if (!toUid) {
    throw new functions.https.HttpsError("invalid-argument", "Missing parameters");
  }

  const fromUid = req.auth.uid;
  const db = admin.firestore();

  // A Nudge is person-to-person across the Circle (ADR-0012): a co-member of
  // at least one shared Group, or a Friend. Anyone else is not eligible.
  if (!(await isCircleMember(db, fromUid, toUid))) {
    throw new functions.https.HttpsError(
      'permission-denied',
      'You can only nudge someone in your Circle.',
    );
  }

  const logRef = db.collection('users').doc(fromUid)
    .collection('nudges').doc(toUid);

  const [enabled, token] = await Promise.all([
    isNotificationEnabled(toUid, 'nudge'),
    getFcmToken(toUid),
  ]);

  if (!enabled) {
    await logRef.set(
      { timestamp: admin.firestore.FieldValue.serverTimestamp() },
      { merge: true }
    );
    return { alreadySent: false };
  }

  const logDoc = await logRef.get();
  const now = new Date();
  if (logDoc.exists) {
    const lastTs = logDoc.data().timestamp?.toDate ? logDoc.data().timestamp.toDate() : null;
    if (lastTs && lastTs.getFullYear() === now.getFullYear() &&
      lastTs.getMonth() === now.getMonth() &&
      lastTs.getDate() === now.getDate()) {
      return { alreadySent: true };
    }
  }

  const dateKey = new Date().toISOString().slice(0, 10);
  const readDoc = await db
    .collection('users')
    .doc(toUid)
    .collection('reading')
    .doc(dateKey)
    .get();
  if (readDoc.exists && readDoc.data()?.read === true) {
    return { alreadyRead: true };
  }

  if (!token) {
    await logRef.set(
      { timestamp: admin.firestore.FieldValue.serverTimestamp() },
      { merge: true }
    );
    return { alreadySent: false };
  }

  const text = messagesFor(await getLanguage(toUid));
  const senderName = await getUserDisplayName(db, fromUid, text.someone);

  try {
    await sendNotification(token, {
      title: text.nudgeTitle,
      body: text.nudgeBody(senderName),
      data: {
        type: 'nudge',
        fromUid,
        toUid,
      },
    });
  } catch (err) {
    functions.logger.error('Failed to send nudge notification', err);
    throw new functions.https.HttpsError(
      'internal',
      'Failed to send nudge notification'
    );
  }

  await logRef.set(
    { timestamp: admin.firestore.FieldValue.serverTimestamp() },
    { merge: true }
  );

  return { alreadySent: false };
});

const signupAlertDeps = {
  get db() { return admin.firestore(); },
  get auth() { return admin.auth(); },
  get adminUid() { return process.env.ADMIN_UID; },
  getFcmToken,
  sendNotification,
  logger: functions.logger,
};

// Tells the admin about a new account, or a guest starting without one.
exports.sendSignupNotification = functions.auth.user().onCreate((user) =>
  runSignupAlert(user, signupAlertDeps)
);

// A guest who makes an account keeps their uid, which raises no Auth event, so
// look for them every 15 minutes.
exports.sendGuestSignupAlerts = onSchedule(
  { region: "us-central1", schedule: "every 15 minutes", timeZone: "UTC" },
  async () => {
    const stats = await runGuestSignupAlerts(signupAlertDeps);
    functions.logger.info("sendGuestSignupAlerts finished", stats);
  }
);

// Whenever an Auth account is deleted (from the app or anywhere else), purge
// what Firestore still holds about the reader. A long history can take longer
// than the default 60 seconds.
exports.cleanupDeletedUser = functions
  .runWith({ timeoutSeconds: 540 })
  .auth.user()
  .onDelete(async (user) => {
    if (!user.uid) return;
    invalidateUserCache(user.uid);
    await cleanupUserData({
      db: admin.firestore(),
      uid: user.uid,
      logger: functions.logger,
    });
  });

const OT_CANON = [
  ['Gen', 50], ['Ex', 40], ['Lev', 27], ['Num', 36], ['Deut', 34],
  ['Josh', 24], ['Judg', 21], ['Ruth', 4], ['1Sam', 31], ['2Sam', 24],
  ['1Kgs', 22], ['2Kgs', 25], ['1Chr', 29], ['2Chr', 36], ['Ezra', 10],
  ['Neh', 13], ['Esth', 10], ['Job', 42], ['Psalm', 150], ['Prov', 31],
  ['Eccl', 12], ['Song', 8], ['Isa', 66], ['Jer', 52], ['Lam', 5],
  ['Ezek', 48], ['Dan', 12], ['Hos', 14], ['Joel', 3], ['Amos', 9],
  ['Obad', 1], ['Jonah', 4], ['Mic', 7], ['Nah', 3], ['Hab', 3],
  ['Zeph', 3], ['Hag', 2], ['Zech', 14], ['Mal', 4],
];
const NT_CANON = [
  ['Matt', 28], ['Mark', 16], ['Luke', 24], ['John', 21], ['Acts', 28],
  ['Rom', 16], ['1Cor', 16], ['2Cor', 13], ['Gal', 6], ['Eph', 6],
  ['Phil', 4], ['Col', 4], ['1Thess', 5], ['2Thess', 3], ['1Tim', 6],
  ['2Tim', 4], ['Titus', 3], ['Phlm', 1], ['Heb', 13], ['Jas', 5],
  ['1Pet', 5], ['2Pet', 3], ['1John', 5], ['2John', 1], ['3John', 1],
  ['Jude', 1], ['Rev', 22],
];
const PSALMS_CANON = [['Psalm', 150]];

const WEEKDAY_MAP = { SU: 'SU', MO: 'MO', TU: 'TU', WE: 'WE', TH: 'TH', FR: 'FR', SA: 'SA' };

function canonForPlan(plan) {
  if (plan === 'sequential_nt') return NT_CANON;
  if (plan === 'psalms') return PSALMS_CANON;
  if (plan === 'sequential_ot') return OT_CANON;
  return null;
}

function parseChapterRef(ref, canon) {
  if (!ref || typeof ref !== 'string') return null;
  const parts = ref.trim().split(/\s+/);
  if (parts.length < 2) return null;
  const book = parts[0];
  const chap = Number(parts[1]);
  if (!Number.isFinite(chap)) return null;
  const idx = canon.findIndex(([name]) => name === book);
  if (idx === -1) return null;
  return { idx, chap };
}

function formatChapterRef(idx, chap, canon) {
  return `${canon[idx][0]} ${chap}`;
}

function advanceCursor(startRef, count, canon) {
  if (!canon) {
    return { chapters: [], nextCursor: startRef };
  }
  const start = parseChapterRef(startRef, canon) || { idx: 0, chap: 1 };
  let i = start.idx;
  let c = start.chap;
  const chapters = [];
  let last = null;
  for (let k = 0; k < count; k += 1) {
    if (i >= canon.length) break;
    chapters.push(formatChapterRef(i, c, canon));
    last = { idx: i, chap: c };
    c += 1;
    const max = canon[i][1];
    if (c > max) {
      i += 1;
      c = 1;
    }
  }
  let nextCursor = startRef;
  if (last) {
    const max = canon[last.idx][1];
    if (last.chap < max) {
      nextCursor = formatChapterRef(last.idx, last.chap + 1, canon);
    } else if (last.idx + 1 < canon.length) {
      nextCursor = formatChapterRef(last.idx + 1, 1, canon);
    } else {
      nextCursor = formatChapterRef(last.idx, last.chap, canon);
    }
  }
  return { chapters, nextCursor };
}

function timestampFromParts(parts) {
  return admin.firestore.Timestamp.fromDate(
    new Date(Date.UTC(parts.y, parts.m - 1, parts.d)),
  );
}

function parseDateValue(value) {
  if (!value) return null;
  if (typeof value.toDate === 'function') {
    const date = value.toDate();
    return { y: date.getUTCFullYear(), m: date.getUTCMonth() + 1, d: date.getUTCDate() };
  }
  if (value instanceof Date) {
    return { y: value.getUTCFullYear(), m: value.getUTCMonth() + 1, d: value.getUTCDate() };
  }
  if (typeof value === 'number') {
    const date = new Date(value);
    if (!Number.isNaN(date.getTime())) {
      return { y: date.getUTCFullYear(), m: date.getUTCMonth() + 1, d: date.getUTCDate() };
    }
    return null;
  }
  if (typeof value === 'string') {
    const trimmed = value.trim();
    const match = /^(-?\d{1,4})-(\d{1,2})-(\d{1,2})$/.exec(trimmed);
    if (match) {
      return {
        y: Number(match[1]),
        m: Number(match[2]),
        d: Number(match[3]),
      };
    }
    const parsed = new Date(trimmed);
    if (!Number.isNaN(parsed.getTime())) {
      return {
        y: parsed.getUTCFullYear(),
        m: parsed.getUTCMonth() + 1,
        d: parsed.getUTCDate(),
      };
    }
  }
  return null;
}

function shiftDateParts(parts, deltaDays) {
  const date = new Date(Date.UTC(parts.y, parts.m - 1, parts.d));
  date.setUTCDate(date.getUTCDate() + deltaDays);
  return {
    y: date.getUTCFullYear(),
    m: date.getUTCMonth() + 1,
    d: date.getUTCDate(),
  };
}

function incrementDateParts(parts) {
  return shiftDateParts(parts, 1);
}

function decrementDateParts(parts) {
  return shiftDateParts(parts, -1);
}

function currentLocalDateParts(timeZone) {
  try {
    const fmt = new Intl.DateTimeFormat('en-US', {
      timeZone,
      year: 'numeric',
      month: '2-digit',
      day: '2-digit',
    });
    const parts = fmt.formatToParts(new Date());
    const y = Number(parts.find((p) => p.type === 'year')?.value);
    const m = Number(parts.find((p) => p.type === 'month')?.value);
    const d = Number(parts.find((p) => p.type === 'day')?.value);
    if (!Number.isFinite(y) || !Number.isFinite(m) || !Number.isFinite(d)) {
      throw new Error('Invalid local date parts');
    }
    return { y, m, d };
  } catch (err) {
    functions.logger.warn('Failed to resolve timezone date, defaulting to UTC', err);
    const now = new Date();
    return { y: now.getUTCFullYear(), m: now.getUTCMonth() + 1, d: now.getUTCDate() };
  }
}

function formatDateKey(parts) {
  return `${parts.y.toString().padStart(4, '0')}-${parts.m
    .toString()
    .padStart(2, '0')}-${parts.d.toString().padStart(2, '0')}`;
}

function localWeekdayCode(parts, timeZone) {
  try {
    const fmt = new Intl.DateTimeFormat('en-US', { timeZone, weekday: 'short' });
    const code = fmt
      .format(new Date(Date.UTC(parts.y, parts.m - 1, parts.d)))
      .slice(0, 2)
      .toUpperCase();
    return WEEKDAY_MAP[code] || code;
  } catch (err) {
    functions.logger.warn('Failed to compute weekday; falling back to UTC', err);
    const date = new Date(Date.UTC(parts.y, parts.m - 1, parts.d));
    return ['SU', 'MO', 'TU', 'WE', 'TH', 'FR', 'SA'][date.getUTCDay()];
  }
}


// Reschedules a Group: writes the new schedule and moves every member's ticked
// chapters to the day that now holds them. Members' progress is writable only
// by themselves, so no client can do this for the others.
exports.remapGroupProgress = onCall({
  region: 'us-central1',
  enforceAppCheck: true,
  timeoutSeconds: 120,
  memory: '1GiB',
}, async (req) => {
  if (!req.auth) {
    throw new functions.https.HttpsError('unauthenticated', 'Sign in required');
  }

  const { groupId, days, expectedRevision } = req.data || {};
  if (!groupId || typeof groupId !== 'string') {
    throw new functions.https.HttpsError('invalid-argument', 'groupId required');
  }
  if (!Array.isArray(days)) {
    throw new functions.https.HttpsError('invalid-argument', 'days must be an array');
  }
  for (const day of days) {
    if (
      !day ||
      typeof day.dateId !== 'string' ||
      day.dateId.trim().length === 0 ||
      !Array.isArray(day.chapters) ||
      !day.chapters.every((c) => typeof c === 'string')
    ) {
      throw new functions.https.HttpsError(
        'invalid-argument',
        'Each day must have a non-empty dateId string and an array of chapter strings.',
      );
    }
  }

  const db = admin.firestore();
  const groupRef = db.collection('groups').doc(groupId);
  const groupSnap = await groupRef.get();
  if (!groupSnap.exists) {
    throw new functions.https.HttpsError('not-found', 'Group not found');
  }

  const uid = req.auth.uid;
  const isOwner = groupSnap.data().ownerUid === uid;
  const memberSnap = await groupRef.collection('members').doc(uid).get();
  const role = memberSnap.exists ? memberSnap.data().role : undefined;
  const isAdmin = role === 'admin' || role === 'owner';
  if (!isOwner && !isAdmin) {
    throw new functions.https.HttpsError('permission-denied', 'Owner/admin only');
  }

  // listDocuments(), not get(): the progress/{dateId} parents are never
  // written, and only listDocuments() returns such missing docs.
  const progressDays = await groupRef.collection('progress').listDocuments();

  // One transaction, so members see the old plan with its marks or the new plan
  // with its marks, and a failure at any point changes nothing.
  return db.runTransaction(async (tx) => {
    // Ticks are positions in the old schedule, so they can only be moved while
    // that schedule is still stored. Shipped apps rewrite it before calling, and
    // its contents cannot prove whether that happened. So the caller must name
    // the plan revision it read the old schedule at; shipped apps never do.
    const group = await tx.get(groupRef);
    const storedRevision = (group.data().planConfig?.revision | 0) || 0;
    if (expectedRevision !== storedRevision) {
      throw new functions.https.HttpsError(
        'failed-precondition',
        'The old schedule is no longer stored, so progress cannot be moved.',
      );
    }
    const newChapters = new Map(days.map((day) => [day.dateId, day.chapters]));
    if (newChapters.size !== days.length) {
      throw new functions.https.HttpsError('invalid-argument', 'Each dateId may appear once.');
    }

    const schedule = await tx.get(groupRef.collection('schedule'));
    const oldDays = schedule.docs.map((doc) => ({
      dateId: doc.id,
      chapters: Array.isArray(doc.data().chapters) ? doc.data().chapters : [],
    }));

    // Every mark, read inside the transaction so a tick made meanwhile is either
    // moved too or waits for the new schedule.
    const entryRef = (dateId, entryUid) =>
      groupRef.collection('progress').doc(dateId).collection('entries').doc(entryUid);
    const itemIds = async (ref) =>
      (await tx.get(ref.collection('items'))).docs.map((item) => item.id);
    const dateIds = new Set([...progressDays, ...schedule.docs].map((doc) => doc.id));
    const entries = (await Promise.all([...dateIds].map(async (dateId) => {
      const day = await tx.get(groupRef.collection('progress').doc(dateId).collection('entries'));
      return Promise.all(day.docs.map(async (doc) => ({
        dateId,
        uid: doc.id,
        data: doc.data(),
        items: await itemIds(entryRef(dateId, doc.id)),
      })));
    }))).flat();

    const { moved, unnamed } = moveMarks({ oldDays, newDays: days, entries });

    // Where marks land on a date the member has no entry for, items may still be
    // left from a deleted one: deleting a document keeps its subcollections.
    const entryAt = new Map(entries.map((entry) => [`${entry.uid}/${entry.dateId}`, entry]));
    const landings = await Promise.all(
      [...moved].flatMap(([markUid, byDate]) => [...byDate].map(async ([dateId, mark]) => {
        const current = entryAt.get(`${markUid}/${dateId}`);
        return {
          ...mark,
          uid: markUid,
          dateId,
          current,
          items: current ? current.items : await itemIds(entryRef(dateId, markUid)),
        };
      })),
    );

    // Reads are done; from here on, only writes, and only where something changed.
    const oldChapters = new Map(oldDays.map((day) => [day.dateId, day.chapters]));
    for (const { dateId, chapters } of days) {
      if (isDeepStrictEqual(oldChapters.get(dateId), chapters)) continue;
      const [y, m, d] = dateId.split('-').map((v) => parseInt(v, 10));
      tx.set(groupRef.collection('schedule').doc(dateId), {
        date: admin.firestore.Timestamp.fromDate(new Date(Date.UTC(y, m - 1, d))),
        chapters,
      });
    }
    for (const doc of schedule.docs) {
      if (!newChapters.has(doc.id)) tx.delete(doc.ref);
    }

    // The latest date it can be for a member anywhere (UTC+14).
    const today = new Date(Date.now() + 14 * 60 * 60 * 1000).toISOString().slice(0, 10);
    for (const entry of entries) {
      if (moved.get(entry.uid)?.has(entry.dateId)) continue;
      // A mark that names no chapter is left alone, unless the new schedule reads
      // on its date: there it would pass for having read those chapters.
      if (unnamed.has(entry) && !newChapters.get(entry.dateId)?.length) continue;
      const ref = entryRef(entry.dateId, entry.uid);
      for (const id of entry.items) tx.delete(ref.collection('items').doc(id));
      // The app counts an entry as showing up on its date, and may have no other
      // record that the member read then. So the entry outlives its chapters.
      if (entry.dateId <= today && entry.data.read !== false) {
        tx.set(ref, { done: false, count: 0 }, { merge: true });
      } else {
        tx.delete(ref);
      }
    }

    for (const { uid: markUid, dateId, indices, ts, current, items } of landings) {
      const ref = entryRef(dateId, markUid);
      const wanted = new Set([...indices].map(String));
      for (const id of wanted) {
        if (!items.includes(id)) tx.set(ref.collection('items').doc(id), { done: true });
      }
      for (const id of items) {
        if (!wanted.has(id)) tx.delete(ref.collection('items').doc(id));
      }
      const data = {
        done: indices.size === newChapters.get(dateId).length,
        count: indices.size,
        uid: markUid,
        groupId,
        dateId,
      };
      if (!current) {
        // Unless `read` is false the entry would count as showing up on its
        // date, and nobody read on this one.
        tx.set(ref, { ...data, ...(ts && { ts }), read: false });
      } else if (Object.keys(data).some((key) => current.data[key] !== data[key])) {
        tx.set(ref, data, { merge: true });
      }
    }

    // Totals are set absolutely, which also repairs any earlier drift. Members
    // with nothing but unnamed marks keep the total they had.
    const named = new Set(entries.filter((e) => !unnamed.has(e)).map((e) => e.uid));
    for (const markUid of named) {
      let completed = 0;
      for (const { indices } of moved.get(markUid)?.values() ?? []) completed += indices.size;
      tx.set(
        groupRef.collection('progressSummary').doc('data').collection('entries').doc(markUid),
        { uid: markUid, completed },
        { merge: true },
      );
    }

    const revision = storedRevision + 1;
    tx.update(groupRef, { 'planConfig.revision': revision });
    return { success: true, revision, moved: moved.size };
  });
});

// Works out where each member's marks land when a schedule changes. An entry is
// { uid, dateId, data, items }: items are the ticked positions in that day's
// chapters, so a tick only means something against the schedule it was made on.
//
// Returns `moved`, uid -> dateId -> { indices, ts }, and `unnamed`, the entries
// with no tick that names a chapter of the old schedule.
function moveMarks({ oldDays, newDays, entries }) {
  const byDate = (a, b) => (a.dateId < b.dateId ? -1 : 1);

  // A plan can hold a chapter more than once, so its nth reading maps to its
  // nth reading.
  const newByRef = new Map();
  for (const { dateId, chapters } of [...newDays].sort(byDate)) {
    chapters.forEach((ref, index) => {
      if (!newByRef.has(ref)) newByRef.set(ref, []);
      newByRef.get(ref).push({ dateId, index });
    });
  }
  const seen = new Map();
  const targets = new Map(); // old dateId -> new position of each chapter
  for (const { dateId, chapters } of [...oldDays].sort(byDate)) {
    targets.set(dateId, chapters.map((ref) => {
      const nth = seen.get(ref) || 0;
      seen.set(ref, nth + 1);
      const positions = newByRef.get(ref) || [];
      return positions[Math.min(nth, positions.length - 1)];
    }));
  }

  const moved = new Map();
  const unnamed = new Set();
  for (const entry of [...entries].sort(byDate)) {
    const { uid, dateId, data, items } = entry;
    const day = targets.get(dateId) || [];
    // Older entries are done with no count, meaning the whole day; so does any
    // marked entry without items.
    const counted = data.count > 0;
    const wholeDay = (data.done === true && !counted) || (counted && items.length === 0);
    const ticked = wholeDay
      ? [...day.keys()]
      : items.map(Number).filter((i) => Number.isInteger(i) && i >= 0 && i < day.length);
    if (ticked.length === 0) unnamed.add(entry);
    for (const i of ticked) {
      const to = day[i];
      if (!to) continue; // the chapter left the plan
      if (!moved.has(uid)) moved.set(uid, new Map());
      const landing = moved.get(uid);
      if (!landing.has(to.dateId)) landing.set(to.dateId, { indices: new Set() });
      const mark = landing.get(to.dateId);
      mark.indices.add(to.index);
      mark.ts = data.ts;
    }
  }
  return { moved, unnamed };
}




// Create and deploy your first functions
// https://firebase.google.com/docs/functions/get-started

// Morning reminder for the day's caller: runs every 15 minutes and sends at
// 8am in the caller's saved timezone, deduped per Group/caller/day.
exports.sendCallerReminders = onSchedule(
  { region: "us-central1", schedule: "every 15 minutes", timeZone: "UTC" },
  async () => {
    const stats = await runCallerReminders({
      db: admin.firestore(),
      now: new Date(),
      sendNotification,
      getFcmToken,
      isNotificationEnabled,
      logger: functions.logger,
    });
    functions.logger.info("sendCallerReminders finished", stats);
  }
);

// The day's caller marks today's Reading for the members who were on the call.
// Only members who agreed beforehand (`callerCheckIn`) can be marked for
// themselves; each attendee is committed atomically.
exports.markCallAttendees = onCall(
  { region: "us-central1", enforceAppCheck: true },
  async (req) => {
    if (!req.auth) {
      throw new functions.https.HttpsError(
        "unauthenticated",
        "Sign in required"
      );
    }
    const { groupId, date, uids } = req.data || {};
    try {
      return await runMarkCallAttendees({
        db: admin.firestore(),
        now: new Date(),
        callerUid: req.auth.uid,
        groupId,
        date,
        uids,
        logger: functions.logger,
      });
    } catch (err) {
      const allowed = new Set([
        "invalid-argument",
        "failed-precondition",
        "not-found",
        "permission-denied",
        "unauthenticated",
        "resource-exhausted",
      ]);
      const code = allowed.has(err.code) ? err.code : "internal";
      if (code === "internal") {
        functions.logger.error("markCallAttendees failed", err);
      }
      throw new functions.https.HttpsError(
        code,
        err.message || "Unable to mark attendees"
      );
    }
  }
);

// Next-morning private catch-up invitation for members of Groups with calls
// whose yesterday Reading is still unmarked. Runs every 15 minutes and acts
// at 9am in each member's saved timezone; deduped per member per day.
exports.sendCallCatchUps = onSchedule(
  { region: "us-central1", schedule: "every 15 minutes", timeZone: "UTC" },
  async () => {
    const stats = await runCallCatchUps({
      db: admin.firestore(),
      now: new Date(),
      sendNotification,
      getFcmToken,
      isNotificationEnabled,
      logger: functions.logger,
    });
    functions.logger.info("sendCallCatchUps finished", stats);
  }
);

// Weekly usage baseline for retention experiments: reads existing reading
// records plus daily app-open events and writes one totals-only summary at
// `metrics/usage_baseline` for the experiment routine.
exports.computeUsageBaseline = onSchedule(
  { region: "us-central1", schedule: "0 3 * * 1", timeZone: "UTC" },
  async () => {
    const summary = await computeAndStoreUsageBaseline(admin.firestore(), {
      auth: admin.auth(),
      now: new Date(),
    });
    functions.logger.info("computeUsageBaseline finished", {
      throughWeek: summary.throughWeek,
      completedWeeks: summary.completedWeeks,
      baselineReady: summary.baselineReady,
    });
  }
);

// Adds one to an anonymous daily count for the website. Visitors have no
// account yet, so App Check is what keeps other callers out.
exports.recordWebCount = onCall(
  { region: "us-central1", enforceAppCheck: true },
  async (req) => {
    try {
      await recordWebCount({
        db: admin.firestore(),
        FieldValue: admin.firestore.FieldValue,
        now: new Date(),
        count: (req.data || {}).count,
      });
    } catch (err) {
      if (err.code === "invalid-argument") {
        throw new functions.https.HttpsError("invalid-argument", err.message);
      }
      functions.logger.error("recordWebCount failed", err);
      throw new functions.https.HttpsError("internal", "Unable to count");
    }
  }
);

// Sweeps any remaining legacy root joinCode / callSchedule fields off Group
// documents left by older builds. Rules already forbid creating or keeping
// them on a public Group, so this is idempotent and a no-op once clean.
exports.cleanupLegacyGroupFields = onSchedule(
  { region: "us-central1", schedule: "0 4 * * *", timeZone: "UTC" },
  async () => {
    const stats = await runCleanupLegacyGroupFields({
      firestore: admin.firestore(),
    });
    functions.logger.info("cleanupLegacyGroupFields finished", stats);
  }
);

// The owner's AI app reads the days the owner has shown up, and nobody else's.
// A fixed bearer token and ADMIN_UID are the only account selectors.
exports.ownerReadingDays = onRequest(
  { region: "us-central1", maxInstances: 2 },
  async (req, res) => {
    const result = await runOwnerReadingDays({
      method: req.method,
      authorization: req.headers?.authorization,
      searchParams: new URL(req.url || "/", "https://localhost").searchParams,
      db: admin.firestore(),
      adminUid: process.env.ADMIN_UID,
      ownerToken: process.env.OWNER_READING_TOKEN,
      logger: functions.logger,
    });
    res.status(result.status);
    for (const [name, value] of Object.entries(result.headers || {})) {
      res.set(name, value);
    }
    res.json(result.body);
  }
);

// exports.helloWorld = onRequest((request, response) => {
//   logger.info("Hello logs!", {structuredData: true});
//   response.send("Hello from Firebase!");
// });
