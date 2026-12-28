import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../providers/document_provider.dart';
import '../utils/constants.dart';
import '../utils/theme.dart';
import '../widgets/custom_app_bar.dart';
import '../widgets/ui.dart';

Future<void> backUpNow(BuildContext context) async {
  final saved = await runBusy(context, context.read<DocumentProvider>().backUp);
  if (saved == true && context.mounted) toast(context, 'Backup saved');
}

class StorageScreen extends StatelessWidget {
  const StorageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final v = context.watch<DocumentProvider>();
    final docs = v.data.docs.where((d) => !d.isArchived).length;

    return AppPage(
      gap: 14,
      header: const TopBar(title: 'Storage & folders'),
      bottom: Row(
        children: [
          Expanded(
            child: PillButton(label: 'Back up now', onTap: () => backUpNow(context)),
          ),
          const SizedBox(width: 10),
          CircleBtn(
            icon: LucideIcons.folderOpen,
            label: 'Open folder in Files app',
            size: 60,
            onTap: () async {
              if (Platform.isAndroid || Platform.isIOS) {
                return toast(context, 'Open your Files app and go to ${v.storage.displayPath(v.root!)}');
              }
              final err = await v.files.openExternal(v.root!);
              if (err != null && context.mounted) toast(context, err);
            },
          ),
        ],
      ),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: context.colors.strong, borderRadius: BorderRadius.circular(24)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Your vault folder', style: TextStyle(fontSize: 13, color: context.colors.onStrongMuted)),
              const SizedBox(height: 2),
              Text(
                v.storage.displayPath(v.root!),
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: context.colors.onStrong),
              ),
              const SizedBox(height: 2),
              FutureBuilder<int>(
                future: v.storage.folderSize(v.root!),
                builder: (_, snap) => Text(
                  '${plural(docs, 'document')}${snap.hasData ? ' · ${fmtSize(snap.data!)}' : ''}',
                  style: TextStyle(fontSize: 13, color: context.colors.onStrongMuted),
                ),
              ),
              Text(
                v.lastBackup == null ? 'No backup saved yet' : 'Last backup ${fmtDate(v.lastBackup!)}',
                style: TextStyle(fontSize: 13, color: context.colors.onStrongMuted),
              ),
              const SizedBox(height: 12),
              PillButton(
                label: 'Change folder',
                dark: Theme.of(context).brightness == Brightness.dark, // stands out on the dark card either way
                height: 48,
                onTap: () => _changeFolder(context, v),
              ),
            ],
          ),
        ),
        _Tree(),
        SwitchRow(
          title: 'Keep folders in sync',
          subtitle: 'Renames and moves in the app update the folders',
          value: v.data.keepInSync,
          onChanged: (b) => runBusy(context, () => v.setKeepInSync(b)),
        ),
        Tile(
          radius: 22,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              const Expanded(
                child: TwoLine(title: 'Google Drive backup', subtitle: 'Send a zip copy to Drive, email or any app'),
              ),
              const SizedBox(width: 12),
              SoftPill(
                label: 'Share',
                onTap: () async {
                  final zip = await runBusy(context, v.exportBackupZip);
                  if (zip != null) await v.files.share([zip], text: 'DocVault backup');
                },
              ),
            ],
          ),
        ),
        Text(
          'Your vault is a normal folder. Copy it to a new phone or computer and open it with "Restore on a new phone".',
          style: TextStyle(fontSize: 13, color: context.colors.muted, height: 1.5),
        ),
      ],
    );
  }

  Future<void> _changeFolder(BuildContext context, DocumentProvider v) async {
    final picked = await v.files.pickFolder('Choose where to keep your vault');
    if (picked == null || !context.mounted) return;
    final old = v.root!;
    final err = await runBusy(context, () => v.moveVaultTo(picked));
    if (!context.mounted) return;
    if (err != null) return toast(context, err);
    if (v.root != old) {
      toast(context, 'Vault copied. The old folder ${v.storage.displayPath(old)} can be deleted when you are ready.');
    }
  }
}

/// "How it is stored": a small picture of the real folder layout.
class _Tree extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final v = context.watch<DocumentProvider>();
    final rows = <(int, IconData, String, String?)>[(0, LucideIcons.folder, AppConstants.vaultFolderName, null)];
    for (final pr in v.profiles) {
      final mine = v.data.docs.where((d) => d.profileId == pr.id).toList();
      if (!v.isUnlocked(pr)) {
        rows.add((1, LucideIcons.lock, pr.name, 'Locked'));
        continue;
      }
      rows.add((1, LucideIcons.folder, pr.name, plural(mine.where((d) => !d.isArchived).length, 'document')));
      final cats = mine.map((d) => d.category).toSet().toList()..sort();
      for (final c in cats) {
        rows.add((2, LucideIcons.folder, c, null));
        for (final g in v.data.groups.where((g) => g.profileId == pr.id && g.category == c)) {
          rows.add((3, LucideIcons.folder, g.name, plural(v.docsInGroup(g.id).length, 'file')));
        }
        if (mine.any((d) => d.category == c && d.isArchived)) {
          rows.add((3, LucideIcons.history, AppConstants.historyFolder, null));
        }
      }
    }
    const maxRows = 12;
    final shown = rows.take(maxRows).toList();

    return Tile(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Text('How it is stored', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          for (final (depth, icon, label, trailing) in shown)
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 36),
              child: Padding(
                padding: EdgeInsets.only(left: depth * 20.0),
                child: Row(
                  children: [
                    Icon(icon, size: 18, color: depth == 0 ? context.colors.ink : context.colors.muted2),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15, fontWeight: depth == 0 ? FontWeight.w600 : FontWeight.w400),
                      ),
                    ),
                    if (trailing != null) Text(trailing, style: TextStyle(fontSize: 13, color: context.colors.muted)),
                  ],
                ),
              ),
            ),
          if (rows.length > maxRows)
            Padding(
              padding: const EdgeInsets.only(left: 20, bottom: 4),
              child: Text(
                '… and ${rows.length - maxRows} more folders',
                style: TextStyle(fontSize: 13, color: context.colors.muted),
              ),
            ),
          Divider(color: context.colors.line, height: 9),
          SizedBox(
            height: 36,
            child: Row(
              children: [
                Icon(LucideIcons.fileJson, size: 18, color: context.colors.muted2),
                SizedBox(width: 10),
                Expanded(child: Text(AppConstants.manifestName, style: TextStyle(fontSize: 15))),
                Text('pins, order, dates', style: TextStyle(fontSize: 13, color: context.colors.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
