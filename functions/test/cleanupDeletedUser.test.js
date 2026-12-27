const {describe, it, afterEach} = require('mocha');
const assert = require('node:assert');
const admin = require('firebase-admin');

const originalInit = admin.initializeApp;
const originalApp = admin.app;
admin.initializeApp = () => {};
admin.app = () => ({ options: { projectId: 'demo' } });

const functionsTest = require('firebase-functions-test')({projectId: 'demo'});
const myFunctions = require('../index');

const originalFirestore = admin.firestore;

afterEach(() => {
  Object.defineProperty(admin, 'firestore', {
    value: originalFirestore,
    writable: true,
    configurable: true,
  });
});

function fakeDb(overrides = {}) {
  const deleted = [];
  const docRef = (path) => ({
    path,
    delete: async () => { deleted.push(path); },
    collection: () => ({...fakeSubcollection(path, deleted), get: async () => ({docs: []})}),
  });
  const db = {
    recursiveDelete: async (ref) => { deleted.push(ref.path); },
    collection: (name) => ({
      doc: (id) => docRef(`${name}/${id}`),
      where: () => ({
        get: async () => ({
          docs: (overrides[name] || []).map((item) => ({
            ref: docRef(item),
          })),
        }),
      }),
    }),
    collectionGroup: (name) => ({
      where: () => ({
        get: async () => ({
          docs: ((overrides.collectionGroups || {})[name] || []).map((item) => ({
            ref: docRef(item),
          })),
        }),
      }),
    }),
    batch: () => ({
      update: () => {},
      commit: async () => {},
    }),
  };
  return {db, deleted};
}

function fakeSubcollection(parentPath, deleted) {
  return {
    get: async () => ({docs: []}),
    doc: (id) => docRef(`${parentPath}/${id}`),
  };
}

describe('cleanupDeletedUser', () => {
  it('recursively deletes the user tree and personal root documents', async () => {
    const {db, deleted} = fakeDb({custom_plans: ['custom_plans/plan-1']});
    Object.defineProperty(admin, 'firestore', {
      value: () => db,
      writable: true,
      configurable: true,
    });

    const wrapped = functionsTest.wrap(myFunctions.cleanupDeletedUser);
    await wrapped({uid: 'u1'});

    assert.ok(deleted.includes('users/u1'));
    assert.ok(deleted.includes('custom_plans/plan-1'));
  });

  it('deletes likes and caller activity the departing user authored', async () => {
    const {db, deleted} = fakeDb({
      collectionGroups: {
        likes: ['groups/g1/read_log/2026-01-01/entries/other/likes/u1'],
        callerActivity: ['groups/g1/callerActivity/2026-03-04_u1_open'],
      },
    });
    Object.defineProperty(admin, 'firestore', {
      value: () => db,
      writable: true,
      configurable: true,
    });

    const wrapped = functionsTest.wrap(myFunctions.cleanupDeletedUser);
    await wrapped({uid: 'u1'});

    assert.ok(
      deleted.includes('groups/g1/read_log/2026-01-01/entries/other/likes/u1'),
    );
    assert.ok(deleted.includes('groups/g1/callerActivity/2026-03-04_u1_open'));
  });
});
