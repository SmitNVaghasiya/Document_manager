import 'dart:async';
import 'dart:io';

import 'package:document_manager/main.dart';
import 'package:document_manager/models/document.dart';
import 'package:document_manager/providers/document_provider.dart';
import 'package:document_manager/screens/shell.dart';
import 'package:document_manager/screens/upload_screen.dart';
import 'package:document_manager/services/file_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pickers that answer what the test tells them. [photos] that run out = Android killed the app in the camera.
class FakeFiles extends FileService {
  final photos = <XFile>[];
  final picks = <List<XFile>>[];
  Completer<String>? combining;

  @override
  bool get canUseCamera => true;
  @override
  Future<XFile?> takePhoto() => photos.isEmpty ? Completer<XFile?>().future : Future.value(photos.removeAt(0));
  @override
  Future<List<XFile>> pickFiles({bool imagesOnly = false, bool pdfOnly = false, bool zipOnly = false}) async =>
      picks.removeAt(0);
  @override
  Future<String> combinePicked(List<XFile> picked, String name) => combining!.future;
}

/// A vault whose save ends when the test says so.
class SlowVault extends DocumentProvider {
  SlowVault(FileService files) : super(files: files);

  final saving = Completer<List<Doc>>();

  @override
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
  }) => saving.future;
}

/// The add sheet never throws away what the person put in it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late DocumentProvider vault;
  late FakeFiles files;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tmp = Directory.systemTemp.createTempSync('docvault_sheet');
    files = FakeFiles();
    vault = DocumentProvider(files: files);
    await vault.createVault(p.join(tmp.path, 'DocVault'), 'Asha');
    vault.ready = true;
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  XFile file(String name) {
    final f = File(p.join(tmp.path, 'in', name))..createSync(recursive: true);
    f.writeAsBytesSync(img.encodeJpg(img.Image(width: 8, height: 8)));
    return XFile(f.path);
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> openSheet(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    shellTab.value = Tabs.home;
    await tester.pumpWidget(ChangeNotifierProvider.value(value: vault, child: const DocVaultApp()));
    await settle(tester);
    await tester.tap(find.byTooltip('Add document'));
    await settle(tester);
  }

  Finder nameField() => find.descendant(of: find.byType(UploadSheet), matching: find.byType(TextField));

  final ways = <String, Future<void> Function(WidgetTester)>{
    'swiping down': (t) => t.fling(find.text('Add document').last, const Offset(0, 500), 2000),
    'a slow drag down': (t) => t.timedDrag(
      find.text('Add document').last,
      const Offset(0, 600),
      const Duration(milliseconds: 800),
    ),
    'a tap outside': (t) => t.tapAt(const Offset(195, 10)),
    'Back': (t) => t.binding.handlePopRoute(),
    'the X': (t) => t.tap(find.byTooltip('Close')),
  };
  for (final MapEntry(key: way, value: close) in ways.entries) {
    testWidgets('$way keeps a sheet that has something typed in it', (tester) async {
      await openSheet(tester);
      await tester.enterText(nameField(), 'Asha passport 2036');
      await close(tester);
      await settle(tester);
      expect(find.text('Asha passport 2036'), findsOneWidget);
    });

    testWidgets('$way closes an untouched sheet at once', (tester) async {
      await openSheet(tester);
      await close(tester);
      await settle(tester);
      expect(find.byType(UploadSheet), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
    });
  }

  testWidgets('Edit details asks before leaving, also when only the category was changed', (tester) async {
    await tester.runAsync(
      () => vault.addDocuments(
        picked: [file('a.jpg')],
        combine: false,
        name: 'Passport',
        category: 'ID',
        profileId: vault.me.id,
      ),
    );
    await openSheet(tester);
    await tester.tap(find.byTooltip('Close'));
    await settle(tester);
    unawaited(showUploadSheet(tester.element(find.byType(Shell)), editing: vault.data.docs.single));
    await settle(tester);
    await tester.tap(find.text('Medical'));
    await settle(tester);
    await tester.tap(find.byTooltip('Close'));
    await settle(tester);
    expect(find.text('Leave without saving?'), findsOneWidget);
    await tester.tap(find.text('Leave'));
    await settle(tester);
    expect(find.byType(UploadSheet), findsNothing);
    expect(vault.data.docs.single.category, 'ID');
  });

  testWidgets('swiping down keeps the pages already photographed', (tester) async {
    files.photos.addAll([file('p1.jpg'), file('p2.jpg')]);
    await openSheet(tester);
    await tester.tap(find.text('Take photo'));
    await settle(tester);
    await tester.tap(find.text('Add page'));
    await settle(tester);
    expect(find.text('2 photos captured'), findsOneWidget);
    await ways['swiping down']!(tester);
    await settle(tester);
    expect(find.text('2 photos captured'), findsOneWidget);
  });

  testWidgets('the name follows the file until the person types one', (tester) async {
    files.picks.addAll([
      [file('Electricity bill.pdf')],
      [file('Passport.pdf')],
    ]);
    await openSheet(tester);
    await tester.tap(find.text('Choose file'));
    await settle(tester);
    await tester.tap(find.byTooltip('Remove files'));
    await settle(tester);
    await tester.tap(find.text('Choose file'));
    await settle(tester);
    expect(find.text('Passport.pdf'), findsOneWidget);
    expect(tester.widget<TextField>(nameField()).controller!.text, 'Passport');
  });

  testWidgets('a typed name survives changing the file', (tester) async {
    files.picks.addAll([
      [file('Electricity bill.pdf')],
      [file('Passport.pdf')],
    ]);
    await openSheet(tester);
    await tester.tap(find.text('Choose file'));
    await settle(tester);
    await tester.enterText(nameField(), 'My name for it');
    await tester.tap(find.byTooltip('Remove files'));
    await settle(tester);
    await tester.tap(find.text('Choose file'));
    await settle(tester);
    expect(tester.widget<TextField>(nameField()).controller!.text, 'My name for it');
  });

  Future<void> startSaving(WidgetTester tester) async {
    files
      ..combining = Completer<String>()
      ..photos.addAll([file('p1.jpg'), file('p2.jpg')]);
    await openSheet(tester);
    await tester.tap(find.text('Take photo'));
    await settle(tester);
    await tester.tap(find.text('Add page'));
    await settle(tester);
    await tester.enterText(nameField(), 'Rent agreement');
    await tester.ensureVisible(find.text('Save document'));
    await tester.tap(find.text('Save document'));
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('a save that fails is never silent, even if the sheet was swiped away', (tester) async {
    await startSaving(tester);
    await ways['swiping down']!(tester);
    await settle(tester);
    files.combining!.completeError(const FormatException('Could not read image p2.jpg'));
    await settle(tester);
    expect(find.textContaining('Could not read image'), findsOneWidget);
  });

  testWidgets('closing the sheet just as the save ends does not close the page under it', (tester) async {
    final slow = SlowVault(files)
      ..data = vault.data
      ..root = vault.root
      ..ready = true;
    vault = slow;
    files.picks.add([file('Passport.pdf')]);
    await openSheet(tester);
    await tester.tap(find.text('Choose file'));
    await settle(tester);
    await tester.tap(find.text('Save document'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.byTooltip('Close'));
    await tester.pump(const Duration(milliseconds: 50));
    slow.saving.complete([]);
    await settle(tester);
    expect(find.byType(Shell), findsOneWidget);
  });
}
