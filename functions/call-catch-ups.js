'use strict';

/**
 * Core of the scheduled `sendCallCatchUps` function.
 *
 * The morning after a Group's call, a member whose Reading for that day is
 * still unmarked gets one private, gentle invitation to catch up. It is gated
 * by the member's `catchUpReminder` notification preference and deduped per
 * member per day, so belonging to several Groups never sends more than one.
 *
 * Dependencies are injected so the behaviour can be tested without Firebase.
 */

const { calendarParts, savedTimeZone, shiftDateKey } = require('./caller-reminders');
const { messagesFor } = require('./messages');

async function readProfile(db, uid) {
  try {
    const profileSnap = await db
      .collection('users')
      .doc(uid)
      .collection('private')
      .doc('profile')
      .get();
    const profile = profileSnap.exists ? profileSnap.data() : undefined;
    return {
      timeZone: savedTimeZone(profile?.timeZone),
      language: profile?.language,
    };
  } catch (err) {
    return { timeZone: null };
  }
}

async function runCallCatchUps({
  db,
  now,
  sendNotification,
  getFcmToken,
  isNotificationEnabled,
  morningHour = 9,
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
    if (!schedule || typeof schedule !== 'object' || Object.keys(schedule).length === 0) {
      continue;
    }
    stats.groups += 1;

    const membersSnap = await groupRef.collection('members').get();
    const members = membersSnap.docs || [];
    for (const memberDoc of members) {
      const uid = memberDoc.id;
      const { timeZone, language } = await readProfile(db, uid);
      if (!timeZone) continue;
      const local = calendarParts(now, timeZone);
      if (local.hour !== morningHour) continue;

      // Only the morning after a call: yesterday's weekday (Monday = 1) must
      // have a caller on this Group's roster.
      const callerUid = schedule[((local.weekday + 5) % 7) + 1]?.callerUid;
      if (typeof callerUid !== 'string' || !callerUid.trim()) continue;
      const yesterday = shiftDateKey(local.dateKey, -1);

      const markerRef = db
        .collection('users')
        .doc(uid)
        .collection('catchUpReminders')
        .doc(yesterday);
      const markerSnap = await markerRef.get();
      if (markerSnap.exists) continue;

      const readingSnap = await groupRef.collection('schedule').doc(yesterday).get();
      if (!readingSnap.exists) continue;
      const chapters = readingSnap.data()?.chapters;
      if (Array.isArray(chapters) && chapters.length === 0) continue;

      const [progressSnap, readLogSnap] = await Promise.all([
        groupRef
          .collection('progress')
          .doc(yesterday)
          .collection('entries')
          .doc(uid)
          .get(),
        groupRef
          .collection('read_log')
          .doc(yesterday)
          .collection('entries')
          .doc(uid)
          .get(),
      ]);
      if (progressSnap.exists || readLogSnap.exists) continue;

      const enabled = await isNotificationEnabled(uid, 'catchUpReminder');
      if (!enabled) {
        stats.skipped += 1;
        continue;
      }

      const token = await getFcmToken(uid);
      if (!token) {
        stats.skipped += 1;
        continue;
      }

      try {
        const text = messagesFor(language);
        await sendNotification(token, {
          title: text.catchUpTitle,
          body: text.catchUpBody,
          data: { type: 'catchUpReminder', groupId },
        });
        await markerRef.set({
          uid,
          date: yesterday,
          sentAt: now,
        });
        stats.sent += 1;
      } catch (err) {
        stats.skipped += 1;
        logger.error('Failed to send catch-up invitation', err);
      }
    }
  }

  return stats;
}

module.exports = {
  runCallCatchUps,
  shiftDateKey,
};
