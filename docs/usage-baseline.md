# Usage baseline

The usage baseline measures whether retention changes help readers. It is a
weekly, totals-only summary stored at `metrics/usage_baseline` and produced by
the `computeUsageBaseline` Cloud Function (Mondays at 03:00 UTC).

## What is measured

Each reader's existing reading records (`users/{uid}/reading/{YYYY-MM-DD}`,
`read: true`) supply Shown-up history. App opens are a new event: the app writes
one document per signed-in reader per local day at
`users/{uid}/app_opens/{YYYY-MM-DD}` (`{ opened: true, date, createdAt }`).
Account creation time comes from Firebase Auth (or `users/{uid}.createdAt` when
present). The reader set is the union of Firebase Auth accounts — including
anonymous guest readers — and existing `users/{uid}` profiles.

Weeks start on Monday (UTC date keys) and only complete weeks are published;
the week containing the summary date is omitted until it ends.

Each week in `weeks` contains:

| Field | Meaning |
| --- | --- |
| `weekStart` | Monday of the week (`YYYY-MM-DD`). |
| `readersOpened` | Distinct readers who opened the app that week. `null` for weeks before app-open tracking started. |
| `readersShownUp` | Distinct readers who Shown up that week. |
| `daysShownUp` | Total reader-days Shown up that week. |
| `daysShownUpPerReader` | `daysShownUp` divided by `readersShownUp`, or `0` when nobody showed up. |
| `newReaders` | Readers whose account was created that week. |
| `retainedAfter1Week` | Readers from that week's new-reader cohort active in the week 1 week later. |
| `retainedAfter2Weeks` | Same, 2 weeks later. |
| `retainedAfter4Weeks` | Same, 4 weeks later. |
| `retainedAfter8Weeks` | Same, 8 weeks later. |
| `website` | The website's own counts (below). `null` for weeks before website tracking started. |

Active means the reader Shown up or opened the app during the target week.
Retention fields are `null` while the target week has not finished.

Top level also carries `generatedAt`, `throughWeek` (latest complete week),
`appOpensSince` (first day app-open tracking applies), `completedWeeks`,
`trackedWeeks`, and `baselineReady` (`trackedWeeks >= 2`). Collect two full
tracked weeks before turning on the first experiment.

Past weeks come from existing reading records. App-open counts only exist from
the day the event shipped, so earlier weeks have `readersOpened: null` while
still reporting the reading-derived metrics.

## The website

The website adds one to an anonymous daily total through the `recordWebCount`
callable, which enforces App Check. The totals live at `webCounts/{YYYY-MM-DD}`
(UTC) and hold counters only. Each week's `website` field adds them up:

| Field | Meaning |
| --- | --- |
| `visits` | Signed-out visitors to the front page, once a day per browser. |
| `inviteVisits` | The same for visitors who opened a Group invite. |
| `guestStarts` | Visitors who started reading without an account. |
| `accounts` | Accounts created on the website, by visitors or by guests. |
| `readersOpened` | Distinct signed-in readers, guests included, who opened the website that week. |

`readersOpened` comes from a `web: true` mark on the reader's app-open event, so
**Share usage totals** covers it. The other four are never tied to an account.

Top level carries `websiteSince` (first day with a count) and
`websiteTrackedWeeks`. Wait for two before starting a website experiment.

Limits: a visitor who leaves before the page finishes loading is not counted,
nor is one whose browser sends Do Not Track or Global Privacy Control. Someone
who uses two browsers counts twice.

## Reading the summary

The summary is read-only to the experiment routine. Firestore rules deny all
client reads and writes; only the Admin SDK can read it:

```bash
node functions/read-usage-baseline.js
```

The script prints the JSON summary and makes no writes. The routine gets
read-only access to these totals and never to readers' records. **Never paste
real summary numbers into public issues, pull requests, or repository files.**

## Opting out

The in-app Settings switch **Share usage totals** (`Settings > App settings`)
writes `usageMeasurementEnabled` to `users/{uid}/settings/general`. It defaults
to on when the field is missing. Readers who opt out are excluded from every
metric, including weeks computed from historical reading records, and the app
stops writing app-open events for them. App-open documents are also removed
when an account is deleted.

If the preference cannot be read, the app skips writing the app-open event.

## Privacy

The summary contains totals only: no uid, name, email, Reflection, or Group
name. Tests assert the summary carries no reader identifiers. Update the
privacy policy and store privacy forms before release; the exact form answers
live in `docs/store-privacy-forms.md`.

## Manual setup

1. Deploy the functions (`firebase deploy --only functions:computeUsageBaseline,functions:recordWebCount`).
2. The first scheduled run creates or updates `metrics/usage_baseline`; it is
   safe to re-run and always replaces the summary with the current totals.
3. After two full tracked weeks, confirm `baselineReady: true` before starting
   the first experiment.
