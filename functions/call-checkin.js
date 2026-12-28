'use strict';

/**
 * Core of the `markCallAttendees` callable.
 *
 * The day's caller picks who was on the Group's call and marks that day's
 * Reading for those members in one step. Only members who agreed beforehand
 * (`groups/{gid}/members/{uid}.callerCheckIn === true`) may be marked for
 * themselves. For those members the check-in is their own marking: it writes
 * the Group Reading progress, Shown up (read_log + reading), the streak
 * summary, and Coverage (current laps, detected Read-Throughs, Milestones).
 *
 * Dependencies are injected so the behaviour can be tested without Firebase.
 */

const { calendarParts, shiftDateKey } = require('./caller-reminders');

const BOOKS = [
  ['Genesis', 50], ['Exodus', 40], ['Leviticus', 27], ['Numbers', 36],
  ['Deuteronomy', 34], ['Joshua', 24], ['Judges', 21], ['Ruth', 4],
  ['1 Samuel', 31], ['2 Samuel', 24], ['1 Kings', 22], ['2 Kings', 25],
  ['1 Chronicles', 29], ['2 Chronicles', 36], ['Ezra', 10],
  ['Nehemiah', 13], ['Esther', 10], ['Job', 42], ['Psalm', 150],
  ['Proverbs', 31], ['Ecclesiastes', 12], ['Song of Songs', 8],
  ['Isaiah', 66], ['Jeremiah', 52], ['Lamentations', 5], ['Ezekiel', 48],
  ['Daniel', 12], ['Hosea', 14], ['Joel', 3], ['Amos', 9], ['Obadiah', 1],
  ['Jonah', 4], ['Micah', 7], ['Nahum', 3], ['Habakkuk', 3], ['Zephaniah', 3],
  ['Haggai', 2], ['Zechariah', 14], ['Malachi', 4],
  ['Matthew', 28], ['Mark', 16], ['Luke', 24], ['John', 21], ['Acts', 28],
  ['Romans', 16], ['1 Corinthians', 16], ['2 Corinthians', 13],
  ['Galatians', 6], ['Ephesians', 6], ['Philippians', 4], ['Colossians', 4],
  ['1 Thessalonians', 5], ['2 Thessalonians', 3], ['1 Timothy', 6],
  ['2 Timothy', 4], ['Titus', 3], ['Philemon', 1], ['Hebrews', 13],
  ['James', 5], ['1 Peter', 5], ['2 Peter', 3], ['1 John', 5],
  ['2 John', 1], ['3 John', 1], ['Jude', 1], ['Revelation', 22],
];
const OT_BOOKS = BOOKS.slice(0, 39);
const NT_BOOKS = BOOKS.slice(39);
const BOOK_COUNTS = new Map(BOOKS);

const ALIASES = {
  gen: 'Genesis', ge: 'Genesis', gn: 'Genesis',
  exo: 'Exodus', ex: 'Exodus',
  lev: 'Leviticus', lv: 'Leviticus',
  num: 'Numbers', nu: 'Numbers', nm: 'Numbers',
  deut: 'Deuteronomy', deu: 'Deuteronomy', dt: 'Deuteronomy',
  josh: 'Joshua', jos: 'Joshua',
  judg: 'Judges', jdg: 'Judges',
  rut: 'Ruth',
  samuel: 'Samuel', sam: 'Samuel',
  kings: 'Kings', kgs: 'Kings', king: 'Kings',
  chronicles: 'Chronicles', chron: 'Chronicles', chr: 'Chronicles', ch: 'Chronicles',
  neh: 'Nehemiah',
  est: 'Esther',
  ps: 'Psalm', psa: 'Psalm', psm: 'Psalm', psalms: 'Psalm',
  prov: 'Proverbs', pr: 'Proverbs', prv: 'Proverbs',
  eccl: 'Ecclesiastes', ecc: 'Ecclesiastes', qoheleth: 'Ecclesiastes',
  songofsongs: 'Song of Songs', songofsolomon: 'Song of Songs',
  songs: 'Song of Songs', song: 'Song of Songs', sos: 'Song of Songs',
  canticles: 'Song of Songs',
  isa: 'Isaiah',
  jer: 'Jeremiah',
  lam: 'Lamentations',
  ezek: 'Ezekiel', ezk: 'Ezekiel',
  dan: 'Daniel', dn: 'Daniel',
  hos: 'Hosea',
  oba: 'Obadiah', ob: 'Obadiah',
  jon: 'Jonah',
  mic: 'Micah',
  nah: 'Nahum',
  hab: 'Habakkuk',
  zep: 'Zephaniah', zeph: 'Zephaniah',
  hag: 'Haggai',
  zec: 'Zechariah', zech: 'Zechariah',
  mal: 'Malachi',
  matt: 'Matthew', mat: 'Matthew', mt: 'Matthew',
  mk: 'Mark',
  luk: 'Luke', lk: 'Luke',
  jhn: 'John', joh: 'John', jn: 'John',
  act: 'Acts', ac: 'Acts',
  rom: 'Romans',
  corinthians: 'Corinthians', cor: 'Corinthians',
  gal: 'Galatians',
  eph: 'Ephesians',
  phil: 'Philippians', php: 'Philippians', phi: 'Philippians',
  col: 'Colossians',
  thessalonians: 'Thessalonians', thess: 'Thessalonians', thes: 'Thessalonians', ths: 'Thessalonians',
  timothy: 'Timothy', tim: 'Timothy',
  tit: 'Titus',
  philem: 'Philemon', phm: 'Philemon',
  heb: 'Hebrews',
  jas: 'James', jam: 'James',
  peter: 'Peter', pet: 'Peter', ptr: 'Peter',
  jud: 'Jude',
  rev: 'Revelation', apocalypse: 'Revelation', apoc: 'Revelation',
};
const ORDINAL_BOOKS = new Set([
  'Samuel', 'Kings', 'Chronicles', 'Corinthians', 'Thessalonians',
  'Timothy', 'Peter', 'John',
]);

function compact(value) {
  return String(value).toLowerCase().replace(/[^a-z0-9]/g, '');
}

const BOOK_LOOKUP = new Map();
for (const [name] of BOOKS) {
  BOOK_LOOKUP.set(compact(name), name);
}
for (const [alias, name] of Object.entries(ALIASES)) {
  if (!BOOK_LOOKUP.has(alias)) BOOK_LOOKUP.set(alias, name);
}

function parseOrdinal(value) {
  const text = String(value).trim();
  if (!text) return null;
  if (/^\d+$/.test(text)) return Number(text);
  const upper = text.toUpperCase();
  if (upper === 'I') return 1;
  if (upper === 'II') return 2;
  if (upper === 'III') return 3;
  return null;
}

function normalizeBook(rawBook) {
  const trimmed = String(rawBook || '').trim();
  if (!trimmed) return null;
  const exact = BOOKS.find(([name]) => name.toLowerCase() === trimmed.toLowerCase());
  if (exact) return exact[0];

  const fullKey = compact(trimmed);
  if (BOOK_LOOKUP.has(fullKey)) return BOOK_LOOKUP.get(fullKey);

  const match = /^(\d|[Ii]{1,3})\s*([A-Za-z][A-Za-z .]*)$/.exec(trimmed);
  if (!match) return null;
  const ordinal = parseOrdinal(match[1]);
  const rest = match[2].trim();
  const base =
    BOOK_LOOKUP.get(compact(rest)) ||
    BOOK_LOOKUP.get(compact(`${match[1]}${rest}`)) ||
    null;
  if (!base) return null;
  if (ordinal && ORDINAL_BOOKS.has(base)) return `${ordinal} ${base}`;
  return base;
}

function parseChapterRef(reference) {
  if (typeof reference !== 'string') return null;
  const raw = reference.trim().replace(/:\d+(?:[-–—]\d+)?\s*$/, '');
  const match = /^(.*\S)\s+(\d+)$/.exec(raw);
  if (!match) return null;
  const book = normalizeBook(match[1]);
  const chapter = Number(match[2]);
  if (!book || !Number.isInteger(chapter) || chapter < 1) return null;
  const total = BOOK_COUNTS.get(book);
  if (!total || chapter > total) return null;
  return { book, chapter };
}

function parseChapterRefs(chapters) {
  const map = new Map();
  for (const chapter of Array.isArray(chapters) ? chapters : []) {
    const parsed = parseChapterRef(chapter);
    if (!parsed) continue;
    if (!map.has(parsed.book)) map.set(parsed.book, new Set());
    map.get(parsed.book).add(parsed.chapter);
  }
  return map;
}

function readLapMap(raw) {
  const map = new Map();
  if (!raw || typeof raw !== 'object') return map;
  for (const [book, chapters] of Object.entries(raw)) {
    const valid = BOOK_COUNTS.has(book);
    if (!valid || !Array.isArray(chapters)) continue;
    const set = new Set(
      chapters.filter((c) => Number.isInteger(c) && c >= 1 && c <= BOOK_COUNTS.get(book)),
    );
    if (set.size > 0) map.set(book, set);
  }
  return map;
}

function serializeLapMap(map) {
  const out = {};
  for (const [book, chapters] of map.entries()) {
    if (!chapters || chapters.size === 0) continue;
    out[book] = [...chapters].sort((a, b) => a - b);
  }
  return out;
}

function addChaptersToLap(lap, refs) {
  for (const [book, chapters] of refs.entries()) {
    const isOt = OT_BOOKS.some(([name]) => name === book);
    const isNt = NT_BOOKS.some(([name]) => name === book);
    if (!isOt && !isNt) continue;
    const target = isOt ? lap.ot : lap.nt;
    if (!target.has(book)) target.set(book, new Set());
    for (const chapter of chapters) target.get(book).add(chapter);
  }
}

function isTestamentComplete(lapMap, books) {
  for (const [book, count] of books) {
    const chapters = lapMap.get(book);
    if (!chapters) return false;
    let covered = 0;
    for (const chapter of chapters) {
      if (chapter >= 1 && chapter <= count) covered += 1;
    }
    if (covered < count) return false;
  }
  return true;
}

function weekdayFromDateKey(dateKey) {
  const [y, m, d] = dateKey.split('-').map(Number);
  const jsDay = new Date(Date.UTC(y, m - 1, d)).getUTCDay();
  return ((jsDay + 6) % 7) + 1;
}

function formatDateKey(date) {
  const y = date.getUTCFullYear();
  const m = String(date.getUTCMonth() + 1).padStart(2, '0');
  const d = String(date.getUTCDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

function parseDateKey(dateKey) {
  const [y, m, d] = dateKey.split('-').map(Number);
  return new Date(Date.UTC(y, m - 1, d));
}

function isValidDateKey(dateKey) {
  if (typeof dateKey !== 'string') return false;
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(dateKey);
  if (!match) return false;
  const y = Number(match[1]);
  const m = Number(match[2]);
  const d = Number(match[3]);
  if (m < 1 || m > 12 || d < 1 || d > 31) return false;
  const date = new Date(Date.UTC(y, m - 1, d));
  return formatDateKey(date) === dateKey;
}

function makeMonthLedger(monthKey, monthStart) {
  return {
    monthKey,
    credits: [
      { earnedOn: monthStart, used: false },
      { earnedOn: monthStart, used: false },
    ],
    used: 0,
  };
}

function monthKeyOf(date) {
  return `${date.getUTCFullYear()}-${String(date.getUTCMonth() + 1).padStart(2, '0')}`;
}

function computeSummaryFromReadingDates(dateKeys, todayKey, existingSummary) {
  const today = parseDateKey(todayKey);
  const validDates = [...new Set(
    [...dateKeys].filter((key) => isValidDateKey(key) && key <= todayKey),
  )].sort();

  const metric = existingSummary && typeof existingSummary === 'object'
    ? existingSummary
    : null;
  let totalReadDays = metric && typeof metric.totalReadDays === 'number'
    ? metric.totalReadDays
    : validDates.length;
  const oldLongest = metric && typeof metric.longestStreak === 'number'
    ? metric.longestStreak
    : 0;

  if (metric) {
    const prevPastMonth = Array.isArray(metric.pastMonthReadDates)
      ? metric.pastMonthReadDates
      : [];
    const wasReadInSummary = prevPastMonth.includes(todayKey);
    const isReadNow = validDates.includes(todayKey);
    if (isReadNow && !wasReadInSummary) {
      totalReadDays += 1;
    } else if (!isReadNow && wasReadInSummary) {
      totalReadDays = Math.max(0, totalReadDays - 1);
    }
  }

  let currentStreak = 0;
  const ledgers = new Map();
  function ledgerFor(date) {
    const key = monthKeyOf(date);
    if (!ledgers.has(key)) {
      const monthStart = new Date(Date.UTC(date.getUTCFullYear(), date.getUTCMonth(), 1));
      ledgers.set(key, makeMonthLedger(key, monthStart));
    }
    return ledgers.get(key);
  }
  function trySpend(ledger, date) {
    for (const credit of ledger.credits) {
      if (credit.used) continue;
      if (credit.earnedOn.getTime() > date.getTime()) return false;
      credit.used = true;
      ledger.used += 1;
      return true;
    }
    return false;
  }

  const dateSet = new Set(validDates);
  if (validDates.length > 0) {
    const start = parseDateKey(validDates[0]);
    const totalDays = Math.floor((today.getTime() - start.getTime()) / 86400000);
    for (let offset = 0; offset <= totalDays; offset += 1) {
      const date = new Date(start.getTime() + offset * 86400000);
      const key = formatDateKey(date);
      const ledger = ledgerFor(date);
      const readToday = dateSet.has(key);
      if (readToday) {
        currentStreak += 1;
        if (currentStreak % 15 === 0) {
          ledger.credits.push({ earnedOn: date, used: false });
        }
      } else if (currentStreak > 0 && trySpend(ledger, date)) {
        currentStreak += 1;
      } else if (date.getTime() < today.getTime()) {
        currentStreak = 0;
      }
    }
  }

  let longestNaive = 0;
  let run = 0;
  let prev = null;
  for (const key of validDates) {
    const date = parseDateKey(key);
    if (prev && date.getTime() - prev.getTime() === 86400000) {
      run += 1;
    } else {
      run = 1;
    }
    if (run > longestNaive) longestNaive = run;
    prev = date;
  }

  const currentMonthKey = monthKeyOf(today);
  const currentLedger = ledgerFor(today);
  const graceCreditsAvailable = currentLedger.credits.filter(
    (credit) => !credit.used && credit.earnedOn.getTime() <= today.getTime(),
  ).length;

  const pastWeekReadDates = [];
  for (let i = 6; i >= 0; i -= 1) {
    const key = shiftDateKey(todayKey, -i);
    if (dateSet.has(key)) pastWeekReadDates.push(key);
  }
  const pastMonthReadDates = [];
  const daysInMonth = new Date(
    Date.UTC(today.getUTCFullYear(), today.getUTCMonth() + 1, 0),
  ).getUTCDate();
  for (let day = 1; day <= daysInMonth; day += 1) {
    const key = `${today.getUTCFullYear()}-${String(today.getUTCMonth() + 1).padStart(2, '0')}-${String(day).padStart(2, '0')}`;
    if (dateSet.has(key)) pastMonthReadDates.push(key);
  }

  return {
    streak: currentStreak,
    pastWeekReadDates,
    pastMonthReadDates,
    totalReadDays,
    longestStreak: Math.max(oldLongest, currentStreak, longestNaive),
    graceCreditsMonth: currentMonthKey,
    graceCreditsAvailable,
    graceCreditsUsed: currentLedger.used,
  };
}

function resolveDisplayName(profileData, memberData) {
  for (const value of [
    profileData && profileData.name,
    profileData && profileData.displayName,
    memberData && memberData.name,
  ]) {
    if (typeof value === 'string' && value.trim()) {
      return value.trim().split(/\s+/)[0];
    }
  }
  return '';
}

function readThroughFromDoc(doc) {
  const data = doc.data() || {};
  const completedAt = data.completedAt;
  let ms = 0;
  if (completedAt && typeof completedAt.toMillis === 'function') {
    ms = completedAt.toMillis();
  } else if (completedAt instanceof Date) {
    ms = completedAt.getTime();
  } else if (typeof completedAt === 'number') {
    ms = completedAt;
  }
  return {
    id: doc.id,
    scope: data.scope === 'ot' || data.scope === 'nt' ? data.scope : 'bible',
    completedAtMs: ms,
  };
}

async function groupIdsFor(db, uid, fallbackGroupId) {
  const ids = new Set();
  if (fallbackGroupId) ids.add(fallbackGroupId);
  try {
    const snap = await db.collectionGroup('members').where('uid', '==', uid).get();
    for (const doc of snap.docs) {
      const groupId = doc.ref && doc.ref.parent && doc.ref.parent.parent
        ? doc.ref.parent.parent.id
        : null;
      if (groupId) ids.add(groupId);
    }
  } catch (err) {
    // Best effort: the calling Group is always included.
  }
  return [...ids];
}

/**
 * Marks [date]'s Reading for [uids] in [groupId] as the day's caller.
 *
 * Returns `{ marked, alreadyMarked, skipped }`; throws an Error with a
 * Firebase HttpsError-compatible `.code` for invalid calls.
 */
async function runMarkCallAttendees({
  db,
  now,
  callerUid,
  groupId,
  date,
  uids,
  logger = console,
}) {
  if (!callerUid || typeof callerUid !== 'string') {
    throw makeError('unauthenticated', 'Sign in required');
  }
  if (!groupId || typeof groupId !== 'string') {
    throw makeError('invalid-argument', 'groupId required');
  }
  if (!isValidDateKey(date)) {
    throw makeError('invalid-argument', 'date must be YYYY-MM-DD');
  }
  if (!Array.isArray(uids) || uids.length === 0 || uids.length > 50) {
    throw makeError('invalid-argument', 'uids must be a non-empty array');
  }
  if (uids.some((uid) => typeof uid !== 'string' || !uid.trim() || uid.length > 128)) {
    throw makeError('invalid-argument', 'uids must be non-empty strings');
  }
  const requestedUids = [...new Set(uids.map((uid) => uid.trim()))];
  if (requestedUids.length === 0) {
    throw makeError('invalid-argument', 'uids must be a non-empty array');
  }

  const groupRef = db.collection('groups').doc(groupId);
  const groupSnap = await groupRef.get();
  if (!groupSnap.exists) {
    throw makeError('not-found', 'Group not found');
  }
  const groupData = groupSnap.data() || {};

  // The caller must be a member and today's assigned caller in their own
  // local calendar.
  const callerMemberSnap = await groupRef.collection('members').doc(callerUid).get();
  if (!callerMemberSnap.exists) {
    throw makeError('permission-denied', 'Only Group members can check in attendees');
  }
  const profileSnap = await db
    .collection('users')
    .doc(callerUid)
    .collection('private')
    .doc('profile')
    .get();
  const timeZone = profileSnap.exists ? profileSnap.data()?.timeZone : undefined;
  const local = calendarParts(now instanceof Date ? now : new Date(now), timeZone);
  if (local.dateKey !== date) {
    throw makeError('failed-precondition', 'Call check-in is only for today');
  }

  const privateScheduleSnap = await groupRef
    .collection('private')
    .doc('callSchedule')
    .get();
  const callSchedule = privateScheduleSnap.exists
    ? privateScheduleSnap.data()
    : groupData.callSchedule;
  const weekdayKey = String(weekdayFromDateKey(date));
  const slot = callSchedule && typeof callSchedule === 'object'
    ? callSchedule[weekdayKey]
    : null;
  if (!slot || slot.callerUid !== callerUid) {
    throw makeError('permission-denied', "Only today's caller can check in attendees");
  }

  const scheduleSnap = await groupRef.collection('schedule').doc(date).get();
  const chaptersRaw = scheduleSnap.exists ? scheduleSnap.data()?.chapters : null;
  const chapters = Array.isArray(chaptersRaw)
    ? chaptersRaw.filter((c) => typeof c === 'string' && c.trim())
    : [];
  if (!scheduleSnap.exists || chapters.length === 0) {
    throw makeError('failed-precondition', 'No Reading scheduled for this date');
  }
  const readingLabel = chapters.join(', ');
  const result = { marked: [], alreadyMarked: [], skipped: [] };

  for (const uid of requestedUids) {
    const memberSnap = await groupRef.collection('members').doc(uid).get();
    if (!memberSnap.exists) {
      result.skipped.push(uid);
      continue;
    }
    const memberData = memberSnap.data() || {};
    if (uid !== callerUid && memberData.callerCheckIn !== true) {
      result.skipped.push(uid);
      continue;
    }

    const progressEntryRef = groupRef
      .collection('progress')
      .doc(date)
      .collection('entries')
      .doc(uid);
    const [entrySnap, summaryEntrySnap] = await Promise.all([
      progressEntryRef.get(),
      groupRef
        .collection('progressSummary')
        .doc('data')
        .collection('entries')
        .doc(uid)
        .get(),
    ]);
    const entryData = entrySnap.exists ? entrySnap.data() || {} : null;
    // `read: false` is a mark a Reschedule moved here: its chapters are read,
    // but the member has not shown up today.
    const alreadyComplete =
      entrySnap.exists &&
      entryData.read !== false &&
      ((entryData.count || 0) >= chapters.length || entryData.done === true);
    if (alreadyComplete) {
      result.alreadyMarked.push(uid);
      continue;
    }

    try {
      const userRef = db.collection('users').doc(uid);
      const [profileDoc, readingSnap, summaryDoc, lapSnap, readThroughsSnap, tickedSnap] =
        await Promise.all([
          userRef.get(),
          userRef.collection('reading').get(),
          userRef.collection('summary').doc('data').get(),
          userRef.collection('read_through_state').doc('current').get(),
          userRef.collection('read_throughs').get(),
          entrySnap.exists ? progressEntryRef.collection('items').get() : { docs: [] },
        ]);

      const readDateKeys = new Set();
      for (const doc of readingSnap.docs) {
        if (doc.data()?.read === true) readDateKeys.add(doc.id);
      }
      readDateKeys.add(date);
      const summaryData = computeSummaryFromReadingDates(
        readDateKeys,
        date,
        summaryDoc.exists ? summaryDoc.data() : null,
      );

      // Coverage: add this day's chapters to the member's current laps, except
      // those already ticked, which were credited then.
      const ticked = new Set(tickedSnap.docs.map((doc) => doc.id));
      const chapterRefs = parseChapterRefs(chapters.filter((_, i) => !ticked.has(String(i))));
      const lap = {
        ot: readLapMap(lapSnap.exists ? lapSnap.data()?.ot : null),
        nt: readLapMap(lapSnap.exists ? lapSnap.data()?.nt : null),
      };
      addChaptersToLap(lap, chapterRefs);

      const createdReadThroughs = [];
      const completedScopes = [];
      const makeReadThroughDoc = () =>
        userRef.collection('read_throughs').doc();

      if (isTestamentComplete(lap.ot, OT_BOOKS)) {
        const ref = makeReadThroughDoc();
        createdReadThroughs.push({
          ref,
          data: {
            scope: 'ot',
            completedAt: now,
            datePrecision: 'day',
            source: 'detected',
            celebrated: false,
          },
        });
        completedScopes.push('ot');
        lap.ot = new Map();
      }
      if (isTestamentComplete(lap.nt, NT_BOOKS)) {
        const ref = makeReadThroughDoc();
        createdReadThroughs.push({
          ref,
          data: {
            scope: 'nt',
            completedAt: now,
            datePrecision: 'day',
            source: 'detected',
            celebrated: false,
          },
        });
        completedScopes.push('nt');
        lap.nt = new Map();
      }

      const existingReadThroughs = readThroughsSnap.docs.map(readThroughFromDoc);
      const allReadThroughs = [
        ...existingReadThroughs,
        ...createdReadThroughs.map((created) => ({
          id: created.ref.id,
          scope: created.data.scope,
          completedAtMs: now instanceof Date ? now.getTime() : new Date(now).getTime(),
        })),
      ].sort((a, b) => a.completedAtMs - b.completedAtMs);

      const byScope = (scope) => allReadThroughs.filter((row) => row.scope === scope);
      const otRows = byScope('ot');
      const ntRows = byScope('nt');
      const derivedRows = byScope('bible');
      const pairs = Math.min(otRows.length, ntRows.length);
      const derivedToCreate = [];
      for (let i = derivedRows.length; i < pairs; i += 1) {
        const ot = otRows[i];
        const nt = ntRows[i];
        const closedBy = ot.completedAtMs >= nt.completedAtMs ? ot : nt;
        const closedAt = new Date(closedBy.completedAtMs);
        const ref = makeReadThroughDoc();
        derivedToCreate.push({
          ref,
          data: {
            scope: 'bible',
            completedAt: closedAt,
            datePrecision: 'day',
            source: 'derived',
            celebrated: false,
            pairedOtId: ot.id,
            pairedNtId: nt.id,
          },
        });
      }

      let milestone = null;
      if (completedScopes.length > 0) {
        const scope = completedScopes[0];
        const lapNumber = (scope === 'ot' ? otRows.length : ntRows.length) || 1;
        const wholeBibleLap = pairs > 0 ? pairs : undefined;
        milestone = { scope, lapNumber };
        if (wholeBibleLap) milestone.wholeBibleLap = wholeBibleLap;
      }

      const groupIds = await groupIdsFor(db, uid, groupId);
      const displayName = resolveDisplayName(profileDoc.data(), memberData);
      const ts = now instanceof Date ? now : new Date(now);

      const batch = db.batch();
      // Group progress + per-chapter items.
      const prevCount = entrySnap.exists ? Number(entryData.count || 0) : 0;
      const delta = chapters.length - prevCount;
      for (let i = 0; i < chapters.length; i += 1) {
        batch.set(progressEntryRef.collection('items').doc(String(i)), {
          done: true,
          ts,
        });
      }
      batch.set(progressEntryRef, {
        done: true,
        ts,
        uid,
        groupId,
        dateId: date,
        count: chapters.length,
      });
      if (delta !== 0) {
        const prevCompleted = summaryEntrySnap.exists
          ? Number(summaryEntrySnap.data()?.completed || 0)
          : 0;
        batch.set(
          groupRef.collection('progressSummary').doc('data').collection('entries').doc(uid),
          { completed: Math.max(0, prevCompleted + delta), uid },
          { merge: true },
        );
      }

      // Shown up: per-user reading doc, summary, and the feed in every Group.
      batch.set(userRef.collection('reading').doc(date), { read: true }, { merge: true });
      batch.set(userRef.collection('summary').doc('data'), summaryData, { merge: true });

      for (const gid of groupIds) {
        const data = {
          uid,
          dateId: date,
          timestamp: ts,
          groupId: gid,
          reading: readingLabel,
        };
        if (displayName) data.name = displayName;
        if (milestone) data.milestone = milestone;
        batch.set(
          db
            .collection('groups')
            .doc(gid)
            .collection('read_log')
            .doc(date)
            .collection('entries')
            .doc(uid),
          data,
          { merge: true },
        );
      }

      // Coverage state, detected Read-Throughs, and any derived whole Bible.
      batch.set(lapSnap.ref, {
        ot: serializeLapMap(lap.ot),
        nt: serializeLapMap(lap.nt),
      });
      for (const created of createdReadThroughs) {
        batch.set(created.ref, created.data);
      }
      for (const created of derivedToCreate) {
        batch.set(created.ref, created.data);
      }

      await batch.commit();
      result.marked.push(uid);
    } catch (err) {
      logger.error(
        'Failed to mark call attendee',
        err?.code ?? err?.name ?? 'unknown',
      );
      result.skipped.push(uid);
    }
  }

  return result;
}

function makeError(code, message) {
  const err = new Error(message);
  err.code = code;
  return err;
}

module.exports = {
  runMarkCallAttendees,
  parseChapterRef,
  parseChapterRefs,
  normalizeBook,
  computeSummaryFromReadingDates,
  isTestamentComplete,
  weekdayFromDateKey,
  shiftDateKey,
  BOOKS,
};
