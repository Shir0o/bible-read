import { randomBytes, randomUUID } from 'node:crypto';
import { readFileSync } from 'node:fs';
import path from 'node:path';

export const PROJECT_ID = 'demo-bible-read';
export const AUTH_EMULATOR = 'http://127.0.0.1:9099';
export const FIRESTORE_EMULATOR = 'http://127.0.0.1:8080';

const FIREBASE_OPTIONS_FILE = path.resolve(
  __dirname,
  '../../lib/firebase_options.dart',
);

export type Reader = {
  uid: string;
  email: string;
  password: string;
  name: string;
};

type Encodable =
  | string
  | number
  | boolean
  | null
  | Date
  | Encodable[]
  | { [key: string]: Encodable }
  | { __timestamp: Date };

type FieldValue = Record<string, unknown>;

function encodeValue(value: Encodable): FieldValue {
  if (value === null) return { nullValue: null };
  if (value instanceof Date) return { timestampValue: value.toISOString() };
  if (typeof value === 'object' && '__timestamp' in value) {
    return { timestampValue: value.__timestamp.toISOString() };
  }
  if (typeof value === 'string') return { stringValue: value };
  if (typeof value === 'boolean') return { booleanValue: value };
  if (typeof value === 'number') {
    if (Number.isInteger(value)) return { integerValue: String(value) };
    return { doubleValue: value };
  }
  if (Array.isArray(value)) {
    return { arrayValue: { values: value.map(encodeValue) } };
  }
  const fields: Record<string, FieldValue> = {};
  for (const [key, child] of Object.entries(value)) {
    if (child === undefined) continue;
    fields[key] = encodeValue(child);
  }
  return { mapValue: { fields } };
}

function encodeFields(
  fields: Record<string, Encodable>,
): Record<string, FieldValue> {
  const encoded: Record<string, FieldValue> = {};
  for (const [key, value] of Object.entries(fields)) {
    if (value === undefined) continue;
    encoded[key] = encodeValue(value);
  }
  return encoded;
}

function decodeValue(value: FieldValue): unknown {
  if ('nullValue' in value) return null;
  if ('stringValue' in value) return value.stringValue;
  if ('booleanValue' in value) return value.booleanValue;
  if ('integerValue' in value) return Number(value.integerValue);
  if ('doubleValue' in value) return Number(value.doubleValue);
  if ('timestampValue' in value) return new Date(String(value.timestampValue));
  if ('arrayValue' in value) {
    const array = value.arrayValue as { values?: FieldValue[] };
    return (array.values ?? []).map(decodeValue);
  }
  if ('mapValue' in value) {
    const map = value.mapValue as { fields?: Record<string, FieldValue> };
    return decodeFields(map.fields ?? {});
  }
  return undefined;
}

function decodeFields(
  fields: Record<string, FieldValue>,
): Record<string, unknown> {
  const decoded: Record<string, unknown> = {};
  for (const [key, value] of Object.entries(fields)) {
    decoded[key] = decodeValue(value);
  }
  return decoded;
}

function documentsUrl(path: string): string {
  return `${FIRESTORE_EMULATOR}/v1/projects/${PROJECT_ID}/databases/(default)/documents/${path}`;
}

export function timestamp(date: Date): { __timestamp: Date } {
  return { __timestamp: date };
}

export async function setDocument(
  path: string,
  fields: Record<string, Encodable>,
): Promise<void> {
  const response = await fetch(documentsUrl(path), {
    method: 'PATCH',
    headers: {
      // The emulator treats this as an administrator write.
      Authorization: 'Bearer owner',
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ fields: encodeFields(fields) }),
  });
  if (!response.ok) {
    throw new Error(
      `Seeding ${path} failed: ${response.status} ${await response.text()}`,
    );
  }
}

export async function getDocument(
  path: string,
): Promise<Record<string, unknown> | null> {
  const response = await fetch(documentsUrl(path), {
    headers: { Authorization: 'Bearer owner' },
  });
  if (response.status === 404) return null;
  if (!response.ok) {
    throw new Error(
      `Reading ${path} failed: ${response.status} ${await response.text()}`,
    );
  }
  const json = (await response.json()) as {
    fields?: Record<string, FieldValue>;
  };
  return decodeFields(json.fields ?? {});
}

let cachedLiveProjectId: string | undefined;

/** The project the shipped app talks to, read from its own options file. */
export function liveProjectId(): string {
  if (cachedLiveProjectId) return cachedLiveProjectId;
  const source = readFileSync(FIREBASE_OPTIONS_FILE, 'utf8');
  const match = source.match(/projectId:\s*'([^']+)'/);
  if (!match) throw new Error('lib/firebase_options.dart has no projectId');
  cachedLiveProjectId = match[1];
  return cachedLiveProjectId;
}

export async function createReader(name = 'Sample Reader'): Promise<Reader> {
  // Generated at run time so the secret scanner stays quiet.
  const email = `reader-${randomUUID()}@example.test`;
  const password = randomBytes(24).toString('base64url');

  const signUp = await fetch(
    `${AUTH_EMULATOR}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo-key`,
    {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password, returnSecureToken: true }),
    },
  );
  if (!signUp.ok) {
    throw new Error(
      `Creating reader failed: ${signUp.status} ${await signUp.text()}`,
    );
  }
  const created = (await signUp.json()) as {
    localId: string;
    idToken: string;
  };

  const update = await fetch(
    `${AUTH_EMULATOR}/identitytoolkit.googleapis.com/v1/accounts:update?key=demo-key`,
    {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ idToken: created.idToken, displayName: name }),
    },
  );
  if (!update.ok) {
    throw new Error(
      `Naming reader failed: ${update.status} ${await update.text()}`,
    );
  }

  return { uid: created.localId, email, password, name };
}
