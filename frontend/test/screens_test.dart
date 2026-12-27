import 'dart:io';
import 'dart:ui' as ui;

import 'package:document_manager/main.dart';
import 'package:document_manager/models/document.dart';
import 'package:document_manager/providers/document_provider.dart';
import 'package:document_manager/screens/document_view_screen.dart';
import 'package:document_manager/screens/shell.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Opens every screen with a realistic family vault, taps the main flows,
/// and writes screenshots to build/screens/ for a visual check.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late DocumentProvider vault;
  late Doc passport;
  final shots = Directory('build/screens');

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
    try {
      await font('MaterialIcons', ['fonts/MaterialIcons-Regular.otf']);
    } catch (_) {}
    shots.createSync(recursive: true);

    tmp = await Directory.systemTemp.createTemp('docvault_screens');
    vault = DocumentProvider();
    await vault.createVault(p.join(tmp.path, 'DocVault'), 'Smit Vaghasiya');
    vault.ready = true; // init() normally sets this at app start
    final me = vault.me;
    final mom = vault.newProfile()
      ..name = 'Mom'
      ..color = 1;
    final dad = vault.newProfile()
      ..name = 'Dad'
      ..color = 2;
    final bro = vault.newProfile()
      ..name = 'Brother'
      ..relation = 'Sibling'
      ..color = 3;
    for (final pr in [mom, dad, bro]) {
      await vault.saveProfile(pr);
    }

    var n = 0;
    Future<Doc> add(String name, String cat, String who, {int? days, String? group, Doc? replacing}) async {
      final f = File(p.join(tmp.path, 'src${n++}.txt'))..writeAsStringSync(name);
      final d = (await vault.addDocuments(
        picked: [XFile(f.path)],
        combine: false,
        name: name,
        category: cat,
        profileId: who,
        groupId: group,
        expiry: days == null ? null : DateTime.now().add(Duration(days: days)),
        replacing: replacing,
      )).single;
      return d;
    }

    final results = await vault.createGroup('College results', 'Education', me.id);
    for (var s = 1; s <= 5; s++) {
      await add('Semester $s result', 'Education', me.id, group: results.id);
    }
    await vault.togglePin(results);
    await vault.togglePin(await add('Aadhaar card', 'ID', me.id));
    passport = await add('Passport', 'ID', mom.id, days: 18);
    await add('Car insurance', 'Vehicle', dad.id, days: -22);
    await add('Health insurance card', 'Medical', me.id, days: 27);
    final oldDl = await add('Driving licence (2016)', 'ID', me.id, days: 400);
    await add('Driving licence', 'ID', me.id, days: 3650, replacing: oldDl);
    await add('House tax receipts', 'Property', dad.id);
    await add('Blood test report', 'Medical', dad.id);
    await add('Class 10 marksheet', 'Education', bro.id);
  });

  tearDownAll(() => tmp.delete(recursive: true));

  final boundary = GlobalKey();

  Future<void> pumpApp(WidgetTester tester, {DocumentProvider? provider}) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    shellTab.value = Tabs.home;
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: ChangeNotifierProvider.value(value: provider ?? vault, child: const DocVaultApp()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  Future<void> shot(WidgetTester tester, String name) async {
    await settle(tester);
    await tester.runAsync(() async {
      final ro = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await ro.toImage(pixelRatio: 2);
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      File('${shots.path}/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).first);
    await settle(tester);
  }

  testWidgets('home shows greeting, expiry banner, pinned and recent', (tester) async {
    await pumpApp(tester);
    expect(find.text('Hello, Smit Vaghasiya'), findsOneWidget);
    expect(find.text('Everyone'), findsOneWidget);
    expect(find.textContaining('need attention'), findsOneWidget);
    expect(find.text('Pinned'), findsOneWidget);
    expect(find.text('College results'), findsOneWidget);
    expect(find.text('Recent'), findsOneWidget);
    await shot(tester, '01_home');

    await tapText(tester, 'Everyone');
    expect(find.text('Viewing documents for'), findsOneWidget);
    expect(find.text('Brother'), findsOneWidget);
    await shot(tester, '02_switcher');
  });

  testWidgets('group detail is locked until Unlock', (tester) async {
    await pumpApp(tester);
    await tapText(tester, 'College results');
    expect(find.text('Files in order'), findsOneWidget);
    expect(find.text('Locked for editing'), findsOneWidget);
    expect(find.text('Unlock to add files'), findsOneWidget);
    expect(find.text('Semester 5 result'), findsOneWidget);
    await shot(tester, '03_group_locked');

    await tapText(tester, 'Unlock');
    expect(find.text('Add files'), findsOneWidget);
    expect(find.text('Rename group'), findsOneWidget);
    await shot(tester, '04_group_unlocked');
  });

  testWidgets('document view shows expiry and actions', (tester) async {
    await pumpApp(tester);
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .push(MaterialPageRoute<void>(builder: (_) => DocumentViewScreen(docId: passport.id)));
    await settle(tester);
    expect(find.text('Passport'), findsOneWidget);
    expect(find.text('Expires in 18 days'), findsOneWidget);
    for (final a in ['Download', 'Share', 'Rename', 'Replace', 'Open document']) {
      expect(find.text(a), findsOneWidget);
    }
    await shot(tester, '05_document');
  });

  testWidgets('upload sheet validates and selects category', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Add document'));
    await settle(tester);
    expect(find.text('Add document'), findsWidgets);
    expect(find.text('Choose file'), findsOneWidget);
    await tapText(tester, 'Medical');
    await shot(tester, '06_upload');
    await tapText(tester, 'Save document');
    expect(find.text('Take a photo or choose a file first'), findsOneWidget);
  });

  testWidgets('reminders lists expired, soon and history', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Reminders'));
    await settle(tester);
    expect(find.text('Expired'), findsWidgets);
    expect(find.text('Car insurance'), findsOneWidget);
    expect(find.text('Upload renewed copy'), findsOneWidget);
    expect(find.text('Expiring soon'), findsOneWidget);
    expect(find.text('Passport'), findsOneWidget);
    await shot(tester, '07_reminders');
    await tapText(tester, 'History · 1');
    expect(find.text('Driving licence (2016)'), findsOneWidget);
    await shot(tester, '08_history');
  });

  testWidgets('library documents and groups', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Library'));
    await settle(tester);
    expect(find.textContaining('Documents ·'), findsOneWidget);
    await shot(tester, '09_library');
    await tester.tap(find.textContaining('Groups ·'));
    await settle(tester);
    expect(find.text('College results'), findsOneWidget);
  });

  testWidgets('more, family, profile, storage, restore, tools', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip('More'));
    await settle(tester);
    expect(find.text('App lock'), findsOneWidget);
    await shot(tester, '10_more');

    Future<void> back() async {
      await tester.tap(find.byTooltip('Back').last);
      await settle(tester);
    }

    await tapText(tester, 'Family');
    expect(find.text('Mom'), findsOneWidget);
    await shot(tester, '11_family');
    await tapText(tester, 'Mom');
    expect(find.text('Edit profile'), findsOneWidget);
    expect(find.text('Lock this profile'), findsOneWidget);
    await shot(tester, '12_profile');
    await back();
    await back();

    await tapText(tester, 'Storage & folders');
    expect(find.text('How it is stored'), findsOneWidget);
    expect(find.text('docvault.json'), findsOneWidget);
    await shot(tester, '13_storage');
    await back();

    await tapText(tester, 'Restore on a new phone');
    expect(find.text('Restore your vault'), findsOneWidget);
    await shot(tester, '14_restore');
    await back();

    await tapText(tester, 'PDF tools');
    expect(find.text('Merge PDFs'), findsOneWidget);
    await shot(tester, '15_tools');
  });

  testWidgets('search finds documents across profiles', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byType(SearchBar));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'insur');
    await settle(tester);
    expect(find.text('Car insurance'), findsOneWidget);
    expect(find.text('Health insurance card'), findsOneWidget);
    await shot(tester, '16_search');
  });

  testWidgets('first run shows welcome', (tester) async {
    final fresh = DocumentProvider()..ready = true;
    await pumpApp(tester, provider: fresh);
    expect(find.text('Create my vault'), findsOneWidget);
    await shot(tester, '17_welcome');
  });

  testWidgets('app lock covers pushed pages too', (tester) async {
    vault.appLock = true;
    addTearDown(() => vault.appLock = false);
    await pumpApp(tester);
    expect(find.text('DocVault is locked'), findsOneWidget);
    await shot(tester, '18_locked');
  });
}
