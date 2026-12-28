# REMINDERS — open decisions, risks, remaining features

_Written 2026-11-19. Update the date line of a section when you change it. Done work is logged in [`PROGRESS.md`](PROGRESS.md)._

Legend: ✅ done · 🟡 built, rough edges · 🔧 partly built · ⬜ not started · 🚫 won't do

## 1. Open decisions (2026-11-19)
| # | Decision | Options | Notes |
|---|---|---|---|
| 1 | `MANAGE_EXTERNAL_STORAGE` in the manifest | Keep (Play needs a declaration, often rejected) · switch to app folder + Storage Access Framework | Must decide before Play. Vault-in-a-visible-folder is the reason it's there. |
| 2 | Priority model | Keep pins (now) · plan's 3 tiers (numbered top 1–10, loved/needed, others) | Ideas page says loved and priority are the same option. |
| 3 | Lock fallback | App PIN (hashed + salted, attempt limit) · just warn when device lock is missing | Needed to fix the lockout risk (§2 #1). |
| 4 | Google Drive backup | Build (plan v3) · keep "zip + share" only | Drive needs INTERNET + sign-in; breaks "no account" feel. |
| 5 | Android `namespace` still `com.example.frontend` | Rename to `com.smitv.docvault` | Cosmetic but needed before release. |
| 6 | ~~`material.dart` deprecation~~ | Done 2026-12-06: migrated to `material_ui` | |

## 2. Known risks (2026-11-19)
| # | Risk | Where | Do when |
|---|---|---|---|
| 1 | Lockout: app lock on + device screen lock removed → can't open the app | `services/auth_service.dart`, `main.dart` lock gate | Next |
| 2 | ~~Picker errors silent~~ — fixed 2026-12-06 (snackbar) | `upload_screen.dart` | Done |
| 3 | ~~`saveCopy` loads the whole file into memory~~ — fixed 2026-12-28 (streamed) | `services/file_service.dart` | Done |
| 4 | ~~Delete removed the file before saving the manifest~~ — fixed 2026-12-06 (manifest first) | `deleteDoc` / `deleteGroup` | Done |
| 5 | ~~Failed import leaves orphan files~~ — fixed 2026-12-28 | `DocumentProvider.addDocuments` | Done |
| 6 | ~~Corrupt `docvault.json` has no recovery path~~ — fixed 2026-12-28 (`.bak`, "Open the last saved copy") | `StorageService` | Done |
| 7 | ~~Zip and index path traversal~~ — 2026-12-28: index paths outside the vault are refused, links removed after unzip | `unpackBackup`, `StorageService.read` | Done |
| 9 | Open questions on lock, backup and screenshots | `../findings.md` | Owner |
| 8 | ~~Manifest read only at startup~~ — 2026-12-29: pull down on Home or Library reads it again | `DocumentProvider.reload` | Done |

## 3. Remaining features (from `docs/planning/docvault_dev_plan.md`, 2026-11-19)
| Feature | State | Plan ref |
|---|---|---|
| Upload, camera, categories, groups (numbered, locked), profiles, expiry + reminders, History, search, sort, pins, share, rename | ✅ | v1 / v2 |
| Local backup zip, restore on new phone, move vault | ✅ | v3 |
| PDF tools: photos→PDF, merge, extract, compress | ✅ | v3 / v4 |
| Recycle bin (soft delete, retention 7d–12m) | ⬜ | v2 Task 2.4A |
| Undo after rename / category change (30 s) | ⬜ | v2 Task 2.4C |
| Full version history (many versions per doc) | 🔧 one replaced copy in History | v2 |
| Dark mode | 🟡 | schema `app_settings.dark_mode` |
| Reload from disk (pull to refresh) | 🟡 | — |
| Thumbnails in list rows (🟡), upload size limit (⬜) | 🔧 | `file_storage.dart` in mvp |
| Photo crop / rotate after upload | ⬜ | v2 Task 2.2 |
| Group lock auto-relock timer, share group across profiles | ⬜ | schema `groups` |
| OCR + full-text search, auto tags | ⬜ | v3 |
| Google Drive backup | ⬜ (see §1 #4) | v3 Task 3.2 |
| Firebase auth, Wallet, premium, ads | ⬜ later / maybe never | v4–v5 |

## 4. Before Play (2026-11-19)
- [ ] Decide §1 #1 (storage permission) and fill Play's declaration if kept
- [ ] Release keystore (`android/key.properties`, never committed)
- [ ] Rename namespace (§1 #5), launcher icon, app name check
- [ ] Privacy policy (what's stored, where; no data leaves the phone)
- [ ] Data safety form
- [ ] Real-phone test matrix (Android 11–16, small + large vault)
