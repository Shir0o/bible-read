const {describe, it} = require('mocha');
const assert = require('node:assert');

const {assertSameBackend, parseExpected, run} = require('../delete-orphaned-user-data');
const {FakeFirestore} = require('./helpers/fake-firestore');

/** Auth double knowing [accounts]; [overrides] replaces single methods. */
function fakeAuth(accounts, overrides = {}) {
  return {
    getUsers: async (ids) => ({
      users: ids.filter(({uid}) => accounts.includes(uid)),
      notFound: ids.filter(({uid}) => !accounts.includes(uid)),
    }),
    getUser: async (uid) => {
      if (accounts.includes(uid)) return {uid};
      throw Object.assign(new Error('none'), {code: 'auth/user-not-found'});
    },
    ...overrides,
  };
}

const amens = 'groups/g1/read_log/2026-01-01/entries/guest/likes';

async function seededDb() {
  const db = new FakeFirestore();
  const docs = {
    'groups/g1': {ownerUid: 'guest', memberCount: 2, callRemindersEnabled: true},
    'groups/g1/members/guest': {uid: 'guest', role: 'owner'},
    'groups/g1/members/gone': {uid: 'gone', role: 'member'},
    'groups/g1/private/callSchedule': {1: {time: '07:00', callerUid: 'gone'}},
    'groups/g1/read_log/2026-01-01/entries/guest': {uid: 'guest'},
    [`${amens}/gone`]: {name: 'Ann'},
    [`${amens}/reader`]: {name: 'Bob'},
    'read_logs/2025-08-01/entries/gone': {name: 'Ann'},
    'read_logs/2025-08-01/entries/reader': {name: 'Bob'},
    'users/guest/friendships/gone': {uid: 'gone', name: 'Ann'},
    'users/gone/private/profile': {email: 'a@b.c'},
    'users/guest': {name: 'Guest'},
    'users/reader': {name: 'Bob'},
  };
  for (const [path, value] of Object.entries(docs)) await db.seed(path, value);
  return db;
}

const dump = (db) => JSON.stringify([...db._docs]);

describe('delete-orphaned-user-data', () => {
  it('changes nothing in a dry run and prints only counts', async () => {
    const db = await seededDb();
    const before = dump(db);
    const lines = [];
    const result = await run({
      db,
      auth: fakeAuth(['guest', 'reader']),
      log: (line) => lines.push(line),
    });
    assert.equal(result.deleted, 1);
    assert.equal(dump(db), before);
    assert.match(lines.join('\n'), /--apply=1/);
    assert.doesNotMatch(lines.join('\n'), /gone|guest|reader|Ann|Bob/);
  });

  it('removes the deleted account and leaves existing ones alone', async () => {
    const db = await seededDb();
    const auth = fakeAuth(['guest', 'reader']);
    const result = await run({db, auth, expected: 1, log: () => {}});

    assert.deepEqual(result, {deleted: 1, cleaned: 1, stamped: 1, failed: 0});
    assert.deepEqual(Object.fromEntries(db._docs), {
      'groups/g1': {ownerUid: 'guest', memberCount: 1, callRemindersEnabled: false},
      'groups/g1/members/guest': {uid: 'guest', role: 'owner'},
      'groups/g1/private/callSchedule': {},
      'groups/g1/read_log/2026-01-01/entries/guest': {uid: 'guest'},
      [`${amens}/reader`]: {name: 'Bob', uid: 'reader'},
      'read_logs/2025-08-01/entries/reader': {name: 'Bob'},
      'users/guest': {name: 'Guest'},
      'users/reader': {name: 'Bob'},
    });

    const again = await run({db, auth, log: () => {}});
    assert.equal(again.deleted, 0);
  });

  describe('changes nothing when', () => {
    const accounts = ['guest', 'reader'];
    const cases = {
      'the Auth lookup fails': {
        auth: fakeAuth(accounts, {
          getUsers: async () => { throw new Error('unavailable'); },
        }),
      },
      'Auth gives no answer for an account': {
        auth: fakeAuth(accounts, {
          getUsers: async () => ({users: [{uid: 'guest'}], notFound: []}),
        }),
      },
      'the second lookup fails': {
        auth: fakeAuth(accounts, {
          getUser: async () => {
            throw Object.assign(new Error('x'), {code: 'auth/internal-error'});
          },
        }),
      },
      'Auth knows none of the accounts': {auth: fakeAuth([]), expected: 3},
      'the count differs from the dry run': {auth: fakeAuth(accounts), expected: 2},
    };
    for (const [name, {auth, expected = 1}] of Object.entries(cases)) {
      it(name, async () => {
        const db = await seededDb();
        const before = dump(db);
        await assert.rejects(run({db, auth, expected, log: () => {}}));
        assert.equal(dump(db), before);
      });
    }

    it('the account turns out to exist after all', async () => {
      const db = await seededDb();
      const auth = fakeAuth(accounts, {getUser: async (uid) => ({uid})});
      const result = await run({db, auth, expected: 1, log: () => {}});
      assert.equal(result.cleaned, 0);
      assert.equal((await db.read('users/gone/private/profile')).exists, true);
    });
  });

  it('only applies when given the count', () => {
    assert.equal(parseExpected([]), null);
    assert.equal(parseExpected(['--apply=4']), 4);
    for (const bad of [['--apply'], ['--apply='], ['4'], ['--apply=4', 'x']]) {
      assert.throws(() => parseExpected(bad));
    }
  });

  it('refuses to mix an emulator with production', () => {
    assert.throws(() => assertSameBackend({FIREBASE_AUTH_EMULATOR_HOST: 'x'}));
    assert.throws(() => assertSameBackend({FIRESTORE_EMULATOR_HOST: 'x'}));
    assertSameBackend({});
  });
});
