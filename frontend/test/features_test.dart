import 'dart:io';

import 'package:document_manager/main.dart';
import 'package:document_manager/models/document.dart';
import 'package:document_manager/providers/document_provider.dart';
import 'package:document_manager/screens/document_view_screen.dart';
import 'package:document_manager/services/file_service.dart';
import 'package:document_manager/services/storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stands in for the system "save as" dialog.
class _SaveDialog extends FileService {
  bool cancel = false;
  String? offered;

  @override
  Future<String> tempPath(String fileName) async => p.join((await Directory.systemTemp.createTemp()).path, fileName);

  @override
  Future<bool> saveCopy(String path, {String? fileName}) async {
    offered = path;
    return !cancel;
  }
}

/// Undo after delete, the getting started list and the remembered backup.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late DocumentProvider vault;
  late _SaveDialog dialog;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tmp = await Directory.systemTemp.createTemp('docvault_features');
    dialog = _SaveDialog();
    vault = DocumentProvider(files: dialog);
    await vault.createVault(p.join(tmp.path, 'DocVault'), 'Asha');
    vault.ready = true; // init() normally sets this at app start
  });

  tearDown(() => tmp.delete(recursive: true));

  Future<Doc> add(String name, {String? groupId, DateTime? expiry}) async {
    final f = File(p.join(tmp.path, 'in', '$name.txt'))..createSync(recursive: true);
    f.writeAsStringSync(name);
    return (await vault.addDocuments(
      picked: [XFile(f.path)],
      combine: false,
      name: name,
      category: 'ID',
      profileId: vault.me.id,
      groupId: groupId,
      expiry: expiry,
    )).single;
  }

  bool onDisk(Doc d) => File(vault.absPath(d)).existsSync();

  Future<List<String>> saved() async => [for (final d in (await StorageService().read(vault.root!))!.docs) d.name];

  test('a delete can be undone and nothing on disk changes until then', () async {
    final doc = await add('Passport');
    vault.deleteDocLater(doc);
    expect(vault.allDocs, isEmpty);
    expect(vault.docCount(vault.me.id), 0);
    expect(onDisk(doc), isTrue);
    expect(await saved(), ['Passport']);

    vault.undoDelete();
    await vault.commitDelete(); // nothing is waiting any more
    expect(vault.allDocs, [doc]);
    expect(onDisk(doc), isTrue);
  });

  test('the delete happens when the time to undo is up', () async {
    final doc = await add('Passport');
    vault.undoWindow = const Duration(milliseconds: 20);
    vault.deleteDocLater(doc);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(onDisk(doc), isFalse);
    expect(await saved(), isEmpty);
  });

  test('a second delete finishes the first, and undo brings back only the second', () async {
    final first = await add('First');
    final second = await add('Second');
    vault.deleteDocLater(first);
    vault.deleteDocLater(second);
    vault.undoDelete();
    await vault.save(); // waits for the first delete
    expect(onDisk(first), isFalse);
    expect(vault.allDocs, [second]);
    expect(await saved(), ['Second']);
  });

  test('a group deleted with its files can be brought back whole', () async {
    final group = await vault.createGroup('Results', 'ID', vault.me.id);
    final a = await add('One', groupId: group.id);
    final b = await add('Two', groupId: group.id);
    vault.deleteGroupLater(group, deleteFiles: true);
    expect(vault.groups, isEmpty);
    expect(vault.allDocs, isEmpty);

    vault.undoDelete();
    expect(vault.groups, [group]);
    expect(vault.docsInGroup(group.id), [a, b]);
    expect(onDisk(a) && onDisk(b), isTrue);
  });

  test('moving the vault finishes a waiting delete first', () async {
    final doc = await add('Passport');
    final old = vault.root!;
    final oldFile = File(vault.absPath(doc));
    vault.deleteDocLater(doc);
    expect(await vault.moveVaultTo(p.join(tmp.path, 'elsewhere')), isNull);
    expect(vault.root, isNot(old));
    expect(oldFile.existsSync(), isFalse);
    expect(vault.data.docs, isEmpty);
  });

  test('the getting started list ticks itself from the vault and stays gone once finished', () async {
    expect(vault.showChecklist, isTrue);
    expect(vault.stepsDone, isEmpty);

    final doc = await add('Passport', expiry: DateTime(2030));
    await vault.saveProfile(vault.newProfile()..name = 'Ravi');
    expect(vault.stepsDone, {StartStep.document, StartStep.person, StartStep.reminder});

    expect(await vault.backUp(), isTrue);
    expect(vault.showChecklist, isFalse);
    await vault.deleteDoc(doc);
    expect(vault.showChecklist, isFalse);
  });

  test('only a backup that was really saved is remembered, and no copy is left behind', () async {
    await add('Passport');
    dialog.cancel = true;
    expect(await vault.backUp(), isFalse);
    expect(vault.lastBackup, isNull);
    expect(File(dialog.offered!).existsSync(), isFalse);

    dialog.cancel = false;
    expect(await vault.backUp(), isTrue);
    expect(vault.lastBackup, isNotNull);
    expect(File(dialog.offered!).existsSync(), isFalse);
  });

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider.value(value: vault, child: const DocVaultApp()));
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  testWidgets('a new vault shows the checklist and it can be hidden', (tester) async {
    await pumpApp(tester);
    expect(find.text('Getting started'), findsOneWidget);
    expect(find.text('0 of 4 done'), findsOneWidget);
    expect(find.text('Recent'), findsNothing);

    await tester.tap(find.byTooltip('Hide getting started'));
    await settle(tester);
    expect(find.text('Getting started'), findsNothing);
    expect(find.text('Your vault is empty'), findsOneWidget);
  });

  testWidgets('delete on the document page offers Undo, which brings it back', (tester) async {
    final doc = (await tester.runAsync(() => add('Passport')))!;
    await pumpApp(tester);
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .push(MaterialPageRoute<void>(builder: (_) => DocumentViewScreen(docId: doc.id)));
    await settle(tester);
    await tester.drag(find.text('Added'), const Offset(0, -600));
    await settle(tester);
    await tester.tap(find.text('Delete'));
    await settle(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await settle(tester);
    expect(find.text('Passport deleted'), findsOneWidget);
    expect(vault.allDocs, isEmpty);

    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(vault.allDocs, [doc]);
    expect(onDisk(doc), isTrue);
  });
}
