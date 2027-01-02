# Website check

Opens the real website in a browser against local Firebase emulators. Accounts
and data are made up, and requests to anything but the emulator are stopped.

Needs Flutter, Node 20+ and Java 21. From the repository root:

    flutter build web --no-web-resources-cdn -t e2e/main_web.dart
    cd e2e
    npm ci
    npx playwright install chromium
    npx firebase emulators:exec --only auth,firestore,hosting --project demo-bible-read "npx playwright test"

Run one test file or project with `npx playwright test --project=desktop`.
