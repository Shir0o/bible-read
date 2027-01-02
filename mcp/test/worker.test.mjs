// Runs the real Worker in workerd: OAuth, MCP, the consent screen and the
// stand-in for the ownerReadingDays function.
import assert from 'node:assert/strict';
import { createHash, randomBytes } from 'node:crypto';
import { mkdir } from 'node:fs/promises';
import { after, before, beforeEach, test } from 'node:test';
import { fileURLToPath } from 'node:url';
import * as esbuild from 'esbuild';
import { Miniflare, convertV4MiniflareOptions } from 'miniflare';

const ROOT = fileURLToPath(new URL('..', import.meta.url));
const OUTFILE = `${ROOT}.wrangler/test-out/index.js`;
const ORIGIN = 'http://localhost:8787';
const PASSWORD = 'correct horse battery';
const TOKEN = 'test-owner-reading-token-0123456789-0123456789';
const FUNCTION_URL = 'https://reading-days.test/ownerReadingDays';
const REDIRECT = 'https://claude.ai/api/mcp/auth_callback';

let mf;
let access;
let responses;
let calls;

const call = (path, init = {}) =>
  mf.dispatchFetch(`${ORIGIN}${path}`, { redirect: 'manual', ...init });

async function handleOutbound(request) {
  calls.push({
    method: request.method,
    url: request.url,
    authorization: request.headers.get('authorization'),
  });
  const next = responses.shift() ?? { status: 200, body: { days: [] } };
  if (next.throw) throw new Error('connection dropped');
  const headers = new Headers(next.headers);
  if (next.status !== 204 && !headers.has('content-type')) {
    headers.set('content-type', 'application/json');
  }
  const body =
    next.status === 204 || next.body === undefined
      ? null
      : typeof next.body === 'string'
        ? next.body
        : JSON.stringify(next.body);
  return new Response(body, { status: next.status, headers });
}

function respondWith(...list) {
  responses = [...list];
}

async function authorizeUrl() {
  const registered = await call('/register', {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({
      client_name: 'Claude',
      redirect_uris: [REDIRECT],
      token_endpoint_auth_method: 'none',
    }),
  });
  const { client_id } = await registered.json();
  const verifier = randomBytes(32).toString('base64url');
  const query = new URLSearchParams({
    response_type: 'code',
    client_id,
    redirect_uri: REDIRECT,
    scope: 'reading',
    state: 's',
    resource: `${ORIGIN}/mcp`,
    code_challenge: createHash('sha256').update(verifier).digest('base64url'),
    code_challenge_method: 'S256',
  });
  return { url: `/authorize?${query}`, client_id, verifier };
}

async function submitPassword(url, password, ip = '203.0.113.1') {
  const page = await call(url);
  const handle = /name="handle" value="([^"]+)"/.exec(await page.text())[1];
  return call(url, {
    method: 'POST',
    headers: {
      origin: ORIGIN,
      'content-type': 'application/x-www-form-urlencoded',
      cookie: page.headers.getSetCookie().map((cookie) => cookie.split(';')[0]).join('; '),
      'cf-connecting-ip': ip,
    },
    body: new URLSearchParams({ handle, password }).toString(),
  });
}

async function connect() {
  const { url, client_id, verifier } = await authorizeUrl();
  const approved = await submitPassword(url, PASSWORD);
  assert.equal(approved.status, 302);
  const code = new URL(approved.headers.get('location')).searchParams.get('code');
  const token = await call('/token', {
    method: 'POST',
    headers: { 'content-type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'authorization_code',
      code,
      client_id,
      redirect_uri: REDIRECT,
      code_verifier: verifier,
    }).toString(),
  });
  return (await token.json()).access_token;
}

const rpc = (accessToken, method, params) =>
  call('/mcp', {
    method: 'POST',
    headers: {
      authorization: `Bearer ${accessToken}`,
      'content-type': 'application/json',
      accept: 'application/json, text/event-stream',
    },
    body: JSON.stringify({ jsonrpc: '2.0', id: 1, method, params }),
  });

async function tool(name, args) {
  const response = await rpc(access, 'tools/call', { name, arguments: args });
  const { result } = await response.json();
  return { text: result.content[0].text, failed: result.isError === true };
}

before(async () => {
  await mkdir(`${ROOT}.wrangler/test-out`, { recursive: true });
  await esbuild.build({
    entryPoints: [`${ROOT}src/index.js`],
    bundle: true,
    format: 'esm',
    platform: 'browser',
    conditions: ['workerd', 'worker', 'browser'],
    external: ['node:*', 'cloudflare:*'],
    target: 'es2022',
    outfile: OUTFILE,
    logLevel: 'silent',
  });
  mf = new Miniflare(convertV4MiniflareOptions({
    workers: [
      {
        name: 'bible-read-mcp',
        modules: true,
        scriptPath: OUTFILE,
        compatibilityDate: '2026-12-01',
        compatibilityFlags: ['nodejs_compat'],
        kvNamespaces: ['OAUTH_KV'],
        ratelimits: {
          CONSENT_LIMIT: { namespace_id: '27894', simple: { limit: 10, period: 60 } },
        },
        bindings: {
          MCP_ACCESS_PASSWORD: PASSWORD,
          OWNER_READING_TOKEN: TOKEN,
          READING_DAYS_URL: FUNCTION_URL,
          TIME_ZONE: 'America/Los_Angeles',
        },
        outboundService: handleOutbound,
      },
    ],
  }));
  await mf.ready;
  access = await connect();
});

after(() => mf?.dispose());

beforeEach(() => {
  responses = [];
  calls = [];
});

test('the whole sign-in works, and /mcp answers 401 without a token', async () => {
  assert.ok(access);
  assert.equal((await rpc('nope', 'tools/list')).status, 401);
  const listed = await rpc(access, 'tools/list');
  assert.equal(listed.status, 200);
  const { result } = await listed.json();
  assert.deepEqual(result.tools.map((entry) => entry.name), ['reading_days']);
});

test('plain http is refused', async () => {
  assert.equal(
    (await mf.dispatchFetch('http://bible-read-mcp.example.com/mcp')).status,
    403,
  );
});

test('a wrong password is refused, and guessing is rate limited', async () => {
  const { url } = await authorizeUrl();
  const statuses = [];
  for (let i = 0; i < 11; i++) {
    statuses.push((await submitPassword(url, 'wrong', '203.0.113.9')).status);
  }
  assert.equal(statuses[0], 401);
  assert.equal(statuses.at(-1), 429);
});

test('the consent page names the app and cannot be framed', async () => {
  const page = await call((await authorizeUrl()).url);
  assert.equal(page.status, 200);
  assert.match(page.headers.get('content-security-policy') ?? '', /frame-ancestors 'none'/);
  assert.match(await page.text(), /Connect claude\.ai to Bible Read/);
});

test('a mark at 06:30 UTC on 2 January counts as 1 January at 22:30 in Los Angeles', async () => {
  respondWith({
    status: 200,
    body: { days: [{ date: '2026-01-01', marked_at: '2026-01-02T06:30:00Z' }] },
  });

  const { text, failed } = await tool('reading_days', {
    from: '2026-01-01',
    to: '2026-01-07',
  });

  assert.equal(failed, false);
  assert.deepEqual(JSON.parse(text), {
    from: '2026-01-01',
    to: '2026-01-07',
    days_in_range: 7,
    days_shown_up: 1,
    days: [{ date: '2026-01-01', marked_time: '22:30', caught_up: false }],
  });
  assert.deepEqual(calls, [
    {
      method: 'GET',
      url: `${FUNCTION_URL}?from=2026-01-01&to=2026-01-07`,
      authorization: `Bearer ${TOKEN}`,
    },
  ]);
});

test('a catch-up mark has caught_up true and no time, and an unknown time has both null', async () => {
  respondWith({
    status: 200,
    body: {
      days: [
        { date: '2026-01-03', marked_at: '2026-01-05T18:00:00Z' },
        { date: '2026-01-04', marked_at: null },
      ],
    },
  });

  const { text, failed } = await tool('reading_days', {
    from: '2026-01-03',
    to: '2026-01-04',
  });

  assert.equal(failed, false);
  const parsed = JSON.parse(text);
  assert.equal(parsed.days_in_range, 2);
  assert.equal(parsed.days_shown_up, 2);
  assert.deepEqual(parsed.days, [
    { date: '2026-01-03', marked_time: null, caught_up: true },
    { date: '2026-01-04', marked_time: null, caught_up: null },
  ]);
  assert.doesNotMatch(text, /completed|missed|failed|score|grade/i);
});

test('a failed or empty function answer says Bible Read couldn\'t be read, with no zero days', async () => {
  const failures = [
    { status: 401, body: { error: 'Unauthorized.' } },
    { status: 503, body: { error: 'Not configured.' } },
    { throw: true },
    { status: 204 },
    { status: 200, body: 'not json' },
    { status: 302, headers: { location: 'https://elsewhere.test/mcp' } },
  ];
  for (const failure of failures) {
    calls = [];
    respondWith(failure);
    const { text, failed } = await tool('reading_days', {
      from: '2026-01-01',
      to: '2026-01-07',
    });
    assert.equal(failed, true, JSON.stringify(failure));
    assert.match(text, /Bible Read couldn't be read/);
    assert.doesNotMatch(text, /days_shown_up|0 days|reading-days\.test|Bearer/i);
    assert.ok(!text.includes(TOKEN));
    assert.equal(calls.length, 1, 'redirects or retries were followed');
  }
});

test('GET /mcp with a valid token answers 405', async () => {
  const response = await call('/mcp', {
    method: 'GET',
    headers: { authorization: `Bearer ${access}` },
  });
  assert.equal(response.status, 405);
  assert.equal(response.headers.get('allow'), 'POST');
});
