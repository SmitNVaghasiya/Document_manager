# PROGRESS — DocVault

Session log: what was done, decisions, what's next. Newest first. Open items live in [`REMINDERS.md`](REMINDERS.md).

## Session 2026-12-29 (2) — update and phone walk on an Android 14 emulator, branch `claude/project-thread-z5se5e`
- **Update keeps the data:** build 8 with 2 people, 1 group and 310 papers, then build 46 over it (night build 26 too): every
  entry, setting and file (md5) is the same. All walk steps an emulator can do pass, and a 603 MB backup and restore (DM-15).
  Test: `.github/emulator/app.py`, run 52468635203. One red line there is the emulator's own black app switcher picture.
- **Fixed, each with a test that failed first:** the keyboard covered the bottom bar after opening a document from search;
  Back on the lock screen closed the page behind it and opened a keyboard; after Replace the page showed the old copy.
- **Still for the real phone:** the old app's signing key, Samsung's battery rules and the reminder, fingerprint, real camera photos.

## Session 2026-12-29 — night run: 40 bugs, DM-33, reload, main flows tested, branch `claude/project-thread-0y94fz`
- Starts from `looks-dec28`, so it holds the undo, dark mode and small pictures too. Every fix with the test that failed first:
  [`../findings.md`](../findings.md), part 2.
- **DM-33:** the add sheet asks before it throws anything away (X, Back, tap outside, pull down). A draft is kept while the
  camera is open; if Android closes the app there, the next start offers to continue, with every page and the last photo.
- **Vault:** a save, delete, restore or move that fails changes nothing; damaged and half zips are reported; backup waits for
  other changes; a renewed copy goes to the person and group chosen.
- **Reminders:** 9:00 local time also on phones that say Asia/Calcutta; a snooze that ends reminds again; one refused alarm
  does not cancel the rest.
- **DM-6:** pull down on Home or Library reads the folder again (`DocumentProvider.reload`).
- Tests 54 → 180 (`flows_test.dart` walks through the main flows). `looks-dec28` was red on GitHub (3 unused imports, which
  also stopped the PDF test); fixed. The workflow runs the date tests a second time with Canada's clock.

**Decisions:** none taken for the owner; open ones are in `findings.md`.
**Not tried on a phone:** all of it, above all the camera kill, HEIC photos, the reminder at 9:00, and Allow notifications.

## Session 2026-12-28 (3) — undo, polish, getting started, branch `features-dec28`
- **Undo after delete** (DM-5, the part with no format change): the delete is only on screen for 7 s; the file and the
  index are untouched until then. Leaving the app does the delete; if the app is killed first, nothing is deleted.
  The recycle bin is a plan: [`../ideas/recycle-bin.md`](../ideas/recycle-bin.md).
- **DM-13:** Take photo and the Home filter button are soft, delete is red, the expiry row lost its × (tap the row to
  change or remove the date). Launcher icon not done (your brand choice; the reminder icon uses the same file).
- **Getting started** card on Home: 4 steps, ticks itself from the vault, hideable, gone for good when finished.
- **Last backup** date on Storage; only a save that was finished counts. Two new settings keys, saved data unchanged.
- Tests 40 → 49 (`test/features_test.dart`).

## Session 2026-12-28 (2) — safety fixes (DM-25, DM-15), branch `fixes-dec28`
- Everything found, with proof and before/after numbers: [`../findings.md`](../findings.md).
- Vault paths from a restored index are refused; one vault change at a time; index saved after every file move and
  before deletes; `docvault.json.bak` and "Open the last saved copy" for a damaged index; locked profiles hidden
  everywhere; app switcher picture blocked when something is locked; streamed "save a copy"; zip off the UI thread.
- `file_picker` 13.6.3, `archive` 4.8.3. No new package or permission; saved data unchanged.
- Tests 23 → 40, 5 shuffled runs clean. Pictures: Screens workflow → branch `ui-screens`. Timings: `test/bench.dart`.

**Decisions:** "delete group and its files" keeps History; a locked profile needs unlock to be deleted or restored over.
**Not tried on a phone:** all of it, above all restore from a zip (now unpacks to shared storage), save a copy, the
switcher picture and the folder picker.
**Next:** the questions in `findings.md`; `features-dec28`.

## Session 2026-12-28 — GitHub workflow for the signed APK (DM-29)
- `.github/workflows/android.yml`: analyze + tests, and a signed arm64 APK on every push that touches more than docs.
  Public repo: push and manual triggers only, never pull requests.
- `android/app/build.gradle.kts` signs release builds with `android/key.properties`; without it, the debug key as before.
- Build number = commit count, as in `scripts/build.ps1`, so merge with a merge commit, not squash.
- The PDF test needs `libpdfium.so` on Linux; the workflow copies the one the package downloads.
- GitHub run: analyze 0 issues, 23/23 tests, APK signed `DocVault`. Not installed on a phone.

**Before the first install on the phone:** an app signed with the debug key will not update to this one. Check where the
vault is (in the app's own folder it is deleted on uninstall), and save a backup zip outside the app first.

## Session 2026-12-06 — Photos_Cleaner standards, emulator QA, fixes
- Copied Photos_Cleaner setup: `.claude/settings.json` (permissions), `.claude/skills/` (apple-design, apple-motion; local),
  `scripts/build.ps1`, formatter page width 120, `dart format` in the commands, emulator QA rule in `CLAUDE.md`.
- `material.dart` → `material_ui` (23 analyzer infos gone). AGP 9.1.0 → 9.3.1, Gradle 9.3.1 → 9.5.0 (Flutter now needs AGP ≥ 9.1.1; release build failed).
- Headless emulator (`s22fe_api34`): welcome → All files access → notifications → upload JPG (ID, expiry) → view → Library → Reminders → More → delete. File lands in `DocVault/Smit/ID/Passport.jpg`; delete removes file + entry. No crashes in logcat.
- Fixed: snackbar covered the bottom nav (nav moved to `Scaffold.bottomNavigationBar` + `extendBody`); doc rows showed an unlabelled date (now "Expires …" or "Added …"); Reminders "Active · 0" while listing a doc (count = rows shown); picker errors now shown; delete saves the manifest before removing files; slow PIN entry no longer relocks the app / profile right after unlocking (`AuthService.busy`).

- Checks at the end: `flutter analyze` 0 issues · `flutter test` 23/23 · `scripts/build.ps1` release APKs build. Emulator shut down.

**Where it was left:** everything **staged, not committed**. Owner to commit with:
`chore: adopt Photos_Cleaner standards, emulator QA fixes (snackbar over nav, delete order, picker errors, PIN relock)`

**Not tested on emulator (test on the real phone):** camera capture · PIN-relock fix (emulator has no screen lock) ·
backup / restore · PDF tools (merge, split, compress).

**Features still left** (vs `docs/ideas/` + `REMINDERS.md`): 9 not started, 1 partial, 2 waiting on owner decisions,
6 before-Play items. Details in `REMINDERS.md` §3–§4. Top of the list: app-PIN fallback (app can't open if the phone
lock is removed), recycle bin (deletes are final today).

**Visual hierarchy review — to fix next** (owner asked, not done yet):
1. Add document sheet has two black primary buttons ("Take photo" + "Save document") — make Take photo soft.
2. Delete button looks like every other action — make it red (`AppColors.danger`).
3. Expiry row shows a redundant × next to the date — remove.
4. Library search filter button is solid black — too loud for a secondary action, make it soft.
5. Home looks empty with few docs — add a hint / quick actions.
6. Launcher icon is still the Flutter default.

**Implicit state machines found** (no code change needed, for reference):
| Where | States |
|---|---|
| `_Root` (main.dart) | loading → no vault (Welcome) → shell |
| `LockGate` (main.dart) | unlocked ↔ hidden (timer) → locked → authing → unlocked — **only complex one; had the PIN-relock bug, fixed** |
| `Doc` expiry | none → ok → expiring soon → expired → snoozed → (renewed) history |
| `Profile` lock | unlocked ↔ locked (relocks after 30 s in background) |
| `shellTab` | home / library / reminders / more; Back goes to home first |
| Upload sheet | pick → details → saving → done / error |
| Restore screen | choose zip → confirm → restoring → done / error |
| Reminders tab | active ↔ history |
| Notifications | unknown → asked → allowed / denied |

**Decisions:** none new. **Next:** commit → visual hierarchy items 1–4 above (small) → test the untested list on the
phone → app-PIN fallback → recycle bin.

## Session 2026-11-18/19 — repo cleanup + project setup
Compared the two local copies and the old GitHub repos. New copy (this repo) is a complete app; old local copy was a
non-compiling draft (duplicate provider class, SQL `order` column, Uuid filename bug); `Document_Manager_mvp` was a
plan + skeleton with no screens.
- `ca8b5a1` docs: ideas/design moved into `docs/`, plan + test specs copied from mvp, `frontend.zip` removed, `android/.kotlin` ignored.
- Ignored `frontend/android/build/`.
- Added `CLAUDE.md`, `STATUS.md`, `PRODUCT.md`, this log, `REMINDERS.md`, `.claude/settings.json`, `.claude/agents/flutter-check.md`.

**Decisions:**
- This repo (`Document_manager`) is the only home of the project. Old local folder deleted by owner.
- `Document_Manager_mvp` deleted from GitHub by owner; its useful docs live in `docs/planning` + `docs/testing`.
- TripGlide mockup (`test.html`, `image1/2.jpg`) stays out of the repo (third-party design).
- Storage stays plain folder + `docvault.json`; the SQLite schema is reference only.
- Owner commits; agents stage + give a one-line conventional message, no trailers.

**Next:** push `main` (2+ commits ahead) → app-PIN fallback (lockout fix) → picker error handling → recycle bin.
