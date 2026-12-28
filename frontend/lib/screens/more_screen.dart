import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../providers/document_provider.dart';
import '../utils/constants.dart';
import '../utils/theme.dart';
import '../widgets/document_tile.dart';
import '../widgets/ui.dart';
import 'family_screen.dart';
import 'profile_edit_screen.dart';
import 'restore_screen.dart';
import 'shell.dart';
import 'storage_screen.dart';
import 'tools_screen.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final v = context.watch<DocumentProvider>();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, navClearance),
      children: [
        const PageTitle('More'),
        const SizedBox(height: 16),
        Tile(
          radius: 24,
          padding: const EdgeInsets.all(14),
          onTap: () => go(context, ProfileEditScreen(profile: v.me)),
          child: Row(
            children: [
              Avatar(v.me, size: 56),
              const SizedBox(width: 14),
              Expanded(
                child: TwoLine(
                  title: v.me.name,
                  subtitle: '${plural(v.docCount(v.me.id), 'document')} · Edit your profile',
                  titleSize: 17,
                ),
              ),
              const Chevron(),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const SectionTitle('Vault', size: 16),
        const SizedBox(height: 10),
        _MenuRow(
          icon: LucideIcons.users,
          title: 'Family',
          subtitle: plural(v.profiles.length, 'profile'),
          onTap: () => go(context, const FamilyScreen()),
        ),
        _MenuRow(
          icon: LucideIcons.hardDrive,
          title: 'Storage & folders',
          subtitle: v.storage.displayPath(v.root!),
          onTap: () => go(context, const StorageScreen()),
        ),
        _MenuRow(
          icon: LucideIcons.smartphone,
          title: 'Restore on a new phone',
          subtitle: 'Open a DocVault folder or backup zip',
          onTap: () => go(context, const RestoreScreen()),
        ),
        _MenuRow(
          icon: LucideIcons.fileStack,
          title: 'PDF tools',
          subtitle: 'Photos to PDF, merge, extract pages, compress',
          onTap: () => go(context, const ToolsScreen()),
        ),
        _MenuRow(
          icon: LucideIcons.bellRing,
          title: 'Reminders',
          subtitle: v.attentionCount == 0 ? 'All documents are valid' : '${v.attentionCount} need attention',
          onTap: () => shellTab.value = Tabs.reminders,
        ),
        const SizedBox(height: 20),
        const SectionTitle('Security', size: 16),
        const SizedBox(height: 10),
        FutureBuilder<bool>(
          future: v.auth.isSupported,
          builder: (context, snap) => SwitchRow(
            icon: LucideIcons.fingerprint,
            title: 'App lock',
            subtitle: snap.data == false
                ? 'Set up a screen lock on this device first'
                : 'Fingerprint, face or phone PIN to open',
            value: v.appLock,
            onChanged: snap.data == true
                ? (b) async {
                    final ok = await v.setAppLock(b);
                    if (!ok && context.mounted) toast(context, 'Could not confirm it was you');
                  }
                : null,
          ),
        ),
        const SizedBox(height: 10),
        const NoteRow(
          icon: LucideIcons.lock,
          child: Text(
            'Groups are locked for editing by default. Lock a whole profile from Family.',
            style: TextStyle(fontSize: 14, height: 1.4),
          ),
        ),
        const SizedBox(height: 20),
        const SectionTitle('Appearance', size: 16),
        const SizedBox(height: 10),
        Segmented<ThemeMode>(
          options: const {ThemeMode.system: 'System', ThemeMode.light: 'Light', ThemeMode.dark: 'Dark'},
          value: v.themeMode,
          onChanged: v.setThemeMode,
        ),
        const SizedBox(height: 24),
        Center(
          child: Text('${AppConstants.appName} 1.0.0', style: TextStyle(fontSize: 13, color: context.colors.muted)),
        ),
      ],
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Tile(
        onTap: onTap,
        child: Row(
          children: [
            IconBadge(icon: icon, bg: context.colors.bg, fg: context.colors.ink),
            const SizedBox(width: 12),
            Expanded(
              child: TwoLine(title: title, subtitle: subtitle),
            ),
            const Chevron(),
          ],
        ),
      ),
    );
  }
}
