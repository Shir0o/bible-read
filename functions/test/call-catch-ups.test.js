'use strict';

const assert = require('node:assert');

const { runCallCatchUps, shiftDateKey } = require('../call-catch-ups');

function makeDb({
  groups = {},
  members = {},
  schedules = {},
  progress = {},
  readLogs = {},
  callSchedules = {},
  users = {},
  languages = {},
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
                const schedule =
                  docId === 'callSchedule' ? callSchedules[id] : undefined;
                return {
                  exists: Boolean(schedule),
                  data: () => schedule,
                };
              },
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
          if (sub === 'progress') {
            return {
              collection: (nested) => ({
                doc: (uid) => {
                  if (nested !== 'entries') throw new Error('unexpected path');
                  return {
                    get: async () => ({
                      exists: Boolean(
                        progress[id] && progress[id][docId] &&
                        progress[id][docId].includes(uid),
                      ),
                    }),
                  };
                },
              }),
            };
          }
          if (sub === 'read_log') {
            return {
              collection: (nested) => ({
                doc: (uid) => {
                  if (nested !== 'entries') throw new Error('unexpected path');
                  return {
                    get: async () => ({
                      exists: Boolean(
                        readLogs[id] && readLogs[id][docId] &&
                        readLogs[id][docId].includes(uid),
                      ),
                    }),
                  };
                },
              }),
            };
          }
          throw new Error(`unexpected subcollection ${sub}`);
        },
        get: async () => ({
          docs: (members[id] || []).map((uid) => ({ id: uid, data: () => ({}) })),
        }),
      }),
    };
  }

  function userRef(uid) {
    return {
      collection: (sub) => ({
        doc: (docId) => {
          if (sub === 'private') {
            return {
              get: async () => {
                if (users[uid] instanceof Error) throw users[uid];
                return {
                  exists: uid in users,
                  data: () =>
                    uid in users
                      ? { timeZone: users[uid], language: languages[uid] }
                      : {},
                };
              },
            };
          }
          if (sub === 'catchUpReminders') {
            return {
              get: async () => ({ exists: markers.has(`${uid}/${docId}`) }),
              set: async (data) => {
                markers.set(`${uid}/${docId}`, data);
              },
            };
          }
          throw new Error(`unexpected user subcollection ${sub}`);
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
                .filter(
                  ([, group]) =>
                    field === 'callRemindersEnabled' &&
                    group.callRemindersEnabled === value,
                )
                .map(([id]) => ({
                  id,
                  data: () => groups[id],
                  ref: groupRef(id),
                })),
            }),
          }),
        };
      }
      if (name === 'users') {
        return { doc: (uid) => userRef(uid) };
      }
      throw new Error(`unexpected collection ${name}`);
    },
  };

  return { db, markers };
}

function baseFixture(overrides = {}) {
  return {
    groups: { g1: { callRemindersEnabled: true } },
    members: { g1: ['u1', 'u2'] },
    callSchedules: {
      g1: { 2: { time: '19:00', callerUid: 'u1' } },
    },
    users: { u1: 'UTC', u2: 'UTC' },
    schedules: { g1: { '2026-03-03': ['John 3'] } },
    progress: { g1: { '2026-03-03': ['u1'] } },
    ...overrides,
  };
}

function deps(overrides = {}) {
  const sent = [];
  const prefs = [];
  return {
    sent,
    prefs,
    sendNotification: async (token, payload) => {
      sent.push({ token, payload });
      return 'message-id';
    },
    getFcmToken: async () => 'token-1',
    isNotificationEnabled: async (uid, type) => {
      prefs.push({ uid, type });
      return true;
    },
    logger: { error: () => {} },
    ...overrides,
  };
}

describe('call catch-up helpers', () => {
  it('shifts date keys across month boundaries', () => {
    assert.strictEqual(shiftDateKey('2026-03-01', -1), '2026-02-28');
    assert.strictEqual(shiftDateKey('2026-03-04', -1), '2026-03-03');
  });
});

describe('runCallCatchUps', () => {
  it('sends one private invitation at 9am to a member whose yesterday Reading is unmarked', async () => {
    const { db, markers } = makeDb(baseFixture());
    const d = deps();

    const stats = await runCallCatchUps({
      db,
      now: new Date('2026-03-04T09:05:00Z'),
      ...d,
    });

    assert.deepStrictEqual(stats, { groups: 1, sent: 1, skipped: 0 });
    assert.strictEqual(d.sent.length, 1);
    assert.strictEqual(d.sent[0].token, 'token-1');
    assert.strictEqual(d.sent[0].payload.title, 'A gentle invitation');
    assert.match(d.sent[0].payload.body, /catch up/i);
    assert.deepStrictEqual(d.sent[0].payload.data, {
      type: 'catchUpReminder',
      groupId: 'g1',
    });
    assert.deepStrictEqual(d.prefs, [{ uid: 'u2', type: 'catchUpReminder' }]);
    assert.ok(markers.has('u2/2026-03-03'));
  });

  it('sends the invitation in the member\'s language', async () => {
    const { db } = makeDb(baseFixture({ languages: { u2: 'es' } }));
    const d = deps();

    await runCallCatchUps({ db, now: new Date('2026-03-04T09:05:00Z'), ...d });

    assert.strictEqual(d.sent[0].payload.title, 'Una invitación amable');
    assert.strictEqual(
      d.sent[0].payload.body,
      'La lectura de ayer sigue aquí para cuando quieras ponerte al día.',
    );
  });

  it('does nothing outside the 9am member-local hour', async () => {
    const { db } = makeDb(baseFixture());
    const d = deps();

    const stats = await runCallCatchUps({
      db,
      now: new Date('2026-03-04T08:05:00Z'),
      ...d,
    });

    assert.strictEqual(stats.sent, 0);
    assert.strictEqual(d.sent.length, 0);
  });

  it('uses the member\'s saved timezone for the 9am window and yesterday date', async () => {
    const { db } = makeDb(
      baseFixture({ users: { u1: 'UTC', u2: 'America/Los_Angeles' } }),
    );
    const d = deps();
    d.getFcmToken = async (uid) => (uid === 'u2' ? 'token-2' : 'token-1');
    d.isNotificationEnabled = async (uid, type) => {
      if (uid === 'u1') return false;
      return true;
    };

    const stats = await runCallCatchUps({
      db,
      now: new Date('2026-03-04T17:05:00Z'), // 09:05 in Los Angeles
      ...d,
    });

    assert.strictEqual(stats.sent, 1);
    assert.strictEqual(d.sent.length, 1);
    assert.strictEqual(d.sent[0].token, 'token-2');
  });

  it('honors the catchUpReminder preference opt-out', async () => {
    const { db, markers } = makeDb(baseFixture());
    const d = deps({ isNotificationEnabled: async () => false });

    const stats = await runCallCatchUps({
      db,
      now: new Date('2026-03-04T09:05:00Z'),
      ...d,
    });

    assert.strictEqual(stats.sent, 0);
    assert.strictEqual(stats.skipped, 1);
    assert.strictEqual(d.sent.length, 0);
    assert.strictEqual(markers.size, 0);
  });

  it('skips members who already have a read_log entry for yesterday', async () => {
    const { db } = makeDb(
      baseFixture({
        progress: { g1: { '2026-03-03': ['u1'] } },
        readLogs: { g1: { '2026-03-03': ['u2'] } },
      }),
    );
    const d = deps();

    const stats = await runCallCatchUps({
      db,
      now: new Date('2026-03-04T09:05:00Z'),
      ...d,
    });

    assert.strictEqual(stats.sent, 0);
    assert.strictEqual(d.sent.length, 0);
  });

  it('skips when yesterday had no scheduled Reading or the member has no token', async () => {
    const noReading = makeDb(baseFixture({ schedules: {} }));
    const d1 = deps();
    const first = await runCallCatchUps({
      db: noReading.db,
      now: new Date('2026-03-04T09:05:00Z'),
      ...d1,
    });
    assert.strictEqual(first.sent, 0);

    const noToken = makeDb(baseFixture());
    const d2 = deps({ getFcmToken: async () => undefined });
    const second = await runCallCatchUps({
      db: noToken.db,
      now: new Date('2026-03-04T09:05:00Z'),
      ...d2,
    });
    assert.strictEqual(second.sent, 0);
    assert.strictEqual(second.skipped, 1);
  });

  it('dedupes per member per day across Groups', async () => {
    const { db, markers } = makeDb(
      baseFixture({
        groups: {
          g1: { callRemindersEnabled: true },
          g2: { callRemindersEnabled: true },
        },
        members: { g1: ['u2'], g2: ['u2'] },
        callSchedules: {
          g1: { 2: { time: '19:00', callerUid: 'u1' } },
          g2: { 2: { time: '20:00', callerUid: 'u1' } },
        },
        schedules: {
          g1: { '2026-03-03': ['John 3'] },
          g2: { '2026-03-03': ['John 3'] },
        },
        progress: { g1: {}, g2: {} },
      }),
    );
    const d = deps();

    const stats = await runCallCatchUps({
      db,
      now: new Date('2026-03-04T09:05:00Z'),
      ...d,
    });

    assert.strictEqual(stats.sent, 1);
    assert.strictEqual(d.sent.length, 1);
    assert.strictEqual(markers.size, 1);
  });

  const slot = { time: '19:00', callerUid: 'u1' };

  it('sends nothing when yesterday was not a call day', async () => {
    const rosters = [
      { 3: slot }, // today's weekday, not yesterday's
      { 2: { time: '19:00', callerUid: '' }, 3: slot },
      { 2: { time: '19:00', callerUid: ' ' }, 3: slot },
      { 2: { time: '19:00' }, 3: slot },
      { 2: null, 3: slot },
    ];
    for (const roster of rosters) {
      const { db, markers } = makeDb(baseFixture({ callSchedules: { g1: roster } }));
      const d = deps();

      const stats = await runCallCatchUps({
        db,
        now: new Date('2026-03-04T09:05:00Z'),
        ...d,
      });

      assert.deepStrictEqual(stats, { groups: 1, sent: 0, skipped: 0 }, JSON.stringify(roster));
      assert.strictEqual(markers.size, 0);
    }
  });

  it('matches each morning to the weekday before it, Sunday included', async () => {
    // 2026-03-02 is a Monday, so its yesterday is Sunday (7).
    for (let day = 2; day <= 8; day += 1) {
      const yesterday = `2026-03-0${day - 1}`;
      const sentFor = [];
      for (let weekday = 1; weekday <= 7; weekday += 1) {
        const { db } = makeDb(baseFixture({
          members: { g1: ['u2'] },
          callSchedules: { g1: { [weekday]: slot } },
          schedules: { g1: { [yesterday]: ['John 3'] } },
        }));
        const d = deps();
        await runCallCatchUps({ db, now: new Date(`2026-03-0${day}T09:05:00Z`), ...d });
        if (d.sent.length > 0) sentFor.push(weekday);
      }
      assert.deepStrictEqual(sentFor, [day === 2 ? 7 : day - 2], `morning of 2026-03-0${day}`);
    }
  });

  it('uses the member-local weekday when it differs from the UTC one', async () => {
    const { db, markers } = makeDb(baseFixture({
      members: { g1: ['u2'] },
      users: { u2: 'Pacific/Auckland' },
    }));
    const d = deps();

    // Tuesday 20:05 UTC is Wednesday 09:05 in Auckland, so yesterday is Tuesday.
    await runCallCatchUps({ db, now: new Date('2026-03-03T20:05:00Z'), ...d });

    assert.strictEqual(d.sent.length, 1);
    assert.ok(markers.has('u2/2026-03-03'));
  });

  it('still invites from the Group that had a call when another had none', async () => {
    const groups = {
      g1: { callRemindersEnabled: true },
      g2: { callRemindersEnabled: true },
    };
    for (const callGroup of ['g1', 'g2']) {
      const otherGroup = callGroup === 'g1' ? 'g2' : 'g1';
      const { db } = makeDb(baseFixture({
        groups,
        members: { g1: ['u2'], g2: ['u2'] },
        callSchedules: { [callGroup]: { 2: slot }, [otherGroup]: { 5: slot } },
        schedules: {
          g1: { '2026-03-03': ['John 3'] },
          g2: { '2026-03-03': ['John 3'] },
        },
        progress: {},
      }));
      const d = deps();

      await runCallCatchUps({ db, now: new Date('2026-03-04T09:05:00Z'), ...d });

      assert.deepStrictEqual(d.sent.map((s) => s.payload.data.groupId), [callGroup]);
    }
  });

  it('never sends without a valid saved time zone', async () => {
    const zones = {
      'no profile': {},
      'no zone': { u2: undefined },
      'blank zone': { u2: '  ' },
      'invalid zone': { u2: 'Not/AZone' },
      'unreadable profile': { u2: new Error('unavailable') },
    };
    for (const [name, users] of Object.entries(zones)) {
      const { db, markers } = makeDb(baseFixture({ members: { g1: ['u2'] }, users }));
      const d = deps();

      const stats = await runCallCatchUps({
        db,
        now: new Date('2026-03-04T09:05:00Z'),
        ...d,
      });

      assert.deepStrictEqual(stats, { groups: 1, sent: 0, skipped: 0 }, name);
      assert.strictEqual(markers.size, 0, name);
    }
  });
});
