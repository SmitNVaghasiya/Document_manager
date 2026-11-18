# DocVault - Complete Database Schema Design

## Overview
This document defines the complete SQLite database structure for DocVault, supporting all features from v1 through v5.

**Database Type:** SQLite 3  
**ORM:** sqflite (Flutter plugin)  
**Location:** App's documents directory  
**Encryption:** Optional (flutter_secure_storage for key)

---

## Design Principles

1. **Normalization:** 3NF to avoid data redundancy
2. **Referential Integrity:** Foreign keys with CASCADE
3. **Soft Deletes:** Use flags instead of actual deletion
4. **Timestamps:** Track creation and modification
5. **Indexing:** On frequently queried columns
6. **Future-Proof:** Extensible schema for cloud sync

---

## Schema Version History

| Version | Date | Changes |
|---------|------|---------|
| 1.0 | v1 (Nov 2025) | Initial schema - documents, groups, categories |
| 2.0 | v2 (Nov 2025) | Added user_profiles, document_versions, recycle_bin |
| 3.0 | v3 (Dec 2025) | Added expiry tracking, OCR text, analytics logs |
| 4.0 | v4 (Jan 2026) | Added Firebase sync fields, accessibility metadata |
| 5.0 | v5 (Jan 2026+) | Added premium features, wallet export tracking |

---

## Table Definitions

### 1. user_profiles
**Purpose:** Store family member profiles (Netflix-style)

```sql
CREATE TABLE user_profiles (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL,
    avatar_color TEXT NOT NULL DEFAULT '#2196F3',  -- Material Blue
    is_active INTEGER NOT NULL DEFAULT 0,          -- Current selected profile
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    
    -- v4: Cloud sync
    firebase_uid TEXT,                              -- Link to Firebase user
    last_synced_at DATETIME,
    
    UNIQUE(name)  -- No duplicate profile names
);

-- Indexes
CREATE INDEX idx_user_profiles_active ON user_profiles(is_active);
CREATE INDEX idx_user_profiles_firebase ON user_profiles(firebase_uid);
```

**Sample Data:**
```sql
INSERT INTO user_profiles (name, avatar_color) VALUES
    ('You', '#2196F3'),
    ('Dad', '#4CAF50'),
    ('Mom', '#F44336'),
    ('Sister', '#9C27B0');
```

---

### 2. categories
**Purpose:** Predefined and custom document categories

```sql
CREATE TABLE categories (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL,
    icon TEXT NOT NULL DEFAULT 'folder',           -- Material icon name
    color TEXT NOT NULL DEFAULT '#757575',         -- Grey
    is_system INTEGER NOT NULL DEFAULT 1,          -- System vs custom
    display_order INTEGER NOT NULL DEFAULT 0,       -- Sort order
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    UNIQUE(name)
);

-- Indexes
CREATE INDEX idx_categories_order ON categories(display_order);
```

**Sample Data:**
```sql
INSERT INTO categories (name, icon, color, is_system, display_order) VALUES
    ('Personal IDs', 'badge', '#2196F3', 1, 1),
    ('Education', 'school', '#4CAF50', 1, 2),
    ('Financial', 'account_balance', '#FF9800', 1, 3),
    ('Medical', 'local_hospital', '#F44336', 1, 4),
    ('Receipts', 'receipt', '#9E9E9E', 1, 5),
    ('Travel', 'flight', '#00BCD4', 1, 6),
    ('Legal', 'gavel', '#795548', 1, 7),
    ('Other', 'folder_open', '#607D8B', 1, 8);
```

---

### 3. groups
**Purpose:** Organize documents into collections (e.g., "College Results", "Bank Documents")

```sql
CREATE TABLE groups (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL,
    description TEXT,
    display_order INTEGER,                          -- Manual numbering (G1, G2, etc.)
    is_locked INTEGER NOT NULL DEFAULT 0,           -- Require unlock to view/edit
    lock_timeout_seconds INTEGER DEFAULT 300,       -- Auto-relock after 5 min
    last_unlocked_at DATETIME,                      -- Track unlock time
    
    -- Sharing
    is_shared INTEGER NOT NULL DEFAULT 0,           -- Visible to all profiles
    user_profile_id INTEGER,                        -- Owner (if not shared)
    
    -- Metadata
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    
    -- v4: Cloud sync
    firebase_id TEXT,
    last_synced_at DATETIME,
    
    FOREIGN KEY (user_profile_id) REFERENCES user_profiles(id) ON DELETE SET NULL
);

-- Indexes
CREATE INDEX idx_groups_owner ON groups(user_profile_id);
CREATE INDEX idx_groups_shared ON groups(is_shared);
CREATE INDEX idx_groups_order ON groups(display_order);
CREATE INDEX idx_groups_firebase ON groups(firebase_id);
```

---

### 4. documents
**Purpose:** Core table storing all document metadata

```sql
CREATE TABLE documents (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    
    -- Basic Info
    name TEXT NOT NULL,
    original_filename TEXT,
    file_path TEXT NOT NULL,                        -- Local storage path
    file_type TEXT NOT NULL,                        -- 'image', 'pdf', 'other'
    file_size_bytes INTEGER NOT NULL,
    thumbnail_path TEXT,                            -- For quick preview
    
    -- Organization
    category_id INTEGER NOT NULL,
    group_id INTEGER,                               -- NULL if ungrouped
    user_profile_id INTEGER NOT NULL,               -- Owner
    
    -- Priority System (Your 3-Tier Logic)
    priority_order INTEGER,                         -- NULL = not priority, 1-10 = fixed top
    is_loved INTEGER NOT NULL DEFAULT 0,            -- Tier 2: Loved docs
    is_needed INTEGER NOT NULL DEFAULT 0,           -- Tier 2: Needed docs
    
    -- Expiry Tracking
    expiry_date DATE,                               -- NULL if no expiry
    expiry_notified INTEGER NOT NULL DEFAULT 0,     -- Reminder sent flag
    is_expired INTEGER NOT NULL DEFAULT 0,          -- Auto-updated by triggers
    
    -- v3: OCR & Search
    ocr_text TEXT,                                  -- Extracted text
    auto_tags TEXT,                                 -- JSON array: ["invoice", "receipt"]
    ocr_language TEXT DEFAULT 'en',
    
    -- v4: Accessibility
    alt_text TEXT,                                  -- For screen readers
    
    -- Status & Lifecycle
    is_deleted INTEGER NOT NULL DEFAULT 0,          -- Soft delete
    deleted_at DATETIME,
    version_number INTEGER NOT NULL DEFAULT 1,      -- Current version
    
    -- Timestamps
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    last_viewed_at DATETIME,                        -- For analytics
    view_count INTEGER NOT NULL DEFAULT 0,
    
    -- v4: Cloud sync
    firebase_id TEXT,
    cloud_url TEXT,                                 -- Drive/Firebase storage URL
    last_synced_at DATETIME,
    sync_status TEXT DEFAULT 'local',               -- 'local', 'synced', 'conflict'
    
    -- v5: Wallet Export
    wallet_pass_id TEXT,                            -- Google Wallet pass ID
    last_exported_to_wallet DATETIME,
    
    FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE RESTRICT,
    FOREIGN KEY (group_id) REFERENCES groups(id) ON DELETE SET NULL,
    FOREIGN KEY (user_profile_id) REFERENCES user_profiles(id) ON DELETE CASCADE
);

-- Indexes (Critical for performance!)
CREATE INDEX idx_documents_category ON documents(category_id);
CREATE INDEX idx_documents_group ON documents(group_id);
CREATE INDEX idx_documents_user ON documents(user_profile_id);
CREATE INDEX idx_documents_priority ON documents(priority_order) WHERE priority_order IS NOT NULL;
CREATE INDEX idx_documents_loved ON documents(is_loved) WHERE is_loved = 1;
CREATE INDEX idx_documents_needed ON documents(is_needed) WHERE is_needed = 1;
CREATE INDEX idx_documents_expiry ON documents(expiry_date) WHERE expiry_date IS NOT NULL;
CREATE INDEX idx_documents_deleted ON documents(is_deleted);
CREATE INDEX idx_documents_created ON documents(created_at);
CREATE INDEX idx_documents_firebase ON documents(firebase_id);

-- Full-Text Search Index (v3)
CREATE VIRTUAL TABLE documents_fts USING fts5(
    name,
    ocr_text,
    auto_tags,
    content=documents,
    content_rowid=id
);

-- Trigger to keep FTS in sync
CREATE TRIGGER documents_fts_insert AFTER INSERT ON documents BEGIN
    INSERT INTO documents_fts(rowid, name, ocr_text, auto_tags)
    VALUES (new.id, new.name, new.ocr_text, new.auto_tags);
END;

CREATE TRIGGER documents_fts_update AFTER UPDATE ON documents BEGIN
    UPDATE documents_fts SET name = new.name, ocr_text = new.ocr_text, auto_tags = new.auto_tags
    WHERE rowid = new.id;
END;

CREATE TRIGGER documents_fts_delete AFTER DELETE ON documents BEGIN
    DELETE FROM documents_fts WHERE rowid = old.id;
END;
```

---

### 5. document_versions
**Purpose:** Store version history when documents are updated

```sql
CREATE TABLE document_versions (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    document_id INTEGER NOT NULL,
    version_number INTEGER NOT NULL,
    file_path TEXT NOT NULL,                        -- Old file location
    file_size_bytes INTEGER NOT NULL,
    notes TEXT,                                     -- User notes about version
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by_profile_id INTEGER,                  -- Who made the change
    
    -- Change tracking
    change_type TEXT NOT NULL,                      -- 'update', 'edit', 'replace'
    changes_description TEXT,                       -- What changed
    
    FOREIGN KEY (document_id) REFERENCES documents(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by_profile_id) REFERENCES user_profiles(id) ON DELETE SET NULL
);

-- Indexes
CREATE INDEX idx_versions_document ON document_versions(document_id, version_number DESC);
CREATE INDEX idx_versions_created ON document_versions(created_at);
```

**Usage Example:**
When user updates resume:
1. Copy current file to versions folder
2. Insert row: `document_id=5, version_number=1, file_path='versions/resume_v1.pdf'`
3. Update documents table with new file
4. Increment `version_number` to 2

---

### 6. recycle_bin (Soft Deletes)
**Purpose:** Temporary storage for deleted documents (extended undo)

```sql
CREATE TABLE recycle_bin (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    document_id INTEGER NOT NULL,                   -- Original document ID
    
    -- Snapshot of deleted document (denormalized for restore)
    name TEXT NOT NULL,
    file_path TEXT NOT NULL,
    category_name TEXT,
    group_name TEXT,
    user_profile_name TEXT,
    
    -- Deletion info
    deleted_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    deleted_by_profile_id INTEGER,
    deletion_reason TEXT,                           -- 'user_delete', 'expired_cleanup', etc.
    
    -- Retention
    auto_delete_at DATETIME NOT NULL,               -- Based on user setting
    
    FOREIGN KEY (document_id) REFERENCES documents(id) ON DELETE CASCADE,
    FOREIGN KEY (deleted_by_profile_id) REFERENCES user_profiles(id) ON DELETE SET NULL
);

-- Indexes
CREATE INDEX idx_recycle_deleted ON recycle_bin(deleted_at);
CREATE INDEX idx_recycle_auto_delete ON recycle_bin(auto_delete_at);
```

**Retention Logic:**
- User setting: 7 days / 1 month / 6 months / 12 months
- `auto_delete_at` = `deleted_at` + retention period
- Background job runs daily to permanently delete expired items

---

### 7. analytics_logs
**Purpose:** Track document access for insights (v3)

```sql
CREATE TABLE analytics_logs (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    document_id INTEGER NOT NULL,
    user_profile_id INTEGER NOT NULL,
    action TEXT NOT NULL,                           -- 'view', 'share', 'edit', 'export'
    action_metadata TEXT,                           -- JSON: {"shared_via": "whatsapp"}
    timestamp DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    FOREIGN KEY (document_id) REFERENCES documents(id) ON DELETE CASCADE,
    FOREIGN KEY (user_profile_id) REFERENCES user_profiles(id) ON DELETE CASCADE
);

-- Indexes
CREATE INDEX idx_logs_document ON analytics_logs(document_id);
CREATE INDEX idx_logs_user ON analytics_logs(user_profile_id);
CREATE INDEX idx_logs_timestamp ON analytics_logs(timestamp);
CREATE INDEX idx_logs_action ON analytics_logs(action);
```

**Privacy Note:** All analytics are local only, never sent to server.

---

### 8. app_settings
**Purpose:** Store user preferences (using Hive as key-value store is also fine)

```sql
CREATE TABLE app_settings (
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL,
    type TEXT NOT NULL,                             -- 'string', 'int', 'bool', 'json'
    updated_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- Sample settings
INSERT INTO app_settings (key, value, type) VALUES
    ('app_password_hash', '', 'string'),
    ('biometric_enabled', 'false', 'bool'),
    ('dark_mode', 'system', 'string'),              -- 'light', 'dark', 'system'
    ('default_category_id', '1', 'int'),
    ('recycle_bin_retention_days', '7', 'int'),
    ('notification_expiry_days', '30,15,7', 'string'),  -- CSV
    ('auto_backup_enabled', 'false', 'bool'),
    ('last_backup_timestamp', '0', 'int'),
    ('storage_quota_mb', '500', 'int'),
    ('ocr_enabled', 'true', 'bool'),
    ('ocr_language', 'en', 'string'),
    ('analytics_enabled', 'true', 'bool'),
    ('firebase_uid', '', 'string'),
    ('premium_status', 'free', 'string');            -- 'free', 'premium_monthly', 'premium_yearly', 'lifetime'
```

**Alternative:** Use Hive for settings (faster for simple key-value)
```dart
// Hive Box: settings
await Hive.openBox('settings');
var box = Hive.box('settings');
box.put('dark_mode', 'dark');
```

---

### 9. expiry_reminders (v3)
**Purpose:** Track which reminders have been sent

```sql
CREATE TABLE expiry_reminders (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    document_id INTEGER NOT NULL,
    reminder_type TEXT NOT NULL,                    -- '30_days', '15_days', '7_days', '1_day', 'expired'
    sent_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    acknowledged INTEGER NOT NULL DEFAULT 0,        -- User clicked notification
    
    FOREIGN KEY (document_id) REFERENCES documents(id) ON DELETE CASCADE
);

-- Indexes
CREATE INDEX idx_reminders_document ON expiry_reminders(document_id);
CREATE INDEX idx_reminders_sent ON expiry_reminders(sent_at);
```

**Logic:**
- Background job checks `documents.expiry_date` daily
- If reminder needed and not in `expiry_reminders` → Send notification
- Insert row to prevent duplicate reminders

---

### 10. sync_queue (v4 - Future)
**Purpose:** Queue for cloud sync operations

```sql
CREATE TABLE sync_queue (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    entity_type TEXT NOT NULL,                      -- 'document', 'group', 'profile'
    entity_id INTEGER NOT NULL,
    operation TEXT NOT NULL,                        -- 'create', 'update', 'delete'
    payload TEXT NOT NULL,                          -- JSON of data to sync
    status TEXT NOT NULL DEFAULT 'pending',         -- 'pending', 'syncing', 'synced', 'failed'
    retry_count INTEGER NOT NULL DEFAULT 0,
    error_message TEXT,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    synced_at DATETIME
);

-- Indexes
CREATE INDEX idx_sync_status ON sync_queue(status);
CREATE INDEX idx_sync_created ON sync_queue(created_at);
```

---

### 11. wallet_exports (v5)
**Purpose:** Track documents exported to Google Wallet

```sql
CREATE TABLE wallet_exports (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    document_id INTEGER NOT NULL,
    wallet_pass_id TEXT NOT NULL,                   -- Google Wallet unique ID
    exported_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    last_updated_at DATETIME,
    status TEXT NOT NULL DEFAULT 'active',          -- 'active', 'expired', 'revoked'
    
    FOREIGN KEY (document_id) REFERENCES documents(id) ON DELETE CASCADE,
    
    UNIQUE(document_id)  -- One wallet pass per document
);

-- Indexes
CREATE INDEX idx_wallet_pass ON wallet_exports(wallet_pass_id);
CREATE INDEX idx_wallet_status ON wallet_exports(status);
```

---

## Database Migrations

### Migration System
Use sqflite migrations for schema updates:

```dart
class DatabaseHelper {
  static const int _currentVersion = 5;
  
  Future<Database> initDatabase() async {
    return openDatabase(
      'docvault.db',
      version: _currentVersion,
      onCreate: _createDb,
      onUpgrade: _upgradeDb,
    );
  }
  
  Future<void> _createDb(Database db, int version) async {
    // Run all CREATE TABLE statements
    await db.execute('''CREATE TABLE user_profiles (...)''');
    await db.execute('''CREATE TABLE categories (...)''');
    // ... all tables
  }
  
  Future<void> _upgradeDb(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // v1 → v2: Add user_profiles and document_versions
      await db.execute('''CREATE TABLE user_profiles (...)''');
      await db.execute('''ALTER TABLE documents ADD COLUMN user_profile_id INTEGER''');
    }
    
    if (oldVersion < 3) {
      // v2 → v3: Add OCR and analytics
      await db.execute('''ALTER TABLE documents ADD COLUMN ocr_text TEXT''');
      await db.execute('''CREATE TABLE analytics_logs (...)''');
    }
    
    if (oldVersion < 4) {
      // v3 → v4: Add Firebase sync fields
      await db.execute('''ALTER TABLE documents ADD COLUMN firebase_id TEXT''');
    }
    
    if (oldVersion < 5) {
      // v4 → v5: Add wallet tracking
      await db.execute('''CREATE TABLE wallet_exports (...)''');
    }
  }
}
```

---

## Queries for Your 3-Tier Priority System

### Home Screen Query (Your Exact Logic)

```sql
-- Tier 1: Fixed Top Priorities (sorted by priority_order)
SELECT * FROM documents
WHERE is_deleted = 0 
  AND user_profile_id = ? 
  AND priority_order IS NOT NULL
ORDER BY priority_order ASC;

-- Tier 2: Loved/Needed Documents (with user-selected filter)
-- Filter: Newest First
SELECT * FROM documents
WHERE is_deleted = 0 
  AND user_profile_id = ?
  AND priority_order IS NULL
  AND (is_loved = 1 OR is_needed = 1)
ORDER BY created_at DESC;

-- Filter: Oldest First
SELECT * FROM documents
WHERE is_deleted = 0 
  AND user_profile_id = ?
  AND priority_order IS NULL
  AND (is_loved = 1 OR is_needed = 1)
ORDER BY created_at ASC;

-- Filter: Alphabetical
SELECT * FROM documents
WHERE is_deleted = 0 
  AND user_profile_id = ?
  AND priority_order IS NULL
  AND (is_loved = 1 OR is_needed = 1)
ORDER BY name COLLATE NOCASE ASC;

-- Tier 3: Other Documents (same filters as Tier 2)
SELECT * FROM documents
WHERE is_deleted = 0 
  AND user_profile_id = ?
  AND priority_order IS NULL
  AND is_loved = 0 
  AND is_needed = 0
ORDER BY created_at DESC;  -- Or ASC, or name
```

### Dart Service Example

```dart
class DocumentService {
  Future<List<Document>> getHomeScreenDocuments({
    required int profileId,
    required SortOrder tier2Sort,
    required SortOrder tier3Sort,
  }) async {
    final db = await DatabaseHelper.instance.database;
    
    // Tier 1: Priorities
    final tier1 = await db.query(
      'documents',
      where: 'is_deleted = 0 AND user_profile_id = ? AND priority_order IS NOT NULL',
      whereArgs: [profileId],
      orderBy: 'priority_order ASC',
    );
    
    // Tier 2: Loved/Needed
    final tier2OrderBy = _getSortClause(tier2Sort);
    final tier2 = await db.query(
      'documents',
      where: 'is_deleted = 0 AND user_profile_id = ? AND priority_order IS NULL AND (is_loved = 1 OR is_needed = 1)',
      whereArgs: [profileId],
      orderBy: tier2OrderBy,
    );
    
    // Tier 3: Others
    final tier3OrderBy = _getSortClause(tier3Sort);
    final tier3 = await db.query(
      'documents',
      where: 'is_deleted = 0 AND user_profile_id = ? AND priority_order IS NULL AND is_loved = 0 AND is_needed = 0',
      whereArgs: [profileId],
      orderBy: tier3OrderBy,
    );
    
    // Combine and convert to models
    return [
      ...tier1.map((e) => Document.fromMap(e)),
      ...tier2.map((e) => Document.fromMap(e)),
      ...tier3.map((e) => Document.fromMap(e)),
    ];
  }
  
  String _getSortClause(SortOrder order) {
    switch (order) {
      case SortOrder.newest:
        return 'created_at DESC';
      case SortOrder.oldest:
        return 'created_at ASC';
      case SortOrder.alphabetical:
        return 'name COLLATE NOCASE ASC';
    }
  }
}
```

---

## Performance Optimization

### Query Optimization Tips

1. **Use EXPLAIN QUERY PLAN** to check index usage:
```sql
EXPLAIN QUERY PLAN
SELECT * FROM documents WHERE user_profile_id = 1 AND is_deleted = 0;
```

2. **Compound Indexes** for common filters:
```sql
CREATE INDEX idx_documents_user_deleted ON documents(user_profile_id, is_deleted);
```

3. **Limit Results** for lists:
```sql
SELECT * FROM documents LIMIT 50 OFFSET 0;  -- Pagination
```

4. **Avoid SELECT \***, specify columns:
```sql
SELECT id, name, thumbnail_path, category_id FROM documents WHERE ...;
```

---

## Backup Strategy

### SQLite Database Backup

```dart
Future<void> backupDatabase() async {
  final dbPath = await getDatabasesPath();
  final source = File('$dbPath/docvault.db');
  
  // Local backup
  final backupDir = await getApplicationDocumentsDirectory();
  final timestamp = DateTime.now().toIso8601String();
  final backup = File('${backupDir.path}/backups/docvault_$timestamp.db');
  await source.copy(backup.path);
  
  // Google Drive backup (v3)
  await _uploadToDrive(backup);
}
```

### Restore Database

```dart
Future<void> restoreDatabase(File backupFile) async {
  final dbPath = await getDatabasesPath();
  final target = File('$dbPath/docvault.db');
  
  // Verify backup integrity
  final db = await openDatabase(backupFile.path, readOnly: true);
  final version = await db.getVersion();
  await db.close();
  
  if (version > 0) {
    await backupFile.copy(target.path);
    print('Database restored successfully');
  }
}
```

---

## Data Integrity Rules

### Triggers for Auto-Updates

```sql
-- Auto-update 'updated_at' timestamp
CREATE TRIGGER update_documents_timestamp 
AFTER UPDATE ON documents
BEGIN
    UPDATE documents SET updated_at = CURRENT_TIMESTAMP WHERE id = NEW.id;
END;

-- Auto-mark expired documents
CREATE TRIGGER check_expiry 
AFTER UPDATE OF expiry_date ON documents
BEGIN
    UPDATE documents 
    SET is_expired = (NEW.expiry_date < DATE('now'))
    WHERE id = NEW.id;
END;

-- Soft delete cascade to recycle_bin
CREATE TRIGGER soft_delete_document
AFTER UPDATE OF is_deleted ON documents
WHEN NEW.is_deleted = 1 AND OLD.is_deleted = 0
BEGIN
    INSERT INTO recycle_bin (
        document_id, name, file_path, deleted_at, auto_delete_at
    ) VALUES (
        NEW.id, NEW.name, NEW.file_path, CURRENT_TIMESTAMP,
        DATETIME('now', '+7 days')  -- Default 7 days retention
    );
END;
```

---

## Testing Queries

### Seed Data Script (For Testing)

```sql
-- Clear existing data
DELETE FROM documents;
DELETE FROM groups;
DELETE FROM categories;
DELETE FROM user_profiles;

-- Create test profiles
INSERT INTO user_profiles (name, avatar_color) VALUES
    ('Test User', '#2196F3'),
    ('Family Member', '#4CAF50');

-- Create test categories (use existing system categories)

-- Create test groups
INSERT INTO groups (name, user_profile_id, is_shared) VALUES
    ('College Documents', 1, 0),
    ('Bank Statements', 1, 0),
    ('Shared Family Docs', 1, 1);

-- Create test documents
INSERT INTO documents (
    name, file_path, file_type, file_size_bytes, category_id, user_profile_id,
    priority_order, is_loved, is_needed, expiry_date
) VALUES
    ('Aadhaar Card', '/files/aadhaar.jpg', 'image', 1024000, 1, 1, 1, 0, 0, NULL),
    ('PAN Card', '/files/pan.jpg', 'image', 512000, 1, 1, 2, 0, 0, '2027-12-31'),
    ('Degree Certificate', '/files/degree.pdf', 'pdf', 2048000, 2, 1, NULL, 1, 0, NULL),
    ('Resume Latest', '/files/resume.pdf', 'pdf', 256000, 2, 1, NULL, 0, 1, NULL),
    ('Random Receipt', '/files/receipt1.jpg', 'image', 128000, 5, 1, NULL, 0, 0, NULL);
```

---

## Storage Estimates

### Space Calculations

**Per Document:**
- Metadata in SQLite: ~1 KB
- Average image (compressed): 1-2 MB
- Average PDF: 0.5-5 MB

**Example:**
- 500 documents
- 50% images (1.5 MB avg) = 375 MB
- 50% PDFs (2 MB avg) = 500 MB
- Total files: ~875 MB
- Database: ~5 MB
- **Total storage: ~880 MB**

**Recommendation:** Warn user if approaching device storage limit.

---

## Security Considerations

### Encryption (v4 Optional)

```dart
import 'package:sqflite_sqlcipher