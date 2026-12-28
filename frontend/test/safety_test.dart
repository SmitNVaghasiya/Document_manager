import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:document_manager/models/document.dart';
import 'package:document_manager/providers/document_provider.dart';
import 'package:document_manager/services/auth_service.dart';
import 'package:document_manager/services/storage_service.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

/// The promises that matter most: a family's files are never lost and never leave the vault unasked.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late DocumentProvider vault;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tmp = await Directory.systemTemp.createTemp('docvault_safety');
    vault = DocumentProvider();
    await vault.createVault(p.join(tmp.path, 'DocVault'), 'Asha');
  });

  tearDown(() => tmp.delete(recursive: true));

  Future<XFile> file(String name) async {
    final f = File(p.join(tmp.path, 'in', name))..createSync(recursive: true);
    await f.writeAsString('content of $name');
    return XFile(f.path);
  }

  Future<Doc> add(String name, {String? profileId, String? groupId, Doc? replacing}) async =>
      (await vault.addDocuments(
        picked: [await file('$name.txt')],
        combine: false,
        name: name,
        category: 'ID',
        profileId: profileId ?? vault.me.id,
        groupId: groupId,
        replacing: replacing,
      )).single;

  /// Every entry in the saved index points at a file that is really there.
  Future<void> expectNothingLost(String root) async {
    final saved = (await StorageService().read(root))!;
    for (final d in saved.docs) {
      expect(File(StorageService().abs(root, d.path)).existsSync(), isTrue, reason: '${d.name} -> ${d.path}');
    }
  }

  /// A folder whose index was written by someone else, with one entry pointing at [path].
  Future<String> foreignVault(String path) async {
    final root = p.join(tmp.path, 'bad', 'DocVault');
    File(p.join(root, 'docvault.json'))
      ..createSync(recursive: true)
      ..writeAsStringSync(
        jsonEncode({
          'profiles': [
            {'id': 'me', 'name': 'A', 'isMe': true},
          ],
          'documents': [
            {'id': 'd', 'name': 'x', 'category': 'ID', 'profileId': 'me', 'path': path},
          ],
        }),
      );
    return root;
  }

  for (final (kind, path) in [('relative', (String f) => '../private.txt'), ('absolute', (String f) => f)]) {
    test('a $kind path out of the vault is refused and the outside file never moves', () async {
      final outside = File(p.join(tmp.path, 'bad', 'private.txt'))
        ..createSync(recursive: true)
        ..writeAsStringSync('keep me');
      final root = await foreignVault(path(outside.path));
      final phone = DocumentProvider();
      try {
        await phone.restoreFrom(root);
        await phone.save();
      } on FormatException {
        // Refusing is the point.
      }
      expect(outside.existsSync(), isTrue, reason: 'a file outside the vault was moved');
      expect(phone.hasVault, isFalse);
    });
  }

  test('a crafted backup zip writes nothing outside the restore folder', () async {
    final elsewhere = Directory(p.join(tmp.path, 'elsewhere'))..createSync();
    final crafted = Archive()
      ..addFile(ArchiveFile.string('DocVault/docvault.json', '{}'))
      ..addFile(ArchiveFile.string('../evil1.txt', 'x'))
      ..addFile(ArchiveFile.string('DocVault/../../../evil2.txt', 'x'))
      ..addFile(ArchiveFile.string(p.join(elsewhere.path, 'evil3.txt'), 'x'))
      ..addFile(ArchiveFile.symlink('DocVault/link', elsewhere.path))
      ..addFile(ArchiveFile.string('DocVault/link/evil4.txt', 'x'));
    final zip = p.join(tmp.path, 'crafted.zip');
    File(zip).writeAsBytesSync(ZipEncoder().encode(crafted));

    final out = p.join(tmp.path, 'restore', 'out');
    try {
      await vault.files.unzip(zip, out);
    } catch (_) {
      // A refused zip is fine too.
    }

    final strays = tmp
        .listSync(recursive: true, followLinks: false)
        .where((e) => p.basename(e.path).startsWith('evil') && !p.isWithin(out, e.path));
    expect(strays.map((e) => e.path), isEmpty);
    final links = Directory(out).existsSync()
        ? Directory(out).listSync(recursive: true, followLinks: false).whereType<Link>().toList()
        : <Link>[];
    expect(links.map((l) => l.path), isEmpty, reason: 'a link could lead a later delete out of the vault');
  });

  test('two saves at the same time do not damage the index or lose track of a file', () async {
    for (var i = 0; i < 12; i++) {
      await add('Doc $i');
    }
    vault.me.name = 'Renamed';
    await Future.wait([vault.save(), vault.save(), vault.togglePin(vault.data.docs.first)]);
    await expectNothingLost(vault.root!);
    expect((await StorageService().read(vault.root!))!.docs.map((d) => d.path), everyElement(startsWith('Renamed/')));
  });

  for (final after in [1, 4]) {
    test('the app killed after $after file moves of a rename finds every file at the next start', () async {
      final dying = _DiesAfterMoves(after);
      final first = DocumentProvider(storage: dying);
      await first.restoreFrom(vault.root!);
      vault = first;
      dying.armed = false;
      for (var i = 0; i < 6; i++) {
        await add('Doc $i');
      }
      dying.armed = true;
      first.me.name = 'Renamed';
      await expectLater(first.save(), throwsStateError);

      final second = DocumentProvider();
      await second.init();
      await second.save();
      await expectNothingLost(second.root!);
      expect(second.data.docs.length, 6);
    });
  }

  test('deleting a group with its files keeps the older versions in History', () async {
    final g = await vault.createGroup('Receipts', 'ID', vault.me.id);
    final old = await add('Receipt', groupId: g.id);
    await add('Receipt new', groupId: g.id, replacing: old);
    await vault.deleteGroup(g, deleteFiles: true);
    expect(vault.history.map((d) => d.name), ['Receipt']);
    expect(File(vault.absPath(vault.history.single)).existsSync(), isTrue);
  });

  test('deleting an entry whose file is gone never takes another document with it', () async {
    final g = await vault.createGroup('Pages', 'ID', vault.me.id);
    final a = await add('Page', groupId: g.id);
    final b = await add('Page', groupId: g.id);
    File(vault.absPath(a)).deleteSync();
    await vault.deleteDoc(a);
    expect(File(vault.absPath(b)).existsSync(), isTrue);
  });

  test('the app killed while deleting a profile never leaves entries without files', () async {
    final storage = _FailsSecondDelete();
    final first = DocumentProvider(storage: storage);
    await first.restoreFrom(vault.root!);
    vault = first;
    final dad = first.newProfile()..name = 'Dad';
    await first.saveProfile(dad);
    await add('One', profileId: dad.id);
    await add('Two', profileId: dad.id);
    await expectLater(first.deleteProfile(dad), throwsStateError);
    await expectNothingLost(first.root!);
  });

  test('an add that fails half way leaves no stray copy in the vault', () async {
    await expectLater(
      vault.addDocuments(
        picked: [await file('one.txt'), XFile(p.join(tmp.path, 'does not exist.txt'))],
        combine: false,
        name: 'x',
        category: 'ID',
        profileId: vault.me.id,
      ),
      throwsA(anything),
    );
    final left = Directory(vault.root!).listSync(recursive: true).whereType<File>().map((f) => p.basename(f.path));
    expect(left.where((n) => !n.startsWith('docvault.json')), isEmpty);
    expect(vault.data.docs, isEmpty);
  });

  test('an index emptied by another program is not opened as an empty vault', () async {
    File(p.join(vault.root!, 'docvault.json')).writeAsStringSync('{}');
    final phone = DocumentProvider();
    await phone.init();
    expect(phone.hasVault, isFalse);
    expect(phone.loadError, isNotNull);
  });

  test('a damaged index opens from the last good copy and the damaged file is kept', () async {
    await add('Passport');
    await add('Deed');
    final index = File(p.join(vault.root!, 'docvault.json'))..writeAsStringSync('{"profiles": [{');

    final phone = DocumentProvider();
    await phone.init();
    expect(phone.hasVault, isFalse);
    await expectLater(phone.createVault(vault.root!, 'New'), throwsFormatException);
    expect(index.readAsStringSync(), '{"profiles": [{', reason: 'an empty vault must never be saved over it');

    await phone.openLastGood();
    expect(phone.data.docs.map((d) => d.name), contains('Passport'));
    await expectNothingLost(phone.root!);
    final kept = Directory(phone.root!).listSync().where((e) => p.basename(e.path).startsWith('docvault.damaged-'));
    expect(kept, hasLength(1));
  });

  test('a folder whose index was deleted is not started again as empty', () async {
    await add('Passport');
    await vault.save();
    File(p.join(vault.root!, 'docvault.json')).deleteSync();
    final phone = DocumentProvider();
    await phone.createVault(vault.root!, 'New');
    expect(phone.data.docs.map((d) => d.name), ['Passport']);
  });

  test('saving a copy streams the file instead of loading it whole', () async {
    final picker = _Picker();
    final real = FilePickerPlatform.instance;
    FilePickerPlatform.instance = picker;
    addTearDown(() => FilePickerPlatform.instance = real);
    final big = File(p.join(tmp.path, 'backup.zip'))..writeAsBytesSync(List.filled(3 << 20, 7));

    expect(await vault.files.saveCopy(big.path), isTrue);
    expect(picker.bytes, 3 << 20);
    expect(picker.largestChunk, lessThan(1 << 20));
  });

  test('locks cannot be removed by restoring without unlocking', () async {
    final mom = vault.newProfile()
      ..name = 'Mom'
      ..locked = true;
    await vault.saveProfile(mom);
    final other = DocumentProvider(auth: _Refuses());
    await other.init();
    await other.restoreFrom(vault.root!);
    expect((await StorageService().read(vault.root!))!.profiles.last.locked, isTrue);
  });

  test('a locked profile cannot be removed without unlocking', () async {
    final strict = DocumentProvider(auth: _Refuses());
    await strict.init();
    final mom = strict.newProfile()
      ..name = 'Mom'
      ..locked = true;
    await strict.saveProfile(mom);
    await strict.deleteProfile(mom);
    expect(strict.profiles.map((e) => e.name), contains('Mom'));
  });

  test('a renewed copy of a locked document stays locked', () async {
    final old = await add('Passport');
    old.locked = true;
    final fresh = await add('Passport', replacing: old);
    expect(fresh.locked, isTrue);
  });
}

/// Behaves like a process killed right after a file was moved: nothing later reaches the disk.
class _DiesAfterMoves extends StorageService {
  _DiesAfterMoves(this.moves);

  final int moves;
  bool armed = false;
  int _done = 0;
  bool get _dead => armed && _done >= moves;

  @override
  Future<String> move(String root, String from, String desired) async {
    if (_dead) throw StateError('app killed');
    final got = await super.move(root, from, desired);
    if (armed && got != from) _done++;
    return got;
  }

  @override
  Future<void> write(String root, VaultData data) {
    if (_dead) throw StateError('app killed');
    return super.write(root, data);
  }
}

class _FailsSecondDelete extends StorageService {
  int _calls = 0;

  @override
  Future<void> deleteFile(String root, String rel) {
    if (++_calls == 2) throw StateError('app killed');
    return super.deleteFile(root, rel);
  }
}

class _Picker extends FilePickerPlatform {
  int bytes = 0;
  int largestChunk = 0;

  @override
  bool get supportsSaveFileFromStream => true;

  @override
  Future<Uri?> saveFileFromStream({
    required String fileName,
    required Stream<Uint8List> data,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    Function(FilePickerStatus)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    await for (final chunk in data) {
      bytes += chunk.length;
      if (chunk.length > largestChunk) largestChunk = chunk.length;
    }
    return Uri.file('/saved/$fileName');
  }
}

class _Refuses extends AuthService {
  @override
  Future<bool> get isSupported async => true;

  @override
  Future<bool> authenticate(String reason) async => false;
}
