import 'dart:io';

import 'package:document_manager/models/document.dart';
import 'package:document_manager/providers/document_provider.dart';
import 'package:document_manager/services/storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

/// Vault logic: folder layout, renames, ordering, history and expiry maths.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late DocumentProvider vault;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tmp = await Directory.systemTemp.createTemp('docvault_test');
    vault = DocumentProvider();
    await vault.createVault(p.join(tmp.path, 'DocVault'), 'Smit');
  });

  tearDown(() => tmp.delete(recursive: true));

  Future<XFile> file(String name) async {
    final f = File(p.join(tmp.path, name));
    await f.writeAsString(name);
    return XFile(f.path);
  }

  bool exists(String rel) => File(vault.storage.abs(vault.root!, rel)).existsSync();

  test('files are placed as Profile/Category/Group/NN name and follow renames', () async {
    final g = await vault.createGroup('College results', 'Education', vault.me.id);
    for (final n in ['Sem 1', 'Sem 2']) {
      await vault.addDocuments(
        picked: [await file('$n.txt')],
        combine: false,
        name: n,
        category: 'Education',
        profileId: vault.me.id,
        groupId: g.id,
      );
    }
    final docs = vault.docsInGroup(g.id);
    expect(docs.map((d) => d.path), [
      'Smit/Education/College results/01 Sem 1.txt',
      'Smit/Education/College results/02 Sem 2.txt',
    ]);

    await vault.reorderGroup(g.id, 1, 0);
    expect(vault.docsInGroup(g.id).map((d) => d.path), [
      'Smit/Education/College results/01 Sem 2.txt',
      'Smit/Education/College results/02 Sem 1.txt',
    ]);

    g.name = 'Degree';
    vault.me.name = 'Smit V';
    await vault.save();
    expect(exists('Smit V/Education/Degree/01 Sem 2.txt'), isTrue);
    expect(Directory(p.join(vault.root!, 'Smit')).existsSync(), isFalse, reason: 'empty folders are pruned');
  });

  test('renewed copy moves the old one to History and keeps the pin', () async {
    final old = (await vault.addDocuments(
      picked: [await file('pass.txt')],
      combine: false,
      name: 'Passport',
      category: 'ID',
      profileId: vault.me.id,
      expiry: DateTime.now().subtract(const Duration(days: 3)),
    )).single;
    await vault.togglePin(old);
    expect(vault.expired, [old]);

    final fresh = (await vault.addDocuments(
      picked: [await file('pass2.txt')],
      combine: false,
      name: 'Passport',
      category: 'ID',
      profileId: vault.me.id,
      expiry: DateTime.now().add(const Duration(days: 3650)),
      replacing: old,
    )).single;
    expect(old.isArchived, isTrue);
    expect(old.path, 'Smit/ID/History/Passport.txt');
    expect(fresh.path, 'Smit/ID/Passport.txt');
    expect(fresh.pinned, isTrue);
    expect(vault.expired, isEmpty);
    expect(vault.history, [old]);
  });

  test('manifest round-trips and expiry maths', () async {
    final again = await StorageService().read(vault.root!);
    expect(again!.profiles.single.name, 'Smit');

    final now = DateTime(2026, 10, 25, 23, 59);
    Doc d(DateTime e) =>
        Doc(id: 'x', name: 'x', category: 'ID', profileId: 'p', path: 'x.pdf', addedAt: now, expiry: e);
    expect(d(DateTime(2026, 10, 26)).daysLeft(now), 1);
    expect(d(DateTime(2026, 10, 25)).isExpired(now), isFalse);
    expect(d(DateTime(2026, 10, 24)).isExpired(now), isTrue);
    expect(StorageService.sanitize('a/b:c?'), 'a b c');
  });

  Future<Doc> addOne(String name, {String cat = 'ID', String? profileId, DateTime? expiry}) async =>
      (await vault.addDocuments(
        picked: [await file('$name.txt')],
        combine: false,
        name: name,
        category: cat,
        profileId: profileId ?? vault.me.id,
        expiry: expiry,
      )).single;

  test('backup zip restores everything on a "new phone"', () async {
    await addOne('Passport', expiry: DateTime(2030));
    final mom = vault.newProfile()..name = 'Mom';
    await vault.saveProfile(mom);
    mom.locked = true;
    await vault.save();

    // Same steps as exportBackupZip, minus the phone-only temp folder lookup.
    final zip = await vault.files.zipFolder(vault.root!, p.join(tmp.path, 'backup.zip'));
    final out = p.join(tmp.path, 'newphone');
    await vault.files.unzip(zip, out);
    final restoredRoot = p.join(out, 'DocVault');

    final phone2 = DocumentProvider();
    await phone2.restoreFrom(restoredRoot);
    expect(phone2.profiles.map((e) => e.name), ['Smit', 'Mom']);
    expect(phone2.profiles.every((e) => !e.locked), isTrue, reason: 'locks do not travel');
    final doc = phone2.data.docs.single;
    expect(File(phone2.absPath(doc)).readAsStringSync(), 'Passport.txt');
    expect(doc.expiry, DateTime(2030));
  });

  test('moving the vault copies files and switches folder', () async {
    final d = await addOne('Aadhaar');
    final oldRoot = vault.root!;
    final err = await vault.moveVaultTo(p.join(tmp.path, 'Elsewhere'));
    expect(err, isNull);
    expect(vault.root, p.join(tmp.path, 'Elsewhere', 'DocVault'));
    expect(File(vault.absPath(d)).existsSync(), isTrue);
    expect(File(p.join(oldRoot, 'docvault.json')).existsSync(), isTrue, reason: 'old copy left untouched');
    expect(
      await vault.moveVaultTo(p.join(tmp.path, 'Elsewhere', 'DocVault')),
      isNull,
      reason: 'same folder is a no-op',
    );
  });

  test('several picked files become separate documents named after the files', () async {
    final added = await vault.addDocuments(
      picked: [await file('Sem 1.txt'), await file('Sem 2.txt')],
      combine: false,
      name: 'ignored',
      category: 'Education',
      profileId: vault.me.id,
    );
    expect(added.map((d) => d.name), ['Sem 1', 'Sem 2']);
  });

  test('deleting a profile removes its documents and files', () async {
    final dad = vault.newProfile()..name = 'Dad';
    await vault.saveProfile(dad);
    final d = await addOne('Car insurance', profileId: dad.id);
    final path = vault.absPath(d);
    await vault.deleteProfile(dad);
    expect(vault.data.docs, isEmpty);
    expect(File(path).existsSync(), isFalse);
    expect(await vault.saveProfile(vault.newProfile()..name = 'smit'), contains('already'), reason: 'names are unique');
  });

  test('with folder sync off, renames leave files where they are', () async {
    final d = await addOne('Licence');
    await vault.setKeepInSync(false);
    d.name = 'Driving licence';
    await vault.save();
    expect(d.path, 'Smit/ID/Licence.txt');
    await vault.setKeepInSync(true);
    expect(d.path, 'Smit/ID/Driving licence.txt');
  });

  test('locked profiles are hidden until unlocked', () async {
    final mom = vault.newProfile()
      ..name = 'Mom'
      ..locked = true;
    await vault.saveProfile(mom);
    await addOne('Passport', profileId: mom.id, expiry: DateTime.now().add(const Duration(days: 5)));
    expect(vault.allDocs, isEmpty);
    expect(vault.search('pass'), isEmpty);
    expect(vault.expiringSoon, isEmpty);
    expect(vault.isUnlocked(mom), isFalse);
  });

  test('moving a document into a group numbers it last', () async {
    final g = await vault.createGroup('Receipts', 'Property', vault.me.id);
    await vault.addDocuments(
      picked: [await file('a.txt')],
      combine: false,
      name: 'Jan',
      category: 'Property',
      profileId: vault.me.id,
      groupId: g.id,
    );
    final loose = await addOne('Feb', cat: 'Property');
    await vault.updateDetails(
      loose,
      name: 'Feb',
      category: 'Property',
      profileId: vault.me.id,
      groupId: g.id,
      expiry: null,
      remind: true,
    );
    expect(vault.docsInGroup(g.id).map((d) => d.name), ['Jan', 'Feb']);
    expect(loose.path, 'Smit/Property/Receipts/02 Feb.txt');
  });

  test('expiry state follows each profile reminder window', () async {
    final d = await addOne('Passport', expiry: DateTime.now().add(const Duration(days: 20)));
    expect(vault.expiryState(d), ExpiryState.soon);
    vault.me.remindDays = 14;
    expect(vault.expiryState(d), ExpiryState.valid);
    d.expiry = DateTime.now().subtract(const Duration(days: 1));
    expect(vault.expiryState(d), ExpiryState.expired);
    await vault.snooze(d);
    expect(vault.expired, isEmpty);
    expect(vault.snoozedExpired, [d]);
  });
}
