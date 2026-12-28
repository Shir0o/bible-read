# Reading Groups

Reading groups allow multiple users to follow a shared Bible plan. The data is stored under the `groups` collection in Firestore.

## Creating and Joining

Users can create a group from the app. A new group is private until its owner turns on **Public Group** in the group settings. Nobody approves a join. A reader joins in one of three ways:

- **From the list.** Public groups are listed on the empty Circle page; tapping one joins it.
- **With its join code**, typed on the **Enter a code** page or opened from an invite link (`docs/f/index.html` → `bibleread://group#code=…`). Holding the group's current code is enough, private groups included. The page first shows the group's name and size. Regenerating the code stops the old one; a deleted or archived group cannot be joined by code. When a member of a private group is removed, the dialog offers to change the code too, ticked by default, so they cannot rejoin with it; codes and links already shared then stop working as well. Removals from app versions up to 1.51.0 leave the code as it is.
- **With an invitation** at `invites/{uid}`. No current screen sends one.

The app sends the code as `joinCode` on the new membership, because that is where the security rules can compare it with `private/code`. It stays there: the two documents have the same readers. App versions up to 1.48.0 do not send it, so they can join public groups only.

Joining and leaving write the membership and step `memberCount` by one in the same batch; the rules refuse a reader's write that does only one of the two. A group without a `memberCount`, or one already at zero, is joined or left without the step it cannot take. Leaving also deletes the reader's own progress, progress summary and feed entries in the group. These are looked up before leaving, since only members may read them, and deleted afterwards. The owner cannot leave from the app; they transfer the group or delete it.

## Collections

- `groups/{groupId}` – group document containing fields:
  - `name`: display name of the group
  - `ownerUid`: UID of the user who created the group
  - `memberCount`: number of members, shown in lists and previews
  - `isPublic`: whether the group is listed for anyone to join
  - `callRemindersEnabled`: whether the Group's caller roster has any assigned weekday, used by the scheduled reminder function to find Groups that need it. A legacy `callSchedule` field may still be present on a private Group until cleanup moves it to `private/callSchedule`; a public Group never keeps a legacy `joinCode` or `callSchedule` (see Security Rules).
- `groups/{groupId}/private/callSchedule` – member-only weekday caller roster (`'1'`..`'7'` → `{time: 'HH:MM', callerUid}`). Members may read it; only owners/admins may write it.
- `groups/{groupId}/members/{uid}` – membership documents for each user; `callerCheckIn` is the member's own agreement to let the Group's caller mark their Reading after a call (default off); `joinCode` is the code the member joined with, if any
- `groups/{groupId}/schedule/{date}` – daily schedule entries storing a list of chapter references for the given date
- `groups/{groupId}/progress/{date}/entries/{uid}` – per-group completion state for a given date, with optional `items/{index}` for per‑chapter checks and a `count` field reflecting checked items that day. Presence of an `entries/{uid}` document indicates the member has completed that group's assignment for the date. This is independent from the global daily read log under `read_logs/`.
- `groups/{groupId}/progressSummary/data/entries/{uid}` – cached per‑member aggregate for the group, with `completed` storing the total number of checked chapters across all dates. This is updated on each check/uncheck and used for fast overall progress.

## Call check-in

After a Group's call, the day's caller sees an attendance picker on the Today caller card listing only the other members who set `callerCheckIn` on their own membership document (`lib/widgets/caller_today_card.dart`). The caller selects who was on the call and marks today's Reading for them in one step through the `markCallAttendees` callable.

Because a member agreed beforehand, the caller's check-in is that member's own marking: the Cloud Function writes their Group Reading progress and summary, `read_log` entries across their Groups, `users/{uid}/reading/{date}` with the streak summary, and Coverage (current laps, detected Read-Throughs, and Milestones). Members already marked that day are skipped so a retry is idempotent. A member can undo a check-in by unmarking their Reading through the normal toggle. The app never shows or posts a count of who read or missed.

The morning after a weekday with a caller on the roster, `sendCallCatchUps` sends one private invitation to each member whose Reading for that day is still unmarked and who has a saved time zone (`docs/functions.md`), honoring the `catchUpReminder` preference.

Each schedule document stores its date (usually in `YYYY-MM-DD` format) and an array of chapter strings.

## Security Rules

Firestore security rules restrict modifications to group data:

- Only the user whose UID matches `ownerUid`, or an admin, may write to group metadata or the `schedule` subcollection. A reader joining or leaving may step `memberCount` by one, and nothing else.
- Members may read group details, member lists, schedules, and `private/callSchedule` but cannot modify schedules or another member's roster; only owners/admins may write `private/callSchedule`. Non-members cannot read a group document that still carries a legacy root `joinCode` or `callSchedule`. A new Group cannot be created with either legacy field, and a public Group cannot be updated while retaining either one: turning a Group public or changing it must remove them in the same write. The daily `cleanupLegacyGroupFields` sweep clears any remaining root fields from older documents.
- A reader may create their own membership, as a plain member, when the group is public or they hold an invitation or its current join code, and may delete their own. Owners and admins may remove others. Only the member themselves may change their own `callerCheckIn` agreement; owner/admin roster edits cannot change another member's agreement.
- Group progress is member-scoped: members can create or delete their own `progress/{date}/entries/{uid}` documents; other users cannot write on their behalf. Cross-member writes for Call check-in happen only in the trusted `markCallAttendees` Cloud Function after verifying today's caller and each member's agreement.

## Separation from Daily Read Log

The group completion checkboxes on the Group Details page now store state under `groups/{groupId}/progress/...` and do not write to the global feed at `read_logs/{date}/entries/{uid}`. The global daily log and the Home page streak are still based on `users/{uid}/reading/{date}` and `read_logs/` and are unaffected by toggling group-specific completion.

## UI

Public groups are listed from the empty Circle page (`lib/widgets/community/empty_group_state.dart`), which also opens `JoinByCodePage` (`lib/pages/join_by_code_page.dart`). Members see the roster on `GroupMembersPage` (`lib/pages/group_members_page.dart`), where the owner removes members or transfers the group. `EditGroupPage` (`lib/pages/edit_group_page.dart`) holds the group settings and **Leave group**.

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
