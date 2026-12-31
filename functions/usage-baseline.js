'use strict';

/**
 * Weekly usage baseline for retaining-reader experiments.
 *
 * Turns per-reader reading records and daily app-open events into one summary
 * of totals at `metrics/usage_baseline`, next to the website's own anonymous
 * counts. The summary never contains a uid,
 * name, email, Reflection, or Group name. Readers who opted out are excluded
 * from every metric, including weeks computed from historical reading records.
 */

const { WEB_COUNTS, loadWebCounts } = require('./web-counts');

const METRICS_COLLECTION = 'metrics';
const SUMMARY_DOC_ID = 'usage_baseline';
const DAY_MS = 24 * 60 * 60 * 1000;
const DATE_KEY_PATTERN = /^(\d{4})-(\d{2})-(\d{2})$/;
const RETENTION_HORIZONS = [1, 2, 4, 8];

function formatDateKey(date) {
  const year = date.getUTCFullYear().toString().padStart(4, '0');
  const month = (date.getUTCMonth() + 1).toString().padStart(2, '0');
  const day = date.getUTCDate().toString().padStart(2, '0');
  return `${year}-${month}-${day}`;
}

function parseDateKey(value) {
  if (typeof value !== 'string') return null;
  const match = DATE_KEY_PATTERN.exec(value.trim());
  if (!match) return null;
  const year = Number(match[1]);
  const month = Number(match[2]);
  const day = Number(match[3]);
  const date = new Date(Date.UTC(year, month - 1, day));
  if (
    date.getUTCFullYear() !== year ||
    date.getUTCMonth() !== month - 1 ||
    date.getUTCDate() !== day
  ) {
    return null;
  }
  return date;
}

/** Normalizes a Date, Firestore Timestamp, or ISO string to a `YYYY-MM-DD` UTC key. */
function dateKeyOf(value) {
  if (value == null) return null;
  if (typeof value === 'string') {
    if (parseDateKey(value)) return value.trim();
    const parsed = new Date(value);
    return Number.isNaN(parsed.getTime()) ? null : formatDateKey(parsed);
  }
  if (value instanceof Date) {
    return Number.isNaN(value.getTime()) ? null : formatDateKey(value);
  }
  if (typeof value.toDate === 'function') {
    return dateKeyOf(value.toDate());
  }
  return null;
}

/** Monday (`YYYY-MM-DD`, UTC) of the week that contains [dateKey]. */
function weekStartOf(dateKey) {
  const date = parseDateKey(dateKey);
  if (!date) return null;
  const dayOfWeek = date.getUTCDay();
  const mondayOffset = dayOfWeek === 0 ? -6 : 1 - dayOfWeek;
  return formatDateKey(new Date(date.getTime() + mondayOffset * DAY_MS));
}

function addDays(dateKey, days) {
  const date = parseDateKey(dateKey);
  if (!date) return null;
  return formatDateKey(new Date(date.getTime() + days * DAY_MS));
}

function normalizeDateSet(values) {
  const set = new Set();
  if (!values || typeof values[Symbol.iterator] !== 'function') return set;
  for (const value of values) {
    const key = dateKeyOf(value);
    if (key) set.add(key);
  }
  return set;
}

function inWeek(dateKey, weekStart) {
  return dateKey >= weekStart && dateKey <= addDays(weekStart, 6);
}

function hasDateInWeek(dates, weekStart) {
  for (const dateKey of dates) {
    if (inWeek(dateKey, weekStart)) return true;
  }
  return false;
}

function countDatesInWeek(dates, weekStart) {
  let count = 0;
  for (const dateKey of dates) {
    if (inWeek(dateKey, weekStart)) count += 1;
  }
  return count;
}

/** Adds up the website's daily counts for the week. */
function sumWebCounts(webDays, weekStart) {
  const totals = Object.fromEntries(WEB_COUNTS.map((count) => [count, 0]));
  for (const [dateKey, day] of webDays) {
    if (!inWeek(dateKey, weekStart)) continue;
    for (const count of WEB_COUNTS) totals[count] += Number(day[count]) || 0;
  }
  return totals;
}

function isActiveInWeek(reader, weekStart) {
  return (
    hasDateInWeek(reader.readDates, weekStart) ||
    hasDateInWeek(reader.openDates, weekStart)
  );
}

function retentionFieldName(weeks) {
  return `retainedAfter${weeks}Week${weeks === 1 ? '' : 's'}`;
}

/**
 * Computes the weekly usage baseline from normalized reader records.
 *
 * @param {object} options
 * @param {Array<{uid?: string, createdAt?: Date|string, readDates?: Iterable<string>,
 *   openDates?: Iterable<string>, webOpenDates?: Iterable<string>,
 *   optedOut?: boolean}>} options.readers
 * @param {Object<string, object>} [options.webCounts] The website's counts by
 *   day. The website is tracked from the earliest day.
 * @param {Date|string} [options.asOf] Day the summary is generated for; the week
 *   containing it is excluded because it is not complete yet.
 * @param {Date|string} [options.appOpensSince] First day app opens are tracked.
 *   Derived from the earliest recorded open event when omitted.
 * @param {string} [options.generatedAt] ISO stamp; defaults to now.
 */
function computeUsageBaseline({
  readers = [],
  asOf = new Date(),
  appOpensSince = null,
  webCounts = {},
  generatedAt = null,
} = {}) {
  const asOfKey = dateKeyOf(asOf);
  if (!asOfKey) throw new Error('asOf must be a valid date');

  const normalized = readers
    .map((reader) => {
      const createdAtKey = dateKeyOf(reader.createdAt);
      return {
        optedOut: reader.optedOut === true,
        createdAtKey,
        createdWeek: createdAtKey ? weekStartOf(createdAtKey) : null,
        readDates: normalizeDateSet(reader.readDates),
        openDates: normalizeDateSet(reader.openDates),
        webOpenDates: normalizeDateSet(reader.webOpenDates),
      };
    });
  const activeReaders = normalized.filter((reader) => !reader.optedOut);

  let earliestOpenKey = null;
  for (const reader of normalized) {
    for (const dateKey of reader.openDates) {
      if (earliestOpenKey === null || dateKey < earliestOpenKey) {
        earliestOpenKey = dateKey;
      }
    }
  }
  const explicitSince = dateKeyOf(appOpensSince);
  const appOpensSinceKey =
    appOpensSince != null ? explicitSince : earliestOpenKey;

  const webDays = Object.entries(webCounts)
    .filter(([dateKey]) => parseDateKey(dateKey))
    .sort(([a], [b]) => (a < b ? -1 : 1));
  const websiteSinceKey = webDays.length ? webDays[0][0] : null;

  let earliestWeekStart = null;
  const consider = (dateKey) => {
    if (!dateKey) return;
    const weekStart = weekStartOf(dateKey);
    if (!weekStart) return;
    if (earliestWeekStart === null || weekStart < earliestWeekStart) {
      earliestWeekStart = weekStart;
    }
  };
  for (const reader of activeReaders) {
    for (const dateKey of reader.readDates) consider(dateKey);
    for (const dateKey of reader.openDates) consider(dateKey);
    consider(reader.createdAtKey);
  }
  consider(websiteSinceKey);

  const weeks = [];
  if (earliestWeekStart !== null) {
    for (
      let weekStart = earliestWeekStart;
      addDays(weekStart, 7) <= asOfKey;
      weekStart = addDays(weekStart, 7)
    ) {
      const daysShownUp = activeReaders.reduce(
        (total, reader) =>
          total + countDatesInWeek(reader.readDates, weekStart),
        0,
      );

      const readersShownUp = activeReaders.filter((reader) =>
        hasDateInWeek(reader.readDates, weekStart),
      ).length;

      const tracked = appOpensSinceKey !== null && weekStart >= appOpensSinceKey;
      const readersOpened = tracked
        ? activeReaders.filter((reader) =>
            hasDateInWeek(reader.openDates, weekStart),
          ).length
        : null;

      const cohort = activeReaders.filter(
        (reader) => reader.createdWeek === weekStart,
      );

      const week = {
        weekStart,
        readersOpened,
        readersShownUp,
        daysShownUp,
        daysShownUpPerReader: readersShownUp
          ? Number((daysShownUp / readersShownUp).toFixed(2))
          : 0,
        newReaders: cohort.length,
        website:
          websiteSinceKey !== null && weekStart >= websiteSinceKey
            ? {
                ...sumWebCounts(webDays, weekStart),
                readersOpened: activeReaders.filter((reader) =>
                  hasDateInWeek(reader.webOpenDates, weekStart),
                ).length,
              }
            : null,
      };

      for (const horizon of RETENTION_HORIZONS) {
        const targetWeekStart = addDays(weekStart, 7 * horizon);
        const horizonComplete = addDays(targetWeekStart, 7) <= asOfKey;
        let retained = null;
        if (horizonComplete) {
          retained = cohort.filter((reader) =>
            isActiveInWeek(reader, targetWeekStart),
          ).length;
        }
        week[retentionFieldName(horizon)] = retained;
      }

      weeks.push(week);
    }
  }

  const trackedWeeks = weeks.filter(
    (week) => week.readersOpened !== null,
  ).length;

  return {
    generatedAt: generatedAt || new Date().toISOString(),
    throughWeek: weeks.length ? weeks[weeks.length - 1].weekStart : null,
    appOpensSince: appOpensSinceKey,
    completedWeeks: weeks.length,
    trackedWeeks,
    baselineReady: trackedWeeks >= 2,
    websiteSince: websiteSinceKey,
    websiteTrackedWeeks: weeks.filter((week) => week.website !== null).length,
    weeks,
  };
}

async function loadAuthCreationTimes(auth) {
  const times = new Map();
  if (!auth || typeof auth.listUsers !== 'function') return times;
  let pageToken;
  do {
    const result = await auth.listUsers(1000, pageToken);
    for (const user of result.users || []) {
      const created =
        (user.metadata && user.metadata.creationTime) ||
        user.creationTime ||
        user.createdAt;
      if (created) times.set(user.uid, created);
    }
    pageToken = result.pageToken;
  } while (pageToken);
  return times;
}

/**
 * Reads every reader's reading records, app opens, and opt-out setting.
 *
 * Readers are the union of Firebase Auth accounts (including anonymous guest
 * readers, and the source of account creation time) and existing `users/{uid}`
 * profiles. [createdAtForUser] is an optional extra creation-time source when
 * no Auth account exists for a profile.
 */
async function collectReaders(
  db,
  { auth = null, createdAtForUser = null } = {},
) {
  const authCreationTimes = await loadAuthCreationTimes(auth);
  const usersSnap = await db.collection('users').get();
  const uids = new Set(usersSnap.docs.map((doc) => doc.id));
  for (const uid of authCreationTimes.keys()) uids.add(uid);

  const readers = [];
  for (const uid of uids) {
    const userRef = db.collection('users').doc(uid);
    const [userSnap, settingsSnap, readingSnap, opensSnap] = await Promise.all([
      userRef.get(),
      userRef.collection('settings').doc('general').get(),
      userRef.collection('reading').get(),
      userRef.collection('app_opens').get(),
    ]);
    const data = userSnap.exists ? userSnap.data() || {} : {};
    const settings = settingsSnap.exists
      ? settingsSnap.data() || {}
      : {};
    const readDates = readingSnap.docs
      .filter((reading) => (reading.data() || {}).read === true)
      .map((reading) => reading.id);
    const opens = opensSnap.docs.filter(
      (open) => (open.data() || {}).opened === true,
    );
    const openDates = opens.map((open) => open.id);
    const webOpenDates = opens
      .filter((open) => open.data().web === true)
      .map((open) => open.id);
    const fallbackCreatedAt =
      createdAtForUser && typeof createdAtForUser === 'function'
        ? await createdAtForUser(uid)
        : null;
    const createdAt =
      dateKeyOf(data.createdAt) ||
      dateKeyOf(authCreationTimes.get(uid)) ||
      dateKeyOf(fallbackCreatedAt);
    readers.push({
      createdAt,
      readDates,
      openDates,
      webOpenDates,
      optedOut: settings.usageMeasurementEnabled === false,
    });
  }
  return readers;
}

/** Computes the baseline and stores it at `metrics/usage_baseline`. */
async function computeAndStoreUsageBaseline(
  db,
  { auth = null, now = new Date(), appOpensSince = null, createdAtForUser } = {},
) {
  const [readers, webCounts] = await Promise.all([
    collectReaders(db, { auth, createdAtForUser }),
    loadWebCounts(db),
  ]);
  const summary = computeUsageBaseline({
    readers,
    asOf: now,
    appOpensSince,
    webCounts,
    generatedAt: now.toISOString(),
  });
  await db
    .collection(METRICS_COLLECTION)
    .doc(SUMMARY_DOC_ID)
    .set(summary);
  return summary;
}

module.exports = {
  METRICS_COLLECTION,
  SUMMARY_DOC_ID,
  computeUsageBaseline,
  collectReaders,
  computeAndStoreUsageBaseline,
  dateKeyOf,
  parseDateKey,
  weekStartOf,
};
