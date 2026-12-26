const {describe, it} = require('mocha');
const assert = require('node:assert');
const sinon = require('sinon');
const admin = require('firebase-admin');

const {migrateGroup} = require('../migrate-legacy-group-join-codes');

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

describe('migrateGroup (legacy group joinCode)', () => {
  it('moves the legacy joinCode into private/code and joinCodes, then removes it', async () => {
    const fake = fakeFirestore({
      docs: {'groups/g1': {name: 'Group', isPublic: true, joinCode: 'ABC234'}},
    });
    try {
      const changed = await migrateGroup('g1', fake.firestore);
      assert.equal(changed, true);
      assert.equal(fake.store['groups/g1'].name, 'Group');
      assert.equal(Object.hasOwn(fake.store['groups/g1'], 'joinCode'), false);
      assert.equal(fake.store['groups/g1/private/code'].code, 'ABC234');
      assert.equal(fake.store['joinCodes/ABC234'].groupId, 'g1');
    } finally {
      fake.restore();
    }
  });

  it('keeps the current private code and only removes the stale root field', async () => {
    const fake = fakeFirestore({
      docs: {
        'groups/g1': {joinCode: 'OLD234'},
        'groups/g1/private/code': {code: 'NEW567'},
      },
    });
    try {
      const changed = await migrateGroup('g1', fake.firestore);
      assert.equal(changed, true);
      assert.equal(fake.store['groups/g1/private/code'].code, 'NEW567');
      assert.equal(Object.hasOwn(fake.store['groups/g1'], 'joinCode'), false);
      assert.equal(Object.hasOwn(fake.store, 'joinCodes/OLD234'), false);
    } finally {
      fake.restore();
    }
  });

  it('does not hijack a lookup that resolves to another group', async () => {
    const fake = fakeFirestore({
      docs: {
        'groups/g1': {joinCode: 'ABC234'},
        'joinCodes/ABC234': {groupId: 'g2'},
      },
    });
    const warn = sinon.stub(console, 'warn');
    try {
      const changed = await migrateGroup('g1', fake.firestore);
      assert.equal(changed, true);
      assert.equal(Object.hasOwn(fake.store['groups/g1'], 'joinCode'), false);
      assert.equal(fake.store['joinCodes/ABC234'].groupId, 'g2');
      assert.equal(
        Object.hasOwn(fake.store, 'groups/g1/private/code'),
        false,
      );
      assert.ok(warn.called);
    } finally {
      warn.restore();
      fake.restore();
    }
  });

  it('is a no-op when the group has no legacy joinCode', async () => {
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
