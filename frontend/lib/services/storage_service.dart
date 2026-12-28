import 'dart:convert';
import 'dart:io';

import 'package:image_picker/image_picker.dart' show XFile;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/document.dart';
import '../models/document_group.dart';
import '../models/profile.dart';
import '../utils/constants.dart';

/// Everything stored in `docvault.json` at the vault root.
class VaultData {
  VaultData({
    List<Profile>? profiles,
    List<Group>? groups,
    List<Doc>? docs,
    List<String>? categories,
    this.keepInSync = true,
  }) : profiles = profiles ?? [],
       groups = groups ?? [],
       docs = docs ?? [],
       categories = categories ?? [];

  final List<Profile> profiles;
  final List<Group> groups;
  final List<Doc> docs;

  /// User-created categories (defaults are always available).
  final List<String> categories;
  bool keepInSync;

  Map<String, dynamic> toJson() => {
    'app': AppConstants.appName,
    'version': AppConstants.manifestVersion,
    'updatedAt': DateTime.now().toIso8601String(),
    'settings': {'keepInSync': keepInSync},
    'categories': categories,
    'profiles': profiles.map((e) => e.toJson()).toList(),
    'groups': groups.map((e) => e.toJson()).toList(),
    'documents': docs.map((e) => e.toJson()).toList(),
  };

  factory VaultData.fromJson(Map<String, dynamic> j) {
    List<Map<String, dynamic>> list(String k) => ((j[k] as List?) ?? const []).cast<Map<String, dynamic>>();
    return VaultData(
      profiles: list('profiles').map(Profile.fromJson).toList(),
      groups: list('groups').map(Group.fromJson).toList(),
      docs: list('documents').map(Doc.fromJson).toList(),
      categories: ((j['categories'] as List?) ?? const []).cast<String>(),
      keepInSync: (j['settings'] as Map?)?['keepInSync'] as bool? ?? true,
    );
  }
}

/// Reads/writes the vault folder. All document paths are relative to [root].
class StorageService {
  String abs(String root, String rel) => p.joinAll([root, ...p.posix.split(rel)]);

  File manifest(String root) => File(p.join(root, AppConstants.manifestName));

  /// The index as it was before the last save.
  File backup(String root) => File(p.join(root, '${AppConstants.manifestName}.bak'));

  /// Null when there is no index. Throws when there is one that can't be trusted.
  Future<VaultData?> read(String root) async {
    final f = manifest(root);
    if (!await f.exists()) return null;
    return _parse(await f.readAsString());
  }

  /// Null when there is no earlier copy that opens.
  Future<VaultData?> readBackup(String root) async {
    try {
      return _parse(await backup(root).readAsString());
    } catch (_) {
      return null;
    }
  }

  VaultData _parse(String text) {
    final j = jsonDecode(text);
    // A vault always has a profile. Without this an emptied file would open as an empty vault and be saved over.
    if (j is! Map<String, dynamic> || j['profiles'] is! List || (j['profiles'] as List).isEmpty) {
      throw const FormatException('The vault index is damaged');
    }
    if (j['documents'] is! List) throw const FormatException('The vault index is damaged');
    final data = VaultData.fromJson(j);
    if (!data.docs.every((d) => isInside(d.path))) {
      throw const FormatException('The vault index points at files outside the vault folder');
    }
    return data;
  }

  /// Index paths are relative and stay in the vault; DocVault never writes any other kind.
  static bool isInside(String rel) =>
      rel.isNotEmpty && !rel.startsWith('/') && !p.isAbsolute(rel) && !rel.split(RegExp(r'[\\/]')).contains('..');

  /// Atomic write: a crash mid-save never leaves a half-written manifest.
  Future<void> write(String root, VaultData data) async {
    await Directory(root).create(recursive: true);
    final target = manifest(root);
    if (await target.exists()) await target.copy(backup(root).path);
    final tmp = File(p.join(root, '${AppConstants.manifestName}.tmp'));
    await tmp.writeAsString(const JsonEncoder.withIndent('  ').convert(data.toJson()), flush: true);
    await tmp.rename(target.path);
  }

  Future<String> defaultVaultPath({required bool shared}) async {
    if (Platform.isAndroid) {
      if (shared) return '/storage/emulated/0/${AppConstants.vaultFolderName}';
      final d = await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory();
      return p.join(d.path, AppConstants.vaultFolderName);
    }
    final d = await getApplicationDocumentsDirectory();
    return p.join(d.path, AppConstants.vaultFolderName);
  }

  /// Android needs "All files access" to keep the vault in shared storage.
  Future<bool> ensureStorageAccess(String root) async {
    if (!Platform.isAndroid || !root.startsWith('/storage/')) return true;
    if (root.contains('/Android/data/')) return true;
    var s = await Permission.manageExternalStorage.request();
    if (!s.isGranted) s = await Permission.storage.request();
    return s.isGranted;
  }

  /// Folder path shown to people: "Internal storage / DocVault".
  String displayPath(String root) {
    var s = root.replaceFirst('/storage/emulated/0', 'Internal storage');
    return s.split(RegExp(r'[\\/]+')).where((e) => e.isNotEmpty).join(' / ');
  }

  static String sanitize(String name) {
    final s = name.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    // Never half an emoji: no file can have such a name.
    final end = s.length > 80 && (s.codeUnitAt(79) & 0xFC00) == 0xD800 ? 79 : 80;
    final cut = s.length > 80 ? s.substring(0, end).trim() : s;
    return cut.isEmpty || cut == '.' || cut == '..' ? 'Untitled' : cut;
  }

  bool get _caseInsensitive => Platform.isWindows || Platform.isMacOS || Platform.isIOS;

  /// First free relative path based on [desired]: "a.pdf", "a (2).pdf", ...
  Future<String> _free(String root, String desired, {String? current}) async {
    final ext = p.posix.extension(desired);
    final stem = desired.substring(0, desired.length - ext.length);
    for (var i = 1; ; i++) {
      final cand = i == 1 ? desired : '$stem ($i)$ext';
      if (cand == current) return cand;
      if (current != null && _caseInsensitive && cand.toLowerCase() == current.toLowerCase()) return cand;
      if (!await File(abs(root, cand)).exists()) return cand;
    }
  }

  /// Copies an outside file into the vault. Returns the final relative path.
  Future<String> import(String root, XFile src, String desired) async {
    final rel = await _free(root, desired);
    final dst = File(abs(root, rel));
    await dst.parent.create(recursive: true);
    try {
      await src.saveTo(dst.path);
    } catch (_) {
      if (await dst.exists()) await dst.delete(); // half a copy; the source is untouched
      rethrow;
    }
    return rel;
  }

  /// Moves a vault file to [desired] (or a free variant). Missing files stay put.
  Future<String> move(String root, String from, String desired) async {
    final src = File(abs(root, from));
    if (!await src.exists()) return from;
    final to = await _free(root, desired, current: from);
    if (to == from) return from;
    final dst = File(abs(root, to));
    await dst.parent.create(recursive: true);
    try {
      await src.rename(dst.path);
    } on FileSystemException {
      // Shared storage ignores case, so these two names are one file: copying it onto itself would empty it.
      if (to.toLowerCase() == from.toLowerCase()) return from;
      await src.copy(dst.path);
      await src.delete();
    }
    return to;
  }

  /// Where a file that an interrupted rename already moved ended up: [desired] or a numbered variant of it
  /// that no entry claims and that has the right [size]. Null if there is none.
  Future<String?> findMoved(String root, String desired, int size, Set<String> claimed) async {
    final ext = p.posix.extension(desired);
    final stem = desired.substring(0, desired.length - ext.length);
    for (var i = 1; i <= 20; i++) {
      final cand = i == 1 ? desired : '$stem ($i)$ext';
      final f = File(abs(root, cand));
      if (!claimed.contains(cand) && await f.exists() && await f.length() == size) return cand;
    }
    return null;
  }

  Future<void> deleteFile(String root, String rel) async {
    final f = File(abs(root, rel));
    if (await f.exists()) await f.delete();
  }

  /// Removes the folders that moving or deleting [rel] left empty (never the root itself).
  Future<void> pruneEmptyParents(String root, String rel) async {
    for (var dir = File(abs(root, rel)).parent; p.isWithin(root, dir.path); dir = dir.parent) {
      try {
        if (!await dir.list().isEmpty) return;
        await dir.delete();
      } on FileSystemException {
        return; // Already gone, busy or not ours to remove.
      }
    }
  }

  Future<int> folderSize(String root) async {
    final dir = Directory(root);
    if (!await dir.exists()) return 0;
    var total = 0;
    await for (final e in dir.list(recursive: true)) {
      if (e is File) total += await e.length();
    }
    return total;
  }

  /// Copies a vault. The index goes last, so a copy cut short is never mistaken for a vault.
  Future<void> copyDir(String from, String to) async {
    await for (final e in Directory(from).list(recursive: true)) {
      final rel = p.relative(e.path, from: from);
      final target = p.join(to, rel);
      if (e is Directory) {
        await Directory(target).create(recursive: true);
      } else if (e is File && !rel.startsWith(AppConstants.manifestName)) {
        await File(target).parent.create(recursive: true);
        await e.copy(target);
      }
    }
    await manifest(from).copy(manifest(to).path);
  }
}
