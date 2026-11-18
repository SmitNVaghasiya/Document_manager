# CLAUDE.md — DocVault

Flutter app (Android first): keep a family's documents organised, reminded and backed up. Everything lives in a
**plain folder on the phone** (`DocVault/`) plus one manifest `docvault.json`, so the user can copy the folder to back up
or move phones. No account, no server.

## Where things are
| Path | What |
|---|---|
| `frontend/` | The app (package `document_manager`, applicationId `com.smitv.docvault`) |
| `STATUS.md` | **Start here:** what works, what's untested on the phone, known risks |
| `PRODUCT.md` | Users, purpose, design principles |
| `docs/tasks/PROGRESS.md` | Session log: what was done, **decisions**, what's next. Add an entry every session. |
| `docs/tasks/REMINDERS.md` | Open decisions, risks, planned-but-not-built, before-Play checklist |
| `docs/planning/` | Original roadmap (v1–v5) + SQLite schema. **Reference only**: the app uses JSON, not SQLite. |
| `docs/ideas/` | Owner's original feature list (handwritten pages + transcriptions) |
| `docs/design/DocVault App Screens_V3.html` | V3 screen designs the UI follows |
| `docs/testing/` | V1 functionality list + test-case specs |

## Code map (`frontend/lib/`)
| File | Role |
|---|---|
| `main.dart` | App root, theme, lock gate (app lock on start / after 30 s in background) |
| `providers/document_provider.dart` | `DocumentProvider` — **single source of truth**: docs, groups, profiles, search, sort, pins, expiry, history, backup/restore, folder sync. Screens mutate models then call `save()`. |
| `services/storage_service.dart` | `VaultData` (what's in `docvault.json`) + vault folder read/write (atomic temp-then-rename) |
| `services/file_service.dart` | Pickers, PDF tools, image compress, share, save copy, export. Stateless. |
| `services/notification_service.dart` | Expiry reminders (cancel all + reschedule on every save) |
| `services/auth_service.dart` | Biometric / device-PIN prompt for app and profile locks |
| `models/` | `Doc`, `Group`, `Profile`, `CategoryStyle` |
| `screens/shell.dart` | Bottom nav (Home · Library · Reminders · More) + centre "+" upload |
| `screens/*` | One file per page: home, library, reminders, more, search, upload (sheet), document view, viewer, group detail, family, profile edit, storage, restore, tools (PDF), welcome |
| `widgets/ui.dart` | **Shared building blocks** (`Tile`, `CircleBtn`, `PillButton`, `ChoicePill`, `SwitchRow`, `EmptyState`…) with the design values |
| `widgets/custom_app_bar.dart` | `TopBar`, `AppPage` |
| `widgets/document_tile.dart` · `group_tile.dart` | Doc rows, pinned cards, group rows |
| `utils/theme.dart` | `AppColors` tokens from the V3 design, `AppTheme` (light only for now) |
| `utils/constants.dart` | App/vault names, pref keys, `SortOrder`, formatters |

Vault layout on disk: `DocVault/<Profile>/<Category>/[<Group>/NN name.ext | History/name.ext | name.ext]` + `docvault.json`.
Paths in the manifest are **relative, posix** (`DocumentProvider.desiredPath`).

Tests: `test/widget_test.dart`, `test/screens_test.dart`, `test/pdf_tools_test.dart`.

## Commands (run from `frontend/`)
```bash
flutter pub get
flutter analyze            # must be 0 issues
flutter test               # the gate; run mid-task and at the end
flutter build apk --release   # slow; only at the end
```

## Rules for working here
- **Logic goes in `DocumentProvider`** (or a service), not in screens. Non-trivial logic gets a test.
- **Look comes from the theme and `widgets/ui.dart`.** No hex colours or font sizes in screens; reuse shared widgets before writing new ones.
- **Never lose a user's file.** Deletes always confirm; replacing a doc moves the old copy to History. Write the manifest before deleting files where possible.
- **The vault must stay a readable plain folder.** No encryption, no database, no hidden formats — the user's backup is "copy the folder".
- **New packages** only when Flutter or an existing package can't do it.
- State: `provider` + `ChangeNotifier`. No Riverpod/Bloc.
- Full quality gate: the `flutter-check` agent (`.claude/agents/flutter-check.md`, read-only). Send "check" at the end of a task, in the background.

## Git
- **The owner commits.** Agents `git add` only, and give the one-line message first.
- Conventional one-line messages: `feat:`, `fix:`, `chore:`, `docs:`. **No co-author / attribution trailers.**
- Remote: `origin` = github.com/SmitNVaghasiya/Document_manager (public — never commit keys, `key.properties`, `local.properties`).

## Gotchas
- `docvault.json` is read **once at startup**; files changed outside the app aren't picked up until restart.
- App lock uses the device lock only. If the user removes the phone's screen lock, `AuthService` fails and the app can't be opened (`auth_service.dart`). Fix planned: app-PIN fallback (`REMINDERS.md`).
- `FileService.saveCopy` reads the whole file into memory — large backup zips can run out of memory.
- `AndroidManifest.xml` asks for `MANAGE_EXTERNAL_STORAGE` — Play restricts it; needs a decision before publishing (`REMINDERS.md`).
- Android `namespace` is still `com.example.frontend`; applicationId is `com.smitv.docvault`.
