# Bible Read AI connector

A small MCP server that runs in your own Cloudflare account. It lets Claude or
another AI app read the days you have shown up in Bible Read and when you marked
each one, for your own reading habit.

**It can see** the days the owner has shown up and their local marking time.
**It cannot see** anyone else's days, Groups, reflections, chapters or names.
It is read only.

```
AI app ── sign-in ──▶ Worker (mcp/) ── shared token ──▶ ownerReadingDays ──▶ your own days
```

## Set it up

You need Node 22.19 or newer and a Cloudflare account. The free plan is enough.

1. Before deploying the function, set the GitHub Actions secret
   `OWNER_READING_TOKEN` to 32 or more random characters. Merging to `main`
   deploys `ownerReadingDays`, and the workflow writes the token into the
   function's environment from that secret.
2. Deploy the Worker and set its three secrets. Use the same
   `OWNER_READING_TOKEN` value as in GitHub, and keep the values in a password
   manager.

   ```sh
   cd mcp
   npm ci
   npx wrangler deploy
   npx wrangler secret put MCP_ACCESS_PASSWORD   # 12+ characters
   npx wrangler secret put OWNER_READING_TOKEN   # same value as in GitHub
   npx wrangler secret put READING_DAYS_URL      # https://us-central1-<project>.cloudfunctions.net/ownerReadingDays
   ```

   The first deploy creates the KV namespace it needs for sign-in and prints
   the address. `TIME_ZONE` in `wrangler.toml` sets the local time zone for
   `marked_time` and defaults to `America/Los_Angeles`; change it before
   deploying if needed.
3. In the AI app, add a custom connector with the address plus `/mcp`, and enter
   the access password when the consent page asks.
4. Compare one week with the app's Path tab before trusting it.

## Tools

| Tool | What it returns |
| --- | --- |
| `reading_days` | For `from` to `to`: each day shown up with its local `marked_time` (`HH:mm`, or `null`), whether it was a catch-up, and `days_shown_up` out of `days_in_range`. |

A mark made on another local day is a catch-up: `marked_time` is `null` and
`caught_up` is `true`. When the time isn't known, both are `null`.

## Security

- The Worker holds no Firebase key. It calls `ownerReadingDays` with a shared
  bearer token, and that function only ever returns the account named by
  `ADMIN_UID`.
- `READING_DAYS_URL` must be `https`. Redirects are not followed, and the call
  times out after 10 seconds.
- Password attempts on the consent page are limited to about 10 a minute per
  address. Request logs are off.
- KV holds only what the sign-in library needs. The connector stores no reading
  data.

## Develop

`npm test` runs the real Worker locally, including sign-in and the MCP
endpoint, with a stand-in for the function. For `npx wrangler dev`, put all
three secrets in `mcp/.dev.vars`, which Git ignores.
