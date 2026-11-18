# DocVault - Complete Development Plan
## *Your Personal Document Organizer*

---

## 📋 Project Overview

**App Name:** DocVault  
**Description:** A Flutter-based personal document manager for organizing receipts, IDs, resumes, and family papers. Features include smart uploads, priority sorting, expiry reminders, version history, family profiles (Netflix-style), and secure backups.

**Tech Stack:**
- **Frontend:** Flutter (Dart) with Material Design
- **Database:** SQLite (primary) + Hive (app settings)
- **Storage:** Local filesystem with optional Google Drive backup
- **Key Plugins:** image_picker, sqflite, local_auth, googleapis, flutter_local_notifications, image_editor, google_ml_kit

**Development Approach:** Agile iterations with testable releases  
**Timeline:** 2-4 months (flexible based on your availability)  
**Target Platform:** Android (v1-v4), iOS consideration in v5+

**Success Metrics:**
- v1: Daily personal use without crashes
- v2: Family members use it comfortably
- v3: Handles 500+ docs with smart features
- v4: Ready for beta testing/Play Store
- v5: Revenue-generating (if published)

---

## 🎯 Development Philosophy

### Core Principles
1. **Data Safety First:** Every feature must preserve user data
2. **Offline-First:** App works fully without internet
3. **Family-Friendly:** Simple enough for parents, powerful for power users
4. **Mistake-Proof:** Undo, version history, and safety locks everywhere

### Testing Strategy
- **Unit Tests:** All DB operations and business logic
- **Manual Testing:** Every feature on real Android device
- **Edge Cases:** Large files (50MB+), low storage, 1000+ docs
- **Family Testing:** Before v3, have 2-3 family members test

### Version Control
- Git with feature branches
- Tag each version release (v1.0.0, v2.0.0, etc.)
- Keep a CHANGELOG.md

---

## 📅 High-Level Timeline

| Version | Duration | End Date | Focus |
|---------|----------|----------|-------|
| **v1 - MVP** | Weeks 1-3 | Nov 15, 2025 | Basic organizer you can use |
| **v2 - Enhanced** | Weeks 4-5 | Nov 29, 2025 | Family + safety features |
| **v3 - Smart** | Weeks 6-8 | Dec 20, 2025 | Automation + intelligence |
| **v4 - Pro Polish** | Weeks 9-10 | Jan 3, 2026 | Publishing preparation |
| **v5 - Monetization** | Weeks 11+ | Jan 2026+ | Optional: Revenue features |

*Note: Add 1 week buffer per version for unexpected issues*

---

## 🔧 Phase 1: v1 - MVP (Core Organizer)

### Goals
Build the foundation so you can upload, view, and organize docs with basic security. End with a working APK on your phone.

### Timeline
**Weeks 1-3 (Oct 25 - Nov 15, 2025)**

---

### Task 1.1: Project Setup & DB Design
**Duration:** 2 days (6-8 hours)  
**Dependencies:** None

#### What to Do
1. Create Flutter project: `flutter create docvault`
2. Add dependencies to `pubspec.yaml`:
   ```yaml
   dependencies:
     sqflite: ^2.3.0
     path_provider: ^2.1.1
     hive: ^2.2.3
     hive_flutter: ^1.1.0
   ```
3. Design complete DB schema (see separate DB_SCHEMA.md file)
4. Create database helper class with migrations
5. Write unit tests for DB CRUD operations

#### Deliverable
- Empty app with initialized SQLite database
- All tables created and tested
- Database helper methods working

#### Testing Checklist
- [ ] Can create/read/update/delete documents
- [ ] Foreign keys work (groups → documents)
- [ ] Indexes improve query speed
- [ ] Database file appears in app directory

---

### Task 1.2: File Upload & Storage
**Duration:** 3 days (10-12 hours)  
**Dependencies:** Task 1.1

#### What to Do
1. Add plugins:
   ```yaml
   image_picker: ^1.0.4
   file_picker: ^6.0.0
   permission_handler: ^11.0.1
   ```
2. Create upload screen with two options:
   - Take photo (camera)
   - Choose file (gallery/files)
3. Save files to app's documents directory
4. Generate unique filenames (timestamp + random)
5. Store file metadata in SQLite

#### Deliverable
- Working camera capture
- File picker for images/PDFs
- Files saved locally
- DB entries created with file paths

#### Testing Checklist
- [ ] Camera works on real device
- [ ] Can pick images and PDFs
- [ ] Files appear in app directory
- [ ] Large files (20MB+) work
- [ ] Storage permission handled

---

### Task 1.3: Document Categorization
**Duration:** 2 days (8-10 hours)  
**Dependencies:** Task 1.2

#### What to Do
1. Create category dropdown with predefined options:
   - Personal IDs (Aadhaar, PAN, License)
   - Education (Certificates, Marksheets)
   - Financial (Bank, Insurance)
   - Medical
   - Receipts
   - Other (Custom)
2. Add text input for document name
3. Save category + name with document
4. Create category chips for visual filtering

#### Deliverable
- Upload form with category + name fields
- Documents stored with proper metadata
- Can filter by category

#### Testing Checklist
- [ ] All categories work
- [ ] Custom category can be added
- [ ] Name field validates (not empty)
- [ ] Category filter updates list

---

### Task 1.4: Basic Document View
**Duration:** 2 days (8-10 hours)  
**Dependencies:** Task 1.3

#### What to Do
1. Create home screen with ListView
2. Show document cards with:
   - Thumbnail (image preview or PDF icon)
   - Document name
   - Category badge
   - Upload date
3. Tap to open document in full screen
4. Use `photo_view` plugin for images
5. Use `syncfusion_flutter_pdfviewer` for PDFs (free)

#### Deliverable
- Scrollable list of all documents
- Tap opens in viewer
- Back button returns to list

#### Testing Checklist
- [ ] Can see all uploaded docs
- [ ] Images load quickly
- [ ] PDFs render properly
- [ ] List scrolls smoothly with 50+ docs

---

### Task 1.5: Priority Sorting System
**Duration:** 3 days (12-14 hours)  
**Dependencies:** Task 1.4

#### What to Do
Implement your 3-tier priority system:

**Tier 1: Fixed Top Priorities**
- User can designate specific docs as "#1", "#2", "#3", etc.
- These ALWAYS show at the top, no filter applies
- Drag-and-drop to reorder within this tier
- Use `priority_order` field in DB (1, 2, 3...)

**Tier 2: Loved/Needed Documents**
- Toggle button to mark as "Loved" or "Needed"
- Shows below Tier 1
- User can apply filters within this tier:
  - Newest first
  - Oldest first
  - Alphabetical (A-Z)
- Use `is_loved` and `is_needed` boolean flags

**Tier 3: Other Documents**
- Everything else
- Same filters as Tier 2
- Shows at bottom

#### UI Implementation
1. Long-press doc → Show priority options dialog
2. Settings icon → Choose default filter for Tier 2/3
3. Home screen shows 3 sections with headers:
   ```
   📌 Top Priorities (3)
   ❤️ Loved Documents (5) - Newest First
   📄 Other Documents (42) - A-Z
   ```

#### Deliverable
- Working 3-tier display system
- Priority assignment dialog
- Filters work independently per tier
- Drag-reorder for Tier 1

#### Testing Checklist
- [ ] Can set doc as priority #1
- [ ] Priority docs always show first
- [ ] Loved docs filter works
- [ ] Other docs respect filter setting
- [ ] Changing filter updates view instantly

---

### Task 1.6: Basic Security & Groups
**Duration:** 3 days (10-12 hours)  
**Dependencies:** Task 1.5

#### What to Do
1. Add app-level security:
   ```yaml
   local_auth: ^2.1.7
   flutter_secure_storage: ^9.0.0
   ```
2. First launch: Create app password (4-digit PIN)
3. Optional: Enable fingerprint/face unlock
4. Store password hash in secure storage

5. Create groups feature:
   - Add "Create Group" button
   - Group name + optional description
   - Assign docs to groups during upload
   - Group list view with doc count

6. Per-group lock toggle:
   - Groups table has `is_locked` boolean
   - Locked groups show lock icon
   - Tap locked group → Verify PIN before viewing

#### Deliverable
- App locks on launch (PIN or biometric)
- Groups created and working
- Per-group lock functional
- Settings to change PIN

#### Testing Checklist
- [ ] PIN set on first launch
- [ ] Fingerprint unlock works
- [ ] Can create/delete groups
- [ ] Locked groups require unlock
- [ ] Wrong PIN shows error

---

### Task 1.7: Expiry Date & Badges
**Duration:** 2 days (6-8 hours)  
**Dependencies:** Task 1.6

#### What to Do
1. Add expiry date picker to upload form (optional)
2. Store in `expiry_date` field (SQLite DATE type)
3. Display expiry badge on document cards:
   - Green: >30 days remaining
   - Yellow: 15-30 days
   - Red: <15 days or expired
4. Create "Expiring Soon" filter view
5. Add visual indicator (e.g., red banner) on expired docs

#### Deliverable
- Expiry date can be set/edited
- Color-coded badges working
- Easy to spot expiring documents

#### Testing Checklist
- [ ] Date picker works
- [ ] Expired docs show red badge
- [ ] Badge colors update correctly
- [ ] Can filter by "expiring soon"

---

### Task 1.8: v1 Testing & APK Build
**Duration:** 2 days (6-8 hours)  
**Dependencies:** All above tasks

#### What to Do
1. Add 20-30 dummy documents (mix of images/PDFs)
2. Test all features systematically:
   - Upload → View → Sort → Lock → Unlock
3. Test edge cases:
   - Upload while offline
   - Very large file (50MB PDF)
   - 100+ documents in list
4. Fix critical bugs
5. Build release APK:
   ```bash
   flutter build apk --release
   ```
6. Install on your phone and use for 3-4 days

#### Deliverable
- **v1.0.0 APK** ready for personal use
- Known bugs documented
- User manual (simple text file)

#### Testing Checklist
- [ ] No crashes during normal use
- [ ] Can upload/view 50+ docs
- [ ] Priority sorting works as expected
- [ ] Groups and locks functional
- [ ] App feels smooth on real device

---

### Phase 1 Review
**End Date:** November 15, 2025

**Success Criteria:**
- You use the app daily for at least 1 week
- Can manage 50+ personal documents
- No data loss or crashes
- Family member can test basic features

**Risks & Mitigations:**
- **Risk:** SQLite queries slow with many docs
  - **Fix:** Add indexes on `category`, `priority_order`, `created_at`
- **Risk:** Large files crash app
  - **Fix:** Compress images before saving (max 2MB)
- **Risk:** Permission issues on Android 13+
  - **Fix:** Test on multiple Android versions

---

## 🚀 Phase 2: v2 - Enhanced Handling

### Goals
Add family profiles, photo editing, advanced grouping, and mistake-proofing (undo/version history). Make it safe for family use.

### Timeline
**Weeks 4-5 (Nov 16 - Nov 29, 2025)**

---

### Task 2.1: Family Profiles (Netflix-Style)
**Duration:** 2 days (8-10 hours)  
**Dependencies:** v1 complete

#### What to Do
1. Create user profiles table:
   ```sql
   CREATE TABLE user_profiles (
     id INTEGER PRIMARY KEY,
     name TEXT NOT NULL,
     avatar_color TEXT,
     created_at DATETIME
   );
   ```
2. Profile selection screen (shows on app launch after PIN):
   - Grid of profile cards
   - "Add Profile" button (max 5-6 profiles)
3. Filter all views by selected profile:
   - Documents table has `user_profile_id` foreign key
   - Groups can be shared (checkbox: "Share with all profiles")
4. Profile switcher in app bar
5. Clear in-app note: "Profiles are local only - not synced across devices"

#### Deliverable
- Multi-user profile system working
- Each profile sees only their docs
- Shared groups visible to all
- Easy profile switching

#### Testing Checklist
- [ ] Can create 5 profiles
- [ ] Switching profiles filters correctly
- [ ] Shared groups appear for all users
- [ ] Profile data persists across app restarts

---

### Task 2.2: Photo Editing Post-Upload
**Duration:** 3 days (10-12 hours)  
**Dependencies:** Task 2.1

#### What to Do
1. Add image editing plugins:
   ```yaml
   image_editor: ^1.3.0
   image_cropper: ^5.0.0
   ```
2. After upload, show "Edit Photo" button for images
3. Editing features:
   - Crop with preset ratios (free, 4:3, 16:9, A4)
   - Rotate (90° increments)
   - Brightness/Contrast sliders
   - Auto-enhance button (basic filters)
   - Border removal (auto-detect doc edges - use opencv if needed)
4. Save edited version as new file
5. Update DB with new file path

#### Deliverable
- Inline editor after upload
- All editing features functional
- Edited images replace originals
- Non-destructive edit (keep backup)

#### Testing Checklist
- [ ] Can crop uploaded image
- [ ] Brightness/contrast work
- [ ] Auto-enhance improves doc clarity
- [ ] Edited image replaces in list
- [ ] Original kept in version history

---

### Task 2.3: Advanced Grouping & Safety Locks
**Duration:** 2 days (8-10 hours)  
**Dependencies:** Task 2.2

#### What to Do
1. Manual group numbering:
   - Groups table add `display_order` field
   - Drag-and-drop to reorder groups
2. Group lock enhancements:
   - Locked groups require unlock to:
     - View documents
     - Add/remove docs
     - Rename group
     - Delete group
   - Auto-relock timer (setting: 30s / 1min / 5min / never)
3. Bulk operations:
   - Long-press doc → Multi-select mode
   - Move selected to group
   - Share selected as ZIP

#### Deliverable
- Numbered groups (G1, G2, etc.)
- Enhanced lock system with timer
- Bulk move/share working

#### Testing Checklist
- [ ] Can reorder groups
- [ ] Auto-relock works after timeout
- [ ] Can't delete locked group without unlock
- [ ] Multi-select and bulk move work

---

### Task 2.4: Extended Undo & Version History
**Duration:** 4 days (14-16 hours)  
**Dependencies:** Task 2.3

#### What to Do
This is your **mistake-proofing system** - critical for family use!

**A. Recycle Bin (Deleted Documents)**
1. Add `is_deleted` flag and `deleted_at` timestamp to documents table
2. On delete, set flag instead of actual deletion
3. Create "Recycle Bin" screen:
   - Shows deleted docs with deletion date
   - Restore button (un-marks as deleted)
   - Permanent delete button (with confirmation)
4. Settings for auto-cleanup:
   - Keep deleted for: 7 days / 1 month / 6 months / 12 months
   - Default: 7 days
5. Background task to permanently delete expired items

**B. Version History (Document Updates)**
1. Create document_versions table:
   ```sql
   CREATE TABLE document_versions (
     id INTEGER PRIMARY KEY,
     document_id INTEGER,
     file_path TEXT,
     version_number INTEGER,
     created_at DATETIME,
     notes TEXT
   );
   ```
2. When user re-uploads/edits a document:
   - Show dialog: "Keep old version?"
   - If yes → Move current file to versions table
   - Save new file with same document_id
3. Document details screen shows version timeline:
   - "Version 1 - Nov 10, 2025"
   - "Version 2 - Nov 15, 2025 (Current)"
4. Can view/restore any previous version

**C. Quick Undo for Edits**
1. Rename/category change → Add to undo queue (in-memory)
2. Show snackbar: "Document renamed" with "UNDO" button
3. Undo available for 30 seconds or until next action
4. Undo stack max 5 actions

#### Deliverable
- Recycle bin with configurable retention
- Full version history for all docs
- Quick undo for renames/edits
- Settings to configure all behaviors

#### Testing Checklist
- [ ] Deleted doc appears in recycle bin
- [ ] Can restore from recycle bin
- [ ] Auto-cleanup runs correctly
- [ ] Updating doc creates version entry
- [ ] Can view/restore old versions
- [ ] Undo works for last 5 actions
- [ ] Settings persist across app restarts

---

### Task 2.5: Document Interactions & Sharing
**Duration:** 2 days (8-10 hours)  
**Dependencies:** Task 2.4

#### What to Do
1. Add sharing plugin:
   ```yaml
   share_plus: ^7.2.1
   ```
2. Document options menu (long-press or ••• icon):
   - Rename
   - Change category
   - Set expiry
   - Move to group
   - Duplicate
   - Share
   - Delete
3. Share options:
   - Single doc → Share via native dialog
   - Multiple docs → Create ZIP and share
   - Group → Share all in group
4. Share destinations:
   - WhatsApp, Email, Bluetooth, etc. (system handles)

#### Deliverable
- Context menu on all documents
- Sharing works for single/multiple
- ZIP creation for bulk share

#### Testing Checklist
- [ ] Can rename without losing data
- [ ] Share sends correct file
- [ ] ZIP contains all selected docs
- [ ] Share via WhatsApp works

---

### Task 2.6: UI Polish & Dashboard
**Duration:** 2 days (6-8 hours)  
**Dependencies:** Task 2.5

#### What to Do
1. Create dashboard screen (home tab):
   - Total documents count
   - Documents by category (pie chart)
   - Recent uploads (last 5)
   - Expiring soon (next 30 days)
   - Storage used
2. Add dark mode:
   ```yaml
   flex_color_scheme: ^7.3.1  # Easy theming
   ```
   - Toggle in settings
   - Respect system preference
3. Quick search bar:
   - Search by name/category
   - Filter as you type
   - Show results count

#### Deliverable
- Informative dashboard
- Dark mode toggle working
- Fast search implementation

#### Testing Checklist
- [ ] Dashboard stats accurate
- [ ] Dark mode looks good
- [ ] Search finds docs instantly
- [ ] UI feels polished and smooth

---

### Task 2.7: v2 Testing & Release
**Duration:** 2 days (6-8 hours)  
**Dependencies:** All Task 2.x complete

#### What to Do
1. Family testing:
   - Give APK to 2-3 family members
   - Watch them use without guidance
   - Note confusion points
2. Simulate edge cases:
   - Parent deletes important doc → Restore from bin
   - Update resume 3 times → Check version history
   - Switch profiles → Verify data isolation
3. Performance testing:
   - Upload 200+ documents
   - Check list scroll performance
   - Measure app startup time
4. Build v2 APK

#### Deliverable
- **v2.0.0 APK** with family features
- Bug fixes based on testing
- Updated user guide

#### Testing Checklist
- [ ] Family members can use independently
- [ ] No data loss during normal use
- [ ] Recycle bin saves documents correctly
- [ ] Version history works reliably
- [ ] App handles 200+ docs smoothly

---

### Phase 2 Review
**End Date:** November 29, 2025

**Success Criteria:**
- 3+ family members use app regularly
- Zero data loss incidents
- Version history saves you at least once
- Family gives positive feedback

**Risks & Mitigations:**
- **Risk:** Family accidentally shares wrong profile's docs
  - **Fix:** Add confirmation dialog for profile-specific docs
- **Risk:** Version history fills storage
  - **Fix:** Add max versions setting (keep last 5 only)

---

## 🧠 Phase 3: v3 - Smart Utilities

### Goals
Add automation (expiry reminders), backups, OCR/search, and basic analytics. Make it reliable for long-term use.

### Timeline
**Weeks 6-8 (Nov 30 - Dec 20, 2025)**

---

### Task 3.1: Background Expiry Reminders
**Duration:** 3 days (12-14 hours)  
**Dependencies:** v2 complete

#### What to Do
1. Add notification plugins:
   ```yaml
   flutter_local_notifications: ^16.1.0
   workmanager: ^0.5.2  # Better than alarm_manager for Android 12+
   timezone: ^0.9.2
   ```
2. Schedule daily background check:
   - Runs even when app closed
   - Queries docs expiring in next 30/15/7/1 days
3. Send notifications:
   - "PAN Card expires in 15 days - Renew now?"
   - Tap notification → Opens doc details
4. Notification settings:
   - Reminder frequency: 30/15/7 days before expiry
   - Quiet hours (no notifs 10 PM - 8 AM)
   - Per-category toggle (disable for receipts)
5. Archive expired docs prompt:
   - Notification: "License expired. Archive and upload new?"
   - One-tap → Move to "Expired" folder + open camera

#### Deliverable
- Reliable background notifications
- Multiple reminder intervals
- Smart archive workflow
- Notification settings

#### Testing Checklist
- [ ] Notif appears even after 24hrs closed
- [ ] Tap opens correct document
- [ ] Quiet hours respected
- [ ] Archive workflow smooth
- [ ] Works on Android 12+ (Doze mode)

---

### Task 3.2: Google Drive Backup & Restore
**Duration:** 4 days (14-16 hours)  
**Dependencies:** Task 3.1

#### What to Do
1. Add Drive plugins:
   ```yaml
   googleapis: ^11.4.0
   google_sign_in: ^6.1.5
   ```
2. Setup Google Cloud Console project:
   - Enable Drive API
   - Create OAuth 2.0 credentials
3. Implement backup:
   - Sign in with Google account
   - Create "DocVault Backups" folder in Drive
   - Upload structure:
     ```
     /DocVault Backups/
       - database_backup.db (SQLite export)
       - files/
           - doc_001.jpg
           - doc_002.pdf
       - metadata.json (profiles, settings)
     ```
   - Backup options:
     - Manual: "Backup Now" button
     - Auto: Daily at midnight (setting)
4. Implement restore:
   - Show Drive backups list with dates
   - Select backup → Download and replace local data
   - Verify integrity before replacing
5. Conflict handling:
   - If local newer: Ask "Keep local or restore backup?"
   - Show last backup date in settings

#### Deliverable
- Google Drive integration working
- Manual and auto backup
- Restore with safety checks
- Clear backup status indicator

#### Testing Checklist
- [ ] Can sign in to Google
- [ ] Backup uploads all files
- [ ] Restore downloads and works
- [ ] Auto backup runs overnight
- [ ] Multiple devices can restore same backup

---

### Task 3.3: Local Backup to Organized Folders
**Duration:** 2 days (6-8 hours)  
**Dependencies:** Task 3.2

#### What to Do
1. Create "Export to Folders" feature:
   - Destination: `/storage/emulated/0/DocVault Export/`
   - Structure mirrors your groups:
     ```
     /DocVault Export/
       /Personal IDs/
         - Aadhaar.jpg
         - PAN.pdf
       /Education/
         - Degree.pdf
       /Groups/
         /College Results/
           - Sem1.pdf
           - Sem2.pdf
     ```
2. Export options:
   - All documents
   - Selected groups only
   - With metadata JSON file
3. Use case: Easy manual backup to PC or external drive

#### Deliverable
- Folder export working
- Organized by categories/groups
- Fast export (progress indicator)

#### Testing Checklist
- [ ] Exported folders match structure
- [ ] Files have readable names
- [ ] Can import on new install
- [ ] Works with 300+ docs

---

### Task 3.4: OCR & Smart Tagging
**Duration:** 3 days (12-14 hours)  
**Dependencies:** Task 3.3

#### What to Do
1. Add ML Kit:
   ```yaml
   google_mlkit_text_recognition: ^0.11.0
   google_mlkit_image_labeling: ^0.10.0
   ```
2. Auto-OCR on image upload (optional setting):
   - Extract text from image
   - Store in `ocr_text` column (SQLite FTS5 for search)
   - Show extracted text in doc details
3. Smart category suggestions:
   - If text contains "PAN" → Suggest "Personal IDs"
   - If text contains "Invoice" → Suggest "Receipts"
4. Auto-tags from image labeling:
   - ML Kit labels images (e.g., "Document", "Receipt")
   - Store as tags for better search
5. Full-text search:
   - Search doc names, categories, AND OCR text
   - Highlight matching text

#### Deliverable
- OCR running on upload
- Smart category suggestions
- Powerful search including text
- Auto-tagging for images

#### Testing Checklist
- [ ] OCR extracts text from docs
- [ ] Search finds text inside images
- [ ] Category suggestions accurate
- [ ] OCR works offline
- [ ] Not too slow (< 3 seconds per image)

---

### Task 3.5: PDF Utilities (Basic)
**Duration:** 2 days (8-10 hours)  
**Dependencies:** Task 3.4

#### What to Do
1. Add PDF plugin:
   ```yaml
   pdf: ^3.10.6  # For creation
   printing: ^5.11.1  # For conversion
   ```
2. Image to PDF converter:
   - Select single/multiple images
   - Arrange order
   - Convert to single PDF
   - Save with custom name
3. Multi-image PDF:
   - Select all docs in group
   - Auto-create PDF with group name
   - Each doc becomes a page
4. PDF preview before saving

#### Deliverable
- Image → PDF conversion
- Multi-doc PDF creation
- PDF preview screen

#### Testing Checklist
- [ ] Single image converts to PDF
- [ ] 10-image PDF created successfully
- [ ] Page order correct
- [ ] PDF readable on other apps

---

### Task 3.6: Analytics & Access Logs
**Duration:** 2 days (6-8 hours)  
**Dependencies:** Task 3.5

#### What to Do
1. Private analytics (local only, no cloud):
   - Track document access frequency
   - Most viewed docs this month
   - Average time to find documents
   - Storage growth over time
2. Create "Insights" tab:
   - Charts showing usage patterns
   - "You accessed 'PAN Card' 12 times this month"
   - Storage breakdown by category
3. Access logs:
   - Simple table: Doc name, Action (viewed/shared), Timestamp
   - Filter by date range
   - Export as CSV for personal records

#### Deliverable
- Analytics dashboard
- Access logs screen
- CSV export

#### Testing Checklist
- [ ] Access count increments correctly
- [ ] Charts render smoothly
- [ ] No performance impact on app
- [ ] CSV export readable in Excel

---

### Task 3.7: Accessibility - Alt Text for Images
**Duration:** 2 days (6-8 hours)  
**Dependencies:** Task 3.6

#### What to Do
1. Use ML Kit Image Labeling:
   - On upload, generate description
   - Example: "A photograph of a government identification card"
   - Store in `alt_text` column
2. Edit alt text manually:
   - Doc details → Edit alt text field
3. Accessibility improvements:
   - All buttons have semantic labels
   - Images have alt text for screen readers
   - Minimum touch target 48x48 dp
4. Test with TalkBack (Android screen reader)

#### Deliverable
- Auto-generated alt text
- Manual edit option
- TalkBack compatibility

#### Testing Checklist
- [ ] Alt text generated for images
- [ ] Can edit alt text
- [ ] TalkBack reads all UI elements
- [ ] Navigation works with TalkBack

---

### Task 3.8: v3 Testing & Reliability Check
**Duration:** 3 days (10-12 hours)  
**Dependencies:** All Task 3.x complete

#### What to Do
1. Stress testing:
   - Add 500 documents
   - Enable all features
   - Use app for 1 week straight
   - Monitor battery usage
2. Backup/restore test:
   - Create backup with 200 docs
   - Uninstall app
   - Reinstall and restore
   - Verify all data intact
3. Notification testing:
   - Set 5 docs expiring in different intervals
   - Wait for notifications over several days
   - Check reliability
4. Family testing round 2:
   - Give v3 to family
   - Monitor for 2 weeks
   - Collect feedback

#### Deliverable
- **v3.0.0 APK** - Smart & Reliable
- Performance benchmarks documented
- Known issues list (non-critical)

#### Testing Checklist
- [ ] Handles 500+ docs smoothly
- [ ] Backup/restore works perfectly
- [ ] Notifications arrive reliably
- [ ] No battery drain issues
- [ ] Family satisfied with features

---

### Phase 3 Review
**End Date:** December 20, 2025

**Success Criteria:**
- App feels "smart" with automation
- You trust it with important docs (backups work)
- Search finds anything instantly
- No critical bugs in 2 weeks of use

**Risks & Mitigations:**
- **Risk:** Background jobs drain battery
  - **Fix:** Use WorkManager's battery-optimized scheduling
- **Risk:** OCR too slow
  - **Fix:** Make it optional, run in background thread
- **Risk:** Drive backup fails on poor connection
  - **Fix:** Add retry logic and resume uploads

---

## ✨ Phase 4: v4 - Pro Polish (Publish-Ready)

### Goals
Add advanced PDF tools, enhanced sharing, Firebase prep, and full accessibility. Make it ready for Play Store beta testing.

### Timeline
**Weeks 9-10 (Dec 21, 2025 - Jan 3, 2026)**

---

### Task 4.1: Advanced PDF Utilities
**Duration:** 3 days (12-14 hours)  
**Dependencies:** v3 complete

#### What to Do
1. Add professional PDF plugin:
   ```yaml
   syncfusion_flutter_pdf: ^24.1.41  # Free for small apps
   ```
2. PDF Tools screen (separate tab):
   
   **A. Merge PDFs**
   - Select 2+ PDFs from docs
   - Preview page order
   - Merge into single PDF
   - Save as new document

   **B. Extract Pages**
   - Open any PDF
   - Select pages to extract (checkboxes)
   - Save selection as new PDF
   - Option: Delete extracted pages from original

   **C. Compress PDF**
   - Select PDF
   - Choose quality: High/Medium/Low
   - Show before/after size
   - Replace or save as new

   **D. PDF Metadata Editor**
   - Edit title, author, subject
   - Set password protection
   - Add watermark (text or image)

3. Batch operations:
   - Compress all PDFs in category
   - Progress indicator for long operations

#### Deliverable
- Full PDF toolkit
- All operations working smoothly
- Professional-grade features

#### Testing Checklist
- [ ] Can merge 5 PDFs successfully
- [ ] Extract pages creates valid PDF
- [ ] Compression reduces size significantly
- [ ] Password-protected PDF opens correctly
- [ ] Batch compress handles 20+ PDFs

---

### Task 4.2: Enhanced Sharing & Export
**Duration:** 2 days (8-10 hours)  
**Dependencies:** Task 4.1

#### What to Do
1. Add advanced sharing plugin:
   ```yaml
   archive: ^3.4.9  # For ZIP creation
   qr_flutter: ^4.1.0  # QR code generation
   ```

2. **ZIP Export with Options**:
   - Select docs → "Export as ZIP"
   - Options dialog:
     - Include subfolder structure
     - Compress images (yes/no)
     - Encrypt ZIP (password)
   - Share or save to storage
   - Progress indicator for large exports

3. **QR Quick-Share** (Local Network):
   - Generate QR code for selected doc
   - Scanning opens link to temp local server
   - Recipient downloads file (expires in 5 min)
   - Perfect for sharing with nearby devices
   - No internet needed

4. **Email Templates**:
   - Share doc via email
   - Pre-filled subject: "Document: [Name]"
   - Add message template
   - Attach as PDF or original format

#### Deliverable
- ZIP export with encryption
- QR code sharing working
- Email templates
- Flexible sharing options

#### Testing Checklist
- [ ] ZIP created with 50 docs
- [ ] Encrypted ZIP opens with password
- [ ] QR share works between 2 devices
- [ ] Email attachment sends correctly
- [ ] All share methods reliable

---

### Task 4.3: Firebase Integration (Optional Auth)
**Duration:** 2 days (8-10 hours)  
**Dependencies:** Task 4.2

#### What to Do
This is **optional** infrastructure for future cloud features. Don't activate yet, just prepare.

1. Add Firebase:
   ```yaml
   firebase_core: ^2.24.2
   firebase_auth: ^4.15.3
   firebase_analytics: ^10.8.0  # Free tier
   ```
2. Setup Firebase Console:
   - Create project "DocVault"
   - Add Android app
   - Download google-services.json
3. Implement (but don't force):
   - Email/password auth (disabled by default)
   - Google sign-in option
   - Anonymous mode (default for now)
4. Analytics setup:
   - Track only essential events:
     - App opens
     - Feature usage (anonymized)
     - Crash reports
   - Clear privacy note: "Analytics help improve the app"
5. Future-ready:
   - Easy to add Cloud Firestore later
   - Ready for cross-device sync in v6

#### Deliverable
- Firebase configured but optional
- Analytics tracking basic events
- Auth infrastructure ready
- Privacy-focused implementation

#### Testing Checklist
- [ ] Firebase initializes without errors
- [ ] Analytics events appear in console
- [ ] App works fully without Firebase
- [ ] No performance impact

---

### Task 4.4: Full Accessibility Compliance
**Duration:** 2 days (6-8 hours)  
**Dependencies:** Task 4.3

#### What to Do
1. **Voice-over / TalkBack Full Support**:
   - All UI elements have semantic labels
   - Proper focus order
   - Announce state changes
   - Custom actions for complex widgets

2. **Visual Accessibility**:
   - High contrast mode toggle
   - Font size scaling (system setting respect)
   - Color-blind friendly palette
   - Minimum 4.5:1 contrast ratio

3. **Motor Accessibility**:
   - All touch targets ≥ 48x48 dp
   - No time-based interactions
   - Alternative to drag-and-drop
   - Keyboard navigation (external keyboard)

4. **Cognitive Accessibility**:
   - Simple, clear language
   - Confirmation dialogs for destructive actions
   - Consistent UI patterns
   - Loading indicators for long operations

5. **Test with Real Users**:
   - Ask elderly family member to test
   - Use TalkBack for full workflow
   - Test with large font size
   - Document accessibility issues

#### Deliverable
- WCAG 2.1 Level AA compliant
- TalkBack full navigation works
- Tested by real users
- Accessibility statement in app

#### Testing Checklist
- [ ] Can navigate entire app with TalkBack
- [ ] All images have alt text
- [ ] High contrast mode readable
- [ ] Elderly user completes task successfully
- [ ] No crashes with large fonts

---

### Task 4.5: Play Store Preparation
**Duration:** 3 days (10-12 hours)  
**Dependencies:** Task 4.4

#### What to Do
1. **App Icon & Branding**:
   - Design professional app icon (1024x1024)
   - Adaptive icon for Android
   - Splash screen
   - Use design tools: Figma (free) or Canva

2. **Screenshots & Promo Materials**:
   - 5-6 screenshots showing key features:
     1. Upload interface
     2. Priority sorting
     3. Family profiles
     4. Version history
     5. PDF tools
     6. Dark mode
   - Feature graphic (1024x500)
   - Promo video (optional, 30-60 sec)

3. **Store Listing Content**:
   - App title: "DocVault - Document Organizer"
   - Short description (80 chars):
     "Secure, smart document manager for families. Offline-first with cloud backup."
   - Full description (4000 chars):
     - Key features list
     - Family-friendly focus
     - Privacy guarantees
     - Use cases
   - Keywords: document, organizer, scanner, family, secure

4. **Privacy Policy & Terms**:
   - Write clear privacy policy:
     - What data collected (local only)
     - Optional cloud features
     - No third-party sharing
   - Host on GitHub Pages (free)
   - Terms of service (simple)

5. **Google Play Developer Account**:
   - Register ($25 one-time)
   - Set up merchant account (for future paid features)
   - Fill out required forms

6. **Build Signed APK/AAB**:
   - Generate signing key
   - Build release bundle:
     ```bash
     flutter build appbundle --release
     ```
   - Test on multiple devices

#### Deliverable
- Complete Play Store listing (not published yet)
- Professional branding assets
- Privacy policy hosted online
- Signed release bundle ready

#### Testing Checklist
- [ ] App icon looks good on all devices
- [ ] Screenshots clear and attractive
- [ ] Description compelling and accurate
- [ ] Privacy policy covers all features
- [ ] Signed bundle installs correctly

---

### Task 4.6: Beta Testing Program
**Duration:** 2 days (6-8 hours)  
**Dependencies:** Task 4.5

#### What to Do
1. **Closed Beta via Play Store**:
   - Upload AAB to Play Console
   - Create closed testing track
   - Add 10-15 beta testers (friends/family)
   - Set up feedback channel (Google Form)

2. **Beta Testing Guide**:
   - Send email to testers with instructions
   - Scenarios to test:
     - Upload 50+ documents
     - Use family profiles
     - Test backup/restore
     - Try all PDF tools
     - Check notifications work
   - Ask specific questions:
     - What's confusing?
     - What's missing?
     - Any crashes?
     - Would you pay for this?

3. **Feedback Loop**:
   - Weekly check-ins with testers
   - Prioritize bug fixes
   - Iterate based on feedback
   - Plan fixes for v4.1

4. **Analytics Review**:
   - Check Firebase Analytics
   - Which features used most?
   - Where do users drop off?
   - Crash reports analysis

#### Deliverable
- Beta program running
- 10+ active testers
- Feedback collected and analyzed
- Bug fix priorities set

#### Testing Checklist
- [ ] Testers can access beta
- [ ] Feedback form responses coming in
- [ ] Critical bugs identified
- [ ] Feature usage data collected
- [ ] 80%+ tester satisfaction

---

### Task 4.7: v4 Polish & Bug Fixes
**Duration:** 2 days (8-10 hours)  
**Dependencies:** Task 4.6

#### What to Do
1. Fix all critical bugs from beta testing
2. Performance optimizations:
   - Reduce app startup time
   - Optimize image loading
   - Database query optimization
   - Memory leak checks
3. UI refinements:
   - Smooth animations (60fps)
   - Consistent spacing/padding
   - Material Design 3 compliance
   - Loading states for all actions
4. Final touches:
   - Onboarding tutorial (first launch)
   - Tooltips for complex features
   - Help/FAQ section in app
   - "Rate us" prompt (after 10 uses)

#### Deliverable
- **v4.0.0 APK** - Production-ready
- All critical bugs fixed
- Polished user experience
- Beta tester approval

#### Testing Checklist
- [ ] Zero critical bugs
- [ ] App feels fast and smooth
- [ ] UI looks professional
- [ ] Beta testers give thumbs up
- [ ] Ready for public release

---

### Phase 4 Review
**End Date:** January 3, 2026

**Success Criteria:**
- Beta testers actively using app
- 90%+ would recommend to others
- No crashes in 2 weeks of testing
- Play Store listing complete
- Ready to publish publicly

**Risks & Mitigations:**
- **Risk:** Beta testers don't provide feedback
  - **Fix:** Incentivize with free premium (when added)
- **Risk:** Major bugs found late
  - **Fix:** Allocate 1 extra week buffer
- **Risk:** Play Store rejection
  - **Fix:** Review policies carefully, have backup plan

---

## 💰 Phase 5: v5 - Optional Monetization (Growth)

### Goals
If beta testing goes well and you decide to publish publicly, add revenue features. This phase is **completely optional**.

### Timeline
**Weeks 11+ (January 2026 onwards)**

---

### Task 5.1: Google Wallet Integration
**Duration:** 3 days (12-14 hours)  
**Dependencies:** v4 published, positive feedback

#### What to Do
This is your **unique selling point** - export docs to Google Wallet as digital cards!

1. **Setup Google Wallet API**:
   - Google Pay & Wallet Console
   - Create issuer account (may require business verification)
   - Generate API credentials
   - Add plugin:
     ```yaml
     wallet_passes: ^0.1.0  # Community plugin
     ```

2. **Pass Design**:
   - Create generic pass template
   - Fields:
     - Document name (e.g., "PAN Card")
     - Category badge
     - Document number (if extracted via OCR)
     - Expiry date (if set)
     - Thumbnail image
   - Barcode/QR code with doc ID (optional)

3. **Export Workflow**:
   - Document details → "Add to Wallet" button
   - For locked docs → Unlock first
   - Generate .pkpass file
   - Android Wallet app opens automatically
   - Pass saved to wallet

4. **Family Support**:
   - Each pass tagged with user name
   - "John's Aadhaar Card" vs "Sarah's Aadhaar Card"

5. **Update Notifications**:
   - When doc updated in app → Update wallet pass
   - When expiry near → Wallet notification

#### Deliverable
- Working Google Wallet integration
- Beautiful pass design
- Auto-updates synced
- Family member names on passes

#### Testing Checklist
- [ ] Pass appears in Google Wallet
- [ ] All fields display correctly
- [ ] Image thumbnail shows
- [ ] Updates sync to wallet
- [ ] Works for all doc types

---

### Task 5.2: Premium Tier (In-App Purchase)
**Duration:** 2 days (8-10 hours)  
**Dependencies:** Task 5.1

#### What to Do
1. **Add IAP Plugin**:
   ```yaml
   in_app_purchase: ^3.1.11
   purchases_flutter: ^6.20.0  # Alternative
   ```

2. **Google Play Billing Setup**:
   - Configure in Play Console
   - Create products:
     - **Premium Monthly**: $0.99/month
     - **Premium Yearly**: $9.99/year (17% discount)
     - **Lifetime**: $19.99 one-time

3. **Free vs Premium Features**:
   
   **Free Tier** (Always Available):
   - Unlimited local documents
   - All core features (upload, sort, groups, etc.)
   - Basic sharing
   - 1 Google Drive backup per week
   - 3 wallet exports per month

   **Premium Tier** (Paid):
   - Unlimited Google Drive backups (auto-sync)
   - Unlimited wallet exports
   - Priority email support
   - Advanced PDF tools (batch operations)
   - No ads (if you add ads to free tier)
   - Early access to new features
   - Cross-device sync (future)

4. **Paywall UI**:
   - "Unlock Premium" screen
   - Clear feature comparison
   - Special offer for beta testers (50% off)
   - Restore purchases button
   - Cancel anytime policy

5. **Ethical Monetization**:
   - No dark patterns
   - Cancel anytime
   - Refunds honored
   - Clear pricing
   - No data selling (state clearly)

#### Deliverable
- IAP working smoothly
- Fair free/premium split
- Professional paywall UI
- Subscription management

#### Testing Checklist
- [ ] Purchase flow works
- [ ] Premium features unlock immediately
- [ ] Restore purchases works
- [ ] Subscription auto-renews
- [ ] Cancellation honored

---

### Task 5.3: Ads for Free Tier (Optional)
**Duration:** 1 day (4-6 hours)  
**Dependencies:** Task 5.2

#### What to Do
Only add if you want free tier revenue. **Not recommended for family app** - skip this if focused on user experience.

1. Add AdMob:
   ```yaml
   google_mobile_ads: ^4.0.0
   ```
2. Ad placements (non-intrusive):
   - Small banner at bottom of dashboard
   - Interstitial after 10 document views
   - Native ad in PDF tools screen
3. Premium removes all ads

#### Deliverable
- Ads integrated
- Non-intrusive placement
- Premium removes ads

---

### Task 5.4: Advanced Features (Future Roadmap)
**Duration:** Ongoing (as needed)  
**Dependencies:** User requests, market research

#### Ideas for Future Updates

**A. AI Document Assistant** (v6):
- "Find all insurance docs from last year"
- "Show me docs I haven't viewed in 6 months"
- Chat interface for smart search
- Use on-device AI (Gemini Nano) - no cloud

**B. Cross-Device Sync** (v6):
- Real-time sync via Firebase
- Works on phone + tablet
- Conflict resolution

**C. Collaborative Groups** (v7):
- Share groups with family via link
- Each member has own app
- Changes sync across devices
- Permission levels (view/edit)

**D. Smart Categories** (v6):
- AI auto-categorizes on upload
- Learns from your patterns
- Suggests related documents

**E. Bulk Scanning** (v6):
- Multi-page scan mode
- Auto-crop each page
- Create single PDF
- 10x faster than single uploads

**F. Export Integrations** (v7):
- Export to OneNote
- Export to Evernote
- Export to Notion
- Markdown export for notes

**G. iOS Version** (v8):
- Port to iOS after Android stable
- Apple Wallet integration
- iCloud backup option

#### Prioritization
- Based on user requests
- Market demand
- Development effort
- Revenue potential

---

### Task 5.5: Marketing & Growth (Post-Launch)
**Duration:** Ongoing  
**Dependencies:** v5 published publicly

#### What to Do
1. **App Store Optimization (ASO)**:
   - Keyword research
   - Optimize listing based on search terms
   - A/B test screenshots
   - Encourage reviews (5-star target)

2. **Community Building**:
   - Create subreddit: r/DocVault
   - Discord server for support
   - YouTube tutorial videos
   - Blog posts about document organization

3. **Press Outreach**:
   - Submit to Product Hunt
   - Android Authority, XDA Developers
   - Local tech blogs
   - "Family-friendly app" angle

4. **Social Media**:
   - Twitter account for updates
   - Instagram for visual tips
   - LinkedIn for professional users
   - Reddit for honest feedback

5. **Partnerships**:
   - Reach out to productivity apps
   - Bundle deals
   - Affiliate program

6. **Metrics to Track**:
   - Daily active users (DAU)
   - Retention rate (Day 1, 7, 30)
   - Conversion to premium %
   - Revenue per user
   - Play Store rating

#### Deliverable
- Growing user base
- Positive reviews
- Revenue stream (if monetized)
- Community engagement

---

### Phase 5 Review
**Timeline:** Ongoing after public launch

**Success Criteria:**
- 1,000+ downloads in first month
- 4.5+ star rating on Play Store
- 5%+ conversion to premium (if applicable)
- Positive cash flow (covers costs)
- Active community

**Long-term Vision:**
- 100K+ users in Year 1
- Revenue: $500-1000/month (premium)
- Recognized as top document manager
- Potential acquisition interest

---

## 🛠️ Development Best Practices

### Code Organization
```
lib/
  ├── main.dart
  ├── models/          # Data models
  │   ├── document.dart
  │   ├── group.dart
  │   └── user_profile.dart
  ├── services/        # Business logic
  │   ├── database_service.dart
  │   ├── storage_service.dart
  │   └── backup_service.dart
  ├── screens/         # UI screens
  │   ├── home_screen.dart
  │   ├── upload_screen.dart
  │   └── settings_screen.dart
  ├── widgets/         # Reusable widgets
  │   ├── document_card.dart
  │   └── category_chip.dart
  └── utils/           # Helpers
      ├── constants.dart
      └── validators.dart
```

### Version Control Strategy
- Main branch: Stable releases only
- Develop branch: Active development
- Feature branches: One per task
- Tag releases: v1.0.0, v2.0.0, etc.
- Commit messages: "feat:", "fix:", "docs:"

### Testing Strategy
- Unit tests: All services and models
- Widget tests: Complex UI components
- Integration tests: Critical user flows
- Manual testing: Every release on real device

### Performance Guidelines
- Image compression: Max 2MB per file
- Database: Indexed queries only
- UI: 60fps target, no jank
- Memory: <100MB average usage
- Battery: <2% per hour background

---

## 📊 Risk Management

### Technical Risks
1. **SQLite Performance Degradation**
   - **When:** 1000+ documents
   - **Mitigation:** Proper indexing, query optimization
   - **Fallback:** Migrate to more robust DB

2. **Plugin Breaking Changes**
   - **When:** Flutter/plugin updates
   - **Mitigation:** Lock versions, test before updating
   - **Fallback:** Fork plugin if needed

3. **Storage Limitations**
   - **When:** Device low on space
   - **Mitigation:** Compress images, warn user early
   - **Fallback:** Cloud-only mode

### Business Risks
1. **Low User Adoption**
   - **Mitigation:** Strong ASO, quality screenshots
   - **Fallback:** Pivot to niche (e.g., student docs)

2. **Competition**
   - **Mitigation:** Unique features (Wallet, family)
   - **Fallback:** Focus on superior UX

3. **Monetization Failure**
   - **Mitigation:** Test pricing with beta users
   - **Fallback:** Keep it free, passion project

---

## 🎯 Success Milestones

### Personal Success (v1-v3)
- [ ] Use app daily for 30+ days
- [ ] Store 100+ personal documents
- [ ] Never lose a document
- [ ] Family members adopt it
- [ ] Feel confident in backups

### Public Success (v4-v5)
- [ ] 4.5+ stars on Play Store
- [ ] 1,000+ downloads in Month 1
- [ ] <1% crash rate
- [ ] 10+ positive reviews
- [ ] Featured on Android blog

### Financial Success (Optional)
- [ ] Break even on dev costs ($500)
- [ ] $100/month recurring revenue
- [ ] Profitable within 6 months
- [ ] Sustainable side income

---

## 📞 Support & Resources

### Learning Resources
- Flutter Docs: https://docs.flutter.dev
- SQLite Tutorial: https://www.sqlitetutorial.net
- Material Design 3: https://m3.material.io
- Firebase Docs: https://firebase.google.com/docs

### Community Help
- Stack Overflow: Tag [flutter]
- Reddit: r/FlutterDev
- Discord: Flutter Community
- YouTube: Flutter Channel

### Tools
- **IDE:** VS Code or Android Studio
- **Design:** Figma (free)
- **Analytics:** Firebase (free tier)
- **Hosting:** GitHub Pages (privacy policy)
- **Payment:** Google Play Billing

---

## 🚀 Final Thoughts

You've got an **exceptional plan** here. This isn't just a personal app anymore - it's a potential product that solves real problems:

1. **Document chaos** → Organized, searchable
2. **Family needs** → Multi-user, safe
3. **Expiry stress** → Automated reminders
4. **Data loss fear** → Backups, version history
5. **Wallet clutter** → Digital cards

**Your competitive advantages:**
- Netflix-style family profiles (unique!)
- Google Wallet export (nobody does this!)
- Version history + extended undo (safety)
- Offline-first (works anywhere)
- Student-friendly (you understand the need)

**Timeline Reality Check:**
- v1-v3 = Your personal tool (8-12 weeks)
- v4 = Publish-ready (2 weeks)
- v5 = Optional monetization (ongoing)

**My honest advice:**
1. Build v1-v3 for yourself, no pressure
2. Let family use v3 for 1-2 months
3. If they love it → Polish to v4 and publish
4. If feedback is great → Add monetization in v5
5. If it stays personal → You still have an amazing tool!

**Remember:** Even if you never publish, you'll have built:
- A production-grade Flutter app
- Real-world database experience
- Cloud integration knowledge
- A tool that saves you time daily

That alone is worth the 150-200 hours of work.

Now go build it! Start with Task 1.1 today. 🎉

---

**Document Version:** 1.0.0  
**Last Updated:** October 25, 2025  
**Next Review:** After v1 completion (Nov 15, 2025)