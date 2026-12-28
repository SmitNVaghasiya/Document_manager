import 'dart:async';
import 'dart:io';

import 'package:document_manager/main.dart';
import 'package:document_manager/providers/document_provider.dart';
import 'package:document_manager/screens/shell.dart';
import 'package:document_manager/screens/upload_screen.dart';
import 'package:document_manager/services/auth_service.dart';
import 'package:document_manager/services/file_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
// ignore: depend_on_referenced_packages
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const continueLabel = 'Continue';
const discardLabel = 'Throw away';

/// image_picker as image_picker_android 0.8.13 behaves: a photo whose app was killed is handed over once, by
/// getLostData, and only some moments after the new start (Android scans the file first).
class FakeCamera extends ImagePickerPlatform {
  final shots = <XFile>[];
  XFile? lost;
  int emptyAnswers = 0;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) => shots.isEmpty ? Completer<XFile?>().future : Future.value(shots.removeAt(0));

  @override
  Future<LostDataResponse> getLostData() async {
    final f = lost;
    if (f == null || emptyAnswers-- > 0) return LostDataResponse.empty();
    lost = null;
    return LostDataResponse(file: f, files: [f], type: RetrieveType.image);
  }
}

class _Auth extends AuthService {
  bool ok = true;

  @override
  Future<bool> authenticate(String reason) async => ok;
}

class PhoneFiles extends FileService {
  @override
  bool get canUseCamera => true;
}

/// Android may close the app while the camera is open. Nothing already typed or photographed may go.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory cache;
  late FakeCamera camera;
  final auth = _Auth();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    cache = Directory.systemTemp.createTempSync('docvault_draft');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => cache.path,
    );
    ImagePickerPlatform.instance = camera = FakeCamera();
  });
  tearDown(() => cache.deleteSync(recursive: true));

  /// Photos lie straight in the app's cache folder, as "scaled_" + a random name.
  XFile photo(String name) {
    final f = File(p.join(cache.path, 'scaled_$name.jpg'))
      ..writeAsBytesSync(img.encodeJpg(img.Image(width: 8, height: 8)));
    return XFile(f.path);
  }

  Future<void> settle(WidgetTester tester, [int times = 8]) async {
    for (var i = 0; i < times; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// A new process: nothing survives but the preferences and the files.
  Future<DocumentProvider> start(WidgetTester tester, {bool firstRun = false}) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const SizedBox());
    final vault = DocumentProvider(files: PhoneFiles(), auth: auth);
    await tester.runAsync(() async {
      if (firstRun) await vault.createVault(p.join(cache.path, 'vault', 'DocVault'), 'Asha');
      await vault.init();
    });
    shellTab.value = Tabs.home;
    await tester.pumpWidget(ChangeNotifierProvider.value(value: vault, child: DocVaultApp(key: UniqueKey())));
    await settle(tester);
    return vault;
  }

  Finder nameField() => find.descendant(of: find.byType(UploadSheet), matching: find.byType(TextField));

  /// Two pages photographed, a name typed, and the app killed in the camera on the third page.
  Future<void> killedInCamera(WidgetTester tester) async {
    await start(tester, firstRun: true);
    camera.shots.addAll([photo('1'), photo('2')]);
    await tester.tap(find.byTooltip('Add document'));
    await settle(tester);
    await tester.enterText(nameField(), 'Rent agreement');
    await tester.tap(find.text('Take photo'));
    await settle(tester);
    await tester.tap(find.text('Add page'));
    await settle(tester);
    expect(find.text('2 photos captured'), findsOneWidget);
    await tester.tap(find.text('Add page'));
    await settle(tester);
  }

  for (final (moment, empty) in [('at once', 0), ('a moment after the start', 2)]) {
    testWidgets('killed in the camera: name, both pages and the last photo come back ($moment)', (tester) async {
      await killedInCamera(tester);
      camera
        ..lost = photo('3')
        ..emptyAnswers = empty;
      final vault = await start(tester);
      await settle(tester, 40);
      expect(find.text(continueLabel), findsOneWidget);
      await tester.tap(find.text(continueLabel));
      await settle(tester);
      expect(find.text('3 photos captured'), findsOneWidget);
      expect(tester.widget<TextField>(nameField()).controller!.text, 'Rent agreement');
      expect(vault.data.docs, isEmpty);
    });
  }

  testWidgets('killed in the camera before a photo was taken: the first two pages come back', (tester) async {
    await killedInCamera(tester);
    await start(tester);
    await settle(tester, 40);
    expect(find.text(continueLabel), findsOneWidget);
    await tester.tap(find.text(continueLabel));
    await settle(tester);
    expect(find.text('2 photos captured'), findsOneWidget);
  });

  testWidgets('thrown away means gone: not offered again and no photo left in the cache', (tester) async {
    await killedInCamera(tester);
    await start(tester);
    await settle(tester, 40);
    expect(find.text(discardLabel), findsOneWidget);
    await tester.tap(find.text(discardLabel));
    await settle(tester);
    await start(tester);
    await settle(tester, 40);
    expect(find.text(continueLabel), findsNothing);
    expect(cache.listSync().whereType<File>(), isEmpty);
  });

  testWidgets('not decided means asked again: another add never takes the photos away', (tester) async {
    await killedInCamera(tester);
    await start(tester);
    await settle(tester, 40);
    await tester.binding.handlePopRoute(); // Back on the question
    await settle(tester);
    expect(find.text(continueLabel), findsNothing);
    await tester.tap(find.byTooltip('Add document'));
    await settle(tester);
    expect(find.text(continueLabel), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(UploadSheet), findsNothing);

    await start(tester);
    await settle(tester, 40);
    expect(find.text(continueLabel), findsOneWidget);
    expect(cache.listSync().whereType<File>(), hasLength(2));
    await tester.tap(find.text(discardLabel));
    await settle(tester);
    await tester.tap(find.byTooltip('Add document'));
    await settle(tester);
    expect(find.byType(UploadSheet), findsOneWidget);
    expect(find.text('2 photos captured'), findsNothing);
  });

  testWidgets("a locked person's unfinished add opens only after the unlock", (tester) async {
    await killedInCamera(tester);
    await tester.runAsync(() async {
      final v = DocumentProvider(files: PhoneFiles());
      await v.init();
      v.me.locked = true;
      await v.save();
    });
    auth.ok = false;
    await start(tester);
    await settle(tester, 40);
    expect(find.textContaining('Rent agreement'), findsNothing);
    await tester.tap(find.text(continueLabel));
    await settle(tester);
    expect(find.byType(UploadSheet), findsNothing);

    auth.ok = true;
    await tester.tap(find.byTooltip('Add document'));
    await settle(tester);
    await tester.tap(find.text(continueLabel));
    await settle(tester);
    expect(find.text('2 photos captured'), findsOneWidget);
  });

  testWidgets('a draft that cannot be read does not stop the app from starting', (tester) async {
    await start(tester, firstRun: true);
    await (await SharedPreferences.getInstance()).setString('upload_draft', '{broken');
    await start(tester);
    expect(find.text('Hello, Asha'), findsOneWidget);
    expect(find.text(continueLabel), findsNothing);
  });

  testWidgets('photos left in the cache by earlier adds are cleared at start', (tester) async {
    await start(tester, firstRun: true);
    photo('of an old passport');
    await start(tester);
    expect(cache.listSync().whereType<File>(), isEmpty);
  });
}
