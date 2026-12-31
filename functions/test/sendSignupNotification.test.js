const {after, describe, it} = require('mocha');
const assert = require('node:assert');
const sinon = require('sinon');
const admin = require('firebase-admin');
const functions = require('firebase-functions/v1');

// Stub initialization before loading the functions module so requiring
// `index.js` does not attempt to load real credentials.
const originalInit = admin.initializeApp;
const originalApp = admin.app;
admin.initializeApp = () => {};
admin.app = () => ({ options: { projectId: 'demo' } });

const functionsTest = require('firebase-functions-test')({projectId: 'demo'});
const myFunctions = require('../index');
const utils = require('../notification-utils');

process.env.ADMIN_UID = 'admin1';

describe('sendSignupNotification', () => {
afterEach(() => utils.invalidateUserCache());

  it('builds payload', async () => {
  const originalFirestore = admin.firestore;
  Object.defineProperty(admin, 'firestore', {
    value: () => ({
      collection: () => ({
        doc: () => ({
          get: async () => ({ data: () => ({ fcmToken: 'token123' }) })
        })
      })
    }),
    configurable: true,
    writable: true,
  });

  let captured;
  const originalMessaging = admin.messaging;
  Object.defineProperty(admin, 'messaging', {
    value: () => ({
      send: async (msg) => { captured = msg; }
    }),
    configurable: true,
    writable: true,
  });

  const wrapped = functionsTest.wrap(myFunctions.sendSignupNotification);
  await wrapped({ displayName: 'Test User', email: 'test@example.com', uid: 'u1' });

  assert.equal(captured.token, 'token123');
  assert.match(captured.notification.body, /Test User/);

  Object.defineProperty(admin, 'firestore', { value: originalFirestore, writable: true, configurable: true });
  Object.defineProperty(admin, 'messaging', { value: originalMessaging, writable: true, configurable: true });
  });

  it('logs error when send fails', async () => {
    const originalFirestore = admin.firestore;
    Object.defineProperty(admin, 'firestore', {
      value: () => ({
        collection: () => ({
          doc: () => ({ get: async () => ({ data: () => ({ fcmToken: 'token123' }) }) })
        })
      }),
      configurable: true,
      writable: true,
    });

    const originalMessaging = admin.messaging;
    Object.defineProperty(admin, 'messaging', {
      value: () => ({ send: async () => { throw new Error('fail'); } }),
      configurable: true,
      writable: true,
    });

    const stderrStub = sinon.stub(process.stderr, 'write');

    const wrapped = functionsTest.wrap(myFunctions.sendSignupNotification);
    await wrapped({ displayName: 'Test User', email: 'test@example.com', uid: 'u1' });

    assert.ok(stderrStub.called);
    const log = stderrStub.getCall(0).args[0];
    assert.match(log, /Failed to send signup notification/);

    stderrStub.restore();
    Object.defineProperty(admin, 'firestore', { value: originalFirestore, writable: true, configurable: true });
    Object.defineProperty(admin, 'messaging', { value: originalMessaging, writable: true, configurable: true });
  });

  it('warns when ADMIN_UID is not set', async () => {
    const origEnv = process.env.ADMIN_UID;
    delete process.env.ADMIN_UID;

    const stderrStub = sinon.stub(process.stderr, 'write');

    let sent = false;
    const originalMessaging = admin.messaging;
    Object.defineProperty(admin, 'messaging', {
      value: () => ({ send: async () => { sent = true; } }),
      configurable: true,
      writable: true,
    });

    const wrapped = functionsTest.wrap(myFunctions.sendSignupNotification);
    await wrapped({ displayName: 'Test User', email: 'test@example.com', uid: 'u1' });

    assert.ok(stderrStub.called);
    const log = stderrStub.getCall(0).args[0];
    assert.match(log, /ADMIN_UID not set/);
    assert.equal(sent, false);

    stderrStub.restore();
    Object.defineProperty(admin, 'messaging', { value: originalMessaging, writable: true, configurable: true });
    process.env.ADMIN_UID = origEnv;
  });

  it('warns when admin user lacks fcmToken', async () => {
    const originalFirestore = admin.firestore;
    Object.defineProperty(admin, 'firestore', {
      value: () => ({
        collection: () => ({
          doc: () => ({ get: async () => ({ data: () => ({}) }) }),
        }),
      }),
      configurable: true,
      writable: true,
    });

    const stderrStub = sinon.stub(process.stderr, 'write');

    let sent = false;
    const originalMessaging = admin.messaging;
    Object.defineProperty(admin, 'messaging', {
      value: () => ({ send: async () => { sent = true; } }),
      configurable: true,
      writable: true,
    });

    const wrapped = functionsTest.wrap(myFunctions.sendSignupNotification);
    await wrapped({ displayName: 'Test User', email: 'test@example.com', uid: 'u1' });

    assert.ok(stderrStub.called);
    const log = stderrStub.getCall(0).args[0];
    assert.match(log, /No FCM token configured for admin user/);
    assert.ok(!log.includes('admin1'), 'log should not include raw admin UID');
    assert.equal(sent, false);

    stderrStub.restore();
    Object.defineProperty(admin, 'messaging', { value: originalMessaging, writable: true, configurable: true });
    Object.defineProperty(admin, 'firestore', { value: originalFirestore, writable: true, configurable: true });
  });

  it('skips Play crawler emails without touching Firestore or messaging', async () => {
    let firestoreCalled = false;
    const originalFirestore = admin.firestore;
    Object.defineProperty(admin, 'firestore', {
      value: () => {
        firestoreCalled = true;
        return {};
      },
      configurable: true,
      writable: true,
    });

    let sent = false;
    const originalMessaging = admin.messaging;
    Object.defineProperty(admin, 'messaging', {
      value: () => ({ send: async () => { sent = true; } }),
      configurable: true,
      writable: true,
    });

    const stdoutStub = sinon.stub(process.stdout, 'write');

    const wrapped = functionsTest.wrap(myFunctions.sendSignupNotification);
    await wrapped({ displayName: 'Roy Hanson', email: 'royhanson.65198@gmail.com', uid: 'u-crawler-1' });
    await wrapped({ displayName: 'Roy Hanson', email: 'RoyHanson.65198@GMAIL.COM', uid: 'u-crawler-2' });

    assert.equal(firestoreCalled, false);
    assert.equal(sent, false);

    stdoutStub.restore();
    Object.defineProperty(admin, 'messaging', { value: originalMessaging, writable: true, configurable: true });
    Object.defineProperty(admin, 'firestore', { value: originalFirestore, writable: true, configurable: true });
  });

  it('still notifies for normal Gmail addresses', async () => {
    const originalFirestore = admin.firestore;
    Object.defineProperty(admin, 'firestore', {
      value: () => ({
        collection: () => ({
          doc: () => ({ get: async () => ({ data: () => ({ fcmToken: 'token123' }) }) }),
        }),
      }),
      configurable: true,
      writable: true,
    });

    let captured;
    const originalMessaging = admin.messaging;
    Object.defineProperty(admin, 'messaging', {
      value: () => ({ send: async (msg) => { captured = msg; } }),
      configurable: true,
      writable: true,
    });

    const wrapped = functionsTest.wrap(myFunctions.sendSignupNotification);
    await wrapped({ displayName: 'Enoch Huang', email: 'enochihuang@gmail.com', uid: 'u-real-1' });

    assert.equal(captured.token, 'token123');
    assert.match(captured.notification.body, /Enoch Huang/);

    Object.defineProperty(admin, 'messaging', { value: originalMessaging, writable: true, configurable: true });
    Object.defineProperty(admin, 'firestore', { value: originalFirestore, writable: true, configurable: true });
  });

});

after(() => {
  admin.initializeApp = originalInit;
  admin.app = originalApp;
  functionsTest.cleanup();
});
