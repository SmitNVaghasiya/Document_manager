# PROGRESS — DocVault

Session log: what was done, decisions, what's next. Newest first. Open items live in [`REMINDERS.md`](REMINDERS.md).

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
