'use strict';

const {
  migrateAll: migrateLegacyJoinCodes,
} = require('./migrate-legacy-group-join-codes');
const {
  migrateAll: migrateLegacyCallSchedules,
} = require('./migrate-legacy-group-call-schedules');

/**
 * Sweeps any remaining legacy root `joinCode` / `callSchedule` fields off
 * Group documents by running the two re-runnable migrations. New writes are
 * already blocked from leaving either field on a public Group; this cleans
 * documents written before those rules.
 */
async function runCleanupLegacyGroupFields({
  firestore,
  migrateJoinCodes = migrateLegacyJoinCodes,
  migrateCallSchedules = migrateLegacyCallSchedules,
}) {
  const joinCodes = await migrateJoinCodes({firestore});
  const callSchedules = await migrateCallSchedules({firestore});
  return {joinCodes, callSchedules};
}

module.exports = {runCleanupLegacyGroupFields};
