# Design review inventory (prompt 04)

## Current state (before any visual change)

- `tools/check_design_tokens.py` passed before the review: no raw colours,
  inline `TextStyle`, hardcoded font family, direct icon package or Material
  `Icons.*` in scanned UI code.
- The scan now also covers `lib/core/updates` and `lib/core/navigation`, and
  rejects direct `showModalBottomSheet`, `showGeneralDialog`, `showDialog(` and
  `showMenu(` outside `lib/core/widgets/app_sheet.dart`. The player folder is
  excluded as before (fixed media colours over video).
- `tools/check_toast_usage.py` passes: all toasts use `AppToast`.
- `test/popup_contract_test.dart` already covers: one popup at a time,
  nested popup opens at once, no overflow on small/large-font/landscape/tablet,
  page still visible dimmed behind a popup, and no raw/opaque popup route in
  `lib/`.
- `test/design_system_test.dart` covers `AppButton`, `AppTextField`,
  `AppFilterChip`, `AppToast` and design tokens.
- No golden test exists yet.

## Popup inventory

All user-facing sheets, dialogs and menus go through `AppSheets` (about 68
call sites). Main entries:

| Area | Popup | Kind |
| :--- | :--- | :--- |
| Auth | Email verification change-email, birthday picker, country picker, completion draft, account deletion password | `AppSheets.raw` / `AppSheets.dialog` |
| Game | Shop item details, task details, ledger, badge closet, task completion | `AppSheets.show` / `AppSheets.centered` |
| Admin | Report reply, canned replies, status confirm, user detail actions | `AppSheets.show` / `AppSheets.dialog` |
| Public profile / leaderboard | User report form, leaderboard long-press options | `AppSheets.show` / `AppSheets.raw` |
| Devices | Devices sheet | `AppSheets.show` |
| Downloads | Download options | `AppSheets.raw` |
| Player | Server panel (side panel over video) | `showGeneralDialog` inside `lib/features/player/` (kept: player is excluded and this is a side panel, not a sheet; flagged for prompt 05) |
| Updates | Release log | moved from `showModalBottomSheet` to `AppSheets.show` |

## Hardcoded design values still present (not fixed in this session)

Counted in scanned UI (`lib/features`, `lib/core/widgets`, excluding player
and data layers):

| Kind | Hits |
| :--- | ---: |
| `Duration(...)` literals | 92 |
| `BorderRadius.circular(...)` | 45 |
| raw icon `size:` numbers | 207 |
| raw `EdgeInsets` numbers | 38 |
| toast/snackbar direct calls | 0 |

These need a separate pass: first add missing tokens (icon sizes, motion
durations, small radii/spacings), then replace screen by screen while running
the design guard.

## What this session changed

1. `whats_new_screen.dart`: release history now opens with `AppSheets.show`
   (title, drag handle, close, dim background, scrolling) instead of
   `showModalBottomSheet`.
2. `app_transitions.dart`: `Colors.black` replaced by `AppColors.mediaScrim`.
3. `tools/check_design_tokens.py`: extended to cover `core/updates` and
   `core/navigation`, and to fail on direct popup APIs outside `app_sheet.dart`.

## Not done

- Replacing the remaining hardcoded durations, icon sizes, radii and paddings.
- Unifying duplicated components and deleting local copies.
- Golden tests for light/dark and Arabic/English.
- Badge/icon drawings audit and toast queue review (already covered partly by
  existing tests).
- Player side panel migration to `AppSheets` (needs a dedicated side-panel
  surface; kept unchanged to avoid breaking playback UI).
