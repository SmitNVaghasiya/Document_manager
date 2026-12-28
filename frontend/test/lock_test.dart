import 'dart:io';

import 'package:document_manager/main.dart';
import 'package:document_manager/providers/document_provider.dart';
import 'package:document_manager/screens/reminders_screen.dart';
import 'package:document_manager/utils/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
// ignore: depend_on_referenced_packages
import 'package:local_auth_platform_interface/local_auth_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'phone_support.dart';

/// The phone side of local_auth: what the real AuthService talks to.
class FakeLock extends LocalAuthPlatform {
  bool secure = true;
  LocalAuthExceptionCode? fails;
  int asked = 0;

  @override
  Future<bool> isDeviceSupported() async => secure;

  @override
  Future<bool> authenticate({
    required String localizedReason,
    required Iterable<AuthMessages> authMessages,
    AuthenticationOptions options = const AuthenticationOptions(),
  }) async {
    asked++;
    if (!secure) throw const LocalAuthException(code: LocalAuthExceptionCode.noCredentialsSet);
    if (fails != null) throw LocalAuthException(code: fails!);
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late DocumentProvider vault;
  late FakeLock phone;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    phone = FakeLock();
    LocalAuthPlatform.instance = phone;
    tmp = await Directory.systemTemp.createTemp('docvault_lock');
    vault = DocumentProvider();
    await vault.createVault('${tmp.path}/DocVault', 'Asha');
    vault.ready = true;
  });
  tearDown(() => tmp.delete(recursive: true));

  Future<void> pump(WidgetTester t) async {
    await t.pumpWidget(ChangeNotifierProvider.value(value: vault, child: const DocVaultApp()));
    await t.pump(const Duration(milliseconds: 500));
  }

  final locked = find.text('DocVault is locked');

  for (final code in LocalAuthExceptionCode.values) {
    if (code == LocalAuthExceptionCode.noCredentialsSet) continue;
    testWidgets('phone with a lock: ${code.name} keeps the app closed', (t) async {
      vault.appLock = true;
      phone.fails = code;
      await pump(t);
      expect(phone.asked, 1);
      expect(locked, findsOneWidget);
      await t.tap(find.text('Unlock'));
      await t.pump(const Duration(milliseconds: 300));
      expect(phone.asked, 2);
      expect(locked, findsOneWidget);
    });
  }

  testWidgets('"Allow notifications" says so when Android refuses', (t) async {
    final f = FakePhone(allowed: false);
    final n = PhoneNotifications();
    await n.init();
    final v = _Fast(n)
      ..data = vault.data
      ..root = vault.root
      ..ready = true;
    await t.pumpWidget(
      ChangeNotifierProvider<DocumentProvider>.value(
        value: v,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: RemindersScreen()),
        ),
      ),
    );
    await t.tap(find.byIcon(LucideIcons.settings));
    await t.pumpAndSettle();
    await t.tap(find.text('Allow notifications'));
    await t.pumpAndSettle();
    expect(f.calls, contains('requestNotificationsPermission'));
    final told = find.byType(SnackBar).evaluate().isNotEmpty || f.calls.contains('openAppNotificationSettings');
    expect(told, isTrue, reason: 'the sheet closed as if reminders were on');
  });
}

class _Fast extends DocumentProvider {
  _Fast(PhoneNotifications n) : super(notifications: n);

  @override
  Future<void> save() async {}
}
