# STATUS — DocVault

_Last updated: 2026-12-28. **Read this first.** One page: what exists, what works, what to test next._
_Update the date and the "Phone result" column after every phone test. Details live in `docs/tasks/`, not here._

## What the app is
Flutter app (Android first) for a family's documents: upload (file or camera), name, category, person, group, expiry.
Everything is stored as a **plain folder** (`DocVault/<Person>/<Category>/…`) + `docvault.json`. Reminders before
expiry. Backup = zip or copy the folder; restore on a new phone. No account, no server.

**Where we are:** v1.0.0+1. 49 tests pass · `flutter analyze`: 0 issues (GitHub, 2026-12-28; safety fixes in
`docs/findings.md`). Headless-emulator run 2026-12-06:
welcome → vault → upload (file) → view → delete all work. Not on Play. Never phone-tested by the owner since this copy.

## Legend
✅ works on the phone (owner tested) · 🟡 built + tested in code, **not yet confirmed on the phone** · ❌ broken / open bug · ⏸ parked

## Features
| Area | Feature | State | Phone result (fill in) |
|---|---|---|---|
| Start | Welcome: name + vault folder, or restore | 🟡 | |
| Start | App lock (biometric / device PIN), 30 s grace | 🟡 ⚠ lockout risk (`REMINDERS.md` §2 #1) | |
| Home | Hello header, profile switcher, search, expiry banner, pinned strip, recent | 🟡 | |
| Upload | Files (multi) or camera; multi-photo → one PDF | 🟡 file upload OK on emulator; camera untested | |
| Upload | Category (7 + custom), person, group, expiry date | 🟡 | |
| Library | All docs / groups, category filter | 🟡 | |
| Groups | Create, rename, reorder (numbered), unlock-to-edit, delete keep/delete files | 🟡 | |
| Document | Preview, open in-app (PDF/image), open externally, share, save copy, rename, replace (old → History) | 🟡 | |
| Pins | Pin docs + groups; pin order = priority | 🟡 | |
| Search | Name, category, person, group, History | 🟡 | |
| Sort | 5 orders, remembered | 🟡 | |
| Reminders | Expired / soon / later / history tabs, notifications, snooze, per-person window | 🟡 | |
| Family | Profiles: colour, relation, reminder window, per-profile lock | 🟡 | |
| Storage | Folder tree view, keep folders in sync, move vault | 🟡 | |
| Backup | Zip backup, restore from folder or zip | 🟡 | |
| Tools | Photos → PDF, merge, extract pages, compress image | 🟡 | |
| Delete | Undo for a few seconds (documents, groups) | 🟡 | |
| Home | Getting started card (4 steps), last backup date on Storage | 🟡 | |
| Theme | V3 design, Plus Jakarta Sans, light only | 🟡 | |

## Not built yet
Recycle bin, undo after rename, dark mode, reload-from-disk, thumbnails, crop/rotate, Drive backup, OCR. Full list + open decisions:
`docs/tasks/REMINDERS.md`.

## Test next on the phone
1. Fresh install → welcome → add 3 docs (file, camera, multi-photo PDF) → find each by search.
2. Set an expiry 1 day out → notification arrives.
3. Turn on app lock → background 1 min → reopen.
4. Backup zip saved outside the app → uninstall → reinstall → restore; check the vault is then in shared storage.
5. Change folder and Restore folder still open the folder picker (library upgraded 2026-12-28).
6. App lock on → open a document → app switcher shows no picture of it.
7. Save a copy of a large file or backup zip.
