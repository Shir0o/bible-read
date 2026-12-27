/****
 * Import function triggers from their respective submodules:
 *
 * const {onCall} = require("firebase-functions/v2/https");
 * const {onDocumentWritten} = require("firebase-functions/v2/firestore");
 *
 * See a full list of supported triggers at https://firebase.google.com/docs/functions
 */

const { onCall } = require("firebase-functions/v2/https");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { runCallerReminders } = require("./caller-reminders");
const { runMarkCallAttendees } = require("./call-checkin");
const { runCallCatchUps } = require("./call-catch-ups");
const { computeAndStoreUsageBaseline } = require("./usage-baseline");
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

exports.sendSignupNotification = functions.auth.user().onCreate(async (user) => {
  const adminUid = process.env.ADMIN_UID;
  if (!adminUid) {
    functions.logger.warn('ADMIN_UID not set');
    return;
  }

  const token = await getFcmToken(adminUid);
  if (!token) {
    functions.logger.warn(`No FCM token for admin user ${adminUid}`);
    return;
  }

  // Prefer displayName, otherwise use a generic label
  const name = user.displayName || 'New user';
  try {
    await sendNotification(token, {
      title: 'New Signup',
      body: `${name} just signed up.`,
      data: {
        type: 'signup',
        fromUid: user.uid,
      },
    });
  } catch (err) {
    functions.logger.error('Failed to send signup notification', err);
  }
});

async function deleteDocDeep(db, ref) {
  if (typeof db.recursiveDelete === 'function') {
    await db.recursiveDelete(ref);
  } else {
    await ref.delete();
  }
}

// Server-side defense in depth: whenever an Auth account is deleted (from the
// app or anywhere else), purge the reader's Firestore tree and personal data.
exports.cleanupDeletedUser = functions.auth.user().onDelete(async (user) => {
  const uid = user.uid;
  if (!uid) return;
  const db = admin.firestore();

  try {
    await deleteDocDeep(db, db.collection('users').doc(uid));
  } catch (err) {
    functions.logger.error('Failed to purge user document tree', err);
  }

  // Delete empty Groups owned by the departing reader, or hand ownership to a
  // remaining member so no personal ownerUid lingers.
  try {
    const ownedGroups = await db
      .collection('groups')
      .where('ownerUid', '==', uid)
      .get();
    for (const groupDoc of ownedGroups.docs) {
      try {
        const members = await groupDoc.ref.collection('members').get();
        const others = members.docs.filter(
          (m) => m.id !== uid && (m.data().uid || m.id) !== uid
        );
        if (others.length === 0) {
          await deleteDocDeep(db, groupDoc.ref);
          continue;
        }
        const newOwner =
          others.find((m) => m.data().role === 'admin') || others[0];
        const batch = db.batch();
        batch.update(groupDoc.ref, {
          ownerUid: newOwner.id,
          memberCount: admin.firestore.FieldValue.increment(-1),
        });
        batch.update(newOwner.ref, { role: 'owner' });
        await batch.commit();
      } catch (err) {
        functions.logger.error('Failed to clean owned group', err);
      }
    }
  } catch (err) {
    functions.logger.error('Failed to query owned groups', err);
  }

  const rootQueries = [
    db.collection('custom_plans').where('userId', '==', uid),
    db.collection('bugReports').where('uid', '==', uid),
    db.collection('featureRequests').where('uid', '==', uid),
    db.collection('friendCodes').where('ownerUid', '==', uid),
  ];
  for (const query of rootQueries) {
    try {
      const snap = await query.get();
      for (const doc of snap.docs) {
        await deleteDocDeep(db, doc.ref);
      }
    } catch (err) {
      functions.logger.error('Failed to purge root user data', err);
    }
  }

  for (const collectionId of ['entries', 'members', 'joinRequests', 'likes', 'callerActivity']) {
    try {
      const snap = await db
        .collectionGroup(collectionId)
        .where('uid', '==', uid)
        .get();
      for (const doc of snap.docs) {
        await deleteDocDeep(db, doc.ref);
      }
    } catch (err) {
      functions.logger.error('Failed to purge collection group', err);
    }
  }

  invalidateUserCache(uid);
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


// Rewrites every member's ticked chapters so each lands on the new day that
// holds the same reference. Eager and cross-member: the admin SDK bypasses
// the per-member progress rules so we can repair everyone's data in one
// shot, where the client-side path (Phase 5a) only repairs the caller's
// own ticks.
exports.remapGroupProgress = onCall({ region: 'us-central1', enforceAppCheck: true }, async (req) => {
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

  // Ticks are positions in the old schedule, so they can only be moved while
  // that schedule is still stored. Shipped apps rewrite it before calling, and
  // its contents cannot prove whether that happened. So the caller must name
  // the plan revision it read the old schedule at; shipped apps never do.
  const refuseRemap = () => {
    throw new functions.https.HttpsError(
      'failed-precondition',
      'The old schedule is no longer stored, so progress cannot be moved.',
    );
  };
  const storedRevision = (groupSnap.data().planConfig?.revision | 0) || 0;
  if (expectedRevision !== storedRevision) refuseRemap();

  // Cap the synchronous path so a giant plan does not time out halfway. The
  // client falls back to per-member self-repair (Phase 5a) when this throws.
  const memberCountSnap = await groupRef.collection('members').get();
  const memberCount = memberCountSnap.size;
  if (days.length * memberCount > 500 * 25) {
    throw new functions.https.HttpsError(
      'resource-exhausted',
      'This plan is too large to rebuild automatically.',
    );
  }

  // Read the existing schedule so we know what to delete.
  const oldScheduleSnap = await groupRef.collection('schedule').get();
  const oldDays = oldScheduleSnap.docs.map((d) => ({
    dateId: d.id,
    chapters: Array.isArray(d.data().chapters) ? d.data().chapters : [],
  }));

  // Read every member's ticked indices across every progress date.
  // listDocuments(), not get(): the progress/{dateId} parents are never
  // written, and only listDocuments() returns such missing docs.
  const progressDayRefs = await groupRef.collection('progress').listDocuments();
  const completedByUid = {};
  const progressDays = []; // [{ dateId, entries: [{ uid, indices, count }] }]
  for (const dayRef of progressDayRefs) {
    const dateId = dayRef.id;
    const entriesSnap = await dayRef.collection('entries').get();
    const entries = [];
    for (const entryDoc of entriesSnap.docs) {
      const entryUid = entryDoc.id;
      const data = entryDoc.data();
      const count = (data.count | 0) || 0;
      let indices = [];
      if (count > 0) {
        const itemsSnap = await entryDoc.ref.collection('items').get();
        indices = itemsSnap.docs.map((it) => parseInt(it.id, 10));
      } else if (data.done === true) {
        // Legacy "whole day done" — empty set means every chapter.
        indices = [];
        indices.__legacyAll = true;
      }
      if (count > 0 || data.done === true) {
        entries.push({ uid: entryUid, indices, count });
        if (!completedByUid[entryUid]) completedByUid[entryUid] = {};
        completedByUid[entryUid][dateId] = indices;
      }
    }
    progressDays.push({ dateId, entries });
  }

  // A tick the stored schedule cannot name (left by an earlier reschedule, or on
  // a day without chapters) cannot be moved, and step 4 would delete it.
  const storedChapters = new Map(oldDays.map((d) => [d.dateId, d.chapters]));
  for (const { dateId, entries } of progressDays) {
    const chapters = storedChapters.get(dateId);
    for (const { indices } of entries) {
      if (!chapters?.length || !indices.every((i) => i < chapters.length)) refuseRemap();
    }
  }

  const remap = remapProgress({
    oldDays,
    newDays: days,
    completedByDate: completedByUid,
  });

  // 1. Write the new schedule first so a mid-flight failure leaves a
  //    *superset* schedule, never a hole.
  const WRITE_BATCH = 450;
  for (let i = 0; i < days.length; i += WRITE_BATCH) {
    const batch = db.batch();
    const end = Math.min(i + WRITE_BATCH, days.length);
    for (let j = i; j < end; j++) {
      const day = days[j];
      const [y, m, d] = day.dateId.split('-').map((v) => parseInt(v, 10));
      batch.set(groupRef.collection('schedule').doc(day.dateId), {
        date: admin.firestore.Timestamp.fromDate(new Date(Date.UTC(y, m - 1, d))),
        chapters: day.chapters,
      });
    }
    await batch.commit();
  }

  // 2. Delete days that no longer belong to the plan.
  const keepIds = new Set(days.map((d) => d.dateId));
  const toDelete = oldScheduleSnap.docs
    .map((d) => d.id)
    .filter((id) => !keepIds.has(id));
  for (let i = 0; i < toDelete.length; i += WRITE_BATCH) {
    const batch = db.batch();
    const end = Math.min(i + WRITE_BATCH, toDelete.length);
    for (let j = i; j < end; j++) {
      batch.delete(groupRef.collection('schedule').doc(toDelete[j]));
    }
    await batch.commit();
  }

  // 3. Rewrite every member's items under the new dates.
  for (const [moveUid, byDate] of Object.entries(remap.byDate)) {
    let ops = [];
    for (const [dateId, indices] of Object.entries(byDate)) {
      if (!indices || indices.length === 0) continue;
      const entryRef = groupRef
        .collection('progress')
        .doc(dateId)
        .collection('entries')
        .doc(moveUid);
      for (const idx of indices) {
        ops.push({
          type: 'set',
          ref: entryRef.collection('items').doc(String(idx)),
          data: { done: true, ts: admin.firestore.FieldValue.serverTimestamp() },
        });
      }
      ops.push({
        type: 'set',
        ref: entryRef,
        data: {
          done: true,
          uid: moveUid,
          groupId: groupId,
          dateId: dateId,
          count: indices.length,
          ts: admin.firestore.FieldValue.serverTimestamp(),
        },
      });
    }
    for (let i = 0; i < ops.length; i += WRITE_BATCH) {
      const batch = db.batch();
      const end = Math.min(i + WRITE_BATCH, ops.length);
      for (let j = i; j < end; j++) {
        const op = ops[j];
        if (op.type === 'set') batch.set(op.ref, op.data);
      }
      await batch.commit();
    }
  }

  // 4. Delete the old progress entries that the remap emptied out.
  const oldEntryRefs = [];
  for (const day of progressDays) {
    for (const entry of day.entries) {
      const stillHas = remap.byDate[entry.uid]
        && remap.byDate[entry.uid][day.dateId]
        && remap.byDate[entry.uid][day.dateId].length > 0;
      if (!stillHas) {
        oldEntryRefs.push(
          groupRef
            .collection('progress')
            .doc(day.dateId)
            .collection('entries')
            .doc(entry.uid),
        );
      }
    }
  }
  for (let i = 0; i < oldEntryRefs.length; i += WRITE_BATCH) {
    const batch = db.batch();
    const end = Math.min(i + WRITE_BATCH, oldEntryRefs.length);
    for (let j = i; j < end; j++) {
      batch.delete(oldEntryRefs[j]);
    }
    await batch.commit();
  }

  // 5. Set every member's progressSummary absolutely (not increment) — also
  //    repairs the pre-existing drift between count and summary.
  const summaryOps = [];
  for (const [moveUid, byDate] of Object.entries(remap.byDate)) {
    const total = Object.values(byDate).reduce(
      (sum, indices) => sum + (indices ? indices.length : 0),
      0,
    );
    summaryOps.push({
      ref: groupRef
        .collection('progressSummary')
        .doc('data')
        .collection('entries')
        .doc(moveUid),
      data: { uid: moveUid, completed: total },
    });
  }
  // Members that had progress but no surviving ticks should be set to 0
  // rather than left stale.
  for (const oldUid of Object.keys(completedByUid)) {
    if (!(oldUid in remap.byDate)) {
      summaryOps.push({
        ref: groupRef
          .collection('progressSummary')
          .doc('data')
          .collection('entries')
          .doc(oldUid),
        data: { uid: oldUid, completed: 0 },
      });
    }
  }
  for (let i = 0; i < summaryOps.length; i += WRITE_BATCH) {
    const batch = db.batch();
    const end = Math.min(i + WRITE_BATCH, summaryOps.length);
    for (let j = i; j < end; j++) {
      batch.set(summaryOps[j].ref, summaryOps[j].data);
    }
    await batch.commit();
  }

  // 6. Bump revision and stamp every member's remappedRevision.
  const planConfigSnap = await groupRef.get();
  const currentRevision = (planConfigSnap.data().planConfig?.revision | 0) || 0;
  const nextRevision = currentRevision + 1;
  await groupRef.set(
    {
      planConfig: {
        ...(planConfigSnap.data().planConfig || {}),
        revision: nextRevision,
      },
    },
    { merge: true },
  );

  const memberSnapAll = await groupRef.collection('members').get();
  for (let i = 0; i < memberSnapAll.docs.length; i += WRITE_BATCH) {
    const batch = db.batch();
    const end = Math.min(i + WRITE_BATCH, memberSnapAll.docs.length);
    for (let j = i; j < end; j++) {
      batch.set(
        memberSnapAll.docs[j].ref,
        { remappedRevision: nextRevision },
        { merge: true },
      );
    }
    await batch.commit();
  }

  return {
    success: true,
    revision: nextRevision,
    moved: Object.keys(remap.byDate).length,
  };
});

// Pure JS port of lib/services/progress_remap.dart. Inputs/outputs match.
function remapProgress({ oldDays, newDays, completedByDate }) {
  const oldByDateId = {};
  for (const day of oldDays) {
    oldByDateId[day.dateId] = day.chapters;
  }
  const newByRef = {};
  for (const day of newDays) {
    for (let i = 0; i < day.chapters.length; i++) {
      newByRef[day.chapters[i]] = { dateId: day.dateId, index: i };
    }
  }

  const byDate = {};
  const droppedRefs = {};
  const droppedByBook = {};

  for (const [uid, perDate] of Object.entries(completedByDate)) {
    const moved = {};
    const dropped = new Set();
    for (const [dateId, indices] of Object.entries(perDate)) {
      const chapters = oldByDateId[dateId];
      if (!chapters) continue;
      // An empty set / a set with __legacyAll means "every chapter on that day".
      const effective = (Array.isArray(indices) && indices.length === 0)
        ? chapters.map((_, i) => i)
        : indices;
      for (const index of effective) {
        if (index < 0 || index >= chapters.length) continue;
        const ref = chapters[index];
        const pos = newByRef[ref];
        if (pos) {
          if (!moved[pos.dateId]) moved[pos.dateId] = new Set();
          moved[pos.dateId].add(pos.index);
        } else {
          dropped.add(ref);
        }
      }
    }
    if (Object.keys(moved).length > 0) {
      byDate[uid] = {};
      for (const [dateId, idxs] of Object.entries(moved)) {
        byDate[uid][dateId] = Array.from(idxs);
      }
    }
    if (dropped.size > 0) {
      droppedRefs[uid] = Array.from(dropped);
      const byBook = {};
      for (const ref of dropped) {
        const space = ref.indexOf(' ');
        const book = space > 0 ? ref.substring(0, space) : ref;
        byBook[book] = (byBook[book] || 0) + 1;
      }
      droppedByBook[uid] = byBook;
    }
  }

  return { byDate, droppedRefs, droppedByBook };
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

// exports.helloWorld = onRequest((request, response) => {
//   logger.info("Hello logs!", {structuredData: true});
//   response.send("Hello from Firebase!");
// });
