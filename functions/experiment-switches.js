'use strict';

/**
 * Remote switches for experiments, shared by Cloud Functions code.
 *
 * One switch lives at `experiments/{experimentId}` with `enabled` (only a
 * strict true turns it on), `startDate` (YYYY-MM-DD), and `endDate`
 * (YYYY-MM-DD or null). Anything missing or unreadable resolves off.
 */

const EXPERIMENTS_COLLECTION = 'experiments';

function disabledExperiment(experimentId) {
  return {
    id: experimentId,
    enabled: false,
    startDate: null,
    endDate: null,
  };
}

const DATE_PATTERN = /^(\d{4})-(\d{2})-(\d{2})$/;

function dateOrNull(value) {
  if (typeof value !== 'string') return null;
  const trimmed = value.trim();
  const match = DATE_PATTERN.exec(trimmed);
  if (!match) return null;
  const year = Number(match[1]);
  const month = Number(match[2]);
  const day = Number(match[3]);
  const date = new Date(Date.UTC(year, month - 1, day));
  if (
    date.getUTCFullYear() !== year ||
    date.getUTCMonth() !== month - 1 ||
    date.getUTCDate() !== day
  ) {
    return null;
  }
  return trimmed;
}

function parseExperiment(experimentId, data) {
  if (!data || typeof data !== 'object') return disabledExperiment(experimentId);
  return {
    id: experimentId,
    enabled: data.enabled === true,
    startDate: dateOrNull(data.startDate),
    endDate: dateOrNull(data.endDate),
  };
}

async function fetchExperiment(db, experimentId, { logger = console } = {}) {
  try {
    const doc = await db
      .collection(EXPERIMENTS_COLLECTION)
      .doc(experimentId)
      .get();
    return parseExperiment(experimentId, doc.exists ? doc.data() : null);
  } catch (error) {
    if (logger && typeof logger.error === 'function') {
      logger.error(`Failed to read experiment switch ${experimentId}`, error);
    }
    return disabledExperiment(experimentId);
  }
}

async function isExperimentEnabled(db, experimentId, options = {}) {
  const experiment = await fetchExperiment(db, experimentId, options);
  return experiment.enabled;
}

module.exports = {
  fetchExperiment,
  isExperimentEnabled,
  parseExperiment,
};
