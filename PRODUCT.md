# Product — DocVault

_Draft 2026-11-19 from `docs/ideas/` and `docs/planning/docvault_dev_plan.md`. Owner: correct anything that's off._

## Users
A family member (often the one who "keeps the papers") holding IDs, certificates, bills, medical reports and
college results for themselves, parents, spouse and kids. Opens the app when something is needed *now*
(an office, a form, a hospital) or when a renewal date is near.

## Purpose
Upload a document once, name it, put it in a category and group, and find it again in seconds. Get reminded
before it expires. Keep it all as a normal folder on the phone that can be copied anywhere — no account, no cloud
lock-in. Success = the right document opened in under 10 seconds, no missed renewal, no lost file.

## Personality
Calm, tidy, trustworthy. Like a well-kept family file box. Plain words, real dates, no alarm-style red unless
something has actually expired.

## Anti-references
- Cloud "document scanner" apps that force sign-in, upsell storage or hide files in a private format.
- Cluttered dashboards with many equal tiles.
- Scary security theatre (fake "encrypted" badges). Locks prevent accidents, and the app says so honestly.

## Design principles
1. **Find it fast**: search, pins and recent first.
2. **Nothing gets lost**: confirm deletes, old versions go to History, the folder is the backup.
3. **One family, many people**: every doc belongs to a person; switch people in one tap.
4. **Thumb first**: main actions at the bottom, ≥ 48 dp targets.
5. **Follow the V3 design** (`docs/design/`): warm grey, white cards, dark pill nav, Plus Jakarta Sans.

## Accessibility
Text ≥ 4.5:1 contrast, targets ≥ 48 dp, labels on every icon button, works at 200 % font, colour never the only signal
(expiry also uses words/days left).
