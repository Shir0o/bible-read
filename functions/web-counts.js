'use strict';

/**
 * Anonymous daily totals for the website, at `webCounts/{YYYY-MM-DD}` (UTC).
 *
 * Each document holds counters only: no account, device, address or time of
 * day. Clients cannot read or write it; the website asks the
 * `recordWebCount` callable to add one.
 */

const COLLECTION = 'webCounts';

// visits: signed-out visitors on the front page, once a day per browser.
// inviteVisits: the same for people who opened a group invite.
// guestStarts: visitors who started reading without an account.
// accounts: accounts created on the website, by visitors or guests.
const WEB_COUNTS = ['visits', 'inviteVisits', 'guestStarts', 'accounts'];

async function recordWebCount({ db, FieldValue, now, count }) {
  if (!WEB_COUNTS.includes(count)) {
    const error = new Error('Unknown count');
    error.code = 'invalid-argument';
    throw error;
  }
  const day = now.toISOString().slice(0, 10);
  await db
    .collection(COLLECTION)
    .doc(day)
    .set({ [count]: FieldValue.increment(1) }, { merge: true });
}

/** Every stored day, as `{ 'YYYY-MM-DD': { visits, ... } }`. */
async function loadWebCounts(db) {
  const snap = await db.collection(COLLECTION).get();
  return Object.fromEntries(snap.docs.map((doc) => [doc.id, doc.data() || {}]));
}

module.exports = { COLLECTION, WEB_COUNTS, loadWebCounts, recordWebCount };
