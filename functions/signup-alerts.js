'use strict';

/**
 * Push alerts to the app operator (`ADMIN_UID`) about new readers.
 *
 * Firebase only reports accounts being created. A guest who later makes an
 * account keeps the same uid and raises no event, so guests are remembered in
 * `signupAlerts/guests` and looked up again on a schedule. That document holds
 * account IDs only, capped so it stays well under Firestore's 1 MiB document
 * limit, and clients can neither read nor write it.
 */

const GUESTS_PATH = ['signupAlerts', 'guests'];

// A uid costs well under 100 bytes in the array; 5000 keeps the document
// around 300 KB, leaving plenty of room below Firestore's 1 MiB limit.
const MAX_TRACKED_GUESTS = 5000;
const TRACKING_FULL = 'Guest tracking list is full; not remembering new guests';

// The app sets an email account's name just after creating the account.
const NAME_WAIT_MS = 5000;
const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

// Google Play Pre-Launch / Test Lab Robo crawler accounts follow
// <name>.<5digits>@gmail.com.
const PLAY_CRAWLER_EMAIL_RE = /^[a-z]+\.\d{5}@gmail\.com$/i;

function isPlayCrawler(user) {
  const email = typeof user.email === 'string' ? user.email.trim() : '';
  return PLAY_CRAWLER_EMAIL_RE.test(email);
}

function isGuest(user) {
  return (
    (user.providerData || []).length === 0 && !user.email && !user.phoneNumber
  );
}

function nameOf(user) {
  if (user.displayName) return user.displayName;
  const provider = (user.providerData || []).find((p) => p.displayName);
  return provider ? provider.displayName : null;
}

function guestsRef(db) {
  return db.collection(GUESTS_PATH[0]).doc(GUESTS_PATH[1]);
}

function trackedGuests(snap) {
  const uids = snap.exists ? snap.data().uids : [];
  return Array.isArray(uids) ? uids : [];
}

async function adminToken({ adminUid, getFcmToken, logger }) {
  if (!adminUid) {
    logger.warn('ADMIN_UID not set');
    return null;
  }
  const token = await getFcmToken(adminUid);
  if (!token) {
    logger.warn('No FCM token configured for admin user');
    return null;
  }
  return token;
}

function accountMessage(user, { wasGuest = false } = {}) {
  const name = nameOf(user);
  return {
    title: 'New Signup',
    body: wasGuest
      ? `${name || 'A guest'} created an account after reading as a guest.`
      : `${name || 'New user'} just signed up.`,
    data: { type: 'signup', fromUid: user.uid },
  };
}

function guestMessage(user) {
  return {
    title: 'New guest',
    body: 'Someone started reading without an account.',
    data: { type: 'signup', fromUid: user.uid },
  };
}

async function loadUser(auth, uid) {
  try {
    return await auth.getUser(uid);
  } catch (_) {
    return null;
  }
}

async function rememberGuest(deps, uid) {
  const { db, logger } = deps;
  const ref = guestsRef(db);
  await db.runTransaction(async (tx) => {
    const known = trackedGuests(await tx.get(ref));
    if (known.includes(uid)) return;
    if (known.length >= MAX_TRACKED_GUESTS) {
      logger.warn(TRACKING_FULL);
      return;
    }
    tx.set(ref, { uids: [...known, uid] }, { merge: true });
  });
}

/** Alerts about a newly created Auth account, guest or not. */
async function runSignupAlert(user, deps) {
  const { sendNotification, logger, wait = sleep } = deps;
  if (isPlayCrawler(user)) {
    logger.info('Skipping signup notification for Play crawler account');
    return;
  }
  const guest = isGuest(user);
  if (guest) {
    try {
      await rememberGuest(deps, user.uid);
    } catch (err) {
      // The next scheduled check adds any guest missing from the list.
      logger.error('Failed to remember a new guest', err);
    }
  }

  const token = await adminToken(deps);
  if (!token) return;

  let account = user;
  if (!guest && !nameOf(user)) {
    await wait(NAME_WAIT_MS);
    account = (await loadUser(deps.auth, user.uid)) || user;
  }
  try {
    await sendNotification(
      token,
      guest ? guestMessage(user) : accountMessage(account),
    );
  } catch (err) {
    logger.error('Failed to send signup notification', err);
  }
}

async function listAllUsers(auth) {
  const users = new Map();
  let pageToken;
  do {
    const page = await auth.listUsers(1000, pageToken);
    for (const user of page.users) users.set(user.uid, user);
    pageToken = page.pageToken;
  } while (pageToken);
  return users;
}

/**
 * Alerts about guests who have made an account since the last run. A guest
 * stays on the list until the alert is sent, so nothing is lost while the
 * admin has no phone set up.
 */
async function runGuestSignupAlerts(deps) {
  const { db, auth, sendNotification, logger } = deps;
  const ref = guestsRef(db);
  // Read before listing accounts: a guest who arrives in between is then seen
  // as new, never as deleted.
  const snap = await ref.get();
  const known = new Set(trackedGuests(snap));
  const users = await listAllUsers(auth);

  const added = [];
  for (const user of users.values()) {
    if (isGuest(user) && !known.has(user.uid)) added.push(user.uid);
  }

  const finished = [];
  const converted = [];
  for (const uid of known) {
    const user = users.get(uid);
    if (!user || isPlayCrawler(user)) finished.push(uid);
    else if (!isGuest(user)) converted.push(user);
  }

  let alerted = 0;
  if (converted.length > 0) {
    const token = await adminToken(deps);
    if (token) {
      for (const user of converted) {
        try {
          await sendNotification(
            token,
            accountMessage(user, { wasGuest: true }),
          );
          finished.push(user.uid);
          alerted += 1;
        } catch (err) {
          logger.error('Failed to send guest signup notification', err);
        }
      }
    }
  }

  const addedCount = await db.runTransaction(async (tx) => {
    const current = trackedGuests(await tx.get(ref));
    const removed = new Set(finished);
    const kept = current.filter((uid) => !removed.has(uid));
    const bounded = kept.slice(Math.max(0, kept.length - MAX_TRACKED_GUESTS));
    const tracked = new Set(bounded);
    const room = Math.max(0, MAX_TRACKED_GUESTS - bounded.length);
    const toAdd = added.filter((uid) => !tracked.has(uid)).slice(0, room);
    if (added.length > toAdd.length) logger.warn(TRACKING_FULL);
    if (
      toAdd.length > 0 ||
      finished.length > 0 ||
      bounded.length !== current.length
    ) {
      tx.set(ref, { uids: [...bounded, ...toAdd] }, { merge: true });
    }
    return toAdd.length;
  });
  return { added: addedCount, alerted };
}

module.exports = { isGuest, runSignupAlert, runGuestSignupAlerts };
