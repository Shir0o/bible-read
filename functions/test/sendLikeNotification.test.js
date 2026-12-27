const {after, describe, it, afterEach} = require('mocha');
const assert = require('node:assert');
const admin = require('firebase-admin');

const originalInit = admin.initializeApp;
const originalApp = admin.app;
admin.initializeApp = () => {};
admin.app = () => ({ options: { projectId: 'demo' } });

const functionsTest = require('firebase-functions-test')({projectId: 'demo'});
const myFunctions = require('../index');
const utils = require('../notification-utils');

process.env.NODE_ENV = 'test';

function fakeDb({
  likerName = 'Alice',
  token = 'token456',
  enabled = true,
  amenEnabled = enabled,
  likeEnabled = enabled,
  member = true,
  language,
} = {}) {
  const docRef = (path) => ({
    path,
    get: async () => {
      if (path === 'users/u1') {
        return {exists: true, data: () => ({name: likerName})};
      }
      if (path === 'users/u2/private/profile') {
        return {
          exists: Boolean(token),
          data: () => (token ? {fcmToken: token, language} : {}),
        };
      }
      if (path === 'users/u2') {
        return {exists: true, data: () => ({})};
      }
      if (path === 'users/u2/notificationPrefs/amen') {
        return {exists: true, data: () => ({enabled: amenEnabled})};
      }
      if (path === 'users/u2/notificationPrefs/like') {
        return {exists: true, data: () => ({enabled: likeEnabled})};
      }
      if (path === 'groups/g1/members/u1' || path === 'groups/g1/members/u2') {
        return {exists: member, data: () => ({uid: path.split('/').pop()})};
      }
      return {exists: false, data: () => ({})};
    },
    collection: (name) => ({
      doc: (id) => docRef(`${path}/${name}/${id}`),
    }),
  });

  return {
    collection: (name) => ({
      doc: (id) => docRef(`${name}/${id}`),
    }),
    collectionGroup: (name) => ({
      where: () => ({
        get: async () => ({
          docs: name === 'members' && member
            ? [
                {
                  ref: {
                    parent: {
                      parent: {
                        collection: (sub) => ({
                          doc: (id) => docRef(`groups/g1/${sub}/${id}`),
                        }),
                      },
                    },
                  },
                },
              ]
            : [],
        }),
      }),
    }),
  };
}

function installFirestore(db) {
  Object.defineProperty(admin, 'firestore', {
    value: () => db,
    configurable: true,
    writable: true,
  });
}

describe('sendLikeNotification', () => {
  const originalFirestore = admin.firestore;
  const originalMessaging = admin.messaging;

  afterEach(() => {
    Object.defineProperty(admin, 'firestore', {
      value: originalFirestore,
      writable: true,
      configurable: true,
    });
    Object.defineProperty(admin, 'messaging', {
      value: originalMessaging,
      writable: true,
      configurable: true,
    });
    utils.invalidateUserCache();
  });

  it('sends payload with the server-derived liker name when enabled', async () => {
    installFirestore(fakeDb({likerName: 'Alice'}));

    let captured;
    Object.defineProperty(admin, 'messaging', {
      value: () => ({
        send: async (msg) => {
          captured = msg;
        },
      }),
      configurable: true,
      writable: true,
    });

    const wrapped = functionsTest.wrap(myFunctions.sendLikeNotification);
    const result = await wrapped({
      data: {ownerUid: 'u2', likerName: 'Spoofed Name'},
      auth: {uid: 'u1'},
    });

    assert.deepEqual(result, {sent: true});
    assert.equal(captured.token, 'token456');
    assert.match(captured.notification.body, /^Alice said Amen/);
    assert.doesNotMatch(captured.notification.body, /Spoofed/);
  });

  it('writes the notification in the recipient\'s language', async () => {
    installFirestore(fakeDb({likerName: '', language: 'es'}));
    let captured;
    Object.defineProperty(admin, 'messaging', {
      value: () => ({send: async (msg) => { captured = msg; }}),
      configurable: true,
      writable: true,
    });
    const wrapped = functionsTest.wrap(myFunctions.sendLikeNotification);
    await wrapped({data: {ownerUid: 'u2'}, auth: {uid: 'u1'}});
    assert.deepEqual(captured.notification, {
      title: '📖 ¡Amén a tu lectura!',
      body: 'Alguien dijo Amén a tu lectura.',
    });
  });

  it('exits when the amen preference is disabled', async () => {
    installFirestore(fakeDb({amenEnabled: false}));
    let sent = false;
    Object.defineProperty(admin, 'messaging', {
      value: () => ({send: async () => { sent = true; }}),
      configurable: true,
      writable: true,
    });
    const wrapped = functionsTest.wrap(myFunctions.sendLikeNotification);
    const result = await wrapped({
      data: {ownerUid: 'u2'},
      auth: {uid: 'u1'},
    });
    assert.deepEqual(result, {sent: false});
    assert.equal(sent, false);
  });

  it('exits when the legacy like preference is disabled', async () => {
    installFirestore(fakeDb({likeEnabled: false}));
    let sent = false;
    Object.defineProperty(admin, 'messaging', {
      value: () => ({send: async () => { sent = true; }}),
      configurable: true,
      writable: true,
    });
    const wrapped = functionsTest.wrap(myFunctions.sendLikeNotification);
    const result = await wrapped({
      data: {ownerUid: 'u2'},
      auth: {uid: 'u1'},
    });
    assert.deepEqual(result, {sent: false});
    assert.equal(sent, false);
  });

  it('exits when no token', async () => {
    installFirestore(fakeDb({token: null}));

    let sent = false;
    Object.defineProperty(admin, 'messaging', {
      value: () => ({
        send: async () => {
          sent = true;
        },
      }),
      configurable: true,
      writable: true,
    });

    const wrapped = functionsTest.wrap(myFunctions.sendLikeNotification);
    const result = await wrapped({
      data: {ownerUid: 'u2', likerName: 'Alice'},
      auth: {uid: 'u1'},
    });

    assert.deepEqual(result, {sent: false});
    assert.equal(sent, false);
  });

  it('does not notify or reveal anything for a non-Circle target', async () => {
    installFirestore(fakeDb({member: false}));

    let sent = false;
    Object.defineProperty(admin, 'messaging', {
      value: () => ({
        send: async () => {
          sent = true;
        },
      }),
      configurable: true,
      writable: true,
    });

    const wrapped = functionsTest.wrap(myFunctions.sendLikeNotification);
    const result = await wrapped({
      data: {ownerUid: 'u2'},
      auth: {uid: 'u1'},
    });

    assert.deepEqual(result, {sent: false});
    assert.equal(sent, false);
  });

  it('throws when messaging fails', async () => {
    installFirestore(fakeDb({token: 'tokenX'}));

    Object.defineProperty(admin, 'messaging', {
      value: () => ({
        send: async () => {
          throw new Error('boom');
        },
      }),
      configurable: true,
      writable: true,
    });

    const wrapped = functionsTest.wrap(myFunctions.sendLikeNotification);
    try {
      await wrapped({data: {ownerUid: 'u2'}, auth: {uid: 'u1'}});
      assert.fail('expected error');
    } catch (err) {
      assert.equal(err.code, 'internal');
      assert.match(err.message, /Failed to send Amen notification/);
    }
  });
});

after(() => {
  admin.initializeApp = originalInit;
  admin.app = originalApp;
  functionsTest.cleanup();
});
