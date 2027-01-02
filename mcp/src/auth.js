export const MIN_PASSWORD_LENGTH = 12;
export const MIN_OWNER_TOKEN_LENGTH = 32;
export const DEFAULT_TIME_ZONE = 'America/Los_Angeles';

/** Compares digests, so timing reveals neither content nor length. */
export async function secretMatches(provided, expected) {
  const encoder = new TextEncoder();
  const [a, b] = await Promise.all(
    [String(provided ?? ''), String(expected ?? '')].map((value) =>
      crypto.subtle.digest('SHA-256', encoder.encode(value)),
    ),
  );
  const left = new Uint8Array(a);
  const right = new Uint8Array(b);
  let diff = 0;
  for (let i = 0; i < left.length; i++) diff |= left[i] ^ right[i];
  return diff === 0;
}

export function isConfigured(env) {
  return (
    (env.MCP_ACCESS_PASSWORD ?? '').length >= MIN_PASSWORD_LENGTH &&
    (env.OWNER_READING_TOKEN ?? '').length >= MIN_OWNER_TOKEN_LENGTH &&
    typeof env.READING_DAYS_URL === 'string' &&
    env.READING_DAYS_URL.length > 0
  );
}
