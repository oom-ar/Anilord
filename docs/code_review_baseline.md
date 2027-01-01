# Code review baseline (prompt 03)

Recorded before any change of this review.

| Measure | Value |
| :--- | :--- |
| `lib` Dart files | 350 |
| `lib` total lines | 125,677 |
| `flutter analyze` warnings/errors | 0 issues |
| `flutter test` | 863 passed, 1 skipped (baseline run 4m15s) |
| Release APK sizes (v0.9.0) | arm64-v8a 43.5 MB, armeabi-v7a 41.5 MB, universal 93.5 MB |
| Largest files | `player_screen.dart` 4,791; `download_service.dart` 3,229; `sync_service.dart` 2,901; `profile_screen.dart` 2,808; `anime_details_screen.dart` 2,385; `admin_screen.dart` 1,860; `game_screen.dart` 2,045; `firebase_auth_repository.dart` 1,708 |

Guard scripts (`tools/check_firebase_gate.py`, `check_design_tokens.py`,
`check_toast_usage.py`, `check_removed_source.py`, `check_android_splash.py`)
pass in CI (`Build Anilord APKs`).
