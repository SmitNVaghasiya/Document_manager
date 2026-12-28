# Findings, 2026-12-28 (safety, speed, tests)

Line numbers are from the base commit `19f4bdb`. "Tested" means a test failed on the old code and passes now.
Nothing here was tried on a phone.

## Lost data and leaks

| # | Problem | file:line (old) | Proof | Who notices | Fix | Size | Risk | Who decides |
|---|---|---|---|---|---|---|---|---|
| 1 | A restored `docvault.json` with `../` or absolute paths let the app move or delete files outside the vault (DM-25) | `services/storage_service.dart:64` | tested | anyone restoring a folder from someone else | index with such a path is refused | S | low | done |
| 2 | Two saves at once crashed (`PathNotFoundException`) and lost track of a file | `providers/document_provider.dart:265` | tested | quick taps during a rename or re-sync | one change to the vault at a time | M | low | done |
| 3 | App killed during a rename: entries pointed nowhere for good | `document_provider.dart:297` | tested (killed after 1 and 4 moves) | whoever renames a person or group | index written after every move; stranded files re-found at start | M | low | done |
| 4 | "Delete group and its files" also deleted the replaced copies in History | `document_provider.dart:480` | tested | looking for last year's copy | History copies stay | S | low | done |
| 5 | Deleting a person removed files before the index was saved | `document_provider.dart:513` | tested | app killed mid-delete | index first, files after | S | low | done |
| 6 | Deleting an entry whose file was missing could delete another document's file | `document_provider.dart:420` | tested | rare, silent | a path another entry uses is never deleted | S | low | done |
| 7 | An emptied index (`{}`) opened as an empty vault, to be saved over the real one | `storage_service.dart:64` | tested | everyone, after a bad sync or editor | refused; "Open the last saved copy" uses `docvault.json.bak` and keeps the damaged file | M | low | done |
| 8 | An add that failed half way left copies no entry knew about | `document_provider.dart:326` | tested | storage fills up | its own copies are removed | S | low | done |
| 9 | Restoring the current folder removed every profile lock without a prompt; a locked profile could be deleted without one | `document_provider.dart:111`, `:513` | tested | the person who set the lock | unlock needed | S | low | done |
| 10 | A locked person's document names showed in the Family badge, storage tree, group picker, reminder notifications and pages left open | `screens/family_screen.dart:65`, `storage_screen.dart:136`, `upload_screen.dart:186`, `services/notification_service.dart:77` | read | anyone holding the phone | hidden until unlocked | M | low | done |
| 11 | With app lock on, the app switcher showed the open document | `MainActivity.kt` | read | anyone holding the phone | recents picture blocked (Android 13+), secure window below | S | low | done; screenshots: see Q3 |
| 12 | A renewed copy of a locked document was not locked | `document_provider.dart:364` | tested | the person who set the lock | lock carried over | S | low | done |
| 13 | Copies of documents and backup zips stayed in the app's temp folder | `services/file_service.dart:55` | read | a rooted or lab-opened phone | cleared at start | S | low | done |
| 14 | A backup zip restored on Android landed in the app's private folder: uninstalling the app deleted the vault | `document_provider.dart:130` | read | whoever reinstalls | unpacks to shared storage when the app has access | S | medium: test on the phone | done |
| 15 | A link inside a restored zip could point anywhere on the phone | `file_service.dart:181` | read (the test does not prove the old version was open to it) | nobody, until attacked | links removed after unzip | S | low | done |

## Speed

| # | Problem | file:line (old) | Proof | Before | After |
|---|---|---|---|---|---|
| 16 | Library, groups and history built every row at once (1000 documents) | `screens/library_screen.dart`, `reminders_screen.dart` | measured | 1000 rows built, 2399 ms | 14 rows, 44 ms |
| 17 | Every save walked the whole vault to remove empty folders (1000 files) | `storage_service.dart:155` | measured | 67 ms | 3 ms |
| 18 | Zipping ran on the UI thread (40 MB) | `file_service.dart:165` | measured | 157 ms longest freeze | 5 ms |
| 19 | "Save a copy" held the whole file in memory (DM-15) | `file_service.dart:154` | tested that it streams; memory not measured | whole file | streamed |

Measured with `flutter test test/bench.dart` on a GitHub runner (before and after in the same run). A phone is slower.

## Also fixed

- Large text (2x): pinned card and "Take photo / Choose file" overflowed, the document title broke letter by letter,
  initials were cut off. Proof: screenshot run.

## Found, not changed

| Problem | Why not | Who decides |
|---|---|---|
| Closing the add sheet by swiping down drops what was typed | behaviour choice | owner |
| Android may kill the app while the camera is open; the photo is then lost | needs `retrieveLostData` and a place to resume to; not reproducible here | owner |

## Questions for the owner

1. The vault is a readable folder, so the Files app and any "all files" app can read it whatever the app lock says.
   Keep it so (the design says yes), and should the App lock switch say this?
2. The manifest does not turn Android auto backup off, so a vault kept in the app's own folder may be copied to the
   phone's Google account (Android limits this to 25 MB per app). Turn it off?
3. Android 13+: the switcher picture is blocked but screenshots still work. Block screenshots too?
4. Backup and Share include a locked person's documents without unlocking. Ask for the unlock first?
5. Restoring a folder on a new install drops all profile locks (as before). Keep the locks instead?
6. `file_picker` 13.2 → 13.6.3 (streamed save) and `archive` 4.5 → 4.8.3 were upgraded. No new package.

## Behaviour that changed

- A new file, `docvault.json.bak`, sits in the vault folder (the index before the last save). Saved data is unchanged.
- Deleting a group with its files keeps the History copies.
- Deleting a locked profile, or restoring over a vault that has one, asks for the unlock.
- Reminders for a locked person do not name the document.

## Tests

Start (base, GitHub run 52160284095): analyze 0 issues, 23 of 23 passed, about 38 s for the test step.
Now: analyze 0 issues, 40 of 40, about 38 s. Five shuffled runs in one job: 40 of 40 each, no flaky test.
None deleted or skipped. `screens_test.dart` no longer writes pictures (`screenshots.dart` does).

| Test (old) | Time ms | Flaky | What it protects | Verdict |
|---|---|---|---|---|
| compress makes a smaller, resized JPEG copy | 2109 | no | compress tool | KEEP |
| home shows greeting, expiry banner, pinned and recent | 1185 | no | home screen | KEEP |
| more, family, profile, storage, restore, tools | 986 | no | those screens open | KEEP |
| photos to PDF, merge with a PDF, then extract pages | 680 | no | PDF tools | KEEP |
| group detail is locked until Unlock | 503 | no | group lock | KEEP |
| search finds documents across profiles | 412 | no | search | KEEP |
| upload sheet validates and selects category | 395 | no | add form | KEEP |
| document view shows expiry and actions | 339 | no | document page | KEEP |
| reminders lists expired, soon and history | 310 | no | reminders | KEEP |
| library documents and groups | 290 | no | library | KEEP |
| app lock covers pushed pages too | 215 | no | app lock | KEEP |
| first run shows welcome | 92 | no | first run | KEEP |
| files are placed as Profile/Category/Group/NN name and follow renames | 73 | no | folder layout | KEEP |
| backup zip restores everything on a "new phone" | 49 | no | backup | KEEP |
| renewed copy moves the old one to History and keeps the pin | 20 | no | replace | KEEP |
| moving a document into a group numbers it last | 19 | no | numbering | KEEP |
| with folder sync off, renames leave files where they are | 15 | no | sync setting | KEEP |
| moving the vault copies files and switches folder | 13 | no | move vault | KEEP |
| deleting a profile removes its documents and files | 13 | no | delete | KEEP |
| expiry state follows each profile reminder window | 11 | no | reminder dates | KEEP |
| locked profiles are hidden until unlocked | 10 | no | profile lock | KEEP |
| several picked files become separate documents named after the files | 9 | no | multi add | KEEP |
| manifest round-trips and expiry maths | 7 | no | saved format | KEEP |

The 17 new tests are in `test/safety_test.dart` (rows 1-9, 12, 15 and 19 above), 6 to 393 ms each, none flaky.

## What people do most

Find and open a document; add one (camera or file); see what expires and add the renewed copy; share or save a copy;
back up.

# Part 2, 2026-12-29 (night run)

Base: `looks-dec28` (`cdea244`). "Tested" means the test fails there and passes now (64 tests did in the count made before the review; more were added after it). Nothing was tried on a phone.

| Area | Problem | Proof | Fix |
|---|---|---|---|
| Add | Swiping down, a tap outside, Back or X dropped typed text and photographed pages (DM-33) | tested | asks first |
| Add | Android closing the app behind the camera lost every page and the text (DM-33) | tested, simulated | draft, offered at the next start |
| Add | A save that failed after the sheet was swiped away said nothing; X just as a save ended closed the page underneath | tested | the sheet stays until the save ends |
| Add | Wrong file removed, right one picked: the document kept the wrong file's name | tested | name goes with the file unless typed |
| Add | "Could not save", then a retry: two documents, and a replaced one was already in History | tested | a failed save is taken back whole |
| Add | A renewed copy ignored the person and group chosen, so it could show in another person's group | tested | the choice counts |
| View | After Replace, the page and viewer went on showing the **old** photo | tested | picture kept per document, not per path |
| View | Password PDF: endless spinner and a developer error; missing file, HEIC and "Open with…" gave no usable message | tested | plain messages |
| Backup | A zip with a damaged byte restored an altered document in silence; a copied folder with missing files said nothing | tested | damaged files are left out and counted on the Restore page |
| Backup | A document deleted seconds before was still in the backup, and files could move while it was made | tested | deletes finish first, changes wait |
| Restore | A failed restore had already switched vaults | tested | the open vault stays open |
| Restore | The folder above DocVault, or a damaged index with a good earlier copy: "No docvault.json" | tested | both open |
| Restore | A zip without a vault left its contents in shared storage; a half zip said "no backup in it" | tested | removed; "damaged or not complete" |
| Move | Moving the vault wrote over files already in the chosen DocVault folder; a move cut short left copies | tested | refused; cleaned up |
| Delete | A delete that failed hid the document and left its file with no entry | tested | it comes back |
| Delete | An old copy restored from History went with its group if that group had just been deleted | tested | the delete finishes first |
| Group | Folder sync off: two files of the same name, only one in the zip or the share | tested | "(2)" |
| Group | "One PDF with every page in order" left out Word files in silence | tested | names them |
| Group | A dragged row jumped back until the files were renamed | tested | stays |
| Names | A long name with an emoji at the 80th letter broke every later save; "😀" as a person's name cut in half | tested | cut between whole characters |
| Reminders | A phone that says "Asia/Calcutta" was reminded at 14:30 instead of 9:00 | tested | full time zone list (about 33 kB more, compressed) |
| Reminders | No reminder after a snooze ended; one refused alarm or a kill in the middle lost the rest; zone not read again after travel; an hour off across a clock change | tested | fixed |
| Reminders | "Allow notifications" closed as if it had worked when Android refused | tested | opens Android's settings page |
| Dates | Canada: one day short across a clock change | tested with Toronto time | calendar days |
| Home | Every document locked: "Your vault is empty"; locking the person on screen: "Nothing here yet" | tested | says they are hidden; back to Everyone |
| Search | "mom passport" found nothing | tested | every word may match any field |
| Privacy | Photos taken in the app stayed in its cache for good | tested | cleared at start |

## Questions for the owner (new)

7. If the app is left while a person's unlock prompt is open and the prompt is then cancelled, the app lock does not close. Close it too?
8. App lock can be turned off in More without a prompt, a person's lock can't. Ask there too?
9. Android pauses apps that are not opened for months and then drops their reminders. Ask once to switch that off for DocVault?
10. A zip that was unpacked but never restored stays in "DocVault restore …". Remove it when the page is left?

## Known, not fixed

- Some kinds of damage make the whole zip unreadable, though most files in it are fine. Needs unpacking file by file.
- The draft covers Add and Replace. Text typed in Edit details is still lost if Android closes the app.
