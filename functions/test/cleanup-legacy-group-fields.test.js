const {describe, it} = require('mocha');
const assert = require('node:assert');

const {runCleanupLegacyGroupFields} = require('../cleanup-legacy-group-fields');

describe('runCleanupLegacyGroupFields', () => {
  it('runs both legacy migrations against the same Firestore', async () => {
    const firestore = {name: 'db'};
    const calls = [];
    const stats = await runCleanupLegacyGroupFields({
      firestore,
      migrateJoinCodes: async ({firestore: db}) => {
        calls.push(['joinCodes', db]);
        return 2;
      },
      migrateCallSchedules: async ({firestore: db}) => {
        calls.push(['callSchedules', db]);
        return 1;
      },
    });

    assert.deepEqual(stats, {joinCodes: 2, callSchedules: 1});
    assert.deepEqual(calls, [
      ['joinCodes', firestore],
      ['callSchedules', firestore],
    ]);
  });
});
