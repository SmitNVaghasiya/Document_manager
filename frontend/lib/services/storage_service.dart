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
  })  : profiles = profiles ?? [],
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

  Future<VaultData?> read(String root) async {
    final f = manifest(root);
    if (!await f.exists()) return null;
    return VaultData.fromJson(jsonDecode(await f.readAsString()) as Map<String, dynamic>);
  }

  /// Atomic write: a crash mid-save never leaves a half-written manifest.
  Future<void> write(String root, VaultData data) async {
    await Directory(root).create(recursive: true);
    final tmp = File(p.join(root, '${AppConstants.manifestName}.tmp'));
    await tmp.writeAsString(const JsonEncoder.withIndent('  ').convert(data.toJson()), flush: true);
    await tmp.rename(manifest(root).path);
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
    final cut = s.length > 80 ? s.substring(0, 80).trim() : s;
    return cut.isEmpty || cut == '.' || cut == '..' ? 'Untitled' : cut;
  }

  bool get _caseInsensitive => Platform.isWindows || Platform.isMacOS || Platform.isIOS;

  /// First free relative path based on [desired]: "a.pdf", "a (2).pdf", ...
  Future<String> _free(String root, String desired, {String? current}) async {
    final ext = p.posix.extension(desired);
    final stem = desired.substring(0, desired.length - ext.length);
    for (var i = 1;; i++) {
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
    await src.saveTo(dst.path);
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
      await src.copy(dst.path);
      await src.delete();
    }
    return to;
  }

  Future<void> deleteFile(String root, String rel) async {
    final f = File(abs(root, rel));
    if (await f.exists()) await f.delete();
  }

  /// Removes folders left empty after moves/deletes (never the root itself).
  Future<void> pruneEmptyDirs(String root) async {
    final dir = Directory(root);
    if (!await dir.exists()) return;
    final dirs = await dir.list(recursive: true).where((e) => e is Directory).cast<Directory>().toList();
    dirs.sort((a, b) => b.path.length.compareTo(a.path.length));
    for (final d in dirs) {
      try {
        if (await d.list().isEmpty) await d.delete();
      } on FileSystemException {
        // Busy or not ours to remove; leave it.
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

  Future<void> copyDir(String from, String to) async {
    await for (final e in Directory(from).list(recursive: true)) {
      final rel = p.relative(e.path, from: from);
      final target = p.join(to, rel);
      if (e is Directory) {
        await Directory(target).create(recursive: true);
      } else if (e is File) {
        await File(target).parent.create(recursive: true);
        await e.copy(target);
      }
    }
  }
}
