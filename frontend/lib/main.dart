import 'dart:async';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import 'providers/document_provider.dart';
import 'screens/shell.dart';
import 'screens/upload_screen.dart';
import 'screens/welcome_screen.dart';
import 'utils/constants.dart';
import 'utils/theme.dart';
import 'widgets/ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // A tap whose save failed (storage full, permission taken away) must not look like it worked.
  PlatformDispatcher.instance.onError = (error, stack) {
    if (error is! FileSystemException) return false;
    _messenger.currentState?.showSnackBar(
      const SnackBar(content: Text('Could not save to your vault folder. Check free space and file access.')),
    );
    return true;
  };
  final vault = DocumentProvider();
  await vault.init();
  runApp(ChangeNotifierProvider.value(value: vault, child: const DocVaultApp()));
}

final _messenger = GlobalKey<ScaffoldMessengerState>();

class DocVaultApp extends StatefulWidget {
  const DocVaultApp({super.key});

  @override
  State<DocVaultApp> createState() => _DocVaultAppState();
}

class _DocVaultAppState extends State<DocVaultApp> {
  final _backGuard = BackGuard();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(_backGuard); // before MaterialApp adds its own, so it is asked first
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(_backGuard);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _messenger,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: context.select<DocumentProvider, ThemeMode>((v) => v.themeMode),
      // Above the navigator so the lock covers every open page.
      builder: (context, child) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: context.colors.bg,
            systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
          ),
          child: LockGate(backGuard: _backGuard, child: child!),
        );
      },
      home: const _Root(),
    );
  }
}

class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final vault = context.watch<DocumentProvider>();
    if (!vault.ready) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (!vault.hasVault) return const WelcomeScreen();
    return AbsorbPointer(absorbing: vault.reloading, child: const DraftOffer(child: Shell()));
  }
}

/// Behind the lock screen Back must not close pages.
class BackGuard with WidgetsBindingObserver {
  bool locked = false;

  @override
  Future<bool> didPopRoute() async => locked;
}

/// Covers the app with a lock screen on start and after it was in the
/// background for a while (when app lock is on). Also re-locks profiles.
class LockGate extends StatefulWidget {
  const LockGate({super.key, required this.backGuard, required this.child});

  final BackGuard backGuard;
  final Widget child;

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> {
  late final AppLifecycleListener _listener;
  late bool _locked = context.read<DocumentProvider>().hasVault && context.read<DocumentProvider>().appLock;
  DateTime? _hiddenAt;
  bool _authing = false;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(
      onHide: () {
        // Leaving the app ends the chance to undo a delete.
        unawaited(context.read<DocumentProvider>().commitDelete());
        // A slow PIN entry (app or profile unlock) would otherwise relock right after unlocking.
        if (!context.read<DocumentProvider>().auth.busy) _hiddenAt ??= DateTime.now();
      },
      onShow: () {
        final away = _hiddenAt == null ? Duration.zero : DateTime.now().difference(_hiddenAt!);
        _hiddenAt = null;
        final vault = context.read<DocumentProvider>();
        if (_authing || away < vault.lockAfter) return;
        vault.relockProfiles();
        if (vault.hasVault && vault.appLock) setState(() => _locked = true);
      },
    );
    if (_locked) WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    if (_authing) return;
    _authing = true;
    final ok = await context.read<DocumentProvider>().auth.authenticate('Unlock DocVault');
    _authing = false;
    if (ok && mounted) setState(() => _locked = false);
  }

  @override
  Widget build(BuildContext context) {
    widget.backGuard.locked = _locked;
    // Stack keeps pages alive underneath, so nothing is lost after unlocking.
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeFocus(
          excluding: _locked, // no keyboard for a field behind the lock
          child: ExcludeSemantics(excluding: _locked, child: widget.child),
        ),
        if (_locked) Positioned.fill(child: _lockScreen()),
      ],
    );
  }

  Widget _lockScreen() {
    return Material(
      color: context.colors.bg,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const Spacer(),
              IconBadge(
                icon: LucideIcons.lock,
                bg: context.colors.surface,
                fg: context.colors.ink,
                size: 80,
                radius: 40,
                iconSize: 34,
              ),
              const SizedBox(height: 20),
              const Text('DocVault is locked', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(
                'Use your fingerprint, face or phone PIN to open.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: context.colors.muted),
              ),
              const Spacer(),
              PillButton(label: 'Unlock', icon: LucideIcons.fingerprint, onTap: _unlock),
            ],
          ),
        ),
      ),
    );
  }
}
