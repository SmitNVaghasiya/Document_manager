import 'dart:io';
import 'dart:math';

import 'package:document_manager/services/file_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

/// Real PDF engine (pdfrx/PDFium): photos -> PDF, merge, extract pages.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  final files = FileService();

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('docvault_pdf');
    // path_provider has no host implementation in tests; point it at tmp.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => tmp.path,
    );
  });
  tearDown(() => tmp.delete(recursive: true));

  String photo(String name, int w, int h) {
    final path = p.join(tmp.path, name);
    final im = img.Image(width: w, height: h)..clear(img.ColorRgb8(200, 30, 30));
    File(path).writeAsBytesSync(name.endsWith('.png') ? img.encodePng(im) : img.encodeJpg(im));
    return path;
  }

  test('photos to PDF, merge with a PDF, then extract pages', () async {
    final twoPhotos = await files.combineToPdf([
      photo('a.jpg', 300, 400),
      photo('b.png', 400, 300),
    ], p.join(tmp.path, 'photos.pdf'));
    expect(await files.pageCount(twoPhotos), 2);

    final merged = await files.combineToPdf([twoPhotos, photo('c.jpg', 200, 200)], p.join(tmp.path, 'merged.pdf'));
    expect(await files.pageCount(merged), 3);

    final picked = await files.extractPages(merged, [1, 3], p.join(tmp.path, 'picked.pdf'));
    expect(await files.pageCount(picked), 2);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('compress makes a smaller, resized JPEG copy', () async {
    // Camera-like noisy image (flat colours compress too well to be a fair test).
    final rnd = Random(1);
    final im = img.Image(width: 3000, height: 2000);
    for (final px in im) {
      px.setRgb(rnd.nextInt(256), rnd.nextInt(256), rnd.nextInt(256));
    }
    final big = p.join(tmp.path, 'big.jpg');
    File(big).writeAsBytesSync(img.encodeJpg(im, quality: 95));
    final small = await files.compressImage(big);
    expect(File(small).lengthSync(), lessThan(File(big).lengthSync()));
    expect(img.decodeJpg(File(small).readAsBytesSync())!.width, 1600);
  });
}
