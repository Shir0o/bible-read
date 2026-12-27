# Store privacy form updates for usage measurement

The usage baseline adds one first-party data collection: a daily app-open
marker plus aggregate totals derived from reading records. The privacy policy
at `docs/privacy/index.html` is updated in the same change. The store console
forms below are manual owner steps and must be updated before the release that
ships app-open recording.

## Google Play Console — Data safety

Add or update the following answer. Do **not** remove the existing answers for
account, reading, or diagnostic data.

- **Data type:** App activity → App interactions
- **Collected:** Yes
- **Shared:** No
- **Optional:** Yes — readers can turn it off in Settings → App settings →
  Share usage totals, and opting out excludes them from all usage totals.
- **Purposes:** Analytics; App functionality
- **Encrypted in transit:** Yes (Firebase/Firestore)
- **Deletion:** Readers can delete their account and data in-app (Settings →
  Account → Delete account) and via
  `https://shir0o.github.io/bible-read/delete-account/index.html`.

## Apple App Store Connect — App Privacy

Add or update the following answer. Keep the existing data types intact.

- **Data type:** Usage Data → Product Interaction
- **Collected:** Yes
- **Linked to the user:** Yes (associated with the reader's account ID)
- **Used for tracking:** No
- **Purposes:** Analytics
- **Note:** Readers can opt out in Settings → App settings → Share usage
  totals; the privacy policy explains the opt-out and that only aggregate
  totals are reported.

## Before submitting the release

- [ ] Publish the updated privacy policy (`docs/privacy/index.html`).
- [ ] Update the Google Play Data safety form as above.
- [ ] Update the App Store Connect App Privacy answers as above.
- [ ] Confirm the in-app opt-out is visible and persists.
