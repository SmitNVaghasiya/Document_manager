import 'dart:io';

import 'package:document_manager/main.dart';
import 'package:document_manager/models/document.dart';
import 'package:document_manager/providers/document_provider.dart';
import 'package:document_manager/screens/shell.dart';
import 'package:document_manager/utils/theme.dart';
import 'package:document_manager/widgets/document_tile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Contrast of the colour tokens, the theme choice, and the small pictures in rows.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  double contrast(Color a, Color b) {
    final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
    return x > y ? x / y : y / x;
  }

  for (final (theme, c) in [('light', AppColors.light), ('dark', AppColors.dark)]) {
    test('every text colour can be read on its background ($theme)', () {
      final pairs = <(String, Color, Color)>[
        for (final (on, bg) in [('bg', c.bg), ('surface', c.surface), ('line', c.line)]) ...[
          ('ink on $on', c.ink, bg),
          ('muted on $on', c.muted, bg),
          ('muted2 on $on', c.muted2, bg),
        ],
        ('ink on segment', c.ink, c.segment),
        ('onInk on ink', c.onInk, c.ink),
        ('onInkMuted on ink', c.onInkMuted, c.ink),
        ('accent on bg', c.accent, c.bg),
        ('accent on surface', c.accent, c.surface),
        ('accent on warnBg', c.accent, c.warnBg),
        ('ink on warnBg', c.ink, c.warnBg),
        ('muted on warnBg', c.muted, c.warnBg),
        ('danger on bg', c.danger, c.bg),
        ('danger on surface', c.danger, c.surface),
        ('danger on dangerBg', c.danger, c.dangerBg),
        ('ok on okBg', c.ok, c.okBg),
        ('onStrong on strong', c.onStrong, c.strong),
        ('onStrongMuted on strong', c.onStrongMuted, c.strong),
        ('strongAction on strong', c.strongAction, c.strong),
        ('onPaper on paper', c.onPaper, c.paper),
        for (final (i, (bg, fg)) in c.avatars.indexed) ('avatar $i', fg, bg),
        for (final e in c.categories.entries) ('category ${e.key}', e.value.$2, e.value.$1),
        ('other category', c.otherCategory.$2, c.otherCategory.$1),
      ];
      final poor = [
        for (final (name, fg, bg) in pairs)
          if (contrast(fg, bg) < 4.5) '$name ${contrast(fg, bg).toStringAsFixed(2)}',
      ];
      expect(poor, isEmpty);
    });
  }

  late Directory tmp;
  late DocumentProvider vault;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tmp = await Directory.systemTemp.createTemp('docvault_looks');
    vault = DocumentProvider();
    await vault.createVault(p.join(tmp.path, 'DocVault'), 'Asha');
    vault.ready = true; // init() normally sets this at app start
    shellTab.value = Tabs.home;
  });

  tearDown(() => tmp.delete(recursive: true));

  Future<Doc> photo(String name, String profileId) async {
    final f = File(p.join(tmp.path, 'in', '$name.jpg'))..createSync(recursive: true);
    f.writeAsBytesSync(img.encodeJpg(img.Image(width: 400, height: 300)));
    return (await vault.addDocuments(
      picked: [XFile(f.path)],
      combine: false,
      name: name,
      category: 'ID',
      profileId: profileId,
    )).single;
  }

  List<String> filesInVault() =>
      [for (final e in Directory(vault.root!).listSync(recursive: true)) e.path]..sort();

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

  Finder pictureOf(String name) => find.descendant(
    of: find.ancestor(of: find.text(name), matching: find.byType(DocRow)),
    matching: find.byType(Image),
  );

  testWidgets('photos get a small picture, a locked person never does, and the vault gets no new files', (tester) async {
    late List<String> before;
    await tester.runAsync(() async {
      final ravi = vault.newProfile()
        ..name = 'Ravi'
        ..locked = true;
      await vault.saveProfile(ravi);
      await photo('Mine', vault.me.id);
      await photo('Private', ravi.id);
      before = filesInVault();
    });
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Library'));
    await settle(tester);

    expect(pictureOf('Mine'), findsOneWidget);
    expect(find.text('Private'), findsNothing); // still locked
    expect(filesInVault(), before);
  });

  testWidgets('a locked person who was unlocked still gets the icon, not the picture', (tester) async {
    final doc = (await tester.runAsync(() async {
      final ravi = vault.newProfile()..name = 'Ravi';
      await vault.saveProfile(ravi);
      final d = await photo('Private', ravi.id);
      ravi.locked = true;
      return d;
    }))!;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: vault,
        child: MaterialApp(theme: AppTheme.light, home: Scaffold(body: DocRow(doc: doc))),
      ),
    );
    expect(find.byType(DocIcon), findsOneWidget);
    expect(pictureOf('Private'), findsNothing);
  });

  testWidgets('the theme follows the choice in More and remembers it', (tester) async {
    await pumpApp(tester);
    Brightness shown() => Theme.of(tester.element(find.byType(Shell))).brightness;
    expect(shown(), Brightness.light); // System, and the test phone is light

    await tester.tap(find.byTooltip('More'));
    await settle(tester);
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -600)); // to the bottom of More
    await settle(tester);
    await tester.tap(find.text('Dark'));
    await settle(tester);
    expect(shown(), Brightness.dark);
    expect((await SharedPreferences.getInstance()).getString('theme_mode'), 'dark');
  });
}
