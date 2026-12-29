import 'dart:convert';
import 'dart:io';

import 'package:document_manager/main.dart';
import 'package:document_manager/models/document.dart';
import 'package:document_manager/models/profile.dart';
import 'package:document_manager/providers/document_provider.dart';
import 'package:document_manager/screens/shell.dart';
import 'package:document_manager/services/auth_service.dart';
import 'package:document_manager/services/file_service.dart';
import 'package:document_manager/services/notification_service.dart';
import 'package:document_manager/utils/constants.dart';
import 'package:document_manager/widgets/document_tile.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:pdfrx/pdfrx.dart' show PdfDocument;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What a family does with the app, from the first tap to the file on disk: the real screens, provider and folder.
/// Only the phone's own windows are replaced (pickers, camera, share, save dialog, fingerprint, notifications).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  WidgetController.hitTestWarningShouldBeFatal = true; // a tap that misses its button is a failure
  late Directory tmp;
  late String phone; // where this phone keeps app files
  late _Files files;
  late _Auth auth;
  late _Reminders reminders;
  late DocumentProvider vault;

  setUpAll(() async {
    final loader = FontLoader('PlusJakartaSans');
    for (final w in [400, 500, 600, 700]) {
      loader.addFont(rootBundle.load('assets/fonts/PlusJakartaSans-$w.ttf'));
    }
    await loader.load();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tmp = await Directory.systemTemp.createTemp('docvault_flows');
    phone = p.join(tmp.path, 'phone');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => p.join(phone, call.method == 'getTemporaryDirectory' ? 'cache' : 'files'),
    );
    files = _Files(Directory(p.join(tmp.path, 'saved'))..createSync());
    auth = _Auth();
    reminders = _Reminders();
  });

  tearDown(() => tmp.delete(recursive: true));

  // ---------------------------------------------------------------- the person

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  /// Lets real file work go on until [done].
  Future<void> until(WidgetTester tester, bool Function() done, String what) async {
    final waited = Stopwatch()..start();
    while (!done()) {
      if (waited.elapsed > const Duration(seconds: 20)) fail('Waited in vain for $what');
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1)));
      await tester.pump(const Duration(milliseconds: 10));
    }
    await settle(tester);
  }

  Future<void> see(WidgetTester tester, String text) =>
      until(tester, () => find.text(text).hitTestable().evaluate().isNotEmpty, '"$text"');

  /// Taps a label (or a finder), swiping up first when it is further down the page.
  Future<void> tap(WidgetTester tester, Object what) async {
    final it = (what is Finder ? what : find.text('$what')).hitTestable();
    for (var i = 0; it.evaluate().isEmpty && i < 5; i++) {
      await tester.dragFrom(const Offset(195, 640), const Offset(0, -250));
      await settle(tester);
    }
    await tester.tap(it);
    await settle(tester);
  }

  Future<void> toTop(WidgetTester tester) async {
    await tester.dragFrom(const Offset(195, 400), const Offset(0, 400));
    await settle(tester);
  }

  Future<void> tapIcon(WidgetTester tester, String tooltip) => tap(tester, find.byTooltip(tooltip));

  Future<void> back(WidgetTester tester) => tapIcon(tester, 'Back');

  /// Types into the field that shows [hint] while it is empty.
  Future<void> type(WidgetTester tester, String hint, String text) async {
    await tester.enterText(
      find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == hint).hitTestable(),
      text,
    );
    await settle(tester);
  }

  Future<void> leaveAndReturn(WidgetTester tester) async {
    const away = [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused];
    for (final s in [...away, AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await settle(tester);
  }

  // ---------------------------------------------------------------- the phone

  /// Starts the app as main() does: a new provider that reads what this phone has saved.
  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const SizedBox());
    shellTab.value = Tabs.home;
    vault = DocumentProvider(files: files, auth: auth, notifications: reminders);
    await tester.runAsync(() async {
      await vault.init();
      await files.cleared;
    });
    await tester.pumpWidget(ChangeNotifierProvider.value(value: vault, child: const DocVaultApp()));
    await settle(tester);
  }

  /// A phone that already has Asha's vault, filled by [fill], with the app just opened.
  Future<void> openWith(WidgetTester tester, [Future<void> Function()? fill]) async {
    vault = DocumentProvider(files: files, auth: auth, notifications: reminders);
    await tester.runAsync(() async {
      await vault.createVault(p.join(phone, 'files', 'DocVault'), 'Asha');
      await fill?.call();
      await vault.save();
    });
    await open(tester);
  }

  /// A made-up photo. [height] tells one from another, also as a page in a PDF (the width is always 100).
  XFile photo(String name, int height) {
    final f = File(p.join(tmp.path, 'camera', '$name.jpg'))..createSync(recursive: true);
    f.writeAsBytesSync(img.encodeJpg(img.Image(width: 100, height: height)));
    return XFile(f.path);
  }

  Future<Doc> add(String name, {int height = 120, Profile? of, String? groupId, int? days}) async =>
      (await vault.addDocuments(
        picked: [photo(name, height)],
        combine: false,
        name: name,
        category: 'ID',
        profileId: (of ?? vault.me).id,
        groupId: groupId,
        expiry: days == null ? null : DateUtils.addDaysToDate(DateTime.now(), days),
      )).single;

  Future<Profile> person(String name) async {
    final pr = vault.newProfile()..name = name;
    await vault.saveProfile(pr);
    return pr;
  }

  // ---------------------------------------------------------------- the disk

  Map<String, dynamic> index() =>
      jsonDecode(File(p.join(vault.root!, 'docvault.json')).readAsStringSync()) as Map<String, dynamic>;

  Map<String, dynamic> saved(String name) => (index()['documents'] as List).cast<Map<String, dynamic>>().singleWhere(
    (d) => d['name'] == name,
    orElse: () => fail('$name is not in docvault.json'),
  );

  /// Every document file in the vault folder at [root], by its place in it.
  Map<String, List<int>> onDisk([String? root]) => {
    for (final f in Directory(root ?? vault.root!).listSync(recursive: true).whereType<File>())
      if (!p.basename(f.path).startsWith('docvault.json'))
        p.posix.joinAll(p.split(p.relative(f.path, from: root ?? vault.root))): f.readAsBytesSync(),
  };

  List<int> bytes(XFile f) => File(f.path).readAsBytesSync();

  /// The heights of the pages of a PDF, for a width of 100.
  Future<List<int>> pages(WidgetTester tester, String path) async => (await tester.runAsync(() async {
    final pdf = await PdfDocument.openFile(path);
    final heights = [for (final page in pdf.pages) (page.height / page.width * 100).round()];
    await pdf.dispose();
    return heights;
  }))!;

  // ---------------------------------------------------------------- adding

  testWidgets('first start: a name makes the vault, and the next start opens it', (tester) async {
    await open(tester);
    await tap(tester, 'Create my vault');
    expect(find.text('Tell us your name first'), findsOneWidget);
    expect(vault.hasVault, isFalse);

    await type(tester, 'e.g. Smit', 'Asha');
    await tap(tester, 'Create my vault');
    await see(tester, 'Hello, Asha');
    expect(find.text('Getting started'), findsOneWidget);
    expect(vault.root, p.join(phone, 'files', 'DocVault'));
    final me = (index()['profiles'] as List).single as Map;
    expect((me['name'], me['isMe']), ('Asha', true));

    await open(tester);
    expect(find.text('Hello, Asha'), findsOneWidget);
    expect(find.text('Create my vault'), findsNothing);
  });

  testWidgets('a chosen file is saved under the name and category given, and the original stays', (tester) async {
    await openWith(tester);
    final scan = photo('IMG_2041', 130);
    files.next = [scan];
    await tapIcon(tester, 'Add document');
    await tap(tester, 'Choose file');
    expect(find.text('IMG_2041.jpg'), findsOneWidget);
    await type(tester, 'e.g. Passport', 'Passport');
    await tap(tester, 'ID');
    await tap(tester, 'Save document');
    await see(tester, 'Saved to your vault');

    expect(find.widgetWithText(DocRow, 'Passport'), findsOneWidget); // Recent on Home
    expect(onDisk(), {'Asha/ID/Passport.jpg': bytes(scan)});
    expect(saved('Passport'), containsPair('path', 'Asha/ID/Passport.jpg'));
    expect(saved('Passport'), containsPair('category', 'ID'));
    expect(File(scan.path).existsSync(), isTrue);
  });

  testWidgets('three photos from the camera become one PDF with the pages in order', (tester) async {
    await openWith(tester);
    files.next = [photo('1', 110), photo('2', 150), photo('3', 130)];
    await tapIcon(tester, 'Add document');
    await tap(tester, 'Take photo');
    expect(find.text('1 photo captured'), findsOneWidget);
    await tap(tester, 'Add page');
    await tap(tester, 'Add page');
    expect(find.text('3 photos captured'), findsOneWidget);
    expect(find.text('Will be saved as one PDF'), findsOneWidget);
    await tap(tester, 'Save document');
    expect(find.text('Give the document a name'), findsOneWidget);
    await type(tester, 'e.g. Passport', 'Rent agreement');
    await tap(tester, 'Save document');
    await see(tester, 'Saved to your vault');

    expect(onDisk().keys, ['Asha/Other/Rent agreement.pdf']);
    expect(saved('Rent agreement'), containsPair('pages', 3));
    expect(await pages(tester, p.join(vault.root!, 'Asha/Other/Rent agreement.pdf')), [110, 150, 130]);
  });

  testWidgets('several chosen files become separate documents', (tester) async {
    await openWith(tester);
    final (a, b, c) = (photo('Sem 1', 110), photo('Sem 2', 120), photo('Sem 3', 130));
    files.next = [a, b, c];
    await tapIcon(tester, 'Add document');
    await tap(tester, 'Choose file');
    expect(find.text('3 files selected'), findsOneWidget);
    expect(find.text('Each file becomes its own document'), findsOneWidget);
    await tap(tester, 'Education');
    await tap(tester, 'Save 3 documents');
    await see(tester, '3 documents saved');

    await tapIcon(tester, 'Library');
    expect(find.text('Documents · 3'), findsOneWidget);
    expect(onDisk(), {
      'Asha/Education/Sem 1.jpg': bytes(a),
      'Asha/Education/Sem 2.jpg': bytes(b),
      'Asha/Education/Sem 3.jpg': bytes(c),
    });
  });

  // ---------------------------------------------------------------- finding and changing

  testWidgets('edited details move the file to the right person, category and name', (tester) async {
    await openWith(tester, () async {
      await person('Mom');
      await add('Scan');
    });
    final before = onDisk()['Asha/ID/Scan.jpg'];
    await tap(tester, 'Scan');
    await tap(tester, 'Edit details');
    await type(tester, 'e.g. Passport', 'Blood report');
    await tap(tester, 'Medical');
    await tap(tester, find.text('Me').last);
    await tap(tester, 'Mom');
    await tap(tester, 'Save changes');
    await see(tester, 'Details saved');

    await toTop(tester);
    expect(find.text('Blood report').hitTestable(), findsOneWidget);
    expect(find.text('Mom').hitTestable(), findsOneWidget);
    expect(onDisk(), {'Mom/Medical/Blood report.jpg': before});
    expect(saved('Blood report'), containsPair('path', 'Mom/Medical/Blood report.jpg'));
    expect(Directory(p.join(vault.root!, 'Asha')).existsSync(), isFalse);
  });

  testWidgets('a search finds the document and opens that file', (tester) async {
    await openWith(tester, () async {
      await add('Car insurance');
      await add('Passport');
    });
    await tester.tap(find.byType(SearchBar));
    await settle(tester);
    await tester.enterText(find.byType(TextField).hitTestable(), 'insur');
    await settle(tester);
    expect(find.text('Passport').hitTestable(), findsNothing);
    await tap(tester, 'Car insurance');
    await tap(tester, 'Open document');

    expect(find.widgetWithText(AppBar, 'Car insurance'), findsOneWidget);
    final picture = find.descendant(of: find.byType(InteractiveViewer), matching: find.byType(Image));
    final shown = tester.widget<Image>(picture);
    expect((shown.image as FileImage).file.path, p.join(vault.root!, 'Asha/ID/Car insurance.jpg'));
  });

  testWidgets('a screen reader finds the search bar and can open it', (tester) async {
    await openWith(tester, () => add('Passport'));
    final bar = find.semantics.byLabel('Search documents');
    expect(bar, findsOne);
    tester.semantics.tap(bar);
    await settle(tester);
    expect(find.byType(DocRow).hitTestable(), findsNothing); // the search page, still empty
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('back from a document found by search does not open the keyboard over the bottom bar', (tester) async {
    await openWith(tester, () => add('Passport'));
    await tester.tap(find.byType(SearchBar));
    await settle(tester);
    await tester.enterText(find.byType(TextField).hitTestable(), 'pass');
    await settle(tester);
    expect(tester.testTextInput.isVisible, isTrue);
    await tap(tester, 'Passport');
    expect(find.text('Open document').hitTestable(), findsOneWidget);
    await back(tester);

    expect(find.text('Recent').hitTestable(), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('an expiry date puts the document in Reminders', (tester) async {
    await openWith(tester, () => add('Passport'));
    final expiry = DateUtils.addDaysToDate(DateTime.now(), 10);
    await tap(tester, 'Passport');
    await tap(tester, 'Edit details');
    await tap(tester, find.text('Expiry date').last);
    await tapIcon(tester, 'Switch to input');
    await tester.enterText(find.byType(TextField).last, '${expiry.month}/${expiry.day}/${expiry.year}');
    await tap(tester, 'OK');
    expect(find.text('${fmtDate(expiry)} · remind 1 month before'), findsOneWidget);
    await tap(tester, 'Save changes');
    await see(tester, 'Details saved');
    await toTop(tester);
    expect(find.text('Expires in 10 days').hitTestable(), findsOneWidget);
    await back(tester);

    await tapIcon(tester, 'Reminders');
    expect(find.text('Expiring soon').hitTestable(), findsOneWidget);
    expect(find.text('Me · ${fmtDate(expiry)}').hitTestable(), findsOneWidget);
    expect(find.text('days left').hitTestable(), findsOneWidget);
    expect(DateTime.parse(saved('Passport')['expiry'] as String), DateUtils.dateOnly(expiry));
    expect(reminders.set, {'Passport': DateUtils.dateOnly(expiry)});
  });

  testWidgets('after Replace the page shows the new copy, not the old one in History', (tester) async {
    await openWith(tester, () => add('Passport', height: 110));
    final renewed = photo('new passport', 150);
    files.next = [renewed];
    await tap(tester, 'Passport');
    await tap(tester, 'Replace');
    await tap(tester, 'Choose file');
    await tap(tester, 'Save renewed copy');
    await see(tester, 'Renewed copy saved. Old one moved to History.');

    expect(find.textContaining('In history since'), findsNothing);
    expect(find.text('Replace').hitTestable(), findsOneWidget);
    await tap(tester, 'Open document');
    final shown = tester.widget<Image>(find.descendant(of: find.byType(InteractiveViewer), matching: find.byType(Image)));
    expect((shown.image as FileImage).file.readAsBytesSync(), bytes(renewed));
  });

  testWidgets('a renewed copy moves the old one to History, and it can come back from there', (tester) async {
    await openWith(tester, () => add('Passport', height: 110, days: -3));
    final old = onDisk()['Asha/ID/Passport.jpg']!;
    final renewed = photo('new passport', 150);
    files.next = [renewed];
    await tapIcon(tester, 'Reminders');
    await tap(tester, 'Upload renewed copy');
    await tap(tester, 'Choose file');
    await tap(tester, 'Save renewed copy');
    await see(tester, 'Renewed copy saved. Old one moved to History.');
    expect(find.text('Expired'), findsNothing);
    expect(onDisk(), {'Asha/ID/Passport.jpg': bytes(renewed), 'Asha/ID/History/Passport.jpg': old});

    await tap(tester, 'History · 1');
    await tap(tester, find.widgetWithText(DocRow, 'Passport'));
    expect(find.text('In history since ${fmtDate(DateTime.now())}'), findsOneWidget);
    await tap(tester, 'Restore');
    await see(tester, 'Moved back to active documents');
    await back(tester);
    expect(find.text('No history yet').hitTestable(), findsOneWidget);

    // Both are kept: the old one under a free name next to the renewed one.
    expect(onDisk(), {'Asha/ID/Passport.jpg': bytes(renewed), 'Asha/ID/Passport (2).jpg': old});
    expect((index()['documents'] as List).map((d) => (d as Map)['archivedAt']), everyElement(isNull));
  });

  testWidgets('a group: made, filled, put in order and exported as one PDF', (tester) async {
    await openWith(tester);
    await tapIcon(tester, 'Library');
    await tapIcon(tester, 'New group');
    await type(tester, 'e.g. College results', 'Results');
    await tap(tester, 'Create group');
    await see(tester, 'No files yet');

    files.next = [photo('Sem 1', 110), photo('Sem 2', 120), photo('Sem 3', 130)];
    await tap(tester, 'Unlock');
    await tap(tester, 'Add files');
    await tap(tester, 'Choose file');
    await tap(tester, 'Save 3 documents');
    await see(tester, '3 documents saved');
    const folder = 'Asha/Education/Results';
    expect(onDisk().keys, unorderedEquals(['$folder/01 Sem 1.jpg', '$folder/02 Sem 2.jpg', '$folder/03 Sem 3.jpg']));

    final top = tester.getCenter(find.text('Sem 1'));
    final grip = find.byIcon(LucideIcons.gripVertical);
    final drag = await tester.startGesture(tester.getCenter(grip.at(2)));
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 4; i++) {
      await drag.moveBy(Offset(0, (top.dy - 30 - tester.getCenter(grip.at(0)).dy - 136) / 4));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await drag.up();
    final numbered = {
      'Sem 3': '$folder/01 Sem 3.jpg',
      'Sem 1': '$folder/02 Sem 1.jpg',
      'Sem 2': '$folder/03 Sem 2.jpg',
    };
    double y(String name) => tester.getCenter(find.text(name)).dy;
    bool renumbered() => numbered.entries.every((e) => saved(e.key)['path'] == e.value);
    await until(tester, () => renumbered() && y('Sem 3') < y('Sem 1') && y('Sem 1') < y('Sem 2'), 'the new order');
    expect(onDisk().keys, unorderedEquals(numbered.values));

    await tap(tester, 'Export PDF');
    await see(tester, 'One PDF with every page in order');
    await tap(tester, 'Save a copy');
    await see(tester, 'Saved');
    expect(await pages(tester, p.join(files.out.path, 'Results.pdf')), [130, 110, 120]);
  });

  testWidgets('a deleted document is gone for good when Undo is not used, or when the app is left', (tester) async {
    final ids = <String, String>{};
    await openWith(tester, () async {
      for (final name in ['Passport', 'Old bill', 'Ticket']) {
        ids[name] = (await add(name)).id;
      }
    });
    Future<void> gone(String name) => until(tester, () => !vault.isDeleting(ids[name]!), '$name to be deleted');
    Future<void> delete(String name) async {
      await tap(tester, name);
      await tap(tester, 'Delete');
      await tap(tester, find.widgetWithText(TextButton, 'Delete'));
      expect(find.text('$name deleted'), findsOneWidget);
      expect(find.widgetWithText(DocRow, name), findsNothing);
      expect(onDisk().keys, contains('Asha/ID/$name.jpg'));
    }

    await delete('Ticket');
    await until(tester, () => find.text('Undo').evaluate().isEmpty, 'the Undo message to go');
    await gone('Ticket');
    expect(onDisk().keys, unorderedEquals(['Asha/ID/Old bill.jpg', 'Asha/ID/Passport.jpg']));

    vault.undoWindow = const Duration(hours: 1); // so only leaving the app can finish this one
    await delete('Old bill');
    await leaveAndReturn(tester);
    await gone('Old bill');
    expect(onDisk().keys, ['Asha/ID/Passport.jpg']);
    expect((index()['documents'] as List).map((d) => (d as Map)['name']), ['Passport']);
  });

  // ---------------------------------------------------------------- family and locks

  testWidgets('a new family member gets their own documents and folder', (tester) async {
    await openWith(tester, () => add('Passport'));
    await tapIcon(tester, 'More');
    await tap(tester, 'Family');
    await tap(tester, find.widgetWithText(FilledButton, 'Add family member'));
    await type(tester, 'e.g. Mom', 'Mom');
    await tap(tester, 'Save profile');
    await see(tester, '0 documents');
    expect(find.text('Mom').hitTestable(), findsOneWidget);
    expect((index()['profiles'] as List).map((e) => (e as Map)['name']), ['Asha', 'Mom']);
    await back(tester);

    await tapIcon(tester, 'Home');
    await tap(tester, 'Everyone');
    await tap(tester, 'Mom');
    expect(find.text('Nothing here yet'), findsOneWidget);
    files.next = [photo('Pension card', 120)];
    await tapIcon(tester, 'Add document');
    await tap(tester, 'Choose file');
    await tap(tester, 'ID');
    await tap(tester, 'Save document');
    await see(tester, 'Saved to your vault');
    expect(find.widgetWithText(DocRow, 'Pension card'), findsOneWidget);
    expect(find.widgetWithText(DocRow, 'Passport'), findsNothing);
    expect(onDisk().keys, unorderedEquals(['Asha/ID/Passport.jpg', 'Mom/ID/Pension card.jpg']));
  });

  testWidgets('a locked person shows nothing until unlocked, and is locked again at the next start', (tester) async {
    await openWith(tester, () async {
      await add('Ration card');
      await add('Pension card', of: await person('Mom'), days: 5);
    });
    expect(find.text('Pension card'), findsWidgets);
    await tapIcon(tester, 'More');
    await tap(tester, 'Family');
    await tap(tester, 'Mom');
    await tap(tester, 'Lock this profile');
    await tap(tester, 'Save profile');
    await see(tester, 'Family');
    expect(((index()['profiles'] as List).last as Map)['locked'], isTrue);
    expect(auth.asked, ['Confirm to lock this profile']);
    expect(find.textContaining('Pension card'), findsNothing);
    await back(tester);

    for (final tab in ['Home', 'Library', 'Reminders']) {
      await tapIcon(tester, tab);
      expect(find.textContaining('ension card'), findsNothing, reason: tab);
    }

    await tapIcon(tester, 'Home');
    await tap(tester, 'Everyone');
    expect(find.text('Locked'), findsOneWidget);
    auth.ok = false;
    await tap(tester, 'Mom');
    expect(find.text('Viewing documents for'), findsOneWidget);
    expect(find.text('Pension card'), findsNothing);
    auth.ok = true;
    await tap(tester, 'Mom');
    expect(find.widgetWithText(DocRow, 'Pension card').hitTestable(), findsOneWidget);
    expect(auth.asked.last, "Unlock Mom's documents");

    await open(tester);
    expect(find.text('Ration card'), findsOneWidget);
    expect(find.textContaining('ension card'), findsNothing);
  });

  testWidgets('app lock asks at the next start, and a short trip out of the app does not lock it', (tester) async {
    await openWith(tester, () => add('Passport'));
    await tapIcon(tester, 'More');
    await tap(tester, 'App lock');
    expect(auth.asked, ['Confirm to turn on app lock']);

    auth
      ..ok = false
      ..asked.clear();
    await open(tester);
    expect(auth.asked, ['Unlock DocVault']);
    expect(find.text('DocVault is locked'), findsOneWidget);
    expect(find.text('Passport').hitTestable(), findsNothing);
    await tap(tester, 'Unlock');
    expect(find.text('DocVault is locked'), findsOneWidget);

    auth.ok = true;
    await tap(tester, 'Unlock');
    expect(find.text('DocVault is locked'), findsNothing);
    expect(find.text('Passport').hitTestable(), findsOneWidget);
    await leaveAndReturn(tester); // to the camera or a picker and back
    expect(find.text('DocVault is locked'), findsNothing);
  });

  testWidgets('behind the lock screen Back closes no page and nothing can be typed', (tester) async {
    await openWith(tester, () async {
      await add('Passport');
      await vault.setAppLock(true);
    });
    await tester.tap(find.byType(SearchBar));
    await settle(tester);
    await tester.enterText(find.byType(TextField).hitTestable(), 'pass');
    await settle(tester);
    vault.lockAfter = Duration.zero;
    auth.ok = false;
    await leaveAndReturn(tester);
    expect(find.text('DocVault is locked'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
    await tester.binding.handlePopRoute();
    await settle(tester);

    auth.ok = true;
    await tap(tester, 'Unlock');
    expect(find.text('pass').hitTestable(), findsOneWidget); // still on the search page
    expect(find.widgetWithText(DocRow, 'Passport').hitTestable(), findsOneWidget);
  });

  testWidgets('away for longer than the time allowed closes the app lock and every unlocked person', (tester) async {
    await openWith(tester, () async {
      await add('Pension card', of: await person('Mom'));
      vault.profiles.last.locked = true;
      await vault.setAppLock(true);
    });
    expect(vault.lockAfter, const Duration(seconds: 30));
    await tap(tester, 'Everyone');
    await tap(tester, 'Mom');
    await tap(tester, 'Pension card'); // a page left open

    vault.lockAfter = Duration.zero;
    auth.ok = false;
    await leaveAndReturn(tester);
    expect(find.text('DocVault is locked'), findsOneWidget);
    auth.ok = true;
    await tap(tester, 'Unlock');
    expect(find.text('Mom is locked'), findsOneWidget);
    expect(find.text('Pension card').hitTestable(), findsNothing);
  });

  testWidgets('a dragged file stays where it was dropped', (tester) async {
    await openWith(tester, () async {
      final g = await vault.createGroup('Results', 'Education', vault.me.id);
      for (final n in ['Sem 1', 'Sem 2', 'Sem 3']) {
        await add(n, groupId: g.id);
      }
    });
    await tapIcon(tester, 'Library');
    await tap(tester, 'Groups · 1');
    await tap(tester, 'Results');
    await tap(tester, 'Unlock');
    double y(String name) => tester.getCenter(find.text(name)).dy;
    final grip = find.byIcon(LucideIcons.gripVertical);
    final drag = await tester.startGesture(tester.getCenter(grip.at(2)));
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 4; i++) {
      await drag.moveBy(const Offset(0, -45));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await drag.up();
    await settle(tester); // the phone is still renaming the files
    expect(vault.docsInGroup(vault.groups.single.id).map((d) => d.name), ['Sem 3', 'Sem 1', 'Sem 2']);
    expect(y('Sem 3') < y('Sem 1'), isTrue, reason: 'the rows jumped back to the old order');
  });

  testWidgets('locking the person being viewed does not say their documents are gone', (tester) async {
    await openWith(tester, () async => add('Pension card', of: await person('Mom')));
    await tap(tester, 'Everyone');
    await tap(tester, 'Mom');
    await tapIcon(tester, 'More');
    await tap(tester, 'Family');
    await tap(tester, 'Mom');
    await tap(tester, 'Lock this profile');
    await tap(tester, 'Save profile');
    await see(tester, 'Family');
    await back(tester);
    await tapIcon(tester, 'Home');
    expect(find.text('Nothing here yet').hitTestable(), findsNothing);
  });

  testWidgets('a document just deleted is not in the backup', (tester) async {
    await openWith(tester, () async {
      await add('Passport');
      await add('Old bill');
    });
    await tap(tester, 'Old bill');
    await tap(tester, 'Delete');
    await tap(tester, find.widgetWithText(TextButton, 'Delete'));
    await tapIcon(tester, 'More');
    await tap(tester, 'Storage & folders');
    await tap(tester, 'Back up now');
    await see(tester, 'Backup saved');
    final out = p.join(tmp.path, 'unzipped');
    await tester.runAsync(() => files.unzip(files.out.listSync().single.path, out));
    expect(onDisk(p.join(out, 'DocVault')).keys, ['Asha/ID/Passport.jpg']);
  });

  testWidgets('pulling the page down reads the folder again, and taps wait until it has', (tester) async {
    await openWith(tester, () => add('Passport'));
    await tester.runAsync(() async {
      final laptop = DocumentProvider(files: files, auth: auth, notifications: reminders);
      await laptop.init();
      laptop.data.docs.single.name = 'Old passport';
      await laptop.save();
    });
    await tester.fling(find.text('Recent'), const Offset(0, 500), 1000);
    await see(tester, 'Old passport');
    expect(onDisk().keys, ['Asha/ID/Old passport.jpg']);

    final again = vault.reload();
    await tester.pump();
    await tester.tap(find.byTooltip('Add document'), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Save document'), findsNothing);
    await until(tester, () => !vault.reloading, 'the reload to end');
    await again;
    await tapIcon(tester, 'Add document');
    expect(find.text('Save document'), findsOneWidget);
  });

  testWidgets('a vault whose documents are all locked is not called empty', (tester) async {
    await openWith(tester, () async {
      await add('Passport');
      vault.me.locked = true;
    });
    expect(find.text('Your vault is empty'), findsNothing);
  });

  // ---------------------------------------------------------------- backup, moving, looks

  testWidgets('a backup zip opened on a new phone brings back every file and detail', (tester) async {
    await openWith(tester, () async {
      final mom = await person('Mom');
      final taxes = await vault.createGroup('Tax', 'Property', vault.me.id);
      await add('2025', height: 110, groupId: taxes.id);
      await add('2024', height: 120, groupId: taxes.id);
      await vault.reorderGroup(taxes.id, 1, 0);
      await vault.togglePin(taxes);
      await add('Pension card', height: 130, of: mom, days: 5);
      final old = await add('Licence', height: 140, days: -9);
      await vault.addDocuments(
        picked: [photo('new', 150)],
        combine: false,
        name: 'Licence',
        category: 'ID',
        profileId: vault.me.id,
        replacing: old,
      );
      mom.locked = true;
    });
    await tapIcon(tester, 'More');
    await tap(tester, 'Storage & folders');
    expect(find.text('No backup saved yet'), findsOneWidget);
    await tap(tester, 'Back up now');
    await see(tester, 'Backup saved');
    expect(find.text('Last backup ${fmtDate(DateTime.now())}'), findsOneWidget);
    final had = onDisk();
    final documents = index()['documents'];
    expect(had, hasLength(5));

    phone = p.join(tmp.path, 'new phone');
    SharedPreferences.setMockInitialValues({});
    files.next = [XFile(files.out.listSync().single.path)];
    await open(tester);
    await tap(tester, 'I have a vault from another phone');
    expect(find.text('No vault found yet'), findsOneWidget);
    await tap(tester, 'Import backup .zip');
    await see(tester, 'Vault found');
    expect(find.textContaining('2 profiles · 4 documents'), findsOneWidget);
    await tap(tester, 'Restore 4 documents');
    await see(tester, 'Hello, Asha');

    expect(p.isWithin(phone, vault.root!), isTrue);
    expect(onDisk(), had);
    expect(index()['documents'], documents);
    expect((index()['profiles'] as List).map((e) => (e as Map)['locked']), everyElement(isFalse));
    expect(reminders.set.keys, ['Pension card']);
    await tap(tester, 'Tax'); // still pinned on Home
    expect(tester.getCenter(find.text('2024')).dy, lessThan(tester.getCenter(find.text('2025')).dy));

    await open(tester);
    expect(find.text('Hello, Asha'), findsOneWidget);
    expect(vault.docCount(vault.me.id), 3);
  });

  testWidgets('changing the vault folder copies everything, and the app goes on from the new place', (tester) async {
    await openWith(tester, () => add('Passport'));
    final old = vault.root!;
    final had = onDisk();
    files.folder = p.join(tmp.path, 'card');
    await tapIcon(tester, 'More');
    await tap(tester, 'Storage & folders');
    await tap(tester, 'Change folder');
    await until(tester, () => find.textContaining('Vault copied.').evaluate().isNotEmpty, 'the copy');
    expect(vault.root, p.join(files.folder!, 'DocVault'));
    expect(find.text(vault.storage.displayPath(vault.root!)).hitTestable(), findsOneWidget);
    expect(onDisk(), had);

    await open(tester);
    expect(vault.root, p.join(files.folder!, 'DocVault'));
    files.next = [photo('Ticket', 130)];
    await tapIcon(tester, 'Add document');
    await tap(tester, 'Choose file');
    await tap(tester, 'Save document');
    await see(tester, 'Saved to your vault');
    expect(onDisk().keys, unorderedEquals(['Asha/ID/Passport.jpg', 'Asha/Other/Ticket.jpg']));
    expect(onDisk(old), had, reason: 'the old folder is left as it was');
  });

  testWidgets('dark mode is still on at the next start', (tester) async {
    await openWith(tester);
    await tapIcon(tester, 'More');
    await tap(tester, 'Dark');
    await open(tester);
    expect(Theme.of(tester.element(find.byType(Shell))).brightness, Brightness.dark);
  });
}

/// Pickers, camera, share and save dialog that answer at once. The PDF, zip and temp work is the real one.
class _Files extends FileService {
  _Files(this.out);

  /// Where "save a copy" puts things.
  final Directory out;

  /// What the picker gives, or the camera photo by photo.
  List<XFile> next = [];
  String? folder;
  Future<void>? cleared;

  @override
  bool get canUseCamera => true;

  @override
  Future<List<XFile>> pickFiles({bool imagesOnly = false, bool pdfOnly = false, bool zipOnly = false}) async => next;

  @override
  Future<XFile?> takePhoto() async => next.removeAt(0);

  @override
  Future<String?> pickFolder(String title) async => folder;

  @override
  Future<void> clearTemp() => cleared = super.clearTemp();

  @override
  Future<void> share(List<String> paths, {String? text}) async {}

  @override
  Future<bool> saveCopy(String path, {String? fileName}) async {
    await File(path).copy(p.join(out.path, fileName ?? p.basename(path)));
    return true;
  }
}

/// The fingerprint prompt: says yes or no, and remembers what it was asked.
class _Auth extends AuthService {
  bool ok = true;
  final asked = <String>[];

  @override
  Future<bool> get isSupported async => true;

  @override
  Future<bool> authenticate(String reason) async {
    asked.add(reason);
    return ok;
  }
}

/// Remembers which documents the last save asked reminders for.
class _Reminders extends NotificationService {
  Map<String, DateTime> set = {};

  @override
  Future<void> reschedule(List<Doc> docs, List<Profile> profiles) async => set = {
    for (final d in docs)
      if (d.expiry != null && d.remind && !d.isArchived) d.name: d.expiry!,
  };
}
