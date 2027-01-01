# Library audit (prompt 03)

## Library audit

| Library | Where used | Why | Duplicate? | Decision | Risk |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `material_ui` | App-wide UI imports | Project's Material export | No | Keep | — |
| `flutter_localizations`, `intl` | l10n, numbers/dates | Arabic/English UI | No | Keep | — |
| `cached_network_image` | `app_network_image.dart`, `hero_carousel.dart` | Image cache | Overlaps with custom image widget but the widget depends on it | Keep | Replacing touches every cover |
| `dio` | Sources and network layer | HTTP with timeouts/cancel | No | Keep | — |
| `flex_color_scheme` | Theme setup | Material 3 schemes | No | Keep | — |
| `flutter_animate` | 4 screens (stats, downloads, verification, latest) | Shake/fade animations | Overlaps with implicit animations in a few places | Keep for now | Removing needs per-screen replacement |
| `skeletonizer` | Cards skeleton, leaderboard, game | Loading skeletons | No | Keep | — |
| `fl_chart` | Watch stats, admin overview | Charts | No | Keep | — |
| `flutter_riverpod` | State management | Project standard | No | Keep | — |
| `go_router` | Routing and redirects | Project standard | No | Keep | — |
| `html` | Source extractors | HTML parsing | No | Keep | — |
| `infinite_scroll_pagination` | Explore, latest | Paged lists | No | Keep | — |
| `phosphor_icons` | `AppIcons` via `fontPackage: 'phosphor_icons'` | Icon font asset (no Dart import needed) | No | Keep | Removing breaks every icon |
| `shared_preferences` | Session and settings | Key-value storage | No | Keep | — |
| `crypto` | IDs, hashes, ranking fingerprints | Hashing | No | Keep | — |
| `smooth_page_indicator` | Setup screen only | Page dots | Used in one screen | Keep (tiny) | Replacing risks setup layout |
| `hive_ce`, `hive_ce_flutter` | Local stores | Library/progress/stats boxes | No | Keep | Keys are frozen |
| `share_plus` | Share sheets | Sharing | No | Keep | — |
| `avatar_glow` | Voice search sheet, anime details | Pulsing glow | Overlaps with `flutter_animate` but used in two screens | Keep | Replacing changes look |
| `speech_to_text` | Voice search | Speech input | No | Keep | — |
| `media_kit`, `media_kit_video`, `media_kit_libs_video` | Player and native libs | Video playback | `libs_video` has no Dart import but supplies native libraries at runtime | Keep | Player is out of scope |
| `screen_brightness`, `volume_controller`, `wakelock_plus`, `floating`, `audio_session` | Player | Playback controls | No | Keep | Player is out of scope |
| `flutter_local_notifications`, `workmanager` | Notifications and background jobs | Local notifications and periodic checks | No | Keep | Names/channels frozen |
| `package_info_plus` | Updates, footer, auth controller | App version | No | Keep | — |
| `image_picker`, `image_cropper`, `flutter_image_compress` | Profile and post images | Picking/cropping/compressing | Each has a distinct job | Keep | — |
| `url_launcher` | Updates, mail, help | Open links/mail | No | Keep | — |
| `path_provider`, `connectivity_plus`, `disk_space_plus` | Storage paths, network status, free space | Device services | No | Keep | — |
| `carousel_slider` | `hero_carousel.dart` only | Hero carousel | Used in one widget | Keep | Replacing with PageView is a UI change, outside this review |
| `smooth_sheets` | `app_sheet.dart` | All app sheets/dialogs use `ModalSheetRoute` | No | Keep | Replacing changes every popup |
| `firebase_core`, `firebase_auth`, `cloud_firestore`, `google_sign_in`, `firebase_crashlytics` | Backend | Auth, data, crash reports | No | Keep | Firebase out of scope |
| `flutter_native_splash`, `flutter_launcher_icons` | Dev config | Splash and launcher icons | No | Keep | — |
| `fake_cloud_firestore` (dev) | Sync tests | Fake Firestore | No | Keep | — |
| `flutter_lints` (dev) | Analysis | Lints | No | Keep | — |

No library is unused at runtime. No package was removed in this review, and no
version was upgraded. `wolt_modal_sheet` was already absent from `pubspec.yaml`.

## Work stopped / not done

The session ended after the baseline and the library audit. Remaining work is
listed in the final report: no code moves, no splits of the large files, no
duplicate-code extraction, and no `DiagnosticsLog` removal.
