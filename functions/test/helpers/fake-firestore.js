'use strict';

// Minimal in-memory Firestore double: documents by path, batches, auto ids,
// collection queries, collection-group queries, transactions and recursive
// deletes.

function clone(value) {
  if (value instanceof Date) return new Date(value.getTime());
  if (Array.isArray(value)) return value.map(clone);
  if (value && typeof value === 'object') {
    const out = {};
    for (const [key, nested] of Object.entries(value)) out[key] = clone(nested);
    return out;
  }
  return value;
}

class FakeCollectionRef {
  constructor(db, path) {
    this.db = db;
    this.path = path;
    const segments = path.split('/');
    this.id = segments[segments.length - 1];
    this.parent =
      segments.length >= 2
        ? new FakeDocumentRef(db, segments.slice(0, -1).join('/'), segments[segments.length - 2])
        : null;
  }

  doc(id) {
    if (id) return new FakeDocumentRef(this.db, `${this.path}/${id}`, id);
    const autoId = `auto_${++this.db._auto}`;
    return new FakeDocumentRef(this.db, `${this.path}/${autoId}`, autoId);
  }

  async get() {
    const prefix = `${this.path}/`;
    const docs = [];
    for (const [key, value] of this.db._docs.entries()) {
      if (!key.startsWith(prefix)) continue;
      const remainder = key.substring(prefix.length);
      if (remainder.includes('/')) continue;
      docs.push(new FakeDocumentRef(this.db, key, remainder).snapshot());
    }
    return { docs, size: docs.length, empty: docs.length === 0 };
  }

  where(field, op, value) {
    return new FakeQuery(this.db, this.path, [{ field, op, value }], false);
  }

  select() {
    return new FakeQuery(this.db, this.path, [], false);
  }

  count() {
    return {
      get: async () => {
        const { size } = await this.get();
        return { data: () => ({ count: size }) };
      },
    };
  }

  // Like the real one, includes documents that only exist as parents.
  async listDocuments() {
    const prefix = `${this.path}/`;
    const ids = new Set();
    for (const key of this.db._docs.keys()) {
      if (key.startsWith(prefix)) ids.add(key.substring(prefix.length).split('/')[0]);
    }
    return [...ids].map((id) => this.doc(id));
  }
}

class FakeQuery {
  constructor(db, path, filters, isGroup) {
    this.db = db;
    this.path = path;
    this.filters = filters;
    this.isGroup = isGroup;
  }

  where(field, op, value) {
    return new FakeQuery(
      this.db,
      this.path,
      [...this.filters, { field, op, value }],
      this.isGroup,
    );
  }

  select() {
    return this;
  }

  async *stream() {
    yield* (await this.get()).docs;
  }

  async get() {
    if (this.db.failing.has(this.path)) throw new Error('FAILED_PRECONDITION');
    const docs = [];
    for (const [key] of this.db._docs.entries()) {
      const segments = key.split('/');
      if (segments.length % 2 !== 0) continue;
      if (this.isGroup) {
        if (segments[segments.length - 2] !== this.path) continue;
      } else {
        if (!key.startsWith(`${this.path}/`)) continue;
        const remainder = key.substring(this.path.length + 1);
        if (remainder.includes('/')) continue;
      }
      const doc = new FakeDocumentRef(this.db, key, segments[segments.length - 1]);
      const snap = doc.snapshot();
      const data = snap.exists ? snap.data() : {};
      const matches = this.filters.every(({ field, op, value }) => {
        if (op === '==') return data[field] === value;
        if (op === '>=') return data[field] >= value;
        if (op === '<=') return data[field] <= value;
        if (op === '>') return data[field] > value;
        if (op === '<') return data[field] < value;
        throw new Error(`Unsupported operator: ${op}`);
      });
      if (matches) docs.push(snap);
    }
    return { docs, size: docs.length, empty: docs.length === 0 };
  }
}

class FakeDocumentRef {
  constructor(db, path, id) {
    this.db = db;
    this.path = path;
    this.id = id;
    const segments = path.split('/');
    this.parent =
      segments.length >= 2
        ? new FakeCollectionRef(db, segments.slice(0, -1).join('/'))
        : null;
  }

  collection(name) {
    return new FakeCollectionRef(this.db, `${this.path}/${name}`);
  }

  snapshot() {
    const exists = this.db._docs.has(this.path);
    const data = exists ? clone(this.db._docs.get(this.path)) : undefined;
    return {
      exists,
      id: this.id,
      ref: this,
      data: () => data,
    };
  }

  async get() {
    return this.snapshot();
  }

  async set(data, options) {
    if (options && options.merge && this.db._docs.has(this.path)) {
      const existing = this.db._docs.get(this.path) || {};
      this.db._docs.set(this.path, { ...existing, ...clone(data) });
      return;
    }
    this.db._docs.set(this.path, clone(data));
  }

  async update(data) {
    if (!this.db._docs.has(this.path)) throw new Error('NOT_FOUND');
    await this.set(data, { merge: true });
  }

  async delete() {
    this.db._docs.delete(this.path);
  }
}

class FakeBatch {
  constructor(db) {
    this.db = db;
    this.ops = [];
  }

  set(ref, data, options) {
    this.ops.push({ type: 'set', ref, data, options });
    return this;
  }

  update(ref, data) {
    this.ops.push({ type: 'update', ref, data });
    return this;
  }

  delete(ref) {
    this.ops.push({ type: 'delete', ref });
    return this;
  }

  async commit() {
    for (const op of this.ops) {
      if (op.type === 'set') {
        await op.ref.set(op.data, op.options);
      } else if (op.type === 'update') {
        await op.ref.update(op.data);
      } else if (op.type === 'delete') {
        await op.ref.delete();
      }
    }
  }
}

class FakeFirestore {
  constructor() {
    this._docs = new Map();
    this._auto = 0;
    // Collections whose filtered queries fail, as they do without an index.
    this.failing = new Set();
  }

  collection(name) {
    return new FakeCollectionRef(this, name);
  }

  collectionGroup(name) {
    return new FakeQuery(this, name, [], true);
  }

  batch() {
    return new FakeBatch(this);
  }

  async getAll(...refs) {
    return refs.map((ref) => ref.snapshot());
  }

  async runTransaction(run) {
    const batch = this.batch();
    batch.get = (target) => target.get();
    const result = await run(batch);
    await batch.commit();
    return result;
  }

  async recursiveDelete(ref) {
    for (const key of [...this._docs.keys()]) {
      if (key === ref.path || key.startsWith(`${ref.path}/`)) this._docs.delete(key);
    }
  }

  async seed(path, data) {
    await navigate(this, path).set(data);
  }

  async read(path) {
    return navigate(this, path).get();
  }
}

function navigate(db, path) {
  const parts = path.split('/');
  let ref = null;
  for (let i = 0; i < parts.length; i += 2) {
    if (i === 0) {
      ref = db.collection(parts[i]);
    } else {
      ref = ref.collection(parts[i]);
    }
    if (i + 1 < parts.length) {
      ref = ref.doc(parts[i + 1]);
    }
  }
  return ref;
}

module.exports = { FakeFirestore };
