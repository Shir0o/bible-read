'use strict';

/**
 * Core of the `ownerReadingDays` HTTPS function.
 *
 * Returns the days the owner (ADMIN_UID) has shown up, and when they marked
 * each one, for an AI connector that is allowed to read only the owner's own
 * record. Every request is checked before Firestore is touched.
 *
 * Dependencies are injected so the behaviour can be tested without Firebase.
 */

const crypto = require('node:crypto');

const MIN_TOKEN_LENGTH = 32;
const MAX_RANGE_DAYS = 400;
const DAY_MS = 24 * 60 * 60 * 1000;
const DATE_KEY = /^\d{4}-\d{2}-\d{2}$/;

function isConfigured(adminUid, ownerToken) {
  return (
    typeof adminUid === 'string' &&
    adminUid.trim().length > 0 &&
    typeof ownerToken === 'string' &&
    ownerToken.length >= MIN_TOKEN_LENGTH
  );
}

// Compares digests, so timing reveals neither content nor length.
function secretMatches(provided, expected) {
  const left = crypto.createHash('sha256').update(String(provided)).digest();
  const right = crypto.createHash('sha256').update(String(expected)).digest();
  return crypto.timingSafeEqual(left, right);
}

function parseDateKey(value) {
  if (typeof value !== 'string' || !DATE_KEY.test(value)) return null;
  const [year, month, day] = value.split('-').map(Number);
  const date = new Date(0);
  date.setUTCHours(0, 0, 0, 0);
  date.setUTCFullYear(year, month - 1, day);
  if (
    date.getUTCFullYear() !== year ||
    date.getUTCMonth() !== month - 1 ||
    date.getUTCDate() !== day
  ) {
    return null;
  }
  return date.getTime();
}

function toMillis(value) {
  if (value == null) return null;
  if (typeof value.toDate === 'function') {
    try {
      const date = value.toDate();
      const ms = date instanceof Date ? date.getTime() : NaN;
      return Number.isFinite(ms) ? ms : null;
    } catch {
      return null;
    }
  }
  if (value instanceof Date) {
    const ms = value.getTime();
    return Number.isFinite(ms) ? ms : null;
  }
  if (typeof value === 'number') {
    return Number.isFinite(value) ? value : null;
  }
  if (typeof value === 'string') {
    const ms = Date.parse(value);
    return Number.isFinite(ms) ? ms : null;
  }
  if (typeof value === 'object') {
    const seconds = value.seconds ?? value._seconds;
    if (typeof seconds === 'number') {
      const nanos = value.nanoseconds ?? value._nanoseconds ?? 0;
      return seconds * 1000 + Math.floor(Number(nanos) / 1e6);
    }
  }
  return null;
}

function respond(status, body, headers = {}) {
  return { status, body, headers };
}

async function runOwnerReadingDays({
  method,
  authorization,
  searchParams,
  db,
  adminUid,
  ownerToken,
  logger,
}) {
  // Configuration first: a missing token must never match an empty one.
  if (!isConfigured(adminUid, ownerToken)) {
    return respond(503, { error: 'Owner reading days is not configured.' });
  }

  if (method !== 'GET') {
    return respond(405, { error: 'Method not allowed.' }, { allow: 'GET' });
  }

  const header = typeof authorization === 'string' ? authorization : '';
  if (!header.startsWith('Bearer ')) {
    return respond(401, { error: 'Unauthorized.' });
  }
  if (!secretMatches(header.slice('Bearer '.length), ownerToken)) {
    return respond(401, { error: 'Unauthorized.' });
  }

  const params = searchParams instanceof URLSearchParams
    ? searchParams
    : new URLSearchParams(searchParams ?? '');
  for (const key of params.keys()) {
    if (key !== 'from' && key !== 'to') {
      return respond(400, { error: 'Only from and to are accepted.' });
    }
  }
  if (params.getAll('from').length !== 1 || params.getAll('to').length !== 1) {
    return respond(400, { error: 'from and to are required once each.' });
  }
  const from = params.get('from');
  const to = params.get('to');
  const fromMs = parseDateKey(from);
  const toMs = parseDateKey(to);
  if (fromMs === null || toMs === null) {
    return respond(400, { error: 'from and to must be YYYY-MM-DD dates.' });
  }
  if (toMs < fromMs) {
    return respond(400, { error: 'to must be on or after from.' });
  }
  const daysInRange = Math.round((toMs - fromMs) / DAY_MS) + 1;
  if (daysInRange > MAX_RANGE_DAYS) {
    return respond(400, { error: 'The range must be 400 days or fewer.' });
  }

  try {
    const readingSnap = await db
      .collection('users')
      .doc(adminUid)
      .collection('reading')
      .get();
    const own = new Map();
    for (const doc of readingSnap.docs) {
      const date = doc.id;
      if (typeof date !== 'string' || date < from || date > to) continue;
      if (parseDateKey(date) === null) continue;
      own.set(date, doc.data() || {});
    }

    const entriesSnap = await db
      .collectionGroup('entries')
      .where('uid', '==', adminUid)
      .where('dateId', '>=', from)
      .where('dateId', '<=', to)
      .get();
    const entryTimes = new Map();
    for (const doc of entriesSnap.docs) {
      const data = doc.data() || {};
      if (data.read === false) continue;
      const date = data.dateId;
      if (typeof date !== 'string' || date < from || date > to) continue;
      if (parseDateKey(date) === null) continue;
      if (!entryTimes.has(date)) entryTimes.set(date, null);
      const ms = toMillis(data.timestamp);
      if (ms !== null) {
        const current = entryTimes.get(date);
        if (current === null || ms < current) entryTimes.set(date, ms);
      }
    }

    const dates = new Set();
    for (const [date, data] of own) {
      if (data.read === true) dates.add(date);
    }
    for (const date of entryTimes.keys()) {
      if (!own.has(date)) dates.add(date);
    }

    const days = [...dates].sort().map((date) => {
      const record = own.get(date);
      let markedAt = null;
      if (record) {
        markedAt = toMillis(record.readAt);
        if (markedAt === null && entryTimes.has(date)) {
          markedAt = entryTimes.get(date);
        }
      } else if (entryTimes.has(date)) {
        markedAt = entryTimes.get(date);
      }
      return {
        date,
        marked_at: markedAt === null ? null : new Date(markedAt).toISOString(),
      };
    });

    return respond(200, { days });
  } catch (err) {
    if (logger && typeof logger.error === 'function') {
      logger.error('ownerReadingDays failed', {
        code: err?.code ?? err?.name ?? 'unknown',
      });
    }
    return respond(500, { error: 'Unable to read reading days.' });
  }
}

module.exports = { runOwnerReadingDays };
