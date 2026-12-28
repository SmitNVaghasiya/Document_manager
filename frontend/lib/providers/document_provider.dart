import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:material_ui/material_ui.dart' show DateUtils, ThemeMode;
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

/// The getting started list, in order. The last one is what makes tomorrow's reminder happen.
enum StartStep { document, person, backup, reminder }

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

  /// A vault whose index would not open but has an earlier copy that does.
  String? recoverPath;
  SortOrder sort = SortOrder.priority;
  bool appLock = false;

  /// How long the app can be away before app and profile locks close again.
  Duration lockAfter = const Duration(seconds: 30);
  bool checklistHidden = false;

  /// Light, dark, or whatever the phone is set to.
  ThemeMode themeMode = ThemeMode.system;

  /// When a backup zip was last saved from this vault on this phone.
  DateTime? lastBackup;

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
    checklistHidden = prefs.getBool(AppConstants.prefChecklistHidden) ?? false;
    themeMode = ThemeMode.values.asNameMap()[prefs.getString(AppConstants.prefTheme)] ?? ThemeMode.system;
    lastBackup = DateTime.tryParse(prefs.getString(AppConstants.prefLastBackup) ?? '');
    try {
      await notifications.init();
    } catch (_) {}
    try {
      draft = jsonDecode(prefs.getString(AppConstants.prefDraft) ?? 'null') as Map<String, dynamic>?;
    } catch (_) {} // unreadable: the app must still start
    // The photos of an unfinished add are still in the temp folders.
    if (draft == null) unawaited(files.clearTemp().catchError((_) {}));
    final path = prefs.getString(AppConstants.prefVaultPath);
    if (path != null) {
      try {
        final d = await storage.read(path);
        if (d == null) {
          loadError = 'Your vault folder was not found at ${storage.displayPath(path)}. Restore it or start a new one.';
        } else {
          data = d;
          root = path;
          if (await _reconnect()) await storage.write(path, data);
        }
      } catch (e) {
        loadError =
            'DocVault could not open the index of your vault: ${e is FormatException ? e.message : e}. '
            'Your files are still in ${storage.displayPath(path)}.';
      }
      if (root == null && await storage.readBackup(path) != null) recoverPath = path;
    }
    ready = true;
    notifyListeners();
    if (hasVault) {
      unawaited(auth.hidePreview(_private));
      unawaited(_reschedule());
    }
  }

  /// Something is locked, so pages shouldn't show in the app switcher.
  bool get _private => appLock || data.profiles.any((p) => p.locked);

  /// Points entries at files that an interrupted rename had already moved. True if any were found.
  Future<bool> _reconnect() async {
    final claimed = {for (final d in data.docs) d.path};
    var found = false;
    for (final d in data.docs) {
      if (await File(absPath(d)).exists()) continue;
      final at = await storage.findMoved(root!, desiredPath(d), d.sizeBytes, claimed);
      if (at == null) continue;
      d.path = at;
      claimed.add(at);
      found = true;
    }
    return found;
  }

  /// Opens the copy of the index from before the last save. The damaged one is renamed, not deleted.
  Future<void> openLastGood() => _exclusive(() async {
    final path = recoverPath!;
    final d = (await storage.readBackup(path))!;
    await _setAside(path);
    data = d;
    await _setRoot(path);
    await _reconnect();
    await _persist();
  });

  /// Renames the index in [path], so a save never replaces it.
  Future<void> _setAside(String path) async {
    final index = storage.manifest(path);
    if (!await index.exists()) return;
    await index.rename(p.join(path, 'docvault.damaged-${DateTime.now().millisecondsSinceEpoch}.json'));
  }

  Future<void> _setRoot(String path) async {
    root = path;
    loadError = null;
    recoverPath = null;
    activeProfileId = null;
    _unlockedProfiles.clear();
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(AppConstants.prefVaultPath) != path) {
      lastBackup = null; // that backup was of another folder
      await prefs.remove(AppConstants.prefLastBackup);
    }
    await prefs.setString(AppConstants.prefVaultPath, path);
  }

  /// Creates a vault (or opens one already at [path]).
  Future<void> createVault(String path, String myName) async {
    await Directory(path).create(recursive: true);
    data =
        await storage.read(path) ??
        // A folder that lost its index still has the earlier copy: never start empty over it.
        await storage.readBackup(path) ??
        VaultData(
          profiles: [Profile(id: _uuid.v4(), name: myName.trim(), relation: 'Me', isMe: true)],
        );
    await _setRoot(path);
    await _reconnect();
    await storage.write(path, data);
    notifyListeners();
    await notifications.requestPermission();
    unawaited(_reschedule());
  }

  /// True when [scan] can only open the copy from before the last change.
  Future<bool> onlyOlderCopy(String path) async {
    try {
      return await storage.read(path) == null;
    } catch (_) {
      return true;
    }
  }

  Future<VaultData?> scan(String path) async {
    try {
      final d = await storage.read(path);
      if (d != null) return d;
    } catch (_) {
      // Damaged: the copy from before the last save may still open.
    }
    return storage.readBackup(path);
  }

  /// Opens an existing vault folder, e.g. copied from an old phone.
  /// Locks use this device's fingerprint/PIN, so they are cleared. False if the person could not unlock.
  Future<bool> restoreFrom(String path) async {
    await commitDelete();
    final d = await scan(path) ?? await storage.read(path); // the second one says what is wrong
    if (d == null) throw const FileSystemException('No docvault.json in that folder');
    // Restoring removes locks, so a locked vault on this phone has to be unlocked first.
    if (profiles.any((e) => e.locked) && await auth.isSupported && !await auth.authenticate('Confirm to restore')) {
      return false;
    }
    for (final pr in d.profiles) {
      pr.locked = false;
    }
    if (!d.profiles.any((e) => e.isMe)) {
      d.profiles.insert(0, Profile(id: _uuid.v4(), name: 'Me', relation: 'Me', isMe: true));
    }
    await _exclusive(() async {
      final was = (data, root);
      data = d;
      root = path;
      try {
        if (await onlyOlderCopy(path)) await _setAside(path);
        await _reconnect();
        await storage.write(path, data);
      } catch (_) {
        data = was.$1; // the open vault stays open
        root = was.$2;
        rethrow;
      }
      await _setRoot(path);
    });
    notifyListeners();
    unawaited(auth.hidePreview(_private));
    await notifications.requestPermission();
    unawaited(_reschedule());
    return true;
  }

  /// Reads the folder again, for changes made outside the app. An index that does not open changes nothing here.
  Future<void> reload() async {
    reloading = true;
    notifyListeners();
    try {
      await commitDelete();
      await _exclusive(() async {
        final d = await storage.read(root!);
        if (d == null) throw const FormatException('The vault folder is not there. Nothing was changed.');
        data = d;
        if (activeProfile == null) activeProfileId = null;
        if (await _reconnect()) await storage.write(root!, data);
      });
      unawaited(_reschedule());
    } finally {
      reloading = false;
      notifyListeners();
    }
  }

  /// Every document object is about to be replaced, so a tap now would change one that is thrown away.
  bool reloading = false;

  /// Unpacks a backup zip next to the default vault location and returns
  /// the folder holding its docvault.json (null if none).
  Future<String?> unpackBackup(String zipPath) async {
    // In shared storage where allowed: the app's own folder is deleted with the app.
    final shared =
        Platform.isAndroid && await storage.ensureStorageAccess(await storage.defaultVaultPath(shared: true));
    final base = p.dirname(await storage.defaultVaultPath(shared: shared));
    final stamp = DateTime.now().toIso8601String().substring(0, 19).replaceAll(':', '-');
    final out = p.join(base, 'DocVault restore $stamp');
    String? found;
    try {
      await files.unzip(zipPath, out);
      if (!await Directory(out).exists() || await Directory(out).list().isEmpty) {
        throw const FormatException('That zip is damaged or not complete. Copy it to this phone again.');
      }
      final all = [
        await for (final e in Directory(out).list(recursive: true))
          if (e is File && p.basename(e.path) == AppConstants.manifestName) e.parent.path,
      ]..sort((a, b) => a.length.compareTo(b.length));
      found = all.firstOrNull;
      if (found != null && await scan(found) == null) {
        found = null;
        throw const FormatException('The backup in that zip is damaged. Try an older one.');
      }
      return found;
    } finally {
      // Someone's papers must not stay behind in shared storage when there is no vault to open.
      if (found == null && await Directory(out).exists()) await Directory(out).delete(recursive: true);
    }
  }

  // ---------------------------------------------------------------- unfinished add

  /// What was on the add sheet when the app was closed behind it. Set at start only.
  Map<String, dynamic>? draft;

  /// Written before the camera opens and when the app is left, because Android may close the app there.
  Future<void> keepDraft(Map<String, dynamic> d) async =>
      (await SharedPreferences.getInstance()).setString(AppConstants.prefDraft, jsonEncode(d));

  /// The add is saved or thrown away. Its photos leave the cache at the next start, with the other copies.
  Future<void> dropDraft() async {
    draft = null;
    await (await SharedPreferences.getInstance()).remove(AppConstants.prefDraft);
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

  Iterable<Doc> get _active =>
      data.docs.where((d) => !d.isArchived && !_hidden.contains(d.id) && _visibleProfile(d.profileId));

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
    final list = data.groups.where((g) => !_hidden.contains(g.id) && _visibleProfile(g.profileId)).toList();
    list.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return list;
  }

  List<Doc> docsInGroup(String groupId) => _members(groupId).where((d) => !_hidden.contains(d.id)).toList();

  /// Also the ones waiting to be deleted: they keep their number until they are really gone.
  List<Doc> _members(String groupId) =>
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
    final list = data.docs
        .where((d) => d.isArchived && !_hidden.contains(d.id) && _visibleProfile(d.profileId))
        .toList();
    list.sort((a, b) => b.archivedAt!.compareTo(a.archivedAt!));
    return list;
  }

  int get attentionCount => expired.length + expiringSoon.length;

  List<String> get categories =>
      {...CategoryStyle.defaults, ...data.categories, ...data.docs.map((d) => d.category)}.toList();

  int docCount(String profileId) =>
      data.docs.where((d) => d.profileId == profileId && !d.isArchived && !_hidden.contains(d.id)).length;

  List<Doc> search(String q) {
    final s = q.trim().toLowerCase();
    if (s.isEmpty) return const [];
    return sorted(
      _active.followedBy(history).where((d) {
        final hay = [d.name, d.category, profileById(d.profileId)?.name ?? '', groupById(d.groupId)?.name ?? ''];
        return s.split(RegExp(r'\s+')).every((w) => hay.any((h) => h.toLowerCase().contains(w)));
      }),
    );
  }

  String absPath(Doc d) => storage.abs(root!, d.path);

  String ownerLabel(Doc d) => profileById(d.profileId)?.label ?? '';

  // ---------------------------------------------------------------- saving

  Future<void>? _busy;

  /// One change to the vault at a time: two saves at once would move the same files and mix up the index.
  Future<T> _exclusive<T>(Future<T> Function() change) async {
    while (_busy != null) {
      await _busy;
    }
    final done = Completer<void>();
    _busy = done.future;
    try {
      return await change();
    } finally {
      _busy = null;
      done.complete();
    }
  }

  /// Persists the vault. Call after mutating any model object.
  Future<void> save() => _exclusive(_persist);

  Future<void> _persist() async {
    final path = root!;
    if (data.keepInSync && data.docs.any((d) => d.path != desiredPath(d))) {
      // The new names reach the index before any file moves, so an interrupted move can be followed.
      await storage.write(path, data);
      await _resync();
    }
    await storage.write(path, data);
    notifyListeners();
    unawaited(auth.hidePreview(_private));
    unawaited(_reschedule());
    _finishChecklist();
  }

  bool _rescheduling = false;
  bool _rescheduleAgain = false;

  /// Cancels and re-creates the reminders. Never two runs at once: the older one would re-add stale reminders.
  Future<void> _reschedule() async {
    if (_rescheduling) {
      _rescheduleAgain = true;
      return;
    }
    _rescheduling = true;
    try {
      do {
        _rescheduleAgain = false;
        await notifications.reschedule(data.docs, data.profiles);
      } while (_rescheduleAgain);
    } catch (e) {
      debugPrint('Reminder scheduling failed: $e');
    } finally {
      _rescheduling = false;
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
  Future<void> _resync() async {
    // Twice: a file can be waiting for a name that another one gives up in the first pass.
    for (var pass = 0; pass < 2; pass++) {
      var moved = false;
      for (final d in data.docs) {
        final want = desiredPath(d);
        if (d.path == want) continue;
        final from = d.path;
        try {
          d.path = await storage.move(root!, from, want);
        } on FileSystemException {
          continue; // That file stays where it is; everything else still saves.
        }
        if (d.path == from) continue;
        moved = true;
        // Record each move at once: a kill can then strand one file at most, and [_reconnect] finds it.
        await storage.write(root!, data);
        await storage.pruneEmptyParents(root!, from);
      }
      if (!moved) break;
    }
  }

  // ---------------------------------------------------------------- documents

  int _nextOrder(String groupId) {
    final docs = _members(groupId);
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
  }) => _exclusive(() async {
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
    try {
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
            ..locked = replacing.locked;
          // Takes the old copy's place, unless the person chose another group. Further files go last.
          if (groupId != null && groupId == replacing.groupId) {
            doc.order = added.isEmpty ? replacing.order : _nextOrder(groupId) + added.length - 1;
          }
        }
        doc.path = await storage.import(root!, file, desiredPath(doc, ext: ext));
        added.add(doc);
        final abs = absPath(doc);
        doc
          ..sizeBytes = await File(abs).length()
          ..pages = await files.pageCount(abs);
      }
    } catch (_) {
      // Take back the copies already made. The originals are untouched, so the person can try again.
      await _takeBack(added);
      rethrow;
    }

    final old = replacing;
    final before = (old?.archivedAt, old?.archivedNote, old?.pinnedAt, old?.snoozedUntil);
    final orders = {for (final d in data.docs) d: d.order};
    if (replacing != null) {
      replacing
        ..archivedAt = now
        ..archivedNote = 'replaced by renewed copy, warning cleared'
        ..pinnedAt = null
        ..snoozedUntil = null;
    }
    _registerCategory(category);
    data.docs.addAll(added);
    if (old?.groupId != null && old!.groupId != groupId) _renumber(old.groupId!);
    try {
      await _persist();
    } catch (_) {
      // The index is written whole or not at all. If it already lists the new files they are saved: keep them.
      final VaultData? onDisk;
      try {
        onDisk = await storage.read(root!);
      } catch (_) {
        rethrow;
      }
      if (onDisk == null) rethrow;
      if (onDisk.docs.any((d) => d.id == added.first.id)) {
        notifyListeners();
        unawaited(_reschedule());
        return added;
      }
      data.docs.removeWhere(added.contains);
      if (old != null) {
        old
          ..archivedAt = before.$1
          ..archivedNote = before.$2
          ..pinnedAt = before.$3
          ..snoozedUntil = before.$4;
      }
      orders.forEach((d, order) => d.order = order);
      await _takeBack(added);
      rethrow;
    }
    return added;
  });

  Future<void> _takeBack(List<Doc> added) async {
    for (final d in added) {
      await storage.deleteFile(root!, d.path);
      await storage.pruneEmptyParents(root!, d.path);
    }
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

  Future<void> deleteDoc(Doc d) => _exclusive(() => _remove({d}));

  /// Index first, then the files: a crash in between leaves a stray file, never a broken entry.
  /// If the index can't be written nothing is deleted: the entries come back, and [undo] brings back the rest.
  Future<void> _remove(Set<Doc> gone, {VoidCallback? undo}) async {
    final groups = {for (final d in gone) ?d.groupId};
    final before = [for (final d in data.docs) (d, d.order)];
    data.docs.removeWhere(gone.contains);
    groups.forEach(_renumber);
    try {
      await storage.write(root!, data);
    } catch (_) {
      data.docs
        ..clear()
        ..addAll([for (final (d, order) in before) d..order = order]);
      undo?.call();
      rethrow;
    }
    // Never a file that another entry still points at.
    final kept = {for (final d in data.docs) d.path};
    for (final d in gone) {
      if (kept.contains(d.path)) continue;
      await storage.deleteFile(root!, d.path);
      await storage.pruneEmptyParents(root!, d.path);
    }
    await _persist();
  }

  void _renumber(String groupId) {
    final docs = _members(groupId);
    for (var i = 0; i < docs.length; i++) {
      docs[i].order = i;
    }
  }

  Future<void> reorderGroup(String groupId, int from, int to) async {
    final docs = docsInGroup(groupId);
    final moved = docs.removeAt(from);
    docs.insert(to, moved);
    // Rows waiting to be deleted go last, so numbers stay unique if the delete is undone.
    docs.addAll(_members(groupId).where((d) => _hidden.contains(d.id)));
    for (var i = 0; i < docs.length; i++) {
      docs[i].order = i;
    }
    notifyListeners(); // the rows stay where they were dropped while the files are renamed
    await save();
  }

  Future<void> togglePin(Object item) async {
    final now = DateTime.now();
    if (item is Doc) item.pinnedAt = item.pinned ? null : now;
    if (item is Group) item.pinnedAt = item.pinned ? null : now;
    await save();
  }

  Future<void> snooze(Doc d) async {
    // Until the start of that day, so the 9:00 reminder and the list say the same.
    d.snoozedUntil = DateUtils.addDaysToDate(DateTime.now(), AppConstants.snoozeDays);
    await save();
  }

  Future<void> restoreFromHistory(Doc d) async {
    await commitDelete(); // its group may be waiting to be deleted with everything in it
    d
      ..archivedAt = null
      ..archivedNote = null;
    if (d.groupId != null && groupById(d.groupId) != null) d.order = _nextOrder(d.groupId!);
    await save();
  }

  // ---------------------------------------------------------------- delete with undo

  // A delete with undo happens only on screen at first. Nothing on disk changes until [commitDelete], so Undo
  // cannot lose anything, and an app killed in between has deleted nothing.
  final Set<String> _hidden = {};
  (Set<String>, Future<void> Function())? _pending;
  Timer? _undoTimer;
  Duration undoWindow = const Duration(seconds: 7);

  /// True for a document or group that is deleted on screen and can still be brought back.
  bool isDeleting(String id) => _hidden.contains(id);

  void deleteDocLater(Doc d) => _deleteLater({d.id}, () => deleteDoc(d));

  void deleteGroupLater(Group g, {required bool deleteFiles}) => _deleteLater({
    g.id,
    if (deleteFiles) ...docsInGroup(g.id).map((d) => d.id),
  }, () => deleteGroup(g, deleteFiles: deleteFiles));

  void _deleteLater(Set<String> ids, Future<void> Function() delete) {
    unawaited(commitDelete()); // one Undo at a time
    _pending = (ids, delete);
    _hidden.addAll(ids);
    _undoTimer = Timer(undoWindow, commitDelete);
    notifyListeners();
  }

  void undoDelete() {
    final pending = _pending;
    if (pending == null) return;
    _pending = null;
    _undoTimer?.cancel();
    _hidden.removeAll(pending.$1);
    notifyListeners();
  }

  /// Does the waiting delete now: the time is up, or the app is left.
  Future<void> commitDelete() async {
    final pending = _pending;
    if (pending == null) return;
    _pending = null;
    _undoTimer?.cancel();
    final (ids, delete) = pending;
    try {
      await delete();
    } finally {
      _hidden.removeAll(ids);
      notifyListeners();
    }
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
    await _exclusive(() async {
      data.groups.add(g);
      _registerCategory(category);
      try {
        await _persist();
      } catch (_) {
        data.groups.remove(g);
        rethrow;
      }
    });
    return g;
  }

  /// With [deleteFiles] the current files go too. Older versions in History always stay.
  Future<void> deleteGroup(Group g, {required bool deleteFiles}) => _exclusive(() async {
    final members = data.docs.where((d) => d.groupId == g.id).toList();
    final gone = {
      if (deleteFiles) ...members.where((d) => !d.isArchived),
    };
    for (final d in members) {
      if (!gone.contains(d)) d.groupId = null;
    }
    data.groups.remove(g);
    await _remove(
      gone,
      undo: () {
        data.groups.add(g);
        for (final d in members) {
          d.groupId = g.id;
        }
      },
    );
  });

  // ---------------------------------------------------------------- profiles

  /// Returns an error message, or null when saved.
  Future<String?> saveProfile(Profile pr) async {
    final name = pr.name.trim();
    if (name.isEmpty) return 'Enter a name';
    final clash = data.profiles.any((o) => o.id != pr.id && o.name.trim().toLowerCase() == name.toLowerCase());
    if (clash) return 'Another profile is already called $name';
    pr.name = name;
    await _exclusive(() async {
      if (!data.profiles.contains(pr)) data.profiles.add(pr);
      if (activeProfileId == pr.id && !isUnlocked(pr)) activeProfileId = null;
      await _persist();
    });
    return null;
  }

  Profile newProfile() => Profile(id: _uuid.v4(), name: '', relation: 'Parent', color: data.profiles.length % 4);

  /// False if nothing was removed: it is you, or a locked profile the person could not unlock.
  Future<bool> deleteProfile(Profile pr) async {
    if (pr.isMe) return false;
    if (!isUnlocked(pr) && await auth.isSupported && !await unlockProfile(pr)) return false;
    await commitDelete();
    await _exclusive(() async {
      final theirs = data.groups.where((g) => g.profileId == pr.id).toList();
      data.groups.removeWhere(theirs.contains);
      data.profiles.remove(pr);
      if (activeProfileId == pr.id) activeProfileId = null;
      await _remove(
        data.docs.where((d) => d.profileId == pr.id).toSet(),
        undo: () {
          data.groups.addAll(theirs);
          data.profiles.add(pr);
        },
      );
    });
    return true;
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

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.prefTheme, mode.name);
  }

  Future<void> setKeepInSync(bool on) {
    data.keepInSync = on;
    return save();
  }

  Future<bool> setAppLock(bool on) async {
    if (on && !await auth.authenticate('Confirm to turn on app lock')) return false;
    appLock = on;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.prefAppLock, on);
    unawaited(auth.hidePreview(_private));
    return true;
  }

  /// Copies the vault into [picked] (or picked/DocVault) and switches to it.
  /// The old folder is left untouched. Returns an error message or null.
  Future<String?> moveVaultTo(String picked) async {
    await commitDelete();
    return _moveVaultTo(picked);
  }

  Future<String?> _moveVaultTo(String picked) => _exclusive(() async {
    final target = p.basename(picked) == AppConstants.vaultFolderName
        ? picked
        : p.join(picked, AppConstants.vaultFolderName);
    if (p.equals(target, root!) || p.equals(picked, root!)) return null;
    if (p.isWithin(root!, target)) return 'Pick a folder outside the current vault.';
    if (await storage.read(picked) != null || await storage.read(target) != null) {
      return 'That folder already has a vault. Use "Restore" to open it.';
    }
    if (!await storage.ensureStorageAccess(target)) return 'Storage permission is needed for that folder.';
    final dir = Directory(target);
    if (await dir.exists() && !await dir.list().isEmpty) {
      return 'That folder already has a DocVault folder with files in it. Pick another folder.';
    }
    var whole = false;
    try {
      await dir.create(recursive: true);
      await storage.copyDir(root!, target);
      // Switch only when every file arrived whole.
      for (final d in data.docs) {
        final from = File(absPath(d));
        if (!await from.exists()) continue;
        final to = File(storage.abs(target, d.path));
        if (!await to.exists() || await to.length() != await from.length()) {
          return 'Copy failed. Your vault is unchanged.';
        }
      }
      whole = true;
    } finally {
      if (!whole && await dir.exists()) await dir.delete(recursive: true); // it was empty before
    }
    await _setRoot(target);
    notifyListeners();
    return null;
  });

  /// Zips the whole vault and lets the person choose where to keep it. False when they cancel.
  Future<bool> backUp() async {
    final zip = await exportBackupZip();
    try {
      if (!await files.saveCopy(zip)) return false;
    } finally {
      await File(zip).delete(); // it holds every document
    }
    lastBackup = DateTime.now();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.prefLastBackup, lastBackup!.toIso8601String());
    notifyListeners();
    _finishChecklist();
    return true;
  }

  // ---------------------------------------------------------------- getting started

  /// Read from what is really in the vault, so the list ticks itself.
  Set<StartStep> get stepsDone => {
    if (data.docs.isNotEmpty) StartStep.document,
    if (data.profiles.length > 1) StartStep.person,
    if (lastBackup != null) StartStep.backup,
    if (data.docs.any((d) => d.expiry != null && d.remind && !d.isArchived)) StartStep.reminder,
  };

  bool get showChecklist => !checklistHidden && stepsDone.length < StartStep.values.length;

  /// Once finished it stays gone, whatever is deleted later.
  void _finishChecklist() {
    if (!checklistHidden && stepsDone.length == StartStep.values.length) unawaited(hideChecklist());
  }

  Future<void> hideChecklist() async {
    checklistHidden = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.prefChecklistHidden, true);
  }

  Future<String> exportBackupZip() async {
    await commitDelete();
    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    return _exclusive(() async => files.zipFolder(root!, await files.tempPath('DocVault backup $stamp.zip')));
  }

  Future<String> exportGroupPdf(Group g) async {
    final docs = docsInGroup(g.id).where((d) => d.isPdf || d.isImage).toList();
    if (docs.isEmpty) throw const FormatException('No PDFs or images in this group');
    return files.combineToPdf([
      for (final d in docs) absPath(d),
    ], await files.tempPath('${StorageService.sanitize(g.name)}.pdf'));
  }

  /// The files of a group with the name each one gets outside the vault. With folder sync off, two files from
  /// different folders can have the same name, and one would replace the other.
  Map<String, String> _outsideNames(Group g) {
    final used = <String>{};
    String unique(String name) {
      final ext = p.extension(name), stem = p.basenameWithoutExtension(name);
      for (var i = 1; ; i++) {
        final n = i == 1 ? name : '$stem ($i)$ext';
        if (used.add(n.toLowerCase())) return n;
      }
    }

    return {for (final d in docsInGroup(g.id)) absPath(d): unique(p.basename(d.path))};
  }

  Future<String> exportGroupZip(Group g) async =>
      files.zipFiles(_outsideNames(g), await files.tempPath('${StorageService.sanitize(g.name)}.zip'));

  /// Paths to share, with no two of the same name.
  Future<List<String>> exportGroupFiles(Group g) async => [
    for (final MapEntry(key: path, value: name) in _outsideNames(g).entries)
      p.basename(path) == name ? path : (await File(path).copy(await files.tempPath(name))).path,
  ];
}
