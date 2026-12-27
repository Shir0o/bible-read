const {describe, it} = require('mocha');
const assert = require('node:assert');
const admin = require('firebase-admin');

const {migrateGroup} = require('../migrate-legacy-group-call-schedules');

function fakeFirestore({docs = {}}) {
  const store = {};
  for (const [path, data] of Object.entries(docs)) store[path] = {...data};
  const writes = [];

  function makeRef(path) {
    return {
      __path: path,
      get: async () => ({
        exists: Object.prototype.hasOwnProperty.call(store, path),
        data: () =>
          Object.prototype.hasOwnProperty.call(store, path)
            ? {...store[path]}
            : undefined,
      }),
      collection: (name) => ({
        doc: (id) => makeRef(`${path}/${name}/${id}`),
      }),
    };
  }

  const firestore = {
    collection: (name) => ({
      doc: (id) => makeRef(`${name}/${id}`),
    }),
    batch: () => {
      const pending = [];
      return {
        set: (ref, data) => pending.push({kind: 'set', ref, data}),
        update: (ref, data) => pending.push({kind: 'update', ref, data}),
        commit: async () => {
          for (const write of pending) {
            writes.push(write);
            const path = write.ref.__path;
            if (write.kind === 'set') {
              store[path] = {...write.data};
            } else {
              const current = {...(store[path] || {})};
              for (const [key, value] of Object.entries(write.data)) {
                if (value && value.__delete) delete current[key];
                else current[key] = value;
              }
              store[path] = current;
            }
          }
        },
      };
    },
  };

  const originalFirestore = admin.firestore;
  const fake = () => firestore;
  fake.FieldValue = {delete: () => ({__delete: true})};
  Object.defineProperty(admin, 'firestore', {
    value: fake,
    writable: true,
    configurable: true,
  });

  return {
    firestore,
    store,
    writes,
    restore: () => {
      Object.defineProperty(admin, 'firestore', {
        value: originalFirestore,
        writable: true,
        configurable: true,
      });
    },
  };
}

const roster = {
  '3': {time: '19:00', callerUid: 'u1'},
};

describe('migrateGroup (legacy group callSchedule)', () => {
  it('moves the legacy callSchedule into private/callSchedule, then removes it', async () => {
    const fake = fakeFirestore({
      docs: {'groups/g1': {name: 'Group', isPublic: true, callSchedule: roster}},
    });
    try {
      const changed = await migrateGroup('g1', fake.firestore);
      assert.equal(changed, true);
      assert.equal(fake.store['groups/g1'].name, 'Group');
      assert.equal(Object.hasOwn(fake.store['groups/g1'], 'callSchedule'), false);
      assert.deepEqual(
        fake.store['groups/g1/private/callSchedule'],
        roster,
      );
    } finally {
      fake.restore();
    }
  });

  it('keeps the current private roster and only removes the stale root field', async () => {
    const newer = {'4': {time: '20:00', callerUid: 'u2'}};
    const fake = fakeFirestore({
      docs: {
        'groups/g1': {callSchedule: roster},
        'groups/g1/private/callSchedule': newer,
      },
    });
    try {
      const changed = await migrateGroup('g1', fake.firestore);
      assert.equal(changed, true);
      assert.deepEqual(fake.store['groups/g1/private/callSchedule'], newer);
      assert.equal(Object.hasOwn(fake.store['groups/g1'], 'callSchedule'), false);
    } finally {
      fake.restore();
    }
  });

  it('removes an empty legacy roster without creating a private document', async () => {
    const fake = fakeFirestore({
      docs: {'groups/g1': {callSchedule: {}}},
    });
    try {
      const changed = await migrateGroup('g1', fake.firestore);
      assert.equal(changed, true);
      assert.equal(Object.hasOwn(fake.store['groups/g1'], 'callSchedule'), false);
      assert.equal(
        Object.hasOwn(fake.store, 'groups/g1/private/callSchedule'),
        false,
      );
    } finally {
      fake.restore();
    }
  });

  it('is a no-op when the group has no legacy callSchedule', async () => {
    const fake = fakeFirestore({docs: {'groups/g1': {name: 'Clean'}}});
    try {
      const changed = await migrateGroup('g1', fake.firestore);
      assert.equal(changed, false);
      assert.equal(fake.writes.length, 0);
    } finally {
      fake.restore();
    }
  });
});
