import 'dart:io';
import 'dart:ui' as ui;

import 'package:document_manager/main.dart';
import 'package:document_manager/models/document.dart';
import 'package:document_manager/providers/document_provider.dart';
import 'package:document_manager/screens/document_view_screen.dart';
import 'package:document_manager/screens/shell.dart';
import 'package:document_manager/services/file_service.dart';
import 'package:document_manager/widgets/document_tile.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pictures of the main screens at phone size (1080x2400), with invented data, for review without a phone.
/// Not part of `flutter test` (no _test suffix): `flutter test test/screenshots.dart` writes build/screens/.
class _PhoneFiles extends FileService {
  @override
  bool get canUseCamera => true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late DocumentProvider family;
  late DocumentProvider starter;
  late Doc passport;
  final shots = Directory('build/screens');
  final boundary = GlobalKey();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    Future<void> font(String family, List<String> assets) async {
      final loader = FontLoader(family);
      for (final a in assets) {
        loader.addFont(rootBundle.load(a));
      }
      await loader.load();
    }

    await font('PlusJakartaSans', [
      for (final w in [400, 500, 600, 700]) 'assets/fonts/PlusJakartaSans-$w.ttf',
    ]);
    await font('packages/lucide_icons_flutter/Lucide', ['packages/lucide_icons_flutter/assets/lucide.ttf']);
    await font('MaterialIcons', ['fonts/MaterialIcons-Regular.otf']);
    if (shots.existsSync()) shots.deleteSync(recursive: true);
    shots.createSync(recursive: true);
    tmp = await Directory.systemTemp.createTemp('docvault_shots');

    // A made-up page, so previews have something to show. No real document.
    final page = img.Image(width: 600, height: 800)..clear(img.ColorRgb8(255, 255, 255));
    img.fillRect(page, x1: 60, y1: 60, x2: 220, y2: 240, color: img.ColorRgb8(220, 222, 224));
    for (var i = 0; i < 9; i++) {
      final y = i < 3 ? 70 + i * 48 : 300 + (i - 3) * 56;
      final x = i < 3 ? 260 : 60;
      img.fillRect(page, x1: x, y1: y, x2: i.isEven ? 540 : 460, y2: y + 18, color: img.ColorRgb8(205, 208, 211));
    }
    var pages = 0;
    // The same page with a different coloured block each time, so the small pictures can be told apart.
    XFile sample() {
      const blocks = [(96, 130, 200), (200, 110, 90), (90, 160, 110), (190, 150, 60), (130, 100, 180)];
      final (r, g, b) = blocks[pages % blocks.length];
      final copy = img.Image.from(page);
      img.fillRect(copy, x1: 60, y1: 60, x2: 540, y2: 250, color: img.ColorRgb8(r, g, b));
      final file = File(p.join(tmp.path, 'sample${pages++}.jpg'))..writeAsBytesSync(img.encodeJpg(copy));
      return XFile(file.path);
    }

    Future<DocumentProvider> newVault(String folder) async {
      final v = DocumentProvider(files: _PhoneFiles());
      await v.createVault(p.join(tmp.path, folder, 'DocVault'), 'Asha Rao');
      v.ready = true; // init() normally sets this at app start
      return v;
    }

    starter = await newVault('starter');
    family = await newVault('family');
    final me = family.me;
    final ravi = family.newProfile()
      ..name = 'Ravi'
      ..relation = 'Spouse'
      ..color = 1;
    final dad = family.newProfile()
      ..name = 'Dad'
      ..color = 2;
    final meera = family.newProfile()
      ..name = 'Meera'
      ..relation = 'Child'
      ..color = 3;
    for (final pr in [ravi, dad, meera]) {
      await family.saveProfile(pr);
    }

    Future<Doc> add(String name, String cat, String who, {int? days, String? group, Doc? replacing}) async =>
        (await family.addDocuments(
          picked: [sample()],
          combine: false,
          name: name,
          category: cat,
          profileId: who,
          groupId: group,
          expiry: days == null ? null : DateTime.now().add(Duration(days: days)),
          replacing: replacing,
        )).single;

    final results = await family.createGroup('College results', 'Education', me.id);
    for (var s = 1; s <= 4; s++) {
      await add('Semester $s result', 'Education', me.id, group: results.id);
    }
    await family.togglePin(results);
    await family.togglePin(await add('National ID card', 'ID', me.id));
    passport = await add('Passport', 'ID', ravi.id, days: 18);
    await add('Car insurance', 'Vehicle', dad.id, days: -22);
    await add('Health insurance card', 'Medical', me.id, days: 27);
    final oldLicence = await add('Driving licence (old)', 'ID', me.id, days: 400);
    await add('Driving licence', 'ID', me.id, days: 3650, replacing: oldLicence);
    await add('House tax receipt', 'Property', dad.id);
    await add('Blood test report', 'Medical', dad.id);
    await add('Class 10 marksheet', 'Education', meera.id);
  });

  tearDownAll(() => tmp.delete(recursive: true));

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  /// One picture session: app on a 360x800 dp phone, overflow errors listed instead of failing the run.
  void picture(String name, DocumentProvider Function() vault, Future<void> Function(WidgetTester) steps,
      {double textScale = 1, bool dark = false}) {
    testWidgets(name, (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = dark ? Brightness.dark : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final report = FlutterError.onError;
      final overflows = <String>{};
      FlutterError.onError = (d) {
        final text = d.exceptionAsString();
        if (!text.contains('overflowed')) return report?.call(d);
        final where = d.informationCollector?.call().map((e) => e.toString()).join(' ') ?? '';
        final at = RegExp(r'lib/[\w/]+\.dart:\d+').firstMatch(where)?.group(0) ?? '?';
        overflows.add('$text at $at');
      };
      debugDisableShadows = false;
      try {
        shellTab.value = Tabs.home;
        final shown = vault();
        // Load the small row pictures first: a widget test does not read files while it draws.
        if (shown.hasVault) {
          await tester.pumpWidget(const SizedBox());
          await tester.runAsync(() async {
            for (final d in shown.data.docs.where((d) => d.isImage)) {
              await precacheImage(
                thumbnail(File(shown.absPath(d)), d.id, 132),
                tester.element(find.byType(SizedBox)),
              );
            }
          });
        }
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: ChangeNotifierProvider.value(value: shown, child: const DocVaultApp()),
          ),
        );
        await settle(tester);
        await steps(tester);
        await settle(tester);
        await tester.runAsync(() async {
          final ro = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await ro.toImage(pixelRatio: 3);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File('${shots.path}/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      } finally {
        debugDisableShadows = true;
        FlutterError.onError = report;
        for (final o in overflows) {
          debugPrint('OVERFLOW $name: $o');
        }
      }
    });
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.tap(f.first);
    await settle(tester);
  }

  Future<void> push(WidgetTester tester, Widget page) async {
    tester.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute<void>(builder: (_) => page));
    await settle(tester);
  }

  Future<void> openPassport(WidgetTester tester) async {
    await tester.runAsync(
      () => precacheImage(
        ResizeImage(FileImage(File(family.absPath(passport))), width: 800),
        tester.element(find.byType(Navigator).first),
      ),
    );
    await push(tester, DocumentViewScreen(docId: passport.id));
  }

  Future<void> more(WidgetTester tester, String row) async {
    await tap(tester, find.byTooltip('More'));
    await tap(tester, find.text(row));
  }

  for (final dark in [false, true]) {
    void shot(String name, DocumentProvider Function() vault, Future<void> Function(WidgetTester) steps,
            {double textScale = 1}) =>
        picture(dark ? 'dark_$name' : name, vault, steps, textScale: textScale, dark: dark);

    shot('01_welcome', () => DocumentProvider()..ready = true, (t) async {});
    shot('02_home_new', () => starter, (t) async {});
    shot('03_home', () => family, (t) async {});
    shot('04_switcher', () => family, (t) => tap(t, find.text('Everyone')));
    shot('05_library', () => family, (t) => tap(t, find.byTooltip('Library')));
    shot('06_group', () => family, (t) => tap(t, find.text('College results')));
    shot('07_document', () => family, openPassport);
    shot('08_upload', () => family, (t) => tap(t, find.byTooltip('Add document')));
    shot('09_reminders', () => family, (t) => tap(t, find.byTooltip('Reminders')));
    shot('10_more', () => family, (t) => tap(t, find.byTooltip('More')));
    shot('11_family', () => family, (t) => more(t, 'Family'));
    shot('12_storage', () => family, (t) => more(t, 'Storage & folders'));
    shot('13_restore', () => family, (t) => more(t, 'Restore on a new phone'));
    shot('14_delete', () => family, (t) async {
      await openPassport(t);
      await t.drag(find.text('Added'), const Offset(0, -500));
      await settle(t);
      await tap(t, find.text('Delete'));
    });
    shot('15_home_large_text', () => family, (t) async {}, textScale: 2);
    shot('16_document_large_text', () => family, openPassport, textScale: 2);
    shot('17_upload_large_text', () => family, (t) => tap(t, find.byTooltip('Add document')), textScale: 2);
    shot('18_more_large_text', () => family, (t) => tap(t, find.byTooltip('More')), textScale: 2);
    shot('19_locked', () => family..appLock = true, (t) async {});
    shot('20_upload_with_date', () => family..appLock = false, (t) async {
      await openPassport(t);
      await t.drag(find.text('Added'), const Offset(0, -500));
      await settle(t);
      await tap(t, find.text('Edit details'));
    });
    shot('21_getting_started_large_text', () => starter, (t) async {}, textScale: 2);
    shot('22_deleted_with_undo', () => family, (t) async {
      await openPassport(t);
      await t.drag(find.text('Added'), const Offset(0, -500));
      await settle(t);
      await tap(t, find.text('Delete'));
      await tap(t, find.widgetWithText(TextButton, 'Delete'));
      addTearDown(family.undoDelete);
    });
  }
}
