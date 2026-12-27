# Reading Groups

Reading groups allow multiple users to follow a shared Bible plan. The data is stored under the `groups` collection in Firestore.

## Creating and Joining

Users can create a group from the app. All groups are visible and listed on the Groups page. Opening a group shows a **Join Group** button on the detail page. Selecting this button sends a join request that the group owner or an admin must approve before membership is granted.

## Collections

- `groups/{groupId}` – group document containing fields:
  - `name`: display name of the group
  - `ownerUid`: UID of the user who created the group
  - `callRemindersEnabled`: whether the Group's caller roster has any assigned weekday, used by the scheduled reminder function to find Groups that need it. A legacy `callSchedule` field may still be present until migration moves it to `private/callSchedule`.
- `groups/{groupId}/private/callSchedule` – member-only weekday caller roster (`'1'`..`'7'` → `{time: 'HH:MM', callerUid}`). Members may read it; only owners/admins may write it.
- `groups/{groupId}/members/{uid}` – membership documents for each user; `callerCheckIn` is the member's own agreement to let the Group's caller mark their Reading after a call (default off)
- `groups/{groupId}/schedule/{date}` – daily schedule entries storing a list of chapter references for the given date
- `groups/{groupId}/progress/{date}/entries/{uid}` – per-group completion state for a given date, with optional `items/{index}` for per‑chapter checks and a `count` field reflecting checked items that day. Presence of an `entries/{uid}` document indicates the member has completed that group's assignment for the date. This is independent from the global daily read log under `read_logs/`.
- `groups/{groupId}/progressSummary/data/entries/{uid}` – cached per‑member aggregate for the group, with `completed` storing the total number of checked chapters across all dates. This is updated on each check/uncheck and used for fast overall progress.

## Call check-in

After a Group's call, the day's caller sees an attendance picker on the Today caller card listing only the other members who set `callerCheckIn` on their own membership document (`lib/widgets/caller_today_card.dart`). The caller selects who was on the call and marks today's Reading for them in one step through the `markCallAttendees` callable.

Because a member agreed beforehand, the caller's check-in is that member's own marking: the Cloud Function writes their Group Reading progress and summary, `read_log` entries across their Groups, `users/{uid}/reading/{date}` with the streak summary, and Coverage (current laps, detected Read-Throughs, and Milestones). Members already marked that day are skipped so a retry is idempotent. A member can undo a check-in by unmarking their Reading through the normal toggle. The app never shows or posts a count of who read or missed.

The next morning, `sendCallCatchUps` sends one private invitation to each member of a Group with a caller roster whose previous day's Reading is still unmarked (`docs/functions.md`), honoring the `catchUpReminder` preference.

Each schedule document stores its date (usually in `YYYY-MM-DD` format) and an array of chapter strings.

## Security Rules

Firestore security rules restrict modifications to group data:

- Only the user whose UID matches `ownerUid` may write to group metadata or the `schedule` subcollection.
- Members may read group details, member lists, schedules, and `private/callSchedule` but cannot modify schedules or another member's roster; only owners/admins may write `private/callSchedule`. Non-members cannot read a group document that still carries a legacy root `joinCode` or `callSchedule`.
- Membership documents are read-only to members; only owners can add or remove members. Only the member themselves may change their own `callerCheckIn` agreement; owner/admin roster edits cannot change another member's agreement.
- Group progress is member-scoped: members can create or delete their own `progress/{date}/entries/{uid}` documents; other users cannot write on their behalf. Cross-member writes for Call check-in happen only in the trusted `markCallAttendees` Cloud Function after verifying today's caller and each member's agreement.

## Separation from Daily Read Log

The group completion checkboxes on the Group Details page now store state under `groups/{groupId}/progress/...` and do not write to the global feed at `read_logs/{date}/entries/{uid}`. The global daily log and the Home page streak are still based on `users/{uid}/reading/{date}` and `read_logs/` and are unaffected by toggling group-specific completion.

## UI

The app includes a `GroupsPage` listing all available groups (`lib/pages/groups_page.dart`). Selecting a group opens a `GroupDetailPage` (`lib/pages/group_detail_page.dart`) showing the member list and reading schedule. Any user can view a group's details and submit a join request, while group owners can add or edit schedule entries from this page.

## Scheduling readings

Group owners (and any admins a group may have) are responsible for keeping the shared schedule stocked. While in edit mode on the Group Details page they can open a specific day, type the chapter references that should be read, and save the entry. The book-name parser used throughout the app is available in this flow, so owners can type references like “Jn 3” or “Psalm 23” and the UI will normalize them before storing the schedule entry.

Because there is no longer an automatic generator, owners add each day’s chapters and assign dates manually. When plans change or a group wants to restart a reading sequence, the owner reschedules it.

### Reschedule

The owner can re-date the whole plan with **Reschedule** (Stretch it out, Keep the finish, Set chapters a day, or Begin again). Chapters already read stay marked for every member and move with their chapters to the new dates, including for Begin again. Moving marks never changes which days a member showed up on: the days they read on still count, and the new dates do not until the member ticks them.

The `remapGroupProgress` Cloud Function does all of it (`docs/functions.md`). The app never writes the new schedule itself: marks are positions in a day's chapters, and only the server may move other members' marks. If the function cannot be reached or refuses, the plan stays as it was and the owner is asked to try again.

## Manual QA

To confirm optimistic updates for group chapter toggles remain visible until Firestore reports the change:

1. Open a group that has a schedule with multiple chapters and join as a member.
2. Toggle one chapter to mark it complete and watch the chip stay selected while the request is in flight.
3. Inspect the Firestore emulator/console and wait for the corresponding `items/{index}` document to appear; the UI should clear the pending override immediately after the snapshot updates.
4. Repeat with a bulk “Mark all done” toggle to ensure the read switch and all chapter chips remain active until the server responds, then settle without flicker once the remote state matches.
