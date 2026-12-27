'use strict';

/**
 * Prints the read-only usage baseline summary stored at `metrics/usage_baseline`.
 *
 * Run with Admin credentials:
 *   node functions/read-usage-baseline.js
 *
 * The summary holds totals only. Do not paste real output into public issues,
 * pull requests, or repository files.
 */

const admin = require('firebase-admin');
const { METRICS_COLLECTION, SUMMARY_DOC_ID } = require('./usage-baseline');

async function readUsageBaseline(db) {
  const snap = await db
    .collection(METRICS_COLLECTION)
    .doc(SUMMARY_DOC_ID)
    .get();
  return snap.exists ? snap.data() : null;
}

async function main() {
  if (!admin.apps.length) admin.initializeApp();
  const summary = await readUsageBaseline(admin.firestore());
  if (!summary) {
    console.error(
      'No usage baseline found at metrics/usage_baseline. Run computeUsageBaseline first.',
    );
    process.exitCode = 1;
    return;
  }
  process.stdout.write(`${JSON.stringify(summary, null, 2)}\n`);
}

if (require.main === module) {
  main().catch((error) => {
    console.error('Failed to read usage baseline', error);
    process.exitCode = 1;
  });
}

module.exports = { readUsageBaseline };
