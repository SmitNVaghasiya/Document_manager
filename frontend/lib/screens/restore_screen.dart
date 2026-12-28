import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../providers/document_provider.dart';
import '../services/storage_service.dart';
import '../utils/constants.dart';
import '../utils/theme.dart';
import '../widgets/custom_app_bar.dart';
import '../widgets/ui.dart';

/// "Restore your vault": open a DocVault folder (or backup zip) from another device.
class RestoreScreen extends StatefulWidget {
  const RestoreScreen({super.key});

  @override
  State<RestoreScreen> createState() => _RestoreScreenState();
}

class _RestoreScreenState extends State<RestoreScreen> {
  late final DocumentProvider vault = context.read<DocumentProvider>();
  String? _path;
  VaultData? _found;
  int _size = 0;
  int _missing = 0;
  bool _older = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _autoScan();
  }

  /// Looks in the usual places a copied vault ends up.
  Future<void> _autoScan() async {
    try {
      final candidates = <String>[
        if (Platform.isAndroid) ...[
          '/storage/emulated/0/Download/${AppConstants.vaultFolderName}',
          '/storage/emulated/0/${AppConstants.vaultFolderName}',
        ],
        await vault.storage.defaultVaultPath(shared: false),
      ];
      for (final c in candidates) {
        if (vault.root != null && p.equals(c, vault.root!)) continue;
        if (await _use(c, quiet: true)) return;
      }
    } catch (_) {
      // Nothing readable in the usual places; the person picks a folder instead.
    }
  }

  Future<bool> _use(String path, {bool quiet = false}) async {
    var data = await vault.scan(path);
    if (data == null) {
      // The folder above it was picked.
      final inside = p.join(path, AppConstants.vaultFolderName);
      data = await vault.scan(inside);
      if (data != null) path = inside;
    }
    if (data == null) {
      if (!quiet && mounted) toast(context, 'No ${AppConstants.manifestName} in that folder');
      return false;
    }
    final size = await vault.storage.folderSize(path);
    var missing = 0;
    for (final d in data.docs) {
      if (!await File(vault.storage.abs(path, d.path)).exists()) missing++;
    }
    final older = await vault.onlyOlderCopy(path);
    if (!mounted) return false;
    setState(() {
      _path = path;
      _found = data;
      _size = size;
      _missing = missing;
      _older = older;
    });
    return true;
  }

  Future<void> _chooseFolder() async {
    final picked = await vault.files.pickFolder('Choose your DocVault folder');
    if (picked == null) return;
    if (!await vault.storage.ensureStorageAccess(picked)) {
      if (mounted) toast(context, 'Storage permission is needed to read that folder');
      return;
    }
    await _use(picked);
  }

  Future<void> _importZip() async {
    final zips = await vault.files.pickFiles(zipOnly: true);
    if (zips.isEmpty || !mounted) return;
    final dir = await runBusy(context, () async => vault.unpackBackup(await vault.files.materialize(zips.first)));
    if (dir == null) {
      if (mounted) toast(context, 'That zip has no DocVault backup in it');
      return;
    }
    await _use(dir);
  }

  Future<void> _restore() async {
    final path = _path!;
    if (vault.hasVault &&
        !await confirm(
          context,
          title: 'Switch to this vault?',
          body:
              'Your current vault stays in ${vault.storage.displayPath(vault.root!)}. You can switch back from here any time.',
          action: 'Switch',
          danger: false,
        )) {
      return;
    }
    setState(() => _busy = true);
    try {
      final restored = await vault.restoreFrom(path);
      if (!mounted) return;
      if (restored) return Navigator.of(context).popUntil((r) => r.isFirst);
      setState(() => _busy = false);
      toast(context, 'Unlock to restore: restoring removes the locks on this phone');
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        toast(context, 'Could not restore: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final found = _found;
    final docs = found?.docs.where((d) => !d.isArchived).length ?? 0;

    return AppPage(
      gap: 14,
      header: const TopBar(title: ''),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PillButton(
            label: found == null ? 'Choose your DocVault folder' : 'Restore ${plural(docs, 'document')}',
            busy: _busy,
            onTap: found == null ? _chooseFolder : _restore,
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              if (found != null)
                Expanded(
                  child: TextButton(onPressed: _chooseFolder, child: const Text('Choose a different folder')),
                ),
              Expanded(
                child: TextButton(onPressed: _importZip, child: const Text('Import backup .zip')),
              ),
            ],
          ),
        ],
      ),
      children: [
        Text('New phone setup', style: TextStyle(fontSize: 14, color: context.colors.muted)),
        const Text(
          'Restore your vault',
          style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: -0.5),
        ),
        Text(
          'Copy your DocVault folder to this phone, then point the app at it. A backup zip works too.',
          style: TextStyle(fontSize: 15, color: context.colors.muted, height: 1.45),
        ),
        Tile(
          radius: 24,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              IconBadge(
                icon: found == null ? LucideIcons.folderSearch : LucideIcons.folderCheck,
                bg: found == null ? context.colors.line : context.colors.okBg,
                fg: found == null ? context.colors.muted2 : context.colors.ok,
                size: 56,
                radius: 18,
                iconSize: 26,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: found == null
                    ? const TwoLine(
                        title: 'No vault found yet',
                        subtitle: 'Looked in Downloads and Internal storage',
                        titleSize: 17,
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Vault found', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          Text(
                            vault.storage.displayPath(_path!),
                            style: TextStyle(fontSize: 14, color: context.colors.muted),
                          ),
                          Text(
                            '${plural(found.profiles.length, 'profile')} · ${plural(docs, 'document')} · ${fmtSize(_size)}',
                            style: TextStyle(fontSize: 14, color: context.colors.muted),
                          ),
                          if (_older)
                            Text(
                              'Its index is damaged or missing, so this is how it was before the last change.',
                              style: TextStyle(fontSize: 14, color: context.colors.accent),
                            ),
                          if (_missing > 0)
                            Text(
                              '${plural(_missing, 'file')} missing from this copy. Keep the original and copy it again.',
                              style: TextStyle(fontSize: 14, color: context.colors.accent),
                            ),
                          if (_path!.contains('/Android/data/'))
                            Text(
                              'This copy is inside the app and is removed if you uninstall it. '
                              'After restoring, move it in Storage & folders.',
                              style: TextStyle(fontSize: 14, color: context.colors.accent),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 4),
          child: Text('What will come back', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        ),
        for (final (icon, text) in const [
          (LucideIcons.users, 'Family profiles and folders'),
          (LucideIcons.listOrdered, 'Groups, file order and names'),
          (LucideIcons.heart, 'Pinned items and priority'),
          (LucideIcons.alarmClock, 'Expiry dates and reminders'),
        ])
          _Item(icon: icon, text: text),
        const _Item(icon: LucideIcons.lock, text: 'Locks: set again on this phone', warn: true),
        Text(
          "Locks use this phone's fingerprint or PIN, so they can't travel with the folder.",
          style: TextStyle(fontSize: 14, color: context.colors.muted, height: 1.45),
        ),
      ],
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.icon, required this.text, this.warn = false});

  final IconData icon;
  final String text;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: warn ? context.colors.warnBg : context.colors.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: warn ? context.colors.accent : context.colors.ok),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 15))),
        ],
      ),
    );
  }
}
