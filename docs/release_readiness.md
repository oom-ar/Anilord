# Release readiness checklist

Status is based on the code in this repository and the CI test run for this
branch. Anything marked «not ready» or «needs a real device» could not be
proven without the Firebase project, signing secrets or a physical device.

## Ready in code

| Item | Status | Reason |
|---|---|---|
| New install boot / splash / auth redirect | Ready | Cold-start gate tests and router redirect tests cover the flow. |
| Email registration and profile completion | Ready | Progressive screen test and the new completion sheet test cover the email path. |
| Google registration and profile completion | Ready | The consent guard now blocks only an unticked box; new widget test presses «Finish» after ticking it. |
| Sign-in and sign-out | Ready | Auth controller tests cover session scope, purge and sign-out order. |
| Verification screen | Ready | Real send status, one automatic resend when unsent, and no double `context.go` after verification. |
| Account deletion (local + Auth + cloud) | Ready | Deletion tests cover pending marker, cleanup and session end. |
| Sync of library, progress, stats, settings, search, coins/game | Ready | Existing two-device, quota, new-device and change-only tests; rules enforce wallet/claim writes. |
| Upgrade from the previous version | Ready (data) | Stored Hive/Preferences keys and Firestore document shapes were not changed. |
| No secrets or diagnostic files committed | Ready | Only source, rules, tests and docs are tracked; keystore and key.properties are ignored. |
| No technical messages to users | Ready | Failures go through localized messages; diagnostics markers stay in the hidden diagnostics page. |
| Privacy policy and terms coverage | Ready | `legal_content.dart` covers public page, leaderboard, reports and admin actions. |

## Needs the real project / device

| Item | Status | Reason |
|---|---|---|
| Google Sign-In on Android | Needs a real device | Requires the release keystore SHA-1 registered in Firebase and Play Services. |
| Verification email delivery | Needs the real project | Send result depends on the Firebase Auth email template and the live network. |
| Game catalog on Firebase | Needs the deploy | `tools/upload_game_catalog.mjs` must be run (and re-run weekly) so claims pass the rules check against `gameCatalog/{tasks,shop,config}`. |
| Crashlytics crash check (verification exit) | Needs Crashlytics | The reported exit was reproduced from code as a double navigation (`state` redirect + `context.go`); the fix removes it, but the live Crashlytics console was not read here. |
| Sync with two physical devices | Needs two devices | Merging is covered by simulation tests; real offline/online timing still needs a manual pass. |
| Firestore rules and index deploy | Needs CI / deploy | Rules tests run in CI; the deploy workflow needs the production credentials. |
| Visual check of consistency (light/dark, ar/en, phone/tablet) | Partly verified | Widget tests cover small sizes and large text for the new dialog; full visual review was not done. |
