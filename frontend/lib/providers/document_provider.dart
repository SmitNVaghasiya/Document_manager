import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/category.dart';
import '../models/document.dart';
import '../models/document_group.dart';
import '../models/profile.dart';
import '../services/auth_service.dart';
import '../services/file_service.dart';
import '../services/notification_service.dart';
import '../services/storage_service.dart';
import '../utils/constants.dart';

/// Single source of truth for the vault. Screens mutate model objects and
/// call [save]; everything else (folder layout, manifest, reminders) follows.
class DocumentProvider extends ChangeNotifier {
  DocumentProvider({StorageService? storage, FileService? files, NotificationService? notifications, AuthService? auth})
    : storage = storage ?? StorageService(),
      files = files ?? FileService(),
      notifications = notifications ?? NotificationService(),
      auth = auth ?? AuthService();

  final StorageService storage;
  final FileService files;
  final NotificationService notifications;
  final AuthService auth;
  static const _uuid = Uuid();

  VaultData data = VaultData();
  String? root;
  bool ready = false;
  String? loadError;
  SortOrder sort = SortOrder.priority;
  bool appLock = false;

  /// null = "Everyone".
  String? activeProfileId;
  bool bannerDismissed = false;
  final Set<String> _unlockedProfiles = {};

  bool get hasVault => root != null;

  // ---------------------------------------------------------------- setup

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    sort = SortOrder.values.asNameMap()[prefs.getString(AppConstants.prefSort)] ?? SortOrder.priority;
    appLock = prefs.getBool(AppConstants.prefAppLock) ?? false;
    try {
      await notifications.init();
    } catch (_) {}
    final path = prefs.getString(AppConstants.prefVaultPath);
    if (path != null) {
      try {
        final d = await storage.read(path);
        if (d == null) {
          loadError = 'Your vault folder was not found at ${storage.displayPath(path)}. Restore it or start a new one.';
        } else {
          data = d;
          root = path;
        }
      } catch (e) {
        loadError = 'Could not read your vault: $e';
      }
    }
    ready = true;
    notifyListeners();
    if (hasVault) unawaited(_reschedule());
  }

  Future<void> _setRoot(String path) async {
    root = path;
    loadError = null;
    activeProfileId = null;
    _unlockedProfiles.clear();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.prefVaultPath, path);
  }

  /// Creates a vault (or opens one already at [path]).
  Future<void> createVault(String path, String myName) async {
    await Directory(path).create(recursive: true);
    data =
        await storage.read(path) ??
        VaultData(
          profiles: [Profile(id: _uuid.v4(), name: myName.trim(), relation: 'Me', isMe: true)],
        );
    await storage.write(path, data);
    await _setRoot(path);
    notifyListeners();
    await notifications.requestPermission();
    unawaited(_reschedule());
  }

  Future<VaultData?> scan(String path) async {
    try {
      return await storage.read(path);
    } catch (_) {
      return null;
    }
  }

  /// Opens an existing vault folder, e.g. copied from an old phone.
  /// Locks use this device's fingerprint/PIN, so they are cleared.
  Future<void> restoreFrom(String path) async {
    final d = await storage.read(path);
    if (d == null) throw const FileSystemException('No docvault.json in that folder');
    for (final pr in d.profiles) {
      pr.locked = false;
    }
    if (!d.profiles.any((e) => e.isMe)) {
      d.profiles.insert(0, Profile(id: _uuid.v4(), name: 'Me', relation: 'Me', isMe: true));
    }
    data = d;
    await _setRoot(path);
    await storage.write(path, data);
    notifyListeners();
    await notifications.requestPermission();
    unawaited(_reschedule());
  }

  /// Unpacks a backup zip next to the default vault location and returns
  /// the folder holding its docvault.json (null if none).
  Future<String?> unpackBackup(String zipPath) async {
    final base = p.dirname(await storage.defaultVaultPath(shared: false));
    final stamp = DateTime.now().toIso8601String().substring(0, 19).replaceAll(':', '-');
    final out = p.join(base, 'DocVault restore $stamp');
    await files.unzip(zipPath, out);
    await for (final e in Directory(out).list(recursive: true)) {
      if (e is File && p.basename(e.path) == AppConstants.manifestName) return p.dirname(e.path);
    }
    return null;
  }

  // ---------------------------------------------------------------- queries

  List<Profile> get profiles => data.profiles;
  Profile get me => data.profiles.firstWhere((e) => e.isMe, orElse: () => data.profiles.first);
  Profile? profileById(String? id) => data.profiles.where((e) => e.id == id).firstOrNull;
  Group? groupById(String? id) => id == null ? null : data.groups.where((e) => e.id == id).firstOrNull;
  Profile? get activeProfile => profileById(activeProfileId);

  bool isUnlocked(Profile pr) => !pr.locked || _unlockedProfiles.contains(pr.id);

  bool _visibleProfile(String profileId) {
    final pr = profileById(profileId);
    if (pr != null && !isUnlocked(pr)) return false;
    return activeProfileId == null || profileId == activeProfileId;
  }

  Iterable<Doc> get _active => data.docs.where((d) => !d.isArchived && _visibleProfile(d.profileId));

  List<Doc> sorted(Iterable<Doc> docs, [SortOrder? by]) {
    final list = docs.toList();
    int byExpiry(Doc a, Doc b) {
      if (a.expiry == null && b.expiry == null) return b.addedAt.compareTo(a.addedAt);
      if (a.expiry == null) return 1;
      if (b.expiry == null) return -1;
      return a.expiry!.compareTo(b.expiry!);
    }

    switch (by ?? sort) {
      case SortOrder.priority:
        list.sort((a, b) {
          if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
          if (a.pinned) return a.pinnedAt!.compareTo(b.pinnedAt!);
          return b.addedAt.compareTo(a.addedAt);
        });
      case SortOrder.newest:
        list.sort((a, b) => b.addedAt.compareTo(a.addedAt));
      case SortOrder.oldest:
        list.sort((a, b) => a.addedAt.compareTo(b.addedAt));
      case SortOrder.name:
        list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      case SortOrder.expiry:
        list.sort(byExpiry);
    }
    return list;
  }

  List<Doc> get allDocs => sorted(_active);

  List<Group> get groups {
    final list = data.groups.where((g) => _visibleProfile(g.profileId)).toList();
    list.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return list;
  }

  List<Doc> docsInGroup(String groupId) =>
      data.docs.where((d) => d.groupId == groupId && !d.isArchived).toList()
        ..sort((a, b) => a.order.compareTo(b.order));

  /// Pinned groups and documents, oldest pin first (pin order = priority).
  List<Object> get pinnedItems {
    final items = <(DateTime, Object)>[
      for (final g in groups.where((g) => g.pinned)) (g.pinnedAt!, g),
      for (final d in _active.where((d) => d.pinned)) (d.pinnedAt!, d),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    return items.map((e) => e.$2).toList();
  }

  List<Doc> get recent => sorted(_active, SortOrder.newest).take(4).toList();

  int remindWindow(Doc d) => profileById(d.profileId)?.remindDays ?? 30;

  /// The one place that decides how urgent a document's expiry is.
  ExpiryState expiryState(Doc d) {
    final left = d.daysLeft();
    if (left == null || d.isArchived) return ExpiryState.none;
    if (left < 0) return ExpiryState.expired;
    if (left <= remindWindow(d)) return ExpiryState.soon;
    return ExpiryState.valid;
  }

  List<Doc> _byState(bool Function(ExpiryState s, Doc d) test) =>
      sorted(_active.where((d) => test(expiryState(d), d)), SortOrder.expiry);

  List<Doc> get expired => _byState((s, d) => s == ExpiryState.expired && !d.isSnoozed());
  List<Doc> get expiringSoon => _byState((s, d) => s == ExpiryState.soon && !d.isSnoozed());
  List<Doc> get snoozedExpired => _byState((s, d) => s == ExpiryState.expired && d.isSnoozed());

  /// Has a date but needs no action yet.
  List<Doc> get upcoming => _byState((s, d) => s == ExpiryState.valid || (s == ExpiryState.soon && d.isSnoozed()));

  List<Doc> get history {
    final list = data.docs.where((d) => d.isArchived && _visibleProfile(d.profileId)).toList();
    list.sort((a, b) => b.archivedAt!.compareTo(a.archivedAt!));
    return list;
  }

  int get attentionCount => expired.length + expiringSoon.length;

  List<String> get categories =>
      {...CategoryStyle.defaults, ...data.categories, ...data.docs.map((d) => d.category)}.toList();

  int docCount(String profileId) => data.docs.where((d) => d.profileId == profileId && !d.isArchived).length;

  List<Doc> search(String q) {
    final s = q.trim().toLowerCase();
    if (s.isEmpty) return const [];
    return sorted(
      _active.followedBy(history).where((d) {
        final hay = [d.name, d.category, profileById(d.profileId)?.name ?? '', groupById(d.groupId)?.name ?? ''];
        return hay.any((h) => h.toLowerCase().contains(s));
      }),
    );
  }

  String absPath(Doc d) => storage.abs(root!, d.path);

  String ownerLabel(Doc d) => profileById(d.profileId)?.label ?? '';

  // ---------------------------------------------------------------- saving

  /// Persists the vault. Call after mutating any model object.
  Future<void> save() async {
    await _resync();
    await storage.write(root!, data);
    notifyListeners();
    unawaited(_reschedule());
  }

  Future<void> _reschedule() async {
    try {
      await notifications.reschedule(data.docs, data.profiles);
    } catch (e) {
      debugPrint('Reminder scheduling failed: $e');
    }
  }

  /// Where a document should live: Profile / Category / [Group | History] / file.
  String desiredPath(Doc d, {String? ext}) {
    final pr = profileById(d.profileId);
    final g = groupById(d.groupId);
    final parts = [StorageService.sanitize(pr?.name ?? 'Unsorted'), StorageService.sanitize(d.category)];
    var file = StorageService.sanitize(d.name);
    if (d.isArchived) {
      parts.add(AppConstants.historyFolder);
    } else if (g != null) {
      parts.add(StorageService.sanitize(g.name));
      file = '${(d.order + 1).toString().padLeft(2, '0')} $file';
    }
    final e = ext ?? d.ext;
    return p.posix.joinAll([...parts, e.isEmpty ? file : '$file.$e']);
  }

  /// Keeps folders matching what the app shows (when "Keep folders in sync" is on).
  Future<void> _resync({bool force = false}) async {
    if (!data.keepInSync && !force) return;
    for (var pass = 0; pass < 2; pass++) {
      var moved = false;
      for (final d in data.docs) {
        final want = desiredPath(d);
        if (d.path == want) continue;
        final got = await storage.move(root!, d.path, want);
        moved |= got != d.path;
        d.path = got;
      }
      if (!moved) break;
    }
    await storage.pruneEmptyDirs(root!);
  }

  // ---------------------------------------------------------------- documents

  int _nextOrder(String groupId) {
    final docs = docsInGroup(groupId);
    return docs.isEmpty ? 0 : docs.last.order + 1;
  }

  void _registerCategory(String c) {
    if (!CategoryStyle.defaults.contains(c) && !data.categories.contains(c)) data.categories.add(c);
  }

  /// Adds picked files. Several files become one PDF when [combine] is set,
  /// otherwise one document per file. [replacing] moves the old copy to History.
  Future<List<Doc>> addDocuments({
    required List<XFile> picked,
    required bool combine,
    required String name,
    required String category,
    required String profileId,
    String? groupId,
    DateTime? expiry,
    bool remind = true,
    Doc? replacing,
  }) async {
    final sources = <(XFile, String)>[];
    if (picked.length > 1 && combine) {
      sources.add((XFile(await files.combinePicked(picked, name)), name));
    } else if (picked.length == 1) {
      sources.add((picked.first, name));
    } else {
      for (final f in picked) {
        sources.add((f, p.basenameWithoutExtension(f.name)));
      }
    }

    final now = DateTime.now();
    final added = <Doc>[];
    for (final (file, docName) in sources) {
      final ext = p.extension(file.name.isEmpty ? file.path : file.name).replaceFirst('.', '').toLowerCase();
      final doc = Doc(
        id: _uuid.v4(),
        name: docName.trim().isEmpty ? 'Untitled' : docName.trim(),
        category: category,
        profileId: profileId,
        groupId: groupId,
        path: '',
        addedAt: now,
        expiry: expiry,
        remind: remind,
        order: groupId == null ? 0 : _nextOrder(groupId) + added.length,
      );
      if (replacing != null) {
        doc
          ..pinnedAt = replacing.pinnedAt
          ..order = replacing.order
          ..groupId = replacing.groupId;
      }
      doc.path = await storage.import(root!, file, desiredPath(doc, ext: ext));
      final abs = absPath(doc);
      doc
        ..sizeBytes = await File(abs).length()
        ..pages = await files.pageCount(abs);
      added.add(doc);
    }

    if (replacing != null) {
      replacing
        ..archivedAt = now
        ..archivedNote = 'replaced by renewed copy, warning cleared'
        ..pinnedAt = null
        ..snoozedUntil = null;
    }
    _registerCategory(category);
    data.docs.addAll(added);
    await save();
    return added;
  }

  Future<void> updateDetails(
    Doc d, {
    required String name,
    required String category,
    required String profileId,
    required String? groupId,
    required DateTime? expiry,
    required bool remind,
  }) async {
    final oldGroup = d.groupId;
    if (expiry != d.expiry) d.snoozedUntil = null;
    if (groupId != oldGroup) {
      d
        ..groupId = null
        ..order = groupId == null ? 0 : _nextOrder(groupId);
    }
    d
      ..name = name.isEmpty ? d.name : name
      ..category = category
      ..profileId = profileId
      ..groupId = groupId
      ..expiry = expiry
      ..remind = remind;
    if (oldGroup != null && oldGroup != groupId) _renumber(oldGroup);
    _registerCategory(category);
    await save();
  }

  // Manifest first, then the file: a crash in between leaves a stray file, never a broken entry.
  Future<void> deleteDoc(Doc d) async {
    data.docs.remove(d);
    if (d.groupId != null) _renumber(d.groupId!);
    await save();
    await storage.deleteFile(root!, d.path);
  }

  void _renumber(String groupId) {
    final docs = docsInGroup(groupId);
    for (var i = 0; i < docs.length; i++) {
      docs[i].order = i;
    }
  }

  Future<void> reorderGroup(String groupId, int from, int to) async {
    final docs = docsInGroup(groupId);
    final moved = docs.removeAt(from);
    docs.insert(to, moved);
    for (var i = 0; i < docs.length; i++) {
      docs[i].order = i;
    }
    await save();
  }

  Future<void> togglePin(Object item) async {
    final now = DateTime.now();
    if (item is Doc) item.pinnedAt = item.pinned ? null : now;
    if (item is Group) item.pinnedAt = item.pinned ? null : now;
    await save();
  }

  Future<void> snooze(Doc d) async {
    d.snoozedUntil = DateTime.now().add(const Duration(days: AppConstants.snoozeDays));
    await save();
  }

  Future<void> restoreFromHistory(Doc d) async {
    d
      ..archivedAt = null
      ..archivedNote = null;
    if (d.groupId != null && groupById(d.groupId) != null) d.order = _nextOrder(d.groupId!);
    await save();
  }

  // ---------------------------------------------------------------- groups

  Future<Group> createGroup(String name, String category, String profileId) async {
    final g = Group(
      id: _uuid.v4(),
      name: name.trim(),
      category: category,
      profileId: profileId,
      createdAt: DateTime.now(),
    );
    data.groups.add(g);
    _registerCategory(category);
    await save();
    return g;
  }

  Future<void> deleteGroup(Group g, {required bool deleteFiles}) async {
    final gone = <String>[];
    for (final d in data.docs.where((d) => d.groupId == g.id).toList()) {
      if (deleteFiles) {
        gone.add(d.path);
        data.docs.remove(d);
      } else {
        d.groupId = null;
      }
    }
    data.groups.remove(g);
    await save();
    for (final path in gone) {
      await storage.deleteFile(root!, path);
    }
  }

  // ---------------------------------------------------------------- profiles

  /// Returns an error message, or null when saved.
  Future<String?> saveProfile(Profile pr) async {
    final name = pr.name.trim();
    if (name.isEmpty) return 'Enter a name';
    final clash = data.profiles.any((o) => o.id != pr.id && o.name.trim().toLowerCase() == name.toLowerCase());
    if (clash) return 'Another profile is already called $name';
    pr.name = name;
    if (!data.profiles.contains(pr)) data.profiles.add(pr);
    await save();
    return null;
  }

  Profile newProfile() => Profile(id: _uuid.v4(), name: '', relation: 'Parent', color: data.profiles.length % 4);

  Future<void> deleteProfile(Profile pr) async {
    if (pr.isMe) return;
    for (final d in data.docs.where((d) => d.profileId == pr.id).toList()) {
      await storage.deleteFile(root!, d.path);
      data.docs.remove(d);
    }
    data.groups.removeWhere((g) => g.profileId == pr.id);
    data.profiles.remove(pr);
    if (activeProfileId == pr.id) activeProfileId = null;
    await save();
  }

  Future<bool> unlockProfile(Profile pr) async {
    if (isUnlocked(pr)) return true;
    final ok = await auth.authenticate('Unlock ${pr.name}\'s documents');
    if (ok) {
      _unlockedProfiles.add(pr.id);
      notifyListeners();
    }
    return ok;
  }

  Future<bool> setActiveProfile(String? id) async {
    final pr = profileById(id);
    if (pr != null && !await unlockProfile(pr)) return false;
    activeProfileId = id;
    notifyListeners();
    return true;
  }

  /// Called when the app goes to the background.
  void relockProfiles() {
    if (_unlockedProfiles.isEmpty) return;
    _unlockedProfiles.clear();
    if (profileById(activeProfileId)?.locked ?? false) activeProfileId = null;
    notifyListeners();
  }

  /// Hides the home expiry banner until the app restarts.
  void dismissBanner() {
    bannerDismissed = true;
    notifyListeners();
  }

  // ---------------------------------------------------------------- settings

  Future<void> setSort(SortOrder s) async {
    sort = s;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.prefSort, s.name);
  }

  Future<void> setKeepInSync(bool on) async {
    data.keepInSync = on;
    if (on) await _resync(force: true);
    await save();
  }

  Future<bool> setAppLock(bool on) async {
    if (on && !await auth.authenticate('Confirm to turn on app lock')) return false;
    appLock = on;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.prefAppLock, on);
    return true;
  }

  /// Copies the vault into [picked] (or picked/DocVault) and switches to it.
  /// The old folder is left untouched. Returns an error message or null.
  Future<String?> moveVaultTo(String picked) async {
    final target = p.basename(picked) == AppConstants.vaultFolderName
        ? picked
        : p.join(picked, AppConstants.vaultFolderName);
    if (p.equals(target, root!) || p.equals(picked, root!)) return null;
    if (p.isWithin(root!, target)) return 'Pick a folder outside the current vault.';
    if (await storage.read(picked) != null || await storage.read(target) != null) {
      return 'That folder already has a vault. Use "Restore" to open it.';
    }
    if (!await storage.ensureStorageAccess(target)) return 'Storage permission is needed for that folder.';
    await Directory(target).create(recursive: true);
    await storage.copyDir(root!, target);
    if (await storage.read(target) == null) return 'Copy failed. Your vault is unchanged.';
    await _setRoot(target);
    notifyListeners();
    return null;
  }

  Future<String> exportBackupZip() async {
    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    return files.zipFolder(root!, await files.tempPath('DocVault backup $stamp.zip'));
  }

  Future<String> exportGroupPdf(Group g) async {
    final docs = docsInGroup(g.id).where((d) => d.isPdf || d.isImage).toList();
    if (docs.isEmpty) throw const FormatException('No PDFs or images in this group');
    return files.combineToPdf([
      for (final d in docs) absPath(d),
    ], await files.tempPath('${StorageService.sanitize(g.name)}.pdf'));
  }

  Future<String> exportGroupZip(Group g) async {
    final docs = docsInGroup(g.id);
    return files.zipFiles({
      for (final d in docs) absPath(d): p.basename(d.path),
    }, await files.tempPath('${StorageService.sanitize(g.name)}.zip'));
  }
}
