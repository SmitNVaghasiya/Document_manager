# Idea: never lock the owner out (DM-14)

Not built: it changes how the app lock lets someone in, and `REMINDERS.md` §1 #3 is still open.

**Problem.** App lock on, then the phone's screen lock is removed: `AuthService.authenticate` fails every time and the
app cannot be opened. The files are still in the folder, but the family does not know that.

## Option A: open with a notice (recommended)

Removing a screen lock needs the current PIN, so whoever did it already held the key to the phone.

Steps for the person:
1. Open DocVault. The lock screen says "This phone has no screen lock any more".
2. Buttons: **Open DocVault** (main) and **Set a screen lock** (opens Android settings).
3. After opening, the app lock switch is off and More shows "Turn app lock back on".

Code: `services/auth_service.dart` (tell "no screen lock" apart from "failed or cancelled"), `main.dart` `LockGate`
(the second state of the lock screen), `providers/document_provider.dart` (`setAppLock(false)`, same for profile
locks: `unlockProfile`). No new package, permission or saved data.

Risk: a phone with no screen lock shows the documents. That is already true of its Files app.

## Option B: an app PIN

A 4 to 6 digit PIN set when the lock is turned on, kept as a salted slow hash in settings, with a growing delay after
wrong tries. Needs a hashing package as a direct dependency, a set-up screen, an enter screen and a "forgot PIN" answer
(which in the end is "delete app data and restore the folder", so it protects little more than A).

## Smallest first version
A. About half a day.

## Tests
Unsupported device: notice shown, Open works, lock setting off. Failed or cancelled prompt on a phone with a lock:
stays locked (the important one).

## Open questions
A or B? With A, should a locked person's documents open too, or stay hidden until a screen lock is back?
