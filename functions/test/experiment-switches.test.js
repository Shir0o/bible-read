'use strict';

const assert = require('node:assert');
const {
  fetchExperiment,
  isExperimentEnabled,
  parseExperiment,
} = require('../experiment-switches');

function makeDb({ experiments = {}, throwOnRead = false } = {}) {
  return {
    collection: (name) => {
      assert.strictEqual(name, 'experiments');
      return {
        doc: (id) => ({
          get: async () => {
            if (throwOnRead) throw new Error('unavailable');
            const data = experiments[id];
            return {
              exists: data !== undefined,
              data: () => data,
            };
          },
        }),
      };
    },
  };
}

describe('experiment switches', () => {
  it('parses enabled, start date, and end date', () => {
    const experiment = parseExperiment('caller_reminders', {
      enabled: true,
      startDate: '2026-03-02',
      endDate: '2026-03-15',
    });

    assert.deepStrictEqual(experiment, {
      id: 'caller_reminders',
      enabled: true,
      startDate: '2026-03-02',
      endDate: '2026-03-15',
    });
  });

  it('is off for missing or malformed data', () => {
    for (const data of [
      null,
      undefined,
      {},
      { enabled: false },
      { enabled: 'true' },
      { enabled: 1 },
    ]) {
      const experiment = parseExperiment('test_experiment', data);
      assert.strictEqual(experiment.enabled, false, `for ${JSON.stringify(data)}`);
      assert.strictEqual(experiment.startDate, null);
      assert.strictEqual(experiment.endDate, null);
    }
  });

  it('ignores malformed dates without changing the switch', () => {
    const experiment = parseExperiment('test_experiment', {
      enabled: true,
      startDate: 'March 2nd',
      endDate: 20260315,
    });

    assert.strictEqual(experiment.enabled, true);
    assert.strictEqual(experiment.startDate, null);
    assert.strictEqual(experiment.endDate, null);
  });

  it('rejects impossible calendar dates', () => {
    const experiment = parseExperiment('test_experiment', {
      enabled: true,
      startDate: '2026-02-31',
      endDate: '2026-03-15',
    });

    assert.strictEqual(experiment.startDate, null);
    assert.strictEqual(experiment.endDate, '2026-03-15');
  });

  it('keeps a running experiment without an end date', () => {
    const experiment = parseExperiment('test_experiment', {
      enabled: true,
      startDate: '2026-03-02',
    });

    assert.strictEqual(experiment.startDate, '2026-03-02');
    assert.strictEqual(experiment.endDate, null);
  });

  it('turns a test experiment on and off without a new release', async () => {
    const experiments = { test_experiment: { enabled: true } };
    const db = makeDb({ experiments });

    assert.strictEqual(await isExperimentEnabled(db, 'test_experiment'), true);

    experiments.test_experiment = { enabled: false };
    assert.strictEqual(await isExperimentEnabled(db, 'test_experiment'), false);
  });

  it('is off when the switch document is missing', async () => {
    const db = makeDb();

    const experiment = await fetchExperiment(db, 'test_experiment');
    assert.deepStrictEqual(experiment, {
      id: 'test_experiment',
      enabled: false,
      startDate: null,
      endDate: null,
    });
    assert.strictEqual(await isExperimentEnabled(db, 'test_experiment'), false);
  });

  it('is off when the switch cannot be read', async () => {
    const logged = [];
    const logger = { error: (...args) => logged.push(args) };
    const db = makeDb({ throwOnRead: true });

    assert.strictEqual(
      await isExperimentEnabled(db, 'test_experiment', { logger }),
      false,
    );
    assert.strictEqual(logged.length, 1);
  });
});
