const {describe, it} = require('mocha');
const assert = require('node:assert');
const fs = require('node:fs');
const path = require('node:path');

const root = path.resolve(__dirname, '..', '..');
const {indexes, fieldOverrides} = require('../../firestore.indexes.json');
const {UID_COLLECTION_GROUPS} = require('../account-cleanup');

// No page calls userInvites() and the rules deny its query.
const UNUSED = ['invites: recipientUid'];

function sources(dir, extension) {
  return fs.readdirSync(dir, {withFileTypes: true}).flatMap((entry) => {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      return ['node_modules', 'test'].includes(entry.name) ? [] : sources(full, extension);
    }
    return entry.name.endsWith(extension) ? [full] : [];
  });
}

/** Every `collectionGroup(x).where(field, ...)` chain, as 'x: field, field'. */
function filteredQueries() {
  const files = [
    ...sources(path.join(root, 'lib'), '.dart'),
    ...sources(path.join(root, 'functions'), '.js'),
  ];
  const found = new Set(UID_COLLECTION_GROUPS.map((name) => `${name}: uid`));
  for (const file of files) {
    const text = fs.readFileSync(file, 'utf8');
    const chains = text.matchAll(
      /collectionGroup\(\s*(?:'(\w+)'|GroupCollections\.(\w+))\s*\)((?:\s*\.where\([^)]*\))+)/g,
    );
    for (const [, literal, constant, wheres] of chains) {
      const fields = new Set(
        [...wheres.matchAll(/\.where\(\s*'(\w+)'/g)].map((m) => m[1]),
      );
      found.add(`${literal || constant}: ${[...fields].sort().join(', ')}`);
    }
  }
  return [...found].filter((query) => !UNUSED.includes(query));
}

function isIndexed(query) {
  const [collectionGroup, list] = query.split(': ');
  const fields = list.split(', ');
  if (fields.length === 1) {
    return fieldOverrides.some(
      (o) =>
        o.collectionGroup === collectionGroup &&
        o.fieldPath === fields[0] &&
        o.indexes.some((i) => i.queryScope === 'COLLECTION_GROUP' && i.order === 'ASCENDING'),
    );
  }
  return indexes.some(
    (i) =>
      i.collectionGroup === collectionGroup &&
      i.queryScope === 'COLLECTION_GROUP' &&
      i.fields.map((f) => f.fieldPath).sort().join(', ') === list,
  );
}

describe('firestore.indexes.json', () => {
  it('has an index for every filtered collection-group query', () => {
    const queries = filteredQueries();
    assert.ok(queries.includes('members: uid') && queries.length > 4, queries.join('; '));
    assert.deepEqual(queries.filter((query) => !isIndexed(query)), []);
  });

  // An override replaces the automatic single-field indexes.
  it('keeps the collection-scope indexes wherever a field is overridden', () => {
    for (const {collectionGroup, fieldPath, indexes: kept} of fieldOverrides) {
      for (const order of ['ASCENDING', 'DESCENDING']) {
        assert.ok(
          kept.some((i) => i.queryScope === 'COLLECTION' && i.order === order),
          `${collectionGroup}.${fieldPath} ${order}`,
        );
      }
    }
  });
});
