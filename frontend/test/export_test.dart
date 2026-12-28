import 'dart:convert';
import 'dart:io';

import 'package:document_manager/models/document.dart';
import 'package:document_manager/providers/document_provider.dart';
import 'package:document_manager/screens/group_detail_screen.dart';
import 'package:document_manager/utils/constants.dart';
import 'package:document_manager/utils/theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Files, tools and search. Invented data. Runs on its own so nothing has started the PDF engine before.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late DocumentProvider vault;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tmp = await Directory.systemTemp.createTemp('docvault_area');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => tmp.path,
    );
    vault = DocumentProvider();
    await vault.createVault(p.join(tmp.path, 'DocVault'), 'Asha');
  });
  tearDown(() => tmp.delete(recursive: true));

  XFile file(String name, List<int> bytes) =>
      XFile((File(p.join(tmp.path, 'in', name))..createSync(recursive: true)..writeAsBytesSync(bytes)).path);

  List<int> jpg() => img.encodeJpg(img.Image(width: 40, height: 60));

  Future<Doc> add(XFile f, String name, {String category = 'ID', String? groupId, String? profileId}) async =>
      (await vault.addDocuments(
        picked: [f],
        combine: false,
        name: name,
        category: category,
        profileId: profileId ?? vault.me.id,
        groupId: groupId,
      )).single;

  /// A plain PDF written without the app or the PDF engine.
  List<int> plainPdf(int pages) {
    final kids = [for (var i = 0; i < pages; i++) '${i + 3} 0 R'].join(' ');
    final objs = [
      '<</Type/Catalog/Pages 2 0 R>>',
      '<</Type/Pages/Count $pages/Kids[$kids]>>',
      for (var i = 0; i < pages; i++) '<</Type/Page/Parent 2 0 R/MediaBox[0 0 100 100]>>',
    ];
    final b = StringBuffer('%PDF-1.4\n');
    final at = <int>[];
    for (final (i, o) in objs.indexed) {
      at.add(b.length);
      b.write('${i + 1} 0 obj\n$o\nendobj\n');
    }
    final x = b.length;
    b.write('xref\n0 ${objs.length + 1}\n0000000000 65535 f \n');
    for (final o in at) {
      b.write('${o.toString().padLeft(10, '0')} 00000 n \n');
    }
    b.write('trailer<</Size ${objs.length + 1}/Root 1 0 R>>\nstartxref\n$x\n%%EOF');
    return latin1.encode(b.toString());
  }

  // Must stay first: later tests start the engine.
  test('the first PDF added after a start has the right page count', () async {
    final d = await add(file('three.pdf', plainPdf(3)), 'Three');
    expect(d.pages, 3);
  });

  for (final name in ['Mom 😀', '😀']) {
    test('initials of "$name" are whole characters', () {
      final s = initials(name);
      expect(() => utf8.encode(s), returnsNormally);
      expect(s.runes.any((r) => r >= 0xD800 && r <= 0xDFFF), isFalse, reason: 'half an emoji: ${s.codeUnits}');
    });
  }

  test('search finds words in any field and any order', () async {
    final mom = vault.newProfile()..name = 'Mom';
    await vault.saveProfile(mom);
    await add(file('a.txt', [1]), 'Passport', profileId: mom.id);
    expect(vault.search('passport'), hasLength(1));
    expect(vault.search('mom'), hasLength(1));
    expect(vault.search('mom passport'), hasLength(1));
  });

  test('a photo that cannot be read is named, not left out in silence', () async {
    final g = await vault.createGroup('Trip', 'Travel', vault.me.id);
    await add(file('a.jpg', jpg()), 'Ticket', category: 'Travel', groupId: g.id);
    await add(file('b.heic', [0, 0, 0, 24, ...ascii.encode('ftypheic')]), 'Visa', category: 'Travel', groupId: g.id);
    await expectLater(
      vault.exportGroupPdf(g),
      throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('Visa'))),
    );
  });

  testWidgets('the group PDF names the files that are not in it', (tester) async {
    final g = (await tester.runAsync(() async {
      final g = await vault.createGroup('Trip', 'Travel', vault.me.id);
      await add(file('a.jpg', jpg()), 'Ticket', category: 'Travel', groupId: g.id);
      await add(file('b.docx', [1, 2, 3]), 'Visa letter', category: 'Travel', groupId: g.id);
      return g;
    }))!;
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: vault,
        child: MaterialApp(theme: AppTheme.light, home: GroupDetailScreen(groupId: g.id)),
      ),
    );
    await tester.tap(find.text('Export PDF'));
    for (var i = 0; i < 200 && find.text('Done').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(find.textContaining('Not in this PDF'), findsOneWidget);
    expect(find.textContaining(': Visa letter'), findsOneWidget);
  });

  testWidgets('a photo only the phone can read (HEIC) still becomes a PDF page', (tester) async {
    // WBMP stands in for HEIC: Flutter's own decoder reads it, the image package does not.
    final f = file('visa.heic', [0, 0, 16, 16, ...List.filled(32, 0x0F)]);
    final out = await tester.runAsync(() => vault.files.compressImage(f.path));
    expect(img.decodeJpg(File(out!).readAsBytesSync())!.width, 16);
  });

  test('a see-through PNG (a signature) stays readable as a PDF or small copy', () async {
    final im = img.Image(width: 100, height: 100, numChannels: 4)..clear(img.ColorRgba8(0, 0, 0, 0));
    img.fillRect(im, x1: 40, y1: 40, x2: 60, y2: 60, color: img.ColorRgba8(0, 0, 0, 255));
    final f = file('signature.png', img.encodePng(im));
    final out = img.decodeJpg(File(await vault.files.compressImage(f.path)).readAsBytesSync())!;
    expect(out.getPixel(5, 5).luminance - out.getPixel(50, 50).luminance, greaterThan(100));
  });


}
