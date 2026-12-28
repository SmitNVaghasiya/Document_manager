import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/document.dart';
import '../models/document_group.dart';
import '../providers/document_provider.dart';
import '../utils/constants.dart';
import '../utils/theme.dart';
import '../widgets/custom_app_bar.dart';
import '../widgets/document_tile.dart';
import '../widgets/ui.dart';
import 'tools_screen.dart';
import 'upload_screen.dart';

class GroupDetailScreen extends StatefulWidget {
  const GroupDetailScreen({super.key, required this.groupId});

  final String groupId;

  @override
  State<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends State<GroupDetailScreen> {
  /// Unlocking lasts until you leave the screen, so nothing changes by accident later.
  bool _unlocked = false;

  @override
  Widget build(BuildContext context) {
    final v = context.watch<DocumentProvider>();
    final g = v.groupById(widget.groupId);
    if (g == null) return const Scaffold(body: Center(child: Text('This group no longer exists')));
    final docs = v.docsInGroup(g.id);
    final owner = v.profileById(g.profileId);

    return ProfileGuard(
      profileId: g.profileId,
      child: AppPage(
      gap: 18,
      header: TopBar(
        title: g.name,
        subtitle: '${g.category} · ${owner?.label ?? ''} · ${plural(docs.length, 'file')}',
        trailing: CircleBtn(
          icon: g.pinned ? Icons.favorite : LucideIcons.heart,
          label: g.pinned ? 'Unpin group' : 'Pin group',
          onTap: () => v.togglePin(g),
        ),
      ),
      bottom: PillButton(
        label: _unlocked ? 'Add files' : 'Unlock to add files',
        icon: _unlocked ? LucideIcons.plus : LucideIcons.lock,
        onTap: _unlocked ? () => showUploadSheet(context, groupId: g.id) : null,
      ),
      children: [
        Tile(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Row(
            children: [
              Icon(_unlocked ? LucideIcons.lockOpen : LucideIcons.lock, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: TwoLine(
                  title: _unlocked ? 'Unlocked for editing' : 'Locked for editing',
                  subtitle: _unlocked ? 'Locks again when you leave this screen' : 'Unlock to add, rename or delete',
                  titleSize: 14,
                ),
              ),
              const SizedBox(width: 8),
              SoftPill(
                label: _unlocked ? 'Lock' : 'Unlock',
                dark: true,
                height: 48,
                onTap: () => setState(() => _unlocked = !_unlocked),
              ),
            ],
          ),
        ),
        ActionRow([
          ActionTile(
            icon: LucideIcons.fileText,
            label: 'Export PDF',
            onTap: docs.isEmpty ? null : () => _exportPdf(v, g),
          ),
          ActionTile(
            icon: LucideIcons.download,
            label: 'Download all',
            onTap: docs.isEmpty ? null : () => _downloadAll(v, g),
          ),
          ActionTile(
            icon: LucideIcons.share2,
            label: 'Share',
            onTap: docs.isEmpty ? null : () async => v.files.share(await v.exportGroupFiles(g), text: g.name),
          ),
        ]),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            const Expanded(
              child: Text('Files in order', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
            Text(
              _unlocked ? 'Drag to renumber' : 'Your numbering',
              style: TextStyle(fontSize: 13, color: context.colors.muted),
            ),
          ],
        ),
        if (docs.isEmpty)
          const EmptyState(
            icon: LucideIcons.listOrdered,
            title: 'No files yet',
            body: 'Unlock the group, then add files. They are numbered in the order you choose.',
          )
        else if (_unlocked)
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: docs.length,
            onReorderItem: (from, to) => v.reorderGroup(g.id, from, to),
            proxyDecorator: (child, _, _) => Material(color: Colors.transparent, child: child),
            itemBuilder: (_, i) => Padding(
              key: ValueKey(docs[i].id),
              padding: EdgeInsets.only(bottom: i == docs.length - 1 ? 0 : 8),
              child: _NumberedRow(
                index: i,
                doc: docs[i],
                category: g.category,
                trailing: ReorderableDragStartListener(
                  index: i,
                  child: Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(LucideIcons.gripVertical, color: context.colors.muted),
                  ),
                ),
              ),
            ),
          )
        else
          Gapped([
            for (var i = 0; i < docs.length; i++)
              _NumberedRow(index: i, doc: docs[i], category: g.category, trailing: const Chevron()),
          ]),
        if (_unlocked)
          Row(
            children: [
              Expanded(
                child: PillButton(
                  label: 'Rename group',
                  icon: LucideIcons.pencil,
                  dark: false,
                  height: 48,
                  onTap: () async {
                    final name = await askText(context, title: 'Rename group', initial: g.name);
                    if (name == null) return;
                    g.name = name;
                    await v.save();
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PillButton(
                  label: 'Delete group',
                  icon: LucideIcons.trash2,
                  dark: false,
                  danger: true,
                  height: 48,
                  onTap: () => _delete(v, g, docs),
                ),
              ),
            ],
          ),
      ],
    ),
    );
  }

  Future<void> _exportPdf(DocumentProvider v, Group g) async {
    final path = await runBusy(context, () => v.exportGroupPdf(g));
    if (path == null || !mounted) return;
    final left = [for (final d in v.docsInGroup(g.id)) if (!d.isPdf && !d.isImage) d.name];
    await showToolResult(
      context,
      path,
      left.isEmpty ? 'One PDF with every page in order' : 'Not in this PDF, only PDFs and photos fit: ${left.join(', ')}',
    );
  }

  Future<void> _downloadAll(DocumentProvider v, Group g) async {
    final path = await runBusy(context, () => v.exportGroupZip(g));
    if (path == null || !mounted) return;
    if (await v.files.saveCopy(path) && mounted) toast(context, 'Saved ${g.name}.zip');
  }

  Future<void> _delete(DocumentProvider v, Group g, List<Doc> docs) async {
    var deleteFiles = false;
    if (docs.isNotEmpty) {
      final choice = await pickFromSheet<bool>(
        context,
        title: 'Delete ${g.name}?',
        options: {
          false: ('Keep the ${plural(docs.length, 'file')}', LucideIcons.folderOpen),
          true: ('Delete files too', LucideIcons.trash2),
        },
      );
      if (choice == null) return;
      deleteFiles = choice;
    }
    if (!mounted) return;
    final body = deleteFiles
        ? '${plural(docs.length, 'file')} will be removed from your phone. Older copies in History stay. '
              'You can undo for a few seconds.'
        : 'The group is removed; its files stay in your vault.';
    if (!await confirm(context, title: 'Delete ${g.name}?', body: body)) return;
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    v.deleteGroupLater(g, deleteFiles: deleteFiles);
    offerUndo(messenger, '${g.name} deleted', v.undoDelete);
  }
}

class _NumberedRow extends StatelessWidget {
  const _NumberedRow({required this.index, required this.doc, required this.category, required this.trailing});

  final int index;
  final Doc doc;
  final String category;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final (badgeBg, badgeFg) = context.colors.category(category);
    return Tile(
      onTap: () => openDoc(context, doc),
      padding: const EdgeInsets.fromLTRB(10, 10, 8, 10),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: badgeBg, borderRadius: BorderRadius.circular(14)),
            child: Text(
              '${index + 1}',
              style: TextStyle(color: badgeFg, fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TwoLine(title: doc.name, subtitle: '${doc.ext.toUpperCase()} · ${fmtSize(doc.sizeBytes)}'),
          ),
          trailing,
        ],
      ),
    );
  }
}
