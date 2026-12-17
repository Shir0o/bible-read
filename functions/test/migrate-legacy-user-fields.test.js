const {describe, it} = require('mocha');
const assert = require('node:assert');
const admin = require('firebase-admin');

const {migrateUser} = require('../migrate-legacy-user-fields');

function fakeFirestore({root = {}, profile = undefined}) {
  const rootData = {...root};
  let profileData = profile === undefined ? undefined : {...profile};
  const writes = [];

  const profileRef = {
    get: async () => ({
      exists: profileData !== undefined,
      data: () => (profileData === undefined ? undefined : {...profileData}),
    }),
    set: async (data, options) => {
      writes.push({kind: 'profile.set', data, options});
      profileData = options?.merge
        ? {...(profileData || {}), ...data}
        : {...data};
    },
  };
  const userRef = {
    get: async () => ({
      exists: Object.keys(rootData).length > 0,
      data: () => ({...rootData}),
    }),
    update: async (data) => {
      writes.push({kind: 'user.update', data});
      for (const [key, value] of Object.entries(data)) {
        if (value && value.__delete) delete rootData[key];
        else rootData[key] = value;
      }
    },
    collection: (name) => ({
      doc: (id) => {
        assert.equal(name, 'private');
        assert.equal(id, 'profile');
        return profileRef;
      },
    }),
  };

  const originalFirestore = admin.firestore;
  const fake = () => ({
    collection: (name) => ({
      doc: (uid) => {
        assert.equal(name, 'users');
        assert.equal(uid, 'u1');
        return userRef;
      },
    }),
  });
  fake.Timestamp = {now: () => 'now'};
  fake.FieldValue = {delete: () => ({__delete: true})};
  Object.defineProperty(admin, 'firestore', {
    value: fake,
    writable: true,
    configurable: true,
  });

  return {
    firestore: fake(),
    rootData,
    get profileData() {
      return profileData;
    },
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

describe('migrateUser (legacy user fields)', () => {
  it('moves email and fcmToken into the private profile and removes them', async () => {
    const fake = fakeFirestore({
      root: {
        name: 'Reader',
        email: 'Legacy@Example.com ',
        fcmToken: 'legacy-token',
      },
    });
    try {
      const changed = await migrateUser('u1', fake.firestore);
      assert.equal(changed, true);
      assert.equal(fake.rootData.name, 'Reader');
      assert.equal(Object.hasOwn(fake.rootData, 'email'), false);
      assert.equal(Object.hasOwn(fake.rootData, 'fcmToken'), false);
      assert.equal(fake.profileData.email, 'legacy@example.com');
      assert.equal(fake.profileData.fcmToken, 'legacy-token');
      assert.equal(fake.profileData.emailUpdatedAt, 'now');
      assert.equal(fake.profileData.fcmTokenUpdatedAt, 'now');
    } finally {
      fake.restore();
    }
  });

  it('keeps newer values already in the private profile', async () => {
    const fake = fakeFirestore({
      root: {email: 'old@example.com', fcmToken: 'old-token'},
      profile: {email: 'current@example.com', fcmToken: 'current-token'},
    });
    try {
      const changed = await migrateUser('u1', fake.firestore);
      assert.equal(changed, true);
      assert.equal(fake.profileData.email, 'current@example.com');
      assert.equal(fake.profileData.fcmToken, 'current-token');
      assert.equal(Object.hasOwn(fake.rootData, 'email'), false);
      assert.equal(Object.hasOwn(fake.rootData, 'fcmToken'), false);
    } finally {
      fake.restore();
    }
  });

  it('is a no-op when there are no legacy fields', async () => {
    const fake = fakeFirestore({root: {name: 'Clean'}});
    try {
      const changed = await migrateUser('u1', fake.firestore);
      assert.equal(changed, false);
      assert.equal(fake.writes.length, 0);
    } finally {
      fake.restore();
    }
  });
});
