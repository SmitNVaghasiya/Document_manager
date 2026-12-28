import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/category.dart';
import '../providers/document_provider.dart';
import '../utils/theme.dart';
import '../widgets/ui.dart';
import 'restore_screen.dart';

/// First run: your name + where the vault folder lives, or restore one.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _name = TextEditingController();
  bool _shared = Platform.isAndroid;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _recover() async {
    setState(() => _busy = true);
    try {
      await context.read<DocumentProvider>().openLastGood();
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        toast(context, 'Could not open it: ${errorText(e)}');
      }
    }
  }

  Future<void> _create() async {
    final name = _name.text.trim();
    if (name.isEmpty) return toast(context, 'Tell us your name first');
    final v = context.read<DocumentProvider>();
    setState(() => _busy = true);
    var path = await v.storage.defaultVaultPath(shared: _shared);
    if (_shared && !await v.storage.ensureStorageAccess(path)) {
      path = await v.storage.defaultVaultPath(shared: false);
      if (mounted) {
        toast(context, 'No storage permission, so the vault is in the private app folder. You can move it later.');
      }
    }
    try {
      await v.createVault(path, name);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        toast(context, 'Could not create the vault: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = context.select<DocumentProvider, String?>((v) => v.loadError);
    final canRecover = context.select<DocumentProvider, bool>((v) => v.recoverPath != null);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
          children: [
            Row(
              children: [
                for (final c in const ['ID', 'Education', 'Medical', 'Property'])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: IconBadge(
                      icon: CategoryStyle.of(c).icon,
                      bg: context.colors.category(c).$1,
                      fg: context.colors.category(c).$2,
                      size: 52,
                      radius: 18,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            const Text('DocVault', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700, letterSpacing: -0.8)),
            const SizedBox(height: 6),
            Text(
              "Every family document in one place: sorted by person, reminded before it expires, and saved as a normal folder you can back up.",
              style: TextStyle(fontSize: 16, color: context.colors.muted, height: 1.45),
            ),
            if (error != null) ...[
              const SizedBox(height: 16),
              NoteRow(
                icon: LucideIcons.circleAlert,
                color: context.colors.warnBg,
                child: Text(error, style: const TextStyle(fontSize: 14, height: 1.4)),
              ),
            ],
            if (canRecover) ...[
              const SizedBox(height: 16),
              PillButton(label: 'Open the last saved copy', busy: _busy, onTap: _recover),
              const SizedBox(height: 8),
              Text(
                'It may miss your very last change. The damaged index is kept in the folder.',
                style: TextStyle(fontSize: 14, color: context.colors.muted, height: 1.4),
              ),
            ],
            const SizedBox(height: 24),
            const FieldLabel('Your name'),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(hintText: 'e.g. Smit'),
              onSubmitted: (_) => _create(),
            ),
            if (Platform.isAndroid) ...[
              const SizedBox(height: 20),
              const FieldLabel('Where to keep your vault'),
              _Choice(
                selected: _shared,
                title: 'Internal storage / DocVault',
                body: 'Recommended. Easy to copy to a new phone or computer. Needs "All files access".',
                onTap: () => setState(() => _shared = true),
              ),
              const SizedBox(height: 8),
              _Choice(
                selected: !_shared,
                title: 'Private app folder',
                body: 'No permission needed, but it is removed if you uninstall the app.',
                onTap: () => setState(() => _shared = false),
              ),
            ],
            const SizedBox(height: 28),
            PillButton(label: 'Create my vault', busy: _busy, onTap: _create),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => go(context, const RestoreScreen()),
              child: const Text('I have a vault from another phone'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.selected, required this.title, required this.body, required this.onTap});

  final bool selected;
  final String title;
  final String body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      child: Tile(
        onTap: onTap,
        radius: 22,
        padding: const EdgeInsets.all(14),
        border: BorderSide(color: selected ? context.colors.ink : Colors.transparent, width: 2),
        child: Row(
          children: [
            Icon(
              selected ? LucideIcons.circleCheck : LucideIcons.circle,
              color: selected ? context.colors.ink : context.colors.dashed,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TwoLine(title: title, subtitle: body, maxLines: 2),
            ),
          ],
        ),
      ),
    );
  }
}
