# Cloud Functions

This document describes the Firebase Cloud Functions exported from [`functions/index.js`](../functions/index.js).

## sendLikeNotification

* **Type:** HTTPS callable (App Check enforced).
* **Input:** `ownerUid` (UID of the entry's author). The liker's display name is derived server-side from the caller's own profile; any client-supplied name is ignored.
* **Authorization:** Only a caller in the owner's Circle (shares a Group) may trigger it.
* **Errors:**
  * `unauthenticated` if the caller is not signed in.
  * `invalid-argument` when `ownerUid` is missing.
  * `internal` if Firebase Messaging fails.
* **Firestore:** Reads `users/{ownerUid}/private/profile` for the `fcmToken` (falling back to legacy `users/{ownerUid}.fcmToken`) and checks `users/{ownerUid}/notificationPrefs/like` to respect the user's preference.
* **Returns:** `{ sent: true }` when a message was dispatched, otherwise `{ sent: false }` (same shape for ineligible targets, disabled preferences, and missing tokens so callers cannot enumerate accounts).

## sendCommentNotification

* **Type:** HTTPS callable.
* **Input:** `ownerUid` (UID of the log owner), `commenterName` (display name of the commenter).
* **Errors:**
  * `unauthenticated` if the caller is not signed in.
  * `invalid-argument` when either field is missing.
  * `internal` if Firebase Messaging fails.
* **Firestore:** Reads `users/{ownerUid}/private/profile` for the `fcmToken` (legacy fallback) and checks `users/{ownerUid}/notificationPrefs/comment`.
* **Returns:** Message ID string from `admin.messaging().send()` or `undefined` if notifications are disabled or the user lacks an FCM token.

## sendSignupNotification

* **Type:** Auth trigger (`functions.auth.user().onCreate`). The code is in `functions/signup-alerts.js`.
* **Input:** Newly created Firebase Auth user.
* **Role:** Tells the admin "New Signup" with the reader's name, or "New guest" for someone reading without an account. An email account has no name yet when it is created, so it looks again after five seconds. A guest is added to `signupAlerts/guests` while there is room (the list holds at most 5,000 account IDs). Google Play's test accounts (`<name>.<5 digits>@gmail.com`) are skipped, here and in `sendGuestSignupAlerts`.
* **Configuration:** Requires the `ADMIN_UID` environment variable (see [ADMIN_UID](#admin_uid)). The function looks up `users/{ADMIN_UID}` to obtain the admin's FCM token, which the phone app saves when that account is signed in and notifications are allowed.
* **Errors:** Logs warnings when `ADMIN_UID` or the admin token is missing and logs an error if the send operation fails.
* **Returns:** `void`.

## sendGuestSignupAlerts

* **Type:** Scheduled function (every 15 minutes).
* **Role:** A guest who makes an account keeps their uid, and Firebase raises no event for it. This compares the guests in `signupAlerts/guests` with their Auth accounts and tells the admin about each one that now has an account.
* **Firestore:** `signupAlerts/guests` holds `uids`, account IDs only, capped at 5,000. Once full, new guest IDs are skipped and a warning is logged; freed slots are filled on later runs. Clients cannot read or write it (no rule matches, so access is denied). Deleted accounts are dropped on the next run, and `cleanupDeletedUser` removes them immediately.
* **Retries:** A guest stays on the list until the alert is sent. If `ADMIN_UID` was missing, the alerts go out once it is set.
* **First run:** Lists the guests there are now and sends nothing.

## cleanupDeletedUser

* **Type:** Auth trigger (`functions.auth.user().onDelete`).
* **Role:** The app deletes what the rules allow first (`lib/services/account_deletion_service.dart`); this removes the rest, and everything when the account is deleted from the console. The code is in `functions/account-cleanup.js`.
* **Own data:** Recursively deletes `users/{uid}` (including `private/profile`) and the reader's copy in each friend's `friendships`; `custom_plans`, `bugReports`, `featureRequests`, `friendCodes` and legacy `daily_rewards` they own; removes their uid from `signupAlerts/guests`; and every `entries`, `likes` and `comments` document carrying their `uid`, with what is under it. Those three are collection-group queries and need the `uid` overrides in `firestore.indexes.json`.
* **Groups:** Goes through every Group, because the app may already have removed the membership and a reader can have left traces in a Group they are no longer in. Deletes their membership, join request, invitation, badges, progress summary, `callerActivity` and `callerReminders`; removes the sender from invitations they sent; and clears their caller slots, setting `callRemindersEnabled` to `false` when no caller is left. An owned Group goes to an admin, else another member, or is deleted when nobody is left. `memberCount` is set to the number of remaining members, never decremented, so running after the app or running twice is safe.
* **Errors:** Every step runs even when one fails. The function then throws, so a partial cleanup shows as a failed run. It is not retried automatically; run `delete-orphaned-user-data.js` (below).
* **Returns:** `void`.
* **Testing:** `functions/test/cleanupDeletedUser.test.js`, and `functions/test/firestore-indexes.test.js`, which checks that every filtered collection-group query in the app and functions has an index.

## remapGroupProgress

* **Type:** HTTPS callable (App Check enforced), Group owner or admin only. 120 s limit.
* **Input:** `groupId`, `days` (the new schedule as `{ dateId, chapters }`, each date once), and `expectedRevision` (the Group's `planConfig.revision`, or `0` when it has none, read together with the old schedule).
* **Order:** Call it *instead of* rewriting `groups/{groupId}/schedule`. It writes the new schedule, moves every member's marks to the day that now holds the same chapter, sets each `progressSummary` total, and bumps the revision.
* **All or nothing:** Everything happens in one transaction, so a failure at any point changes nothing. A mark made meanwhile is either moved too or saved after the change. Sending the same request again after it worked is refused.
* **Refusal:** Throws `failed-precondition` and changes nothing when `expectedRevision` is missing or is not the stored revision. Older apps rewrite the schedule before calling and never send `expectedRevision`, so they are always refused.
* **Marks that name no chapter:** An earlier Reschedule may have left marks on dates or chapter positions the stored schedule does not have. They cannot be matched to a chapter, so they are left where they are while the rest move. On a date the new schedule reads on, they are cleared, because there they would show its chapters as read. A mark whose date is still scheduled but was made against an earlier schedule looks like any other and cannot be detected.
* **Moved marks:** Keep the entry's original `ts` and carry `read: false`, so that landing on a date never counts as having shown up that day. Ticking the day in the app or through `markCallAttendees` clears it.
* **Days already read on:** The app counts a day as shown up from its progress entry when `users/{uid}/reading/{date}` was never written (the reader keeps the two separate, or caught up on a past day). So when the marks on a date up to today move away, the entry stays with `count: 0`, `done: false`, and no `items`. Entries with `read: false` and entries on future dates are deleted.
* **Size:** The change must fit one Firestore transaction (10 MiB, which includes index entries). Only marks that move count towards it, so Begin again in a large Group far into a plan is the likeliest to be too big. It then fails without changing anything.
* **Testing:** `functions/test/remapGroupProgress.test.js`.

## sendCallerReminders

* **Type:** Scheduled function (`firebase-functions/v2/scheduler`), runs every 15 minutes.
* **Firestore:** Queries Groups with `callRemindersEnabled == true` and reads each Group's weekday roster from `groups/{groupId}/private/callSchedule` (falling back to a legacy root `callSchedule` field until migration removes it). Uses the caller's private profile `timeZone` to find their local weekday and only acts during the 8am caller-local hour. A caller with no saved or valid `timeZone` is not reminded, and is not counted in `skipped`. Reads `groups/{groupId}/members/{callerUid}` to skip callers who have left, `groups/{groupId}/schedule/{localDate}` for today's Reading, and `users/{callerUid}/notificationPrefs/callerReminder` to honor the opt-out.
* **Dedupe:** Writes `groups/{groupId}/callerReminders/{localDate}_{callerUid}` after a send so the four 8am runs deliver once per Group, caller, and day.
* **Push:** Sends **You're the caller today** with today's Reading (`Today's reading: … Tap for the text to share.`) and `data: { type: 'callerReminder', groupId }`. Missing tokens are skipped silently.
* **Testing:** `functions/test/caller-reminders.test.js` covers the local-time window, language, timezone conversion, missing or invalid timezones, preference opt-out, membership, missing tokens, and dedupe.

## markCallAttendees

* **Type:** HTTPS callable (App Check enforced).
* **Input:** `groupId`, `date` (`YYYY-MM-DD` in the caller's local calendar), and `uids` (members who were on the call, up to 50).
* **Authorization:** The caller must be a member and today's assigned caller for the weekday in `groups/{groupId}/private/callSchedule` (legacy root fallback). Each target member must be a member whose own `callerCheckIn` flag is `true` (the caller checking in themselves is always allowed); otherwise they are returned as `skipped`.
* **Firestore:** Requires a non-empty Reading in `groups/{groupId}/schedule/{date}`. For each attendee whose Group progress entry is not already complete, or is complete only because a Reschedule moved it to today (`read: false`), commits one batch that writes `progress/{date}/entries/{uid}` plus per-chapter `items`, `progressSummary`, `read_log/{date}/entries/{uid}` in every Group they belong to, `users/{uid}/reading/{date}`, the recomputed streak summary, `read_through_state/current`, detected/derived `read_throughs`, and any Milestone on the feed entry. Already-marked members are returned as `alreadyMarked` without crediting Coverage twice, and chapters already ticked on the day are not credited again.
* **Returns:** `{ marked, alreadyMarked, skipped }` uid lists.
* **Testing:** `functions/test/call-checkin.test.js` covers chapter parsing, opt-in enforcement, one-step writes, idempotency, Coverage/Read-Through/Milestone detection, and validation errors.

## computeUsageBaseline

* **Type:** Scheduled function (`firebase-functions/v2/scheduler`), runs Mondays at 03:00 UTC.
* **Firestore:** Readers are the union of Firebase Auth `listUsers` accounts (including anonymous guest readers) and `users/{uid}` profiles. Reads each reader's `settings/general` (`usageMeasurementEnabled === false` opts the reader out of every metric), `reading/*` documents with `read === true`, and `app_opens/*` documents with `opened === true`. Account creation time comes from Firebase Auth (falling back to `users/{uid}.createdAt` when present). Reads the website's daily totals from `webCounts/*`. Writes one totals-only summary to `metrics/usage_baseline`.
* **Metrics:** `readersOpened`, `readersShownUp`, `daysShownUp`, `daysShownUpPerReader`, `newReaders`, and 1/2/4/8-week new-reader retention per complete Monday-based week, plus `appOpensSince`, `completedWeeks`, `trackedWeeks`, and `baselineReady` (two full tracked weeks). Weeks before app-open tracking starts report `readersOpened: null` while keeping reading-derived metrics.
* **Privacy:** The summary contains totals only — no uid, name, email, Reflection, or Group name. Firestore rules deny all client reads and writes; read it with `node functions/read-usage-baseline.js`.
* **Testing:** `functions/test/usage-baseline.test.js` covers each metric, opt-out exclusion, retention horizons, tracking boundaries, the two-week readiness gate, totals-only output, and the Firestore loader/store path. `firestore-tests/test/usage-baseline.rules.test.js` covers owner-only app opens and denied client access to the summary. See `docs/usage-baseline.md`.

## recordWebCount

* **Type:** Callable, App Check enforced. No sign-in needed, because visitors have no account yet. The code is in `functions/web-counts.js`.
* **Input:** `{ count }`, one of `visits`, `inviteVisits`, `guestStarts` or `accounts`.
* **Role:** Adds one to that count in `webCounts/{YYYY-MM-DD}` (UTC). See [usage-baseline.md](usage-baseline.md#the-website).
* **Errors:** `invalid-argument` for any other count; `internal` if the write fails.
* **Returns:** Nothing.

## cleanupLegacyGroupFields

* **Type:** Scheduled function (`firebase-functions/v2/scheduler`), runs daily at 04:00 UTC.
* **Firestore:** Runs the re-runnable `migrate-legacy-group-join-codes` and `migrate-legacy-group-call-schedules` sweeps over every Group, moving any remaining legacy root `joinCode` / `callSchedule` into `private/code` / `private/callSchedule` and deleting the root fields.
* **Why:** A public Group is listed for any signed-in reader, and a list query cannot exclude documents by missing field (rules are not filters). `firestore.rules` denies creating a Group with either legacy field and requires a write to remove them before a Group can be public; this sweep clears documents written before those rules.
* **Idempotency:** Both migrations skip Groups without the legacy fields, so a run after cleanup changes nothing.
* **Testing:** `functions/test/cleanup-legacy-group-fields.test.js` covers the sweep wiring; `functions/test/migrate-legacy-group-join-codes.test.js` and `functions/test/migrate-legacy-group-call-schedules.test.js` cover the migrations.

## sendCallCatchUps

* **Type:** Scheduled function (`firebase-functions/v2/scheduler`), runs every 15 minutes.
* **Firestore:** Queries Groups with `callRemindersEnabled == true` and a non-empty caller roster (`private/callSchedule`, legacy root fallback). For each member, uses their private profile `timeZone`, acts at 9am member-local time, and only when the roster has a caller for yesterday's member-local weekday. A member with no saved or valid `timeZone`, or whose profile cannot be read, is not invited, and is not counted in `skipped`. Skips members whose `groups/{gid}/progress/{yesterday}/entries/{uid}` or `groups/{gid}/read_log/{yesterday}/entries/{uid}` already exists, dates without a scheduled Reading, and disabled `users/{uid}/notificationPrefs/catchUpReminder` or missing FCM tokens.
* **Dedupe:** Writes `users/{uid}/catchUpReminders/{yesterday}` after a send so a member in several Groups gets one invitation per day.
* **Push:** Sends **A gentle invitation** (`Yesterday's reading is still waiting whenever you're ready to catch up.`) and `data: { type: 'catchUpReminder', groupId }`. Nobody else sees it.
* **Testing:** `functions/test/call-catch-ups.test.js` covers the 9am member-local window, call days, timezone conversion, missing or invalid timezones, preference opt-out, marked members, missing Reading/tokens, and cross-Group dedupe.

## awardConsistencyBadges

* **Type:** Firestore trigger (`onDocumentWritten`) on `users/{uid}/summary/data`.
* **Firestore:** Reads the Showing-up summary's cumulative `totalReadDays` and awards the consistency badges (`days_7`, `days_30`, `days_50`, `days_100`, `days_365`) each new total earns, under `users/{uid}/achievements/`. Showing up counts however the day was marked — with or without a Plan. Also mirrors the biggest newly earned badge into `groups/{g}/badges/{uid}` for each of the reader's groups and writes a `badge` notification document for the reader.
* **Idempotency:** Badges are created, not set — a re-run never re-awards one or moves its `dateUnlocked`.

## awardPlanFinishedBadge

* **Type:** Firestore trigger (`onDocumentWritten`) on `users/{uid}/plan_progress/{planId}`.
* **Firestore:** When the progress document's `completedDays` covers every day of the plan's schedule (`custom_plans/{planId}`), the reader earns the `plan_finished` badge, with the mirror and notification as above. If the plan definition cannot be read, nothing is awarded rather than guessing.
* **Idempotency:** As above.

## awardReadThroughBadges

* **Type:** Firestore trigger (`onDocumentCreated`) on `users/{uid}/read_throughs/{docId}`.
* **Firestore:** Recounts the reader's read-through ledger and awards any read-through badge (`first_ot`, `first_nt`, `first_bible`, `bible_5`, `bible_10`) the new total earns, under `users/{uid}/achievements/`. Also mirrors the biggest newly earned badge into `groups/{g}/badges/{uid}` for each of the reader's groups, the path co-members can read (ADR-0004).
* **Idempotency:** Badges are created, not set — a re-run never re-awards one or moves its `dateUnlocked`.

## awardFirstBookBadge

* **Type:** Firestore trigger (`onDocumentCreated`) on `users/{uid}/bible_books/{book}`.
* **Firestore:** The collection only ever holds completed books, so when it holds exactly one document the reader earns the `first_book` badge and their groups' badge mirrors update as above.

## migrate-legacy-user-fields (one-off script)

* **Type:** One-off, re-runnable Admin SDK script (`node functions/migrate-legacy-user-fields.js`), not a deployed trigger.
* **Firestore:** Pages through `users/*` and moves any legacy `email` / `fcmToken` fields into `users/{uid}/private/profile` (keeping newer private values when present), then deletes the root fields. Non-sensitive profile fields are left alone.
* **Idempotency:** Users without legacy fields are skipped, so a second run is a no-op.
* **After running:** Legacy read/write allowances in `firestore.rules` can be retired once every released client writes only to the private profile.

## migrate-legacy-group-call-schedules (one-off script)

* **Type:** One-off, re-runnable Admin SDK script (`node functions/migrate-legacy-group-call-schedules.js`), not a deployed trigger.
* **Firestore:** Pages through `groups/*`. For each Group still carrying a legacy root `callSchedule`, moves the weekday roster into `groups/{groupId}/private/callSchedule` when that document is absent, then deletes the root `callSchedule`. A current private roster wins; the stale root field is still removed. Empty legacy maps are deleted without creating a private document.
* **Idempotency:** Groups without a legacy root field are skipped, so a second run is a no-op.
* **After running:** Confirm no Group document retains a root `callSchedule`; non-member previews of Groups that had one resume once the field is gone.

## migrate-legacy-group-join-codes (one-off script)

* **Type:** One-off, re-runnable Admin SDK script (`node functions/migrate-legacy-group-join-codes.js`), not a deployed trigger.
* **Firestore:** Pages through `groups/*`. For each Group still carrying a legacy root `joinCode`, moves the code into `groups/{groupId}/private/code` and its `joinCodes/{code}` lookup when the private document is absent and the lookup does not already point at another Group, then deletes the root `joinCode`. A current private code wins; a conflicting lookup is left untouched and only the stale root field is removed.
* **Idempotency:** Groups without a legacy root field are skipped, so a second run is a no-op.
* **After running:** Confirm no Group document retains a root `joinCode`; non-member previews of Groups that had one resume once the field is gone.

## delete-orphaned-user-data (one-off script)

* **Type:** One-off, re-runnable Admin SDK script, not a deployed trigger. Run it after the `uid` indexes have finished building.
* **Purpose:** Finds data of accounts that no longer exist in Firebase Auth and removes it with the `cleanupDeletedUser` code. It also stores the missing `uid` on Amens of existing accounts, which apps released before December 2026 did not write, so that deleting those accounts later finds them.
* **Usage:** From the repository root, with a service account that can read Firebase Auth and write Firestore. The dry run changes nothing and prints counts only; the second command must repeat the count it printed.

  ```
  export GOOGLE_APPLICATION_CREDENTIALS=<service-account.json>
  npm ci --prefix functions
  node functions/delete-orphaned-user-data.js
  node functions/delete-orphaned-user-data.js --apply=<count>
  ```

* **Safety:** Guests are Auth accounts and are kept. Only an explicit "not found" from Auth, asked twice, counts as deleted; a failed lookup stops the run. It also stops when Auth knows none of the accounts, when the count differs from `--apply`, or when only one of the two emulator variables is set.
* **Idempotency:** A second run finds nothing left.
* **Testing:** `functions/test/delete-orphaned-user-data.test.js`.

## ownerReadingDays

* **Type:** HTTPS request (`onRequest`, `us-central1`, `maxInstances: 2`). The logic is in `functions/owner-reading-days.js`; the exported function is in `functions/index.js`.
* **Input:** `GET` only, with `Authorization: Bearer <OWNER_READING_TOKEN>` and query parameters `from` and `to` (`YYYY-MM-DD`, both included, at most 400 days). Any other query parameter is refused with `400`. `POST` and other methods answer `405`.
* **Authorization:** The account is always `process.env.ADMIN_UID`; a query parameter cannot select another reader. Missing configuration (`ADMIN_UID` unset, or `OWNER_READING_TOKEN` unset or shorter than 32 characters) answers `503` before anything is read. A missing, wrong or extended bearer token answers `401`. Tokens are compared as SHA-256 digests in constant time.
* **Firestore:** Reads `users/{ADMIN_UID}/reading/*` and the `entries` collection group where `uid == ADMIN_UID` and `dateId` is in the range. Days with `read: true` are returned oldest first. A day missing from the owner's own records, or without `readAt`, takes the earliest timestamp from the owner's Group entries; entries with `read: false` are skipped, and a day whose own record says `read: false` stays out.
* **Returns:** `{ days: [{ date, marked_at }] }` only. `marked_at` is a UTC ISO time, or `null` when unknown. No Group ids or names, reflections, chapters, names or account ids. Logs record no dates or ids.
* **Configuration:** `ADMIN_UID` and `OWNER_READING_TOKEN` environment variables, written to `functions/.env` by the deploy workflow. See [OWNER_READING_TOKEN](#owner_reading_token).
* **Testing:** `functions/test/owner-reading-days.test.js` covers owner-only output, the `uid` parameter, bearer checks, configuration `503`s, Group-entry fallback, unmarked days, response content and input validation.

## backfill-achievements (one-off script)

* **Type:** One-off, re-runnable script (`node functions/backfill-achievements.js`), not a deployed trigger.
* **Firestore:** For every reader holding history in `read_throughs`, `bible_books`, `plan_progress` or `summary`, re-derives each badge family from the same sources the triggers use and awards what is missing — silently: no notification documents and no FCM push, since these are milestones earned long ago. The unlock stamp is the backfill run's date; where a crossing date cannot be recovered from the ledger, no past date is invented.
* **Idempotency:** As the triggers — a second run re-derives the same earned set, finds every badge held, and writes nothing.
* **Verification:** `functions/verify-backfill-emulator.js` seeds fixtures into the Firestore emulator, runs the pass twice, and asserts derivation, stamps, mirror and no-op idempotency.


### Related Collections and Config

* `notificationPrefs` – subcollection under each user controlling notification opt‑ins.
* `ADMIN_UID` – environment variable pointing to the admin user who receives signup alerts.
* `OWNER_READING_TOKEN` – bearer token for `ownerReadingDays`, at least 32 characters.



## Deployment

Pushes to `main` that change `functions/**` deploy automatically through [`firebase-functions-deploy.yml`](../.github/workflows/firebase-functions-deploy.yml), which runs the tests first. It can also be run by hand from the Actions tab (`main` only). Manual fallback, from the repository root:

```
firebase deploy --only functions --project <id>
```

The workflow never passes `--force`, so it fails if a live function no longer exists in the source. Check `firebase functions:list --project <id>`, then remove the old one with `firebase functions:delete <name> --region <region>`. It also fails after deploying if Artifact Registry has no cleanup policy; set one once with `firebase functions:artifacts:setpolicy`.

### ADMIN_UID

Set it as a GitHub Actions repository variable named `ADMIN_UID` (or a secret of the same name, to keep it out of the step log). The workflow writes it to `functions/.env`. Once a `.env` file is used, environment variables set on a live function but missing from that file are removed. Without the GitHub value, no file is written and live values are kept, but a newly created function gets none, so set it before deploying `sendGuestSignupAlerts` for the first time. To find the value, open Firebase console → Authentication → Users and copy the User UID of the account signed in on your phone. For a manual deploy, put `ADMIN_UID=<uid>` in `functions/.env` (git-ignored).

### OWNER_READING_TOKEN

Set it as a GitHub Actions secret named `OWNER_READING_TOKEN`, 32 or more random characters (letters, digits, `_` and `-`). The deploy workflow masks it and writes it beside `ADMIN_UID` in `functions/.env`. If the secret is missing, the workflow warns and still deploys, keeping `ADMIN_UID`; `ownerReadingDays` then answers `503` until the secret is set and the function is deployed again. For a manual deploy, add `OWNER_READING_TOKEN=<token>` to `functions/.env` (git-ignored).

### Deploy service account

The workflow signs in through Workload Identity Federation as the `GCP_SERVICE_ACCOUNT` repository variable. That account needs:

* On the project: Cloud Functions Admin, Cloud Run Admin, Cloud Scheduler Admin, Service Usage Admin, Artifact Registry Reader and Firebase Viewer.
* Service Account User on `<id>@appspot.gserviceaccount.com` (1st gen functions) and `<project-number>-compute@developer.gserviceaccount.com` (2nd gen functions).
