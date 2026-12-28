// Before-and-after timings of the speed fixes, both measured in one run: `flutter test test/bench.dart`.
// "before" repeats what the old code did. A CI machine is not a phone: compare the two, not the numbers alone.
import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:archive/archive_io.dart';
import 'package:document_manager/models/document.dart';
import 'package:document_manager/providers/document_provider.dart';
import 'package:document_manager/services/file_service.dart';
import 'package:document_manager/services/storage_service.dart';
import 'package:document_manager/utils/theme.dart';
import 'package:document_manager/widgets/document_tile.dart';
import 'package:document_manager/widgets/ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

void main() {
  testWidgets('library list with 1000 documents', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final docs = [
      for (var i = 0; i < 1000; i++)
        Doc(id: '$i', name: 'Document $i', category: 'ID', profileId: 'a', path: '$i.pdf', addedAt: DateTime(2026)),
    ];
    Future<void> measure(String label, List<Widget> Function(Iterable<Widget>) layout) async {
      await tester.pumpWidget(const SizedBox());
      final clock = Stopwatch()..start();
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => DocumentProvider(),
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(body: ListView(children: layout([for (final d in docs) DocRow(doc: d, subtitle: 'ID')]))),
          ),
        ),
      );
      clock.stop();
      final built = find.byType(DocRow, skipOffstage: false).evaluate().length;
      debugPrint('BENCH list $label: $built rows built, ${clock.elapsedMilliseconds} ms');
    }

    await measure('before', (rows) => [Gapped(rows.toList())]);
    await measure('after', spaced);
  });

  test('tidying empty folders after one rename, 1000 documents', () async {
    final tmp = await Directory.systemTemp.createTemp('docvault_bench');
    addTearDown(() => tmp.delete(recursive: true));
    for (var i = 0; i < 1000; i++) {
      File(p.join(tmp.path, 'Person ${i % 5}', 'Category ${i % 8}', 'Group ${i % 40}', '$i.pdf'))
        ..createSync(recursive: true)
        ..writeAsStringSync('x');
    }

    var clock = Stopwatch()..start();
    final dirs = await tmp.list(recursive: true).where((e) => e is Directory).cast<Directory>().toList();
    for (final d in dirs) {
      try {
        if (await d.list().isEmpty) await d.delete();
      } on FileSystemException {
        // As before.
      }
    }
    debugPrint('BENCH prune before: ${clock.elapsedMicroseconds} us');

    clock = Stopwatch()..start();
    await StorageService().pruneEmptyParents(tmp.path, 'Person 0/Category 0/Group 0/0.pdf');
    debugPrint('BENCH prune after: ${clock.elapsedMicroseconds} us');
  });

  test('longest freeze of the UI thread while zipping 40 MB', () async {
    final tmp = await Directory.systemTemp.createTemp('docvault_bench');
    addTearDown(() => tmp.delete(recursive: true));
    final random = Random(1);
    final files = <String, String>{};
    for (var i = 0; i < 8; i++) {
      final f = File(p.join(tmp.path, '$i.bin'))
        ..writeAsBytesSync(List.generate(5 * 1024 * 1024, (_) => random.nextInt(64)));
      files[f.path] = '$i.bin';
    }

    Future<void> measure(String label, Future<void> Function(String out) zip) async {
      final since = Stopwatch()..start();
      var longest = 0;
      void tick() {
        longest = max(longest, since.elapsedMilliseconds);
        since.reset();
      }

      final timer = Timer.periodic(const Duration(milliseconds: 4), (_) => tick());
      final total = Stopwatch()..start();
      await zip(p.join(tmp.path, '$label.zip'));
      tick();
      timer.cancel();
      debugPrint('BENCH zip $label: longest freeze $longest ms of ${total.elapsedMilliseconds} ms');
    }

    await measure('before', (out) async {
      final enc = ZipFileEncoder()..create(out);
      for (final e in files.entries) {
        await enc.addFile(File(e.key), e.value);
      }
      await enc.close();
    });
    await measure('after', (out) => FileService().zipFiles(files, out));
  });

  testWidgets('memory held by the pictures of 20 photos in a list', (tester) async {
    final tmp = await tester.runAsync(() => Directory.systemTemp.createTemp('docvault_bench'));
    addTearDown(() => tmp!.deleteSync(recursive: true));
    final jpg = img.encodeJpg(img.Image(width: 2400, height: 3200));
    final photos = [for (var i = 0; i < 20; i++) File(p.join(tmp!.path, '$i.jpg'))..writeAsBytesSync(jpg)];
    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));
    final cache = PaintingBinding.instance.imageCache;
    final limit = cache.maximumSizeBytes;
    cache.maximumSizeBytes = 1 << 30; // count everything, evict nothing
    addTearDown(() => cache.maximumSizeBytes = limit);

    Future<void> measure(String label, ImageProvider Function(int) provider) async {
      cache
        ..clear()
        ..clearLiveImages();
      final clock = Stopwatch()..start();
      await tester.runAsync(() async {
        for (var i = 0; i < photos.length; i++) {
          await precacheImage(provider(i), context);
        }
      });
      debugPrint('BENCH pictures $label: ${cache.currentSizeBytes ~/ 1024} KB decoded, ${clock.elapsedMilliseconds} ms');
    }

    await measure('full size', (i) => FileImage(photos[i]));
    await measure('row size', (i) => thumbnail(photos[i], '$i', 132)); // 44 dp on a 3x screen
  });
}
