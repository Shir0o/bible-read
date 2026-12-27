'use strict';

/**
 * Core of the scheduled `sendCallerReminders` function.
 *
 * For each Group with a weekday caller roster, finds the weekday slot for the
 * caller's own local weekday and sends a morning reminder at 8am in the
 * caller's saved timezone. Callers are deduped per Group, day, and uid.
 *
 * Dependencies are injected so the behaviour can be tested without Firebase.
 */

const { messagesFor } = require('./messages');

const WEEKDAYS = { Mon: 1, Tue: 2, Wed: 3, Thu: 4, Fri: 5, Sat: 6, Sun: 7 };
const DEFAULT_TIME_ZONE = 'UTC';

function calendarParts(now, timeZone) {
  const zone = typeof timeZone === 'string' && timeZone.trim() ? timeZone.trim() : DEFAULT_TIME_ZONE;
  try {
    const formatter = new Intl.DateTimeFormat('en-US', {
      timeZone: zone,
      year: 'numeric',
      month: '2-digit',
      day: '2-digit',
      weekday: 'short',
      hour: '2-digit',
      hour12: false,
    });
    const parts = {};
    for (const part of formatter.formatToParts(now)) parts[part.type] = part.value;
    const hour = parseInt(parts.hour, 10) % 24;
    return {
      dateKey: `${parts.year}-${parts.month}-${parts.day}`,
      weekday: WEEKDAYS[parts.weekday],
      hour,
    };
  } catch (err) {
    return calendarParts(now, DEFAULT_TIME_ZONE);
  }
}

// The saved zone, or null when missing or invalid. Scheduled sends skip those
// people: guessing UTC would notify them in the middle of the night.
function savedTimeZone(value) {
  const zone = typeof value === 'string' ? value.trim() : '';
  if (!zone) return null;
  try {
    new Intl.DateTimeFormat('en-US', { timeZone: zone });
    return zone;
  } catch (err) {
    return null;
  }
}

function reminderBody(chapters, language) {
  const text = messagesFor(language);
  const reading = (Array.isArray(chapters) ? chapters : [])
    .filter((chapter) => typeof chapter === 'string' && chapter.trim())
    .join(', ');
  if (!reading) return text.callerBodyNoReading;
  return text.callerBody(text.reference(reading));
}

function shiftDateKey(dateKey, deltaDays) {
  const [y, m, d] = dateKey.split('-').map(Number);
  const date = new Date(Date.UTC(y, m - 1, d));
  date.setUTCDate(date.getUTCDate() + deltaDays);
  const month = String(date.getUTCMonth() + 1).padStart(2, '0');
  const day = String(date.getUTCDate()).padStart(2, '0');
  return `${date.getUTCFullYear()}-${month}-${day}`;
}

async function runCallerReminders({
  db,
  now,
  sendNotification,
  getFcmToken,
  isNotificationEnabled,
  morningHour = 8,
  logger = console,
}) {
  const stats = { groups: 0, sent: 0, skipped: 0 };
  const groupsSnap = await db
    .collection('groups')
    .where('callRemindersEnabled', '==', true)
    .get();

  for (const doc of groupsSnap.docs) {
    const groupId = doc.id;
    const data = doc.data() || {};
    const groupRef = doc.ref || db.collection('groups').doc(groupId);
    const privateSnap = await groupRef
      .collection('private')
      .doc('callSchedule')
      .get();
    const schedule = privateSnap.exists ? privateSnap.data() : data.callSchedule;
    if (!schedule || typeof schedule !== 'object') continue;
    stats.groups += 1;

    for (const [weekdayKey, slot] of Object.entries(schedule)) {
      const callerUid = slot && typeof slot === 'object' ? slot.callerUid : null;
      if (typeof callerUid !== 'string' || !callerUid) continue;

      const memberSnap = await groupRef.collection('members').doc(callerUid).get();
      if (!memberSnap.exists) continue;

      const profileSnap = await db
        .collection('users')
        .doc(callerUid)
        .collection('private')
        .doc('profile')
        .get();
      const profile = profileSnap.exists ? profileSnap.data() : undefined;
      const timeZone = savedTimeZone(profile?.timeZone);
      if (!timeZone) continue;
      const local = calendarParts(now, timeZone);
      if (local.hour !== morningHour) continue;
      if (String(local.weekday) !== String(weekdayKey)) continue;

      const markerRef = groupRef
        .collection('callerReminders')
        .doc(`${local.dateKey}_${callerUid}`);
      const markerSnap = await markerRef.get();
      if (markerSnap.exists) continue;

      const enabled = await isNotificationEnabled(callerUid, 'callerReminder');
      if (!enabled) {
        stats.skipped += 1;
        continue;
      }

      const token = await getFcmToken(callerUid);
      if (!token) {
        stats.skipped += 1;
        continue;
      }

      let chapters = [];
      const scheduleSnap = await groupRef
        .collection('schedule')
        .doc(local.dateKey)
        .get();
      if (scheduleSnap.exists) {
        const raw = scheduleSnap.data()?.chapters;
        if (Array.isArray(raw)) chapters = raw;
      }

      try {
        await sendNotification(token, {
          title: messagesFor(profile?.language).callerTitle,
          body: reminderBody(chapters, profile?.language),
          data: { type: 'callerReminder', groupId },
        });
        await markerRef.set({
          uid: callerUid,
          date: local.dateKey,
          sentAt: now,
        });
        stats.sent += 1;
      } catch (err) {
        stats.skipped += 1;
        logger.error('Failed to send caller reminder', err);
      }
    }
  }

  return stats;
}

module.exports = {
  runCallerReminders,
  calendarParts,
  savedTimeZone,
  reminderBody,
  shiftDateKey,
};
