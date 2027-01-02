# Integration Tests

This directory contains end-to-end tests that run on a real device or emulator.

## Core check

CI runs `core_features_test.dart` on an Android emulator (`.github/workflows/core-check.yml`):

`flutter test --no-pub -d emulator-5554 integration_test/core_features_test.dart`

It uses stand-ins for the account, Google sign-in and the database (`integration_test/core/support.dart`): no live Firebase project and no real reader's data. One entry file holds the whole check; the tests for each area live in `integration_test/core/`.

## Other tests

The remaining files in this directory are older tests that no workflow runs. When run by hand, they can reach the configured Firebase project. Ensure you are using a test project or Firebase Emulators to avoid affecting production data.
