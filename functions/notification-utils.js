const admin = require('firebase-admin');

// Cache tokens and notification pref flags by UID with a short TTL so
// sign-out/opt-out takes effect promptly across warm instances.
// Map structure: uid -> {
//   token: string|undefined,
//   tokenExpiresAt: number,
//   prefs: Map<string, { enabled: boolean, expiresAt: number }>,
// }
const cache = new Map();
const CACHE_TTL_MS = 60 * 1000;

/**
 * Retrieves the FCM token for a user.
 * @param {string} uid User ID.
 * @returns {Promise<string|undefined>} token or undefined if not found.
 */
async function getFcmToken(uid) {
  const now = Date.now();
  const entry = cache.get(uid);
  if (entry && entry.token !== undefined && entry.tokenExpiresAt > now) {
    return entry.token;
  }
  const userRef = admin.firestore().collection('users').doc(uid);
  let token;
  // Sensitive metadata lives in the owner-only private profile. Fall back to
  // the legacy root field for accounts that have not signed in since migrating.
  try {
    const profileSnap = await userRef.collection('private').doc('profile').get();
    token = profileSnap.data()?.fcmToken;
  } catch (_) {
    token = undefined;
  }
  if (!token) {
    const snap = await userRef.get();
    token = snap.data()?.fcmToken;
  }
  const expiresAt = Date.now() + CACHE_TTL_MS;
  if (entry) {
    entry.token = token;
    entry.tokenExpiresAt = expiresAt;
  } else {
    cache.set(uid, { token, tokenExpiresAt: expiresAt, prefs: new Map() });
  }
  return token;
}

/**
 * Retrieves the language the user's app last ran in.
 * @param {string} uid User ID.
 * @returns {Promise<string|undefined>} language code, or undefined if unknown.
 */
async function getLanguage(uid) {
  try {
    const snap = await admin.firestore()
      .collection('users').doc(uid)
      .collection('private').doc('profile')
      .get();
    return snap.data()?.language;
  } catch (_) {
    return undefined;
  }
}

/**
 * Checks if a notification type is enabled for a user.
 * @param {string} uid User ID.
 * @param {string} type Notification type doc ID.
 * @returns {Promise<boolean>} True if enabled.
 */
async function isNotificationEnabled(uid, type) {
  const now = Date.now();
  const entry = cache.get(uid);
  const cachedPref = entry && entry.prefs.get(type);
  if (cachedPref && cachedPref.expiresAt > now) {
    return cachedPref.enabled;
  }
  const prefSnap = await admin.firestore()
    .collection('users')
    .doc(uid)
    .collection('notificationPrefs')
    .doc(type)
    .get();
  const enabled = !(prefSnap.exists && prefSnap.data()?.enabled === false);
  const expiresAt = Date.now() + CACHE_TTL_MS;
  if (entry) {
    entry.prefs.set(type, { enabled, expiresAt });
  } else {
    cache.set(uid, {
      token: undefined,
      tokenExpiresAt: 0,
      prefs: new Map([[type, { enabled, expiresAt }]]),
    });
  }
  return enabled;
}

/**
 * Sends an FCM notification.
 * @param {string} token FCM token.
 * @param {{title: string, body: string, data?: Record<string, any>}} payload Notification content.
 * @returns {Promise<string>} messaging ID.
 */
function sendNotification(token, { title, body, data }) {
  const normalizedData = {};
  if (data && typeof data === 'object') {
    Object.entries(data).forEach(([key, value]) => {
      if (value !== undefined && value !== null) {
        normalizedData[String(key)] = String(value);
      }
    });
  }

  const message = {
    token,
    notification: { title, body },
    android: { priority: 'high' },
    apns: { payload: { aps: { sound: 'default' } } },
  };
  if (Object.keys(normalizedData).length > 0) {
    message.data = normalizedData;
  }
  return admin.messaging().send(message);
}

/**
 * Invalidates cached token and prefs for a user.
 * @param {string} uid User ID.
 */
function invalidateUserCache(uid) {
  if (uid) {
    cache.delete(uid);
  } else {
    cache.clear();
  }
}

module.exports = {
  getFcmToken,
  getLanguage,
  isNotificationEnabled,
  sendNotification,
  invalidateUserCache,
};
