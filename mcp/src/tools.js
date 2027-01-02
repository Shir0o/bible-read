// Tool catalogue and handler. Read only: it asks the ownerReadingDays function
// for the owner's own days and never stores anything.
import { DEFAULT_TIME_ZONE } from './auth.js';

export const UNREADABLE = "Bible Read couldn't be read.";

const DATE_KEY = /^\d{4}-\d{2}-\d{2}$/;
const MAX_RANGE_DAYS = 400;
const DAY_MS = 24 * 60 * 60 * 1000;
const TIMEOUT_MS = 10_000;

export const TOOLS = [
  {
    name: 'reading_days',
    description:
      'The days the owner has shown up in Bible Read between from and to (inclusive). ' +
      'Returns each day shown up with its local marked_time (HH:mm, or null) and caught_up, ' +
      'plus days_shown_up out of days_in_range. Read only; it can see nobody else\'s days.',
    inputSchema: {
      type: 'object',
      properties: {
        from: { type: 'string', description: 'First day, YYYY-MM-DD, included.' },
        to: { type: 'string', description: 'Last day, YYYY-MM-DD, included.' },
      },
      required: ['from', 'to'],
    },
    annotations: {
      title: 'Read Bible Read reading days',
      readOnlyHint: true,
      openWorldHint: false,
    },
  },
];

function parseDateKey(value) {
  if (typeof value !== 'string' || !DATE_KEY.test(value)) return null;
  const [year, month, day] = value.split('-').map(Number);
  const date = new Date(0);
  date.setUTCHours(0, 0, 0, 0);
  date.setUTCFullYear(year, month - 1, day);
  if (
    date.getUTCFullYear() !== year ||
    date.getUTCMonth() !== month - 1 ||
    date.getUTCDate() !== day
  ) {
    return null;
  }
  return date.getTime();
}

function localParts(instant, timeZone) {
  const fmt = new Intl.DateTimeFormat('en-US', {
    timeZone,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    hourCycle: 'h23',
  });
  const parts = Object.fromEntries(
    fmt
      .formatToParts(instant)
      .filter((part) => part.type !== 'literal')
      .map((part) => [part.type, part.value]),
  );
  return {
    date: `${String(parts.year).padStart(4, '0')}-${parts.month}-${parts.day}`,
    time: `${parts.hour}:${parts.minute}`,
  };
}

async function fetchReadingDays(env, from, to) {
  let url;
  try {
    url = new URL(env.READING_DAYS_URL);
  } catch {
    throw new Error(UNREADABLE);
  }
  if (url.protocol !== 'https:') throw new Error(UNREADABLE);
  url.searchParams.set('from', from);
  url.searchParams.set('to', to);

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), TIMEOUT_MS);
  try {
    const response = await fetch(url.toString(), {
      method: 'GET',
      headers: { authorization: `Bearer ${env.OWNER_READING_TOKEN}` },
      redirect: 'manual',
      signal: controller.signal,
    });
    if (!response.ok) throw new Error(UNREADABLE);
    const body = await response.json();
    if (!body || !Array.isArray(body.days)) throw new Error(UNREADABLE);
    return body.days;
  } catch {
    throw new Error(UNREADABLE);
  } finally {
    clearTimeout(timer);
  }
}

export async function callTool(env, name, args = {}) {
  if (name !== 'reading_days') throw new Error(`Unknown tool: ${name}`);

  const { from, to } = args ?? {};
  const fromMs = parseDateKey(from);
  const toMs = parseDateKey(to);
  if (fromMs === null || toMs === null) {
    throw new Error('from and to must be YYYY-MM-DD dates.');
  }
  if (toMs < fromMs) throw new Error('to must be on or after from.');
  const daysInRange = Math.round((toMs - fromMs) / DAY_MS) + 1;
  if (daysInRange > MAX_RANGE_DAYS) {
    throw new Error('The range must be 400 days or fewer.');
  }

  const rawDays = await fetchReadingDays(env, from, to);
  const byDate = new Map();
  for (const day of rawDays) {
    if (
      !day ||
      typeof day.date !== 'string' ||
      !DATE_KEY.test(day.date) ||
      parseDateKey(day.date) === null ||
      (day.marked_at !== null && typeof day.marked_at !== 'string')
    ) {
      throw new Error(UNREADABLE);
    }
    if (day.date < from || day.date > to) continue;
    if (!byDate.has(day.date)) byDate.set(day.date, day.marked_at);
  }

  const timeZone = env.TIME_ZONE || DEFAULT_TIME_ZONE;
  const days = [...byDate.keys()].sort().map((date) => {
    const markedAt = byDate.get(date);
    if (markedAt === null) {
      return { date, marked_time: null, caught_up: null };
    }
    const instant = new Date(markedAt);
    if (Number.isNaN(instant.getTime())) throw new Error(UNREADABLE);
    const local = localParts(instant, timeZone);
    if (local.date !== date) {
      return { date, marked_time: null, caught_up: true };
    }
    return { date, marked_time: local.time, caught_up: false };
  });

  return JSON.stringify(
    {
      from,
      to,
      days_in_range: daysInRange,
      days_shown_up: days.length,
      days,
    },
    null,
    2,
  );
}
