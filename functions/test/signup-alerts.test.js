'use strict';

const assert = require('node:assert');
const { runGuestSignupAlerts, runSignupAlert } = require('../signup-alerts');

// Models the single signupAlerts/guests document holding one `uids` list.
function guestList(initial) {
  const state = { uids: initial };
  const ref = {
    get: async () => ({
      exists: state.uids !== undefined,
      data: () => ({ uids: [...state.uids] }),
    }),
    set: async ({ uids: change }, options) => {
      assert.deepStrictEqual(options, { merge: true });
      state.uids = [...change];
    },
  };
  const tx = {
    get: async (target) => target.get(),
    set: async (target, data, options) => target.set(data, options),
  };
  const db = {
    collection: (name) => {
      assert.strictEqual(name, 'signupAlerts');
      return { doc: () => ref };
    },
    runTransaction: async (run) => run(tx),
  };
  return { db, state };
}

function setup({ guests, users = [], adminUid = 'admin1', token = 't' } = {}) {
  const { db, state } = guestList(guests);
  const sent = [];
  const waits = [];
  const warnings = [];
  return {
    sent,
    state,
    waits,
    warnings,
    deps: {
      db,
      auth: {
        // Two pages, to cover paging.
        listUsers: async (_, pageToken) =>
          pageToken
            ? { users: users.slice(1) }
            : { users: users.slice(0, 1), pageToken: 'next' },
        getUser: async (uid) => {
          const user = users.find((u) => u.uid === uid);
          if (!user) throw new Error('not found');
          return user;
        },
      },
      adminUid,
      getFcmToken: async () => token,
      sendNotification: async (to, message) => sent.push(message),
      logger: {
        info: () => {},
        warn: (message) => warnings.push(message),
        error: () => {},
      },
      wait: async (ms) => waits.push(ms),
    },
  };
}

const MAX_GUESTS = 5000;
const guest = (uid) => ({ uid, providerData: [] });
const account = (uid, displayName) => ({
  uid,
  displayName,
  email: `${uid}@example.com`,
  providerData: [{ providerId: 'password' }],
});

describe('signup alerts', () => {
  it('says a guest started, and remembers them', async () => {
    const t = setup();
    await runSignupAlert(guest('g1'), t.deps);
    assert.strictEqual(t.sent[0].title, 'New guest');
    assert.deepStrictEqual(t.state.uids, ['g1']);
  });

  it('remembers a guest even when no admin is set', async () => {
    const t = setup({ adminUid: null });
    await runSignupAlert(guest('g1'), t.deps);
    assert.deepStrictEqual(t.sent, []);
    assert.deepStrictEqual(t.state.uids, ['g1']);
  });

  it('names an account, waiting for a name the app sets later', async () => {
    const t = setup({ users: [account('a1', 'Ada')] });
    await runSignupAlert(account('a1', undefined), t.deps);
    assert.strictEqual(t.sent[0].body, 'Ada just signed up.');
    assert.strictEqual(t.waits.length, 1);
    assert.strictEqual(t.state.uids, undefined);
  });

  it('does not wait when the name is already known', async () => {
    const t = setup();
    await runSignupAlert(account('a1', 'Ada'), t.deps);
    assert.strictEqual(t.sent[0].body, 'Ada just signed up.');
    assert.deepStrictEqual(t.waits, []);
  });

  it('stops remembering new guests once the tracking list is full', async () => {
    const full = Array.from({ length: MAX_GUESTS }, (_, i) => `g${i}`);
    const t = setup({ guests: full });
    await runSignupAlert(guest('extra'), t.deps);
    assert.strictEqual(t.state.uids.length, MAX_GUESTS);
    assert.ok(!t.state.uids.includes('extra'));
    assert.match(t.warnings.join(' '), /full/i);
  });

  it('never puts an email in the alert', async () => {
    const t = setup({ users: [account('a1', undefined)] });
    await runSignupAlert(account('a1', undefined), t.deps);
    assert.strictEqual(t.sent[0].body, 'New user just signed up.');
  });
});

describe('guest signup alerts', () => {
  it('alerts once when a guest makes an account', async () => {
    const t = setup({
      guests: ['g1', 'g2'],
      users: [guest('g1'), account('g2', 'Ben')],
    });
    assert.deepStrictEqual(await runGuestSignupAlerts(t.deps), {
      added: 0,
      alerted: 1,
    });
    assert.strictEqual(
      t.sent[0].body,
      'Ben created an account after reading as a guest.',
    );
    assert.deepStrictEqual(t.state.uids, ['g1']);

    await runGuestSignupAlerts(t.deps);
    assert.strictEqual(t.sent.length, 1);
  });

  it('uses the provider name when the account has none of its own', async () => {
    const linked = {
      uid: 'g1',
      email: 'g1@example.com',
      providerData: [{ providerId: 'google.com', displayName: 'Cleo' }],
    };
    const t = setup({ guests: ['g1'], users: [linked] });
    await runGuestSignupAlerts(t.deps);
    assert.match(t.sent[0].body, /^Cleo created/);
  });

  it('starts by listing current guests, without alerting about accounts', async () => {
    const t = setup({ users: [guest('g1'), account('a1', 'Ada')] });
    await runGuestSignupAlerts(t.deps);
    assert.deepStrictEqual(t.sent, []);
    assert.deepStrictEqual(t.state.uids, ['g1']);
  });

  it('forgets a guest whose account was deleted', async () => {
    const t = setup({ guests: ['gone'], users: [guest('g1')] });
    await runGuestSignupAlerts(t.deps);
    assert.deepStrictEqual(t.sent, []);
    assert.deepStrictEqual(t.state.uids, ['g1']);
  });

  it('keeps the guest for next time when the alert cannot be sent', async () => {
    const users = [account('g1', 'Ben')];
    const noPhone = setup({ guests: ['g1'], users, token: null });
    await runGuestSignupAlerts(noPhone.deps);
    assert.deepStrictEqual(noPhone.state.uids, ['g1']);

    const failing = setup({ guests: ['g1'], users });
    failing.deps.sendNotification = async () => {
      throw new Error('down');
    };
    await runGuestSignupAlerts(failing.deps);
    assert.deepStrictEqual(failing.state.uids, ['g1']);
  });

  it('caps how many guests are tracked', async () => {
    const tracked = Array.from({ length: MAX_GUESTS }, (_, i) => guest(`g${i}`));
    const t = setup({
      guests: tracked.map((u) => u.uid),
      users: [...tracked, guest('extra')],
    });
    assert.deepStrictEqual(await runGuestSignupAlerts(t.deps), {
      added: 0,
      alerted: 0,
    });
    assert.strictEqual(t.state.uids.length, MAX_GUESTS);
    assert.ok(!t.state.uids.includes('extra'));
  });

  it('trims an overfull tracking list to the newest guests', async () => {
    const tracked = Array.from(
      { length: MAX_GUESTS + 1 },
      (_, i) => guest(`g${i}`),
    );
    const t = setup({
      guests: tracked.map((u) => u.uid),
      users: tracked,
    });
    assert.deepStrictEqual(await runGuestSignupAlerts(t.deps), {
      added: 0,
      alerted: 0,
    });
    assert.strictEqual(t.state.uids.length, MAX_GUESTS);
    assert.ok(!t.state.uids.includes('g0'));
    assert.ok(t.state.uids.includes('g5000'));
  });

  it('fills a freed tracking slot without exceeding the cap', async () => {
    const tracked = Array.from({ length: MAX_GUESTS }, (_, i) => guest(`g${i}`));
    const users = [
      account('g0', 'Ada'),
      ...tracked.slice(1),
      guest('extra'),
    ];
    const t = setup({
      guests: tracked.map((u) => u.uid),
      users,
    });
    assert.deepStrictEqual(await runGuestSignupAlerts(t.deps), {
      added: 1,
      alerted: 1,
    });
    assert.strictEqual(t.state.uids.length, MAX_GUESTS);
    assert.ok(t.state.uids.includes('extra'));
    assert.ok(!t.state.uids.includes('g0'));
  });

  it('drops a guest who becomes a Play crawler account, without an alert', async () => {
    const crawler = {
      ...account('g1', 'Roy Hanson'),
      email: 'royhanson.65198@gmail.com',
    };
    const t = setup({ guests: ['g1', 'g2'], users: [crawler, account('g2', 'Ana')] });
    const stats = await runGuestSignupAlerts(t.deps);
    assert.deepStrictEqual(stats, { added: 0, alerted: 1 });
    assert.deepStrictEqual(t.sent.map((m) => m.data.fromUid), ['g2']);
    assert.deepStrictEqual(t.state.uids, []);
  });
});
