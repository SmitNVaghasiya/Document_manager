import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:document_manager/models/document.dart';
import 'package:document_manager/providers/document_provider.dart';
import 'package:document_manager/screens/document_view_screen.dart';
import 'package:document_manager/screens/viewer_screen.dart';
import 'package:document_manager/services/file_service.dart';
import 'package:document_manager/utils/theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:pdfrx/pdfrx.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Two blank pages behind the password "1990", as e-Aadhaar, bank statements and payslips come.
const lockedPdf = 'JVBERi0xLjMKJeLjz9MKMSAwIG9iago8PAovUHJvZHVjZXIgPDFhZTkxM2NkMDg+Cj4+CmVuZG9iagoyIDAgb2JqCjw8Ci9UeXBlIC9QYWdlcwovQ291bnQgMgovS2lkcyBbIDQgMCBSIDUgMCBSIF0KPj4KZW5kb2JqCjMgMCBvYmoKPDwKL1R5cGUgL0NhdGFsb2cKL1BhZ2VzIDIgMCBSCj4+CmVuZG9iago0IDAgb2JqCjw8Ci9UeXBlIC9QYWdlCi9SZXNvdXJjZXMgPDwKPj4KL01lZGlhQm94IFsgMC4wIDAuMCAxMDAgMTAwIF0KL1BhcmVudCAyIDAgUgo+PgplbmRvYmoKNSAwIG9iago8PAovVHlwZSAvUGFnZQovUmVzb3VyY2VzIDw8Cj4+Ci9NZWRpYUJveCBbIDAuMCAwLjAgMTAwIDEwMCBdCi9QYXJlbnQgMiAwIFIKPj4KZW5kb2JqCjYgMCBvYmoKPDwKL1YgMgovUiAzCi9MZW5ndGggMTI4Ci9QIDQyOTQ5NjcyOTIKL0ZpbHRlciAvU3RhbmRhcmQKL08gPGI5ZmRjNmEwYmM3OGMzZDc5NjE0YWQ0ZGQxNjU4NTdiMTMxNTI3NTdmZmM4NTcyZmNlZmY0MzhlZjcxNzY3M2M+Ci9VIDw0ZDJiYmIwNWVmZmQzNGZiZGQ1NjUzMGNjNjI3YmVmZjI4YmY0ZTVlNGU3NThhNDE2NDAwNGU1NmZmZmEwMTA4Pgo+PgplbmRvYmoKeHJlZgowIDcKMDAwMDAwMDAwMCA2NTUzNSBmIAowMDAwMDAwMDE1IDAwMDAwIG4gCjAwMDAwMDAwNTkgMDAwMDAgbiAKMDAwMDAwMDEyNCAwMDAwMCBuIAowMDAwMDAwMTczIDAwMDAwIG4gCjAwMDAwMDAyNjcgMDAwMDAgbiAKMDAwMDAwMDM2MSAwMDAwMCBuIAp0cmFpbGVyCjw8Ci9TaXplIDcKL1Jvb3QgMyAwIFIKL0luZm8gMSAwIFIKL0lEIFsgPDY0NjU2NDY2MzkzODMzNjIzMzY0MzMzMzM0MzczODY0MzIzMDM0NjUzMTM3MzE2NTYzMzUzNzM1MzE2MjM3Mzc+IDw2NDY1NjQ2NjM5MzgzMzYyMzM2NDMzMzMzNDM3Mzg2NDMyMzAzNDY1MzEzNzMxNjU2MzM1MzczNTMxNjIzNzM3PiBdCi9FbmNyeXB0IDYgMCBSCj4+CnN0YXJ0eHJlZgo1NzYKJSVFT0YK';

/// A phone without an app for the file.
class NoApps extends FileService {
  @override
  Future<String?> openExternal(String path) async => 'No APP found to open this file';
}

/// What the document page and the viewer show. Invented data.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late DocumentProvider vault;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PaintingBinding.instance.imageCache.clear();
    tmp = Directory.systemTemp.createTempSync('docvault_view');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => tmp.path,
    );
    vault = DocumentProvider();
    await vault.createVault(p.join(tmp.path, 'DocVault'), 'Asha');
    vault.ready = true;
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  var n = 0;
  XFile file(String name, List<int> bytes) =>
      XFile((File(p.join(tmp.path, 'in${n++}', name))..createSync(recursive: true)..writeAsBytesSync(bytes)).path);

  List<int> photo(int r, int g, int b) => img.encodePng(img.Image(width: 20, height: 20)..clear(img.ColorRgb8(r, g, b)));

  Future<Doc> add(XFile f, {Doc? replacing}) async => (await vault.addDocuments(
    picked: [f],
    combine: false,
    name: 'Passport',
    category: 'ID',
    profileId: vault.me.id,
    replacing: replacing,
  )).single;

  /// Lets real file reads and the PDF engine finish.
  Future<void> load(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> show(WidgetTester tester, Widget page) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: vault,
        child: MaterialApp(theme: AppTheme.light, home: page),
      ),
    );
    await load(tester);
  }

  /// The colour in the middle of the picture that is really on screen.
  Future<List<int>> colour(WidgetTester tester) async {
    final image = tester.widget<RawImage>(find.byType(RawImage)).image!;
    final data = (await tester.runAsync(() => image.toByteData(format: ui.ImageByteFormat.rawRgba)))!;
    return data.buffer.asUint8List(data.lengthInBytes ~/ 2, 3).toList();
  }

  for (final page in ['document page', 'viewer']) {
    testWidgets('after a renewed copy the $page shows the new photo, not the old one', (tester) async {
      Future<void> open(Doc d) async {
        await show(tester, DocumentViewScreen(docId: d.id));
        if (page == 'viewer') {
          await tester.tap(find.text('Open document'));
          await load(tester);
        }
      }

      final old = (await tester.runAsync(() => add(file('a.png', photo(255, 0, 0)))))!;
      await open(old);
      expect(await colour(tester), [255, 0, 0]);
      await tester.pumpWidget(const SizedBox());

      final renewed = (await tester.runAsync(() => add(file('b.png', photo(0, 0, 255)), replacing: old)))!;
      await open(renewed);
      expect(await colour(tester), [0, 0, 255]);
    });
  }

  testWidgets('a password PDF does not spin for ever on the document page', (tester) async {
    await tester.runAsync(pdfrxFlutterInitialize);
    final d = (await tester.runAsync(() => add(file('s.pdf', base64Decode(lockedPdf)))))!;
    await show(tester, DocumentViewScreen(docId: d.id));
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('what the viewer says about a password PDF', (tester) async {
    await tester.runAsync(pdfrxFlutterInitialize);
    final d = (await tester.runAsync(() => add(file('s.pdf', base64Decode(lockedPdf)))))!;
    await show(tester, ViewerScreen(path: vault.absPath(d), title: d.name));
    expect(find.textContaining('PdfViewerParams', findRichText: true), findsNothing);
    expect(find.text('Open with…'), findsOneWidget);
  });

  testWidgets('what the viewer says about a missing PDF', (tester) async {
    await tester.runAsync(pdfrxFlutterInitialize);
    await show(tester, ViewerScreen(path: p.join(tmp.path, 'gone.pdf'), title: 'Gone'));
    expect(find.textContaining('missing', findRichText: true), findsOneWidget);
  });

  testWidgets('what the viewer says about a missing photo', (tester) async {
    await show(tester, ViewerScreen(path: p.join(tmp.path, 'gone.jpg'), title: 'Gone'));
    tester.takeException();
    expect(find.textContaining('missing'), findsOneWidget);
  });

  testWidgets('a HEIC photo opens in the viewer like on the document page', (tester) async {
    await show(tester, ViewerScreen(path: file('IMG_1.heic', [1]).path, title: 'Visa'));
    tester.takeException();
    expect(find.text('No preview for this file type'), findsNothing);
  });

  testWidgets('"Open with…" says when no app can open the file', (tester) async {
    vault = DocumentProvider(files: NoApps())
      ..data = vault.data
      ..root = vault.root
      ..ready = true;
    await show(tester, ViewerScreen(path: file('letter.docx', [1]).path, title: 'Letter'));
    await tester.tap(find.text('Open with…'));
    await load(tester);
    expect(find.byType(SnackBar), findsOneWidget);
  });
}
