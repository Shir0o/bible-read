# Experiment switches

Each experiment ships behind one remote switch so it can be turned on and off
without a new app release. Switches live in Firestore under
`experiments/{experimentId}`.

## Switch document

| Field | Type | Meaning |
| --- | --- | --- |
| `enabled` | boolean | Only a strict `true` turns the experiment on. Missing or any other value is off. |
| `startDate` | string `YYYY-MM-DD` | First day the experiment runs, so results can be compared with the baseline. |
| `endDate` | string `YYYY-MM-DD` or `null` | Last day the experiment runs. Leave unset/`null` while it is running. |

"One switch per experiment" means one document per experiment, controlling
that experiment for every reader. There is no per-reader targeting or A/B
bucketing.

## Safe default

Every switch is **off** unless the document exists with `enabled: true`.
Reading a switch never blocks or throws:

- Client: `ExperimentService.fetch(id)` returns an off `Experiment` when the
  document is missing, `enabled` is not strictly `true`, the read fails,
  times out (2 seconds), or the device is offline.
- Cloud Functions: `fetchExperiment(db, id)` returns an off switch with
  `startDate`/`endDate` when the document is missing or the read fails.

Because all reads go through Firestore's disk cache when available, an
unreadable switch — for example offline with no cached copy — resolves off.
The dates are carried on the model/helper for measurement alongside the
reading, but they do not gate the switch: `enabled` is the only on/off input.

## Turning a switch on or off without a release

Switches are toggled by the maintainer in the Firebase console (Firestore →
`experiments` → document → edit `enabled`), or with the Admin SDK. Firestore
rules allow any authenticated reader to read switches (guest readers count)
and deny every client write, including from admin-claim clients, so the app
cannot change them.

To verify a test experiment end to end, create `experiments/test_experiment`
with `enabled: true, startDate: "YYYY-MM-DD", endDate: null`, confirm code
gated by `isEnabled('test_experiment')` turns on, then set `enabled: false`
and confirm it turns off — no store release required. The automated tests
exercise this toggle in Dart (`ExperimentService`) and Cloud Functions
(`experiment-switches`).

## Measuring results

Weekly totals for comparing an experiment with the baseline come from
`metrics/usage_baseline`, computed by `computeUsageBaseline` from existing
reading records plus daily app opens. See `docs/usage-baseline.md` for every
metric, the two-week readiness gate, opt-out, and how the experiment routine
reads the summary. Real numbers never belong in this public repository.

## Adding a new experiment

1. Create `experiments/{experimentId}` in the Firebase console with
   `enabled: false`, today's `startDate`, and no `endDate`.
2. Gate the change on the client with
   `ExperimentService(firestore: ...).isEnabled('{experimentId}')`, or in a
   Cloud Function with `isExperimentEnabled(db, '{experimentId}')`.
3. Keep the default off, and record the start date before turning the switch on.
4. When the experiment stops, set `endDate` and turn `enabled` to `false` in the
   same edit so the measured window is preserved.

## Removing a dropped experiment

Once an experiment is dropped, remove the feature code and its tests, remove
its switch document from Firestore, and drop its entry from any register kept
for measurement. The shared `experiments` rule and helpers stay for future
experiments.
