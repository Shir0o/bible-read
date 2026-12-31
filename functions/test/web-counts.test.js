'use strict';

const assert = require('node:assert');
const { recordWebCount } = require('../web-counts');

function setup() {
  const writes = [];
  return {
    writes,
    db: {
      collection: (name) => ({
        doc: (id) => ({
          set: async (data, options) =>
            writes.push({ path: `${name}/${id}`, data, options }),
        }),
      }),
    },
    FieldValue: { increment: (by) => ({ increment: by }) },
    now: new Date('2026-01-05T23:59:00Z'),
  };
}

describe('website counts', () => {
  it('adds one to the count for the UTC day, and stores nothing else', async () => {
    const t = setup();
    await recordWebCount({ ...t, count: 'visits' });
    assert.deepStrictEqual(t.writes, [
      {
        path: 'webCounts/2026-01-05',
        data: { visits: { increment: 1 } },
        options: { merge: true },
      },
    ]);
  });

  it('refuses anything but a known count', async () => {
    const t = setup();
    for (const count of ['other', '__proto__', undefined, { visits: 1 }]) {
      await assert.rejects(recordWebCount({ ...t, count }), {
        code: 'invalid-argument',
      });
    }
    assert.deepStrictEqual(t.writes, []);
  });
});
