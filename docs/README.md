# DocVault docs

| Folder | What's in it |
|---|---|
| `ideas/` | Original handwritten feature list (`idea_page_1-3.jpg`, Jul 2025) and its text transcriptions. `ideas.md` is the verbatim transcription; the `_backup` files are earlier rewrites. |
| `planning/` | `docvault_dev_plan.md`: phased roadmap v1–v5 (Nov 2025–Jan 2026). `docvault_db_schema.md`: SQLite schema from the first plan. The app now stores data as a plain folder + `docvault.json` instead, so treat the schema as a reference for fields (recycle bin, versions, reminders), not as the live design. |
| `testing/` | V1 functionality list and test-case specs. Specs only; no test code is derived from them yet. |
| `design/` | `DocVault App Screens_V3.html`: the V3 screen designs the app's UI follows. |

`planning/` and `testing/` came from the old `Document_Manager_mvp` repo (deleted from GitHub; its Dart code was a non-compiling skeleton and wasn't kept).

## Planned but not built yet

From the dev plan, not yet in the app:
recycle bin / soft delete, undo, app PIN fallback, dark mode, list thumbnails,
multi-version history, 3-tier priority, Google Drive backup, OCR search, photo crop/rotate.
