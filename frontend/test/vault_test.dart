import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:document_manager/models/document.dart';
import 'package:document_manager/providers/document_provider.dart';
import 'package:document_manager/screens/restore_screen.dart';
import 'package:document_manager/services/file_service.dart';
import 'package:document_manager/services/storage_service.dart';
import 'package:document_manager/utils/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Vault storage: what a full phone, a delete still waiting, or a damaged backup must not break.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late _Disk disk;
  late _Files files;
  late DocumentProvider vault;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tmp = await Directory.systemTemp.createTemp('docvault_vault');
    disk = _Disk(tmp.path);
    files = _Files(tmp.path);
    vault = DocumentProvider(storage: disk, files: files);
    await vault.createVault(p.join(tmp.path, 'DocVault'), 'Asha');
  });

  tearDown(() => tmp.delete(recursive: true));

  XFile file(String name, [String? content]) {
    final f = File(p.join(tmp.path, 'in', name))..createSync(recursive: true);
    f.writeAsStringSync(content ?? 'content of $name');
    return XFile(f.path);
  }

  Future<Doc> add(String name, {String category = 'ID', String? profileId, String? groupId, Doc? replacing}) async =>
      (await vault.addDocuments(
        picked: [file('$name.txt')],
        combine: false,
        name: name,
        category: category,
        profileId: profileId ?? vault.me.id,
        groupId: groupId,
        replacing: replacing,
      )).single;

  /// Vault files on disk, without the index.
  List<String> onDisk([String? root]) => [
    for (final f in Directory(root ?? vault.root!).listSync(recursive: true).whereType<File>())
      if (!p.basename(f.path).startsWith('docvault.')) p.relative(f.path, from: root ?? vault.root!),
  ]..sort();

  Future<VaultData> saved() async => (await StorageService().read(vault.root!))!;

  Future<void> expectNothingLost() async {
    for (final d in (await saved()).docs) {
      expect(File(StorageService().abs(vault.root!, d.path)).existsSync(), isTrue, reason: '${d.name} -> ${d.path}');
    }
  }

  group('full phone while adding', () {
    test('a retry after "Could not save" makes one document, not two', () async {
      disk.failWrites = 1;
      await expectLater(add('Passport'), throwsA(isA<FileSystemException>()));
      await add('Passport');
      expect(vault.data.docs.map((d) => d.name), ['Passport']);
      expect(onDisk(), ['Asha/ID/Passport.txt']);
    });

    test('a renewed copy that could not be saved leaves the old one current', () async {
      final old = await add('Passport');
      disk.failWrites = 1;
      await expectLater(add('Passport', replacing: old), throwsA(isA<FileSystemException>()));
      expect(old.isArchived, isFalse);
      expect(vault.allDocs, [old]);
    });

    test('a file the saved index already lists is never removed', () async {
      final old = await add('Passport');
      disk
        ..failWrites = 1
        ..skipWrites = 1; // the first write (with the new entry) works, the one after the move fails
      try {
        await add('Passport', replacing: old);
      } on FileSystemException {
        // Saying so is fine too, as long as the file stays.
      }
      final phone = DocumentProvider();
      await phone.init();
      expect(phone.data.docs, hasLength(2));
      for (final d in phone.data.docs) {
        expect(File(phone.absPath(d)).existsSync(), isTrue, reason: d.path);
      }
    });

    test('a new group that could not be saved is not there twice after a retry', () async {
      disk.failWrites = 1;
      await expectLater(vault.createGroup('Results', 'ID', vault.me.id), throwsA(isA<FileSystemException>()));
      await vault.createGroup('Results', 'ID', vault.me.id);
      expect(vault.groups, hasLength(1));
    });
  });

  group('renewed copy', () {
    test('goes to the person and group chosen in the sheet', () async {
      final g = await vault.createGroup('Asha papers', 'ID', vault.me.id);
      final old = await add('Passport', groupId: g.id);
      final mom = vault.newProfile()..name = 'Mom';
      await vault.saveProfile(mom);
      // The sheet clears the group when the person changes.
      final fresh = await add('Passport', profileId: mom.id, replacing: old);
      expect(vault.docsInGroup(g.id), isEmpty, reason: "Mom's document shows in Asha's group");
      expect(fresh.path, 'Mom/ID/Passport.txt');
    });

    test('goes into another group of the same person', () async {
      final a = await vault.createGroup('A', 'ID', vault.me.id);
      final b = await vault.createGroup('B', 'ID', vault.me.id);
      await add('Other', groupId: b.id);
      final old = await add('Passport', groupId: a.id);
      final fresh = await add('Passport', groupId: b.id, replacing: old);
      expect(vault.docsInGroup(b.id).map((d) => d.name), ['Other', 'Passport']);
      expect(fresh.order, 1);
    });

    test('several separate files get their own numbers', () async {
      final g = await vault.createGroup('A', 'ID', vault.me.id);
      final one = await add('One', groupId: g.id);
      await add('Two', groupId: g.id);
      await vault.addDocuments(
        picked: [file('x.txt'), file('y.txt')],
        combine: false,
        name: '',
        category: 'ID',
        profileId: vault.me.id,
        groupId: g.id,
        replacing: one,
      );
      final orders = vault.docsInGroup(g.id).map((d) => d.order).toList();
      expect(orders.toSet(), hasLength(orders.length), reason: '$orders');
    });
  });

  group('backup', () {
    test('does not hold a document that was just deleted', () async {
      final d = await add('Secret');
      await add('Passport');
      vault.deleteDocLater(d);
      final zip = await vault.exportBackupZip();
      vault.undoDelete();
      final names = ZipDecoder().decodeBytes(File(zip).readAsBytesSync()).files.map((f) => f.name);
      expect(names.where((n) => n.contains('Secret')), isEmpty);
    });

    test('files do not move while the zip is being made', () async {
      final d = await add('Passport');
      late bool moved;
      files.whileZipping = () async {
        vault.me.name = 'Renamed';
        final save = vault.save();
        await Future<void>.delayed(const Duration(milliseconds: 300));
        moved = d.path.startsWith('Renamed');
        return save;
      };
      await vault.exportBackupZip();
      await files.pending;
      expect(moved, isFalse, reason: 'the backup was being read while a rename moved its files');
    });

    test('the undo timer does not take a file out of a backup in progress', () async {
      final d = await add('Secret');
      vault.undoWindow = const Duration(milliseconds: 100);
      vault.deleteDocLater(d);
      late bool goneMeanwhile;
      final before = File(vault.absPath(d));
      files.whileZipping = () async {
        final had = before.existsSync();
        await Future<void>.delayed(const Duration(milliseconds: 400));
        goneMeanwhile = had && !before.existsSync();
      };
      await vault.exportBackupZip();
      expect(goneMeanwhile, isFalse);
    });
  });

  test('the zip of a group holds every file, also when two have the same file name', () async {
    await vault.setKeepInSync(false);
    final g = await vault.createGroup('Results', 'Education', vault.me.id);
    final a = await add('Marksheet', category: 'ID');
    final b = await add('Marksheet', category: 'Education');
    for (final d in [a, b]) {
      await vault.updateDetails(
        d,
        name: d.name,
        category: g.category,
        profileId: d.profileId,
        groupId: g.id,
        expiry: null,
        remind: true,
      );
    }
    expect(vault.docsInGroup(g.id), hasLength(2));
    final zip = await vault.exportGroupZip(g);
    final out = p.join(tmp.path, 'group');
    await vault.files.unzip(zip, out);
    expect(Directory(out).listSync(recursive: true).whereType<File>(), hasLength(2));
  });

  group('import that fails', () {
    List<String> leftovers() => [
      for (final e in Directory(tmp.path).listSync())
        if (p.basename(e.path).startsWith('DocVault restore')) p.basename(e.path),
    ];

    test('a zip without a vault leaves nothing unpacked behind', () async {
      final zip = p.join(tmp.path, 'photos.zip');
      File(zip).writeAsBytesSync(ZipEncoder().encode(Archive()..addFile(ArchiveFile.string('a/private.txt', 'x'))));
      expect(await vault.unpackBackup(zip), isNull);
      expect(leftovers(), isEmpty);
    });

    test('nor does a zip whose index cannot be read', () async {
      final zip = p.join(tmp.path, 'bad.zip');
      final bad = Archive()
        ..addFile(ArchiveFile.string('DocVault/docvault.json', '{"profiles": [{'))
        ..addFile(ArchiveFile.string('DocVault/Asha/ID/Passport.txt', 'x'));
      File(zip).writeAsBytesSync(ZipEncoder().encode(bad));
      await expectLater(vault.unpackBackup(zip), throwsFormatException);
      expect(leftovers(), isEmpty);
    });

    test('nor does an import that stops half way (full phone)', () async {
      await add('Passport');
      final zip = await vault.exportBackupZip();
      files.unzipFails = true;
      await expectLater(vault.unpackBackup(zip), throwsA(anything));
      expect(leftovers(), isEmpty);
    });
  });

  group('names', () {
    final names = [
      'આધાર કાર્ડ',
      'મમ્મીનો પાસપોર્ટ ૨૦૨૬',
      'पैन कार्ड फ़ाइल',
      'Birthday 🎂👨‍👩‍👧',
      'Flat No. 12.B v1.0',
      'Rent..2026',
      '...',
      '.hidden',
      'Ends with dot.',
      'ક' * 120,
      'a/b:c*?"<>|',
      "L'été",
    ];

    test('survive a backup zip and restore', () async {
      final dada = vault.newProfile()..name = 'દાદા 👴';
      await vault.saveProfile(dada);
      final g = await vault.createGroup('ધોરણ ૧૦ પરિણામ 🎓', 'શિક્ષણ', dada.id);
      for (final n in names) {
        await vault.addDocuments(
          picked: [file('src.pdf', n)],
          combine: false,
          name: n,
          category: 'શિક્ષણ',
          profileId: dada.id,
          groupId: g.id,
        );
        await vault.addDocuments(
          picked: [file('src.pdf', n)],
          combine: false,
          name: n,
          category: 'ID',
          profileId: vault.me.id,
        );
      }
      await expectNothingLost();
      final zip = await vault.exportBackupZip();
      final dir = (await vault.unpackBackup(zip))!;
      final phone = DocumentProvider();
      await phone.restoreFrom(dir);
      expect(phone.data.docs, hasLength(names.length * 2));
      for (final d in phone.data.docs) {
        expect(File(phone.absPath(d)).existsSync(), isTrue, reason: d.path);
        expect(File(phone.absPath(d)).readAsStringSync(), d.name, reason: d.path);
      }
      await phone.save();
      final start = DocumentProvider();
      await start.init();
      for (final d in start.data.docs) {
        expect(File(start.absPath(d)).existsSync(), isTrue, reason: 'after save ${d.path}');
      }
    });

    test('a long name with an emoji at the 80th letter can be saved', () async {
      await add('a' * 79 + '🎂 party');
      await expectNothingLost();
    });

    test('renaming to such a name does not break every later save', () async {
      final d = await add('Passport');
      d.name = 'a' * 79 + '🎂 party';
      try {
        await vault.save();
      } catch (_) {}
      await add('Deed');
      expect((await saved()).docs, hasLength(2));
    });

    for (final name in ['BACKUP.ZIP', 'DocVault backup 2026-12-28.zip (1)', 'બેકઅપ.Zip', 'backup', 'a.tar.gz']) {
      test('a backup called "$name" opens', () async {
        await add('Passport');
        final zip = await vault.exportBackupZip();
        final renamed = File(zip).copySync(p.join(tmp.path, name)).path;
        expect(await vault.unpackBackup(renamed), isNotNull);
      });
    }

  });

  group('choosing the folder', () {
    test('a copied vault with a damaged index opens from its earlier copy', () async {
      await add('Passport');
      await vault.save();
      File(p.join(vault.root!, 'docvault.json')).writeAsStringSync('{"profiles": [{');
      expect(await DocumentProvider().scan(vault.root!), isNotNull);
    });

    test('a restore that could not be saved leaves the current vault open', () async {
      final d = await add('Mine');
      final other = p.join(tmp.path, 'other', 'DocVault');
      await DocumentProvider().createVault(other, 'Ravi');
      SharedPreferences.setMockInitialValues({'vault_path': vault.root!});
      final mine = vault.root!;
      disk.failWrites = 1;
      await expectLater(vault.restoreFrom(other), throwsA(isA<FileSystemException>()));
      expect(vault.root, mine);
      expect(vault.data.docs, [d]);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('vault_path'), mine);
    });
  });

  group('damaged backup', () {
    Future<String> bigBackup() async {
      for (var i = 0; i < 5; i++) {
        final f = File(p.join(tmp.path, 'in', 'doc$i.bin'))..createSync(recursive: true);
        f.writeAsBytesSync(Uint8List.fromList(List.generate(200000, (j) => (j * 7919 + i * 31 + (j >> 7) * 13) & 255)));
        await vault.addDocuments(
          picked: [XFile(f.path)],
          combine: false,
          name: 'Doc $i',
          category: 'ID',
          profileId: vault.me.id,
        );
      }
      return vault.exportBackupZip();
    }

    test('what a damaged zip restores is reported, not silently short', () async {
      final zip = await bigBackup();
      final bytes = File(zip).readAsBytesSync();
      // A block of the file is lost, as after a bad download or a worn card.
      final at = bytes.length ~/ 2;
      for (var i = at; i < at + 4096; i++) {
        bytes[i] = 0;
      }
      File(zip).writeAsBytesSync(bytes);
      String? dir;
      Object? error;
      try {
        dir = await vault.unpackBackup(zip);
      } catch (e) {
        error = e;
      }
      if (error != null) return; // refusing is honest
      final phone = DocumentProvider();
      await phone.restoreFrom(dir!);
      final bad = [
        for (final d in phone.data.docs)
          if (!File(phone.absPath(d)).existsSync())
            '${d.name}: missing'
          else if (File(phone.absPath(d)).lengthSync() != d.sizeBytes)
            '${d.name}: wrong size'
          else if (!_same(File(phone.absPath(d)), File(p.join(vault.root!, d.path))))
            '${d.name}: wrong content',
      ];
      expect(bad, isEmpty, reason: 'restored without a word');
    });

    test('a zip cut short', () async {
      final zip = await bigBackup();
      final bytes = File(zip).readAsBytesSync();
      File(zip).writeAsBytesSync(bytes.sublist(0, bytes.length ~/ 2));
      String? dir;
      Object? error;
      try {
        dir = await vault.unpackBackup(zip);
      } catch (e) {
        error = e;
      }
      printOnFailure('dir $dir error $error');
      expect(dir == null, isTrue, reason: 'dir $dir error $error');
      expect(error, isNotNull, reason: 'says "That zip has no DocVault backup in it"');
    });
  });

  group('moving the vault', () {
    test('never writes over files already in the chosen folder', () async {
      await add('Passport');
      // An older DocVault folder there whose index is gone, holding a different Passport.
      final there = File(p.join(tmp.path, 'Card', 'DocVault', 'Asha', 'ID', 'Passport.txt'))
        ..createSync(recursive: true)
        ..writeAsStringSync('the older passport');
      await vault.moveVaultTo(p.join(tmp.path, 'Card'));
      expect(there.readAsStringSync(), 'the older passport');
    });

    test('a move that runs out of space leaves no copies behind', () async {
      await add('Passport');
      await add('Deed');
      disk.failCopy = true;
      final to = p.join(tmp.path, 'Card');
      try {
        await vault.moveVaultTo(to);
      } catch (_) {}
      expect(vault.root, p.join(tmp.path, 'DocVault'));
      expect(Directory(p.join(to, 'DocVault')).existsSync() ? onDisk(p.join(to, 'DocVault')) : [], isEmpty);
    });
  });

  group('while a delete can still be undone', () {
    test('an older copy restored from History is not deleted with its group', () async {
      final g = await vault.createGroup('Papers', 'ID', vault.me.id);
      final old = await add('Passport', groupId: g.id);
      await add('Passport', groupId: g.id, replacing: old);
      vault.deleteGroupLater(g, deleteFiles: true); // "Older copies in History stay"
      await vault.restoreFromHistory(old);
      await vault.commitDelete();
      expect(vault.data.docs, [old]);
      expect(File(vault.absPath(old)).existsSync(), isTrue);
    });
  });

  test('a group or a person that could not be deleted is still there, with everything in it', () async {
    final g = await vault.createGroup('Papers', 'ID', vault.me.id);
    final a = await add('One', groupId: g.id);
    final b = await add('Two', groupId: g.id);
    disk.failWrites = 1;
    await expectLater(vault.deleteGroup(g, deleteFiles: true), throwsA(isA<FileSystemException>()));
    expect(vault.groups, [g]);
    expect(vault.docsInGroup(g.id), [a, b]);

    final mom = vault.newProfile()..name = 'Mom';
    await vault.saveProfile(mom);
    final hers = await add('Passport', profileId: mom.id);
    disk.failWrites = 1;
    await expectLater(vault.deleteProfile(mom), throwsA(isA<FileSystemException>()));
    expect(vault.profiles, contains(mom));
    await vault.save();
    expect(hers.path, 'Mom/ID/Passport.txt');
    await expectNothingLost();
  });

  test('sharing a group gives every file its own name', () async {
    await vault.setKeepInSync(false);
    final g = await vault.createGroup('Results', 'Education', vault.me.id);
    for (final category in ['ID', 'Education']) {
      (await add('Marksheet', category: category)).groupId = g.id;
    }
    final shared = await vault.exportGroupFiles(g);
    expect(shared.map(p.basename), ['Marksheet.txt', 'Marksheet (2).txt']);
    expect(shared.every((f) => File(f).existsSync()), isTrue);
  });

  test('a snooze ends at the start of the day, before the 9:00 reminder', () async {
    final d = await add('Passport');
    await vault.snooze(d);
    final now = DateTime.now();
    expect(d.snoozedUntil, DateTime(now.year, now.month, now.day + 7));
  });

  test('a renewed copy that could not be saved leaves the order of the old group as it was', () async {
    final a = await vault.createGroup('A', 'ID', vault.me.id);
    final b = await vault.createGroup('B', 'ID', vault.me.id);
    final one = await add('One', groupId: a.id);
    await add('Two', groupId: a.id);
    await add('Three', groupId: a.id);
    disk.failWrites = 1;
    await expectLater(add('One', groupId: b.id, replacing: one), throwsA(isA<FileSystemException>()));
    expect(vault.docsInGroup(a.id).map((d) => (d.name, d.order)), [('One', 0), ('Two', 1), ('Three', 2)]);
  });

  test('restoring a vault with a damaged index keeps the damaged one next to it', () async {
    final other = p.join(tmp.path, 'other', 'DocVault');
    final ravi = DocumentProvider();
    await ravi.createVault(other, 'Ravi');
    await ravi.save();
    File(p.join(other, 'docvault.json')).writeAsStringSync('{"profiles": [{');
    await vault.restoreFrom(other);
    expect(vault.me.name, 'Ravi');
    final kept = Directory(other).listSync().where((e) => p.basename(e.path).startsWith('docvault.damaged-'));
    expect(File(kept.single.path).readAsStringSync(), '{"profiles": [{');
  });

  test('reading the folder again picks up changes made outside the app', () async {
    await add('Passport');
    final laptop = DocumentProvider();
    await laptop.init();
    laptop.data.docs.single.name = 'Old passport';
    await laptop.save();

    await vault.reload();
    expect(vault.allDocs.single.name, 'Old passport');
    expect(File(vault.absPath(vault.allDocs.single)).existsSync(), isTrue);

    File(p.join(vault.root!, 'docvault.json')).writeAsStringSync('{');
    await expectLater(vault.reload(), throwsFormatException);
    expect(vault.allDocs.single.name, 'Old passport', reason: 'what was open stays open');
  });

  test('a delete that could not be saved shows the document again', () async {
    final d = await add('Passport');
    disk.failWrites = 1;
    vault.deleteDocLater(d);
    await expectLater(vault.commitDelete(), throwsA(isA<FileSystemException>()));
    expect(vault.allDocs, [d], reason: 'the file is still in the folder but the app no longer knows it');
  });

  // ---- restore screen
  Future<void> openRestore(WidgetTester tester, String folder) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    files.folder = folder;
    final empty = _Disk(p.join(tmp.path, 'nothing here'));
    final phone = DocumentProvider(storage: empty, files: files)..ready = true;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: phone,
        child: MaterialApp(theme: AppTheme.light, home: const RestoreScreen()),
      ),
    );
    Future<void> settle() async {
      for (var i = 0; i < 60; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    await settle();
    await tester.tap(find.text('Choose your DocVault folder'));
    await settle();
  }

  testWidgets('picking the folder above DocVault finds the vault', (tester) async {
    final up = p.join(tmp.path, 'Download');
    Directory(up).createSync();
    Directory(vault.root!).renameSync(p.join(up, 'DocVault'));
    await openRestore(tester, up);
    expect(find.text('Vault found'), findsOneWidget);
  });

  testWidgets('the restore page says when files are missing from the copied folder', (tester) async {
    await tester.runAsync(() async {
      final d = await add('Passport');
      await add('Deed');
      File(vault.absPath(d)).deleteSync(); // the copy over USB skipped it
    });
    await openRestore(tester, vault.root!);
    expect(find.text('Vault found'), findsOneWidget);
    expect(find.textContaining('missing'), findsOneWidget);
  });
}

bool _same(File a, File b) {
  final x = a.readAsBytesSync(), y = b.readAsBytesSync();
  if (x.length != y.length) return false;
  for (var i = 0; i < x.length; i++) {
    if (x[i] != y[i]) return false;
  }
  return true;
}

/// A phone whose storage can be full for a moment.
class _Disk extends StorageService {
  _Disk(this.base);

  final String base;
  int skipWrites = 0;
  int failWrites = 0;
  bool failCopy = false;

  @override
  Future<void> write(String root, VaultData data) async {
    if (failWrites > 0) {
      if (skipWrites > 0) {
        skipWrites--;
      } else {
        failWrites--;
        throw FileSystemException('No space left on device', root);
      }
    }
    return super.write(root, data);
  }

  @override
  Future<void> copyDir(String from, String to) async {
    if (!failCopy) return super.copyDir(from, to);
    // One file arrives, then the target is full.
    final first = Directory(from).listSync(recursive: true).whereType<File>().firstWhere((f) => f.path.endsWith('.txt'));
    final target = File(p.join(to, p.relative(first.path, from: from)))..createSync(recursive: true);
    first.copySync(target.path);
    throw FileSystemException('No space left on device', to);
  }

  @override
  Future<String> defaultVaultPath({required bool shared}) async => p.join(base, 'default', 'DocVault').replaceFirst('/default', '');
}

class _Files extends FileService {
  _Files(this.base);

  final String base;
  int _n = 0;
  Future<void> Function()? whileZipping;
  Future<void> pending = Future.value();
  bool unzipFails = false;
  String? folder;

  @override
  Future<String> tempPath(String fileName) async {
    final dir = Directory(p.join(base, 'temp${_n++}'))..createSync();
    return p.join(dir.path, fileName);
  }

  @override
  Future<String?> pickFolder(String title) async => folder;

  @override
  Future<String> zipFolder(String dir, String outPath) async {
    if (whileZipping != null) {
      pending = whileZipping!();
      await Future<void>.delayed(const Duration(milliseconds: 600));
    }
    return super.zipFolder(dir, outPath);
  }

  @override
  Future<void> unzip(String zipPath, String outDir) async {
    await super.unzip(zipPath, outDir);
    if (unzipFails) throw FileSystemException('No space left on device', outDir);
  }
}
