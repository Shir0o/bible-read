'use strict';

const assert = require('node:assert');
const { runCallerReminders, calendarParts, reminderBody } = require('../caller-reminders');

function makeDb({
  groups = {},
  users = {},
  languages = {},
  members = {},
  schedules = {},
  callSchedules = {},
} = {}) {
  const markers = new Map();

  function groupRef(id) {
    return {
      id,
      collection: (sub) => ({
        doc: (docId) => {
          if (sub === 'private') {
            return {
              get: async () => {
                const privateSchedule =
                  docId === 'callSchedule' ? callSchedules[id] : undefined;
                return {
                  exists: Boolean(privateSchedule),
                  data: () => privateSchedule,
                };
              },
            };
          }
          if (sub === 'members') {
            return {
              get: async () => ({
                exists: Boolean(members[id] && members[id].includes(docId)),
              }),
            };
          }
          if (sub === 'schedule') {
            return {
              get: async () => {
                const chapters = schedules[id] && schedules[id][docId];
                return {
                  exists: Boolean(chapters),
                  data: () => ({ chapters: chapters || [] }),
                };
              },
            };
          }
          if (sub === 'callerReminders') {
            return {
              get: async () => ({ exists: markers.has(`${id}/${docId}`) }),
              set: async (data) => {
                markers.set(`${id}/${docId}`, data);
              },
            };
          }
          throw new Error(`unexpected subcollection ${sub}`);
        },
      }),
    };
  }

  const db = {
    collection: (name) => {
      if (name === 'groups') {
        return {
          doc: (id) => groupRef(id),
          where: (field, _op, value) => ({
            get: async () => ({
              docs: Object.entries(groups)
                .filter(([, group]) => field === 'callRemindersEnabled' && group.callRemindersEnabled === value)
                .map(([id, group]) => ({ id, data: () => group, ref: groupRef(id) })),
            }),
          }),
        };
      }
      if (name === 'users') {
        return {
          doc: (uid) => ({
            collection: (sub) => ({
              doc: (docId) => ({
                get: async () => {
                  const tz = users[uid];
                  return {
                    exists: tz !== undefined,
                    data: () => (tz !== undefined ? { timeZone: tz, language: languages[uid] } : {}),
                  };
                },
              }),
            }),
          }),
        };
      }
      throw new Error(`unexpected collection ${name}`);
    },
  };

  return { db, markers };
}

function baseFixture(overrides = {}) {
  return {
    groups: {
      g1: {
        callRemindersEnabled: true,
        callSchedule: {
          3: { time: '19:00', callerUid: 'u1' },
        },
      },
    },
    users: { u1: 'America/Los_Angeles' },
    members: { g1: ['u1'] },
    schedules: { g1: { '2026-03-04': ['John 3', 'Psalm 23'] } },
    ...overrides,
  };
}

function deps(overrides = {}) {
  const sent = [];
  const prefs = [];
  const tokens = [];
  const logger = { error: () => {} };
  return {
    sent,
    prefs,
    tokens,
    sendNotification: async (token, payload) => {
      sent.push({ token, payload });
      return 'message-id';
    },
    getFcmToken: async (uid) => {
      tokens.push(uid);
      return 'token-1';
    },
    isNotificationEnabled: async (uid, type) => {
      prefs.push({ uid, type });
      return true;
    },
    logger,
    ...overrides,
  };
}

describe('caller reminder helpers', () => {
  it('computes local date, weekday, and hour in the caller timezone', () => {
    const parts = calendarParts(new Date('2026-03-04T16:10:00Z'), 'America/Los_Angeles');
    assert.deepStrictEqual(parts, {
      dateKey: '2026-03-04',
      weekday: 3,
      hour: 8,
    });
  });

  it('falls back to UTC for an invalid timezone name', () => {
    const parts = calendarParts(new Date('2026-03-04T08:10:00Z'), 'Not/AZone');
    assert.strictEqual(parts.hour, 8);
    assert.strictEqual(parts.weekday, 3);
  });

  it('formats the reminder body with today\'s Reading', () => {
    assert.strictEqual(
      reminderBody(['John 3', 'Psalm 23']),
      "Today's reading: John 3, Psalm 23. Tap for the text to share.",
    );
    assert.strictEqual(
      reminderBody([]),
      'Tap for the text to share for today’s call.',
    );
  });
});

describe('runCallerReminders', () => {
  it('sends the day\'s caller a morning reminder at 8am local with today\'s Reading', async () => {
    const { db, markers } = makeDb(baseFixture());
    const d = deps();

    const stats = await runCallerReminders({
      db,
      now: new Date('2026-03-04T16:10:00Z'), // 08:10 in Los Angeles
      ...d,
    });

    assert.deepStrictEqual(stats, { groups: 1, sent: 1, skipped: 0 });
    assert.strictEqual(d.sent.length, 1);
    assert.strictEqual(d.sent[0].token, 'token-1');
    assert.strictEqual(d.sent[0].payload.title, "You're the caller today");
    assert.match(d.sent[0].payload.body, /John 3, Psalm 23/);
    assert.deepStrictEqual(d.sent[0].payload.data, {
      type: 'callerReminder',
      groupId: 'g1',
    });
    assert.deepStrictEqual(d.prefs, [{ uid: 'u1', type: 'callerReminder' }]);
    assert.ok(markers.has('g1/2026-03-04_u1'));
  });

  it('sends the reminder in the caller\'s language, book names included', async () => {
    const { db } = makeDb(baseFixture({
      languages: { u1: 'es' },
      schedules: { g1: { '2026-03-04': ['1 John 3', 'Song of Songs 2', 'Psalm 23'] } },
    }));
    const d = deps();

    await runCallerReminders({ db, now: new Date('2026-03-04T16:10:00Z'), ...d });

    assert.strictEqual(d.sent[0].payload.title, 'Hoy te toca a ti');
    assert.strictEqual(
      d.sent[0].payload.body,
      'Lectura de hoy: 1 Juan 3, Cantares 2, Salmos 23. Toca para ver el texto que puedes compartir.',
    );
  });

  it('never double-sends on a later run the same morning', async () => {
    const { db } = makeDb(baseFixture());
    const d = deps();
    const now = new Date('2026-03-04T16:10:00Z');

    await runCallerReminders({ db, now, ...d });
    const second = await runCallerReminders({
      db,
      now: new Date('2026-03-04T16:40:00Z'),
      ...d,
    });

    assert.strictEqual(d.sent.length, 1);
    assert.strictEqual(second.sent, 0);
  });

  it('does nothing outside the 8am caller-local hour', async () => {
    const { db } = makeDb(baseFixture());
    const d = deps();

    const stats = await runCallerReminders({
      db,
      now: new Date('2026-03-04T15:10:00Z'), // 07:10 in Los Angeles
      ...d,
    });

    assert.strictEqual(stats.sent, 0);
    assert.strictEqual(d.sent.length, 0);
  });

  it('only reminds the caller assigned to the caller-local weekday', async () => {
    const { db } = makeDb(baseFixture({
      groups: {
        g1: {
          callRemindersEnabled: true,
          callSchedule: { 4: { time: '19:00', callerUid: 'u1' } },
        },
      },
    }));
    const d = deps();

    const stats = await runCallerReminders({
      db,
      now: new Date('2026-03-04T16:10:00Z'), // Wednesday locally
      ...d,
    });

    assert.strictEqual(stats.sent, 0);
    assert.strictEqual(d.sent.length, 0);
  });

  it('honors the callerReminder preference opt-out', async () => {
    const { db, markers } = makeDb(baseFixture());
    const d = deps({ isNotificationEnabled: async () => false });

    const stats = await runCallerReminders({
      db,
      now: new Date('2026-03-04T16:10:00Z'),
      ...d,
    });

    assert.deepStrictEqual(stats, { groups: 1, sent: 0, skipped: 1 });
    assert.strictEqual(d.sent.length, 0);
    assert.strictEqual(markers.size, 0);
  });

  it('skips callers without an FCM token', async () => {
    const { db } = makeDb(baseFixture());
    const d = deps({ getFcmToken: async () => undefined });

    const stats = await runCallerReminders({
      db,
      now: new Date('2026-03-04T16:10:00Z'),
      ...d,
    });

    assert.strictEqual(stats.sent, 0);
    assert.strictEqual(stats.skipped, 1);
    assert.strictEqual(d.sent.length, 0);
  });

  it('skips a caller who is no longer a member', async () => {
    const { db } = makeDb(baseFixture({ members: { g1: [] } }));
    const d = deps();

    const stats = await runCallerReminders({
      db,
      now: new Date('2026-03-04T16:10:00Z'),
      ...d,
    });

    assert.strictEqual(stats.sent, 0);
    assert.strictEqual(d.sent.length, 0);
  });

  it('sends without Reading text when the day has no schedule entry', async () => {
    const { db } = makeDb(baseFixture({ schedules: {} }));
    const d = deps();

    const stats = await runCallerReminders({
      db,
      now: new Date('2026-03-04T16:10:00Z'),
      ...d,
    });

    assert.strictEqual(stats.sent, 1);
    assert.strictEqual(d.sent[0].payload.body, 'Tap for the text to share for today’s call.');
  });

  it('reads the roster from the member-only private/callSchedule document', async () => {
    const { db } = makeDb(
      baseFixture({
        groups: { g1: { callRemindersEnabled: true } },
        callSchedules: {
          g1: { 3: { time: '19:00', callerUid: 'u1' } },
        },
      }),
    );
    const d = deps();

    const stats = await runCallerReminders({
      db,
      now: new Date('2026-03-04T16:10:00Z'),
      ...d,
    });

    assert.deepStrictEqual(stats, { groups: 1, sent: 1, skipped: 0 });
    assert.strictEqual(d.sent.length, 1);
  });

  it('prefers the private roster over a stale legacy root roster', async () => {
    const { db } = makeDb(
      baseFixture({
        groups: {
          g1: {
            callRemindersEnabled: true,
            callSchedule: { 4: { time: '19:00', callerUid: 'u1' } },
          },
        },
        callSchedules: {
          g1: { 3: { time: '19:00', callerUid: 'u1' } },
        },
      }),
    );
    const d = deps();

    const stats = await runCallerReminders({
      db,
      now: new Date('2026-03-04T16:10:00Z'),
      ...d,
    });

    assert.strictEqual(stats.sent, 1);
  });

  it('never sends without a valid saved time zone', async () => {
    for (const users of [{}, { u1: null }, { u1: '  ' }, { u1: 'Not/AZone' }]) {
      const { db, markers } = makeDb(baseFixture({ users }));
      const d = deps();

      const stats = await runCallerReminders({
        db,
        now: new Date('2026-03-04T08:10:00Z'), // 8am in UTC
        ...d,
      });

      assert.deepStrictEqual(stats, { groups: 1, sent: 0, skipped: 0 }, JSON.stringify(users));
      assert.strictEqual(markers.size, 0);
    }
  });
});
