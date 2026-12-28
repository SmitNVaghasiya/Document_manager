# Idea: recycle bin (DM-5, the part that needs a decision)

The undo for a few seconds after a delete needs no format change and is in the `features-dec28` pull request.
The bin itself adds to the saved format, so it is a plan.

**Problem.** A passport deleted yesterday by mistake is gone.

## Steps for the person
1. Delete works as now; the message says "Moved to Recycle bin".
2. More → **Recycle bin**: rows with name, person, "removed 3 days ago, erased in 27 days".
3. Tap a row: **Restore** (main), **Delete for good** (red, asks first).

## Data and code
- File moves to `DocVault/<Person>/<Category>/Deleted/<name>` so the folder stays readable by hand.
- `models/document.dart`: optional `deletedAt`. An older app version would show binned documents as normal ones
  (it ignores the field), which loses nothing.
- `document_provider.dart`: `deleteDoc` / `deleteGroup` / `deleteProfile` set it; `_active` hides it; `desiredPath`
  knows `Deleted/`; purge at start after the retention time.
- `services/notification_service.dart`: no reminders for binned documents.
- New `screens/recycle_bin_screen.dart`, built from `DocRow` and `EmptyState`.

## Risks
Automatic erasing is a delete nobody watches: never erase when the phone's date jumped, and keep the retention long.
A deleted locked person's documents must stay locked in the bin. Backups include the bin.

## Smallest first version
Documents only (not whole groups or people), 30 days fixed.

## Tests
Delete then restore gives the same path and index; purge only after 30 days; binned files are not adopted by the
start-up re-find.

## Size
One to two days.

## Open questions
Retention (the old plan says 7 days to 12 months, your choice)? Does "delete for good" ask for the profile unlock?
