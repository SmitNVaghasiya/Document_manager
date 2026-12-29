import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:provider/provider.dart';

import '../models/category.dart';
import '../models/document.dart';
import '../providers/document_provider.dart';
import '../utils/constants.dart';
import '../utils/theme.dart';
import '../widgets/document_tile.dart';
import '../widgets/ui.dart';
import 'upload_screen.dart';
import 'viewer_screen.dart';

class DocumentViewScreen extends StatefulWidget {
  const DocumentViewScreen({super.key, required this.docId});

  final String docId;

  @override
  State<DocumentViewScreen> createState() => _DocumentViewScreenState();
}

class _DocumentViewScreenState extends State<DocumentViewScreen> {
  late String _docId = widget.docId;
  bool _unlocked = false;

  @override
  Widget build(BuildContext context) {
    final v = context.watch<DocumentProvider>();
    final d = v.data.docs.where((e) => e.id == _docId).firstOrNull;
    if (d == null) return const Scaffold(body: Center(child: Text('This document was deleted')));
    final group = v.groupById(d.groupId);
    final guarded = (group != null || d.locked) && !_unlocked && !d.isArchived;
    final path = v.absPath(d);
    final (badgeBg, badgeFg) = context.colors.category(d.category);
    // At large text sizes the expiry pill would squeeze the name into a column of letters.
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;

    void gated(VoidCallback action) {
      if (guarded) {
        return toast(context, group != null ? 'Unlock to edit files in ${group.name}' : 'Unlock to edit this document');
      }
      action();
    }

    return ProfileGuard(
      profileId: d.profileId,
      child: Scaffold(
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 360,
            child: _Preview(doc: d, path: path),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Row(
                  children: [
                    CircleBtn(icon: LucideIcons.chevronLeft, label: 'Back', onTap: () => Navigator.maybePop(context)),
                    const Spacer(),
                    if (!d.isArchived)
                      CircleBtn(
                        icon: d.pinned ? Icons.favorite : LucideIcons.heart,
                        label: d.pinned ? 'Unpin document' : 'Pin document',
                        onTap: () => v.togglePin(d),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 300,
            right: 20,
            child: StatusPill(
              d.isPdf ? 'Page 1 of ${d.pages}' : d.ext.toUpperCase(),
              bg: context.colors.strong,
              fg: context.colors.onStrong,
              height: 28,
            ),
          ),
          Positioned.fill(
            top: 340,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: context.colors.bg,
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
              ),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 120),
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              d.name,
                              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.4),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                StatusPill(d.category, bg: badgeBg, fg: badgeFg),
                                StatusPill(v.ownerLabel(d), bg: context.colors.surface, fg: context.colors.ink),
                                if (group != null)
                                  StatusPill(group.name, bg: context.colors.surface, fg: context.colors.muted2),
                                if (largeText) ?expiryPill(context, v, d),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (!largeText) ...[const SizedBox(width: 8), ?expiryPill(context, v, d)],
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (d.isArchived) ...[
                    NoteRow(
                      icon: LucideIcons.history,
                      child: TwoLine(
                        title: 'In history since ${fmtDate(d.archivedAt!)}',
                        subtitle: d.archivedNote ?? 'Kept for your records',
                        subtitleColor: context.colors.muted2,
                      ),
                    ),
                    const SizedBox(height: 18),
                  ],
                  Row(
                    children: [
                      Expanded(child: _Info('Added', fmtDate(d.addedAt))),
                      const SizedBox(width: 10),
                      Expanded(child: _Info('Expiry date', d.expiry == null ? 'None' : fmtDate(d.expiry!))),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _Info('Format', d.isPdf ? 'PDF · ${plural(d.pages, 'page')}' : d.ext.toUpperCase()),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: _Info('Size', fmtSize(d.sizeBytes))),
                    ],
                  ),
                  const SizedBox(height: 18),
                  ActionRow(gap: 8, [
                    ActionTile(
                      icon: LucideIcons.download,
                      label: 'Download',
                      height: 72,
                      radius: 18,
                      onTap: () => _download(v, d),
                    ),
                    ActionTile(
                      icon: LucideIcons.share2,
                      label: 'Share',
                      height: 72,
                      radius: 18,
                      onTap: () => _share(v, d),
                    ),
                    if (d.isArchived) ...[
                      ActionTile(
                        icon: LucideIcons.undo2,
                        label: 'Restore',
                        height: 72,
                        radius: 18,
                        onTap: () async {
                          await v.restoreFromHistory(d);
                          if (context.mounted) toast(context, 'Moved back to active documents');
                        },
                      ),
                      ActionTile(
                        icon: LucideIcons.trash2,
                        label: 'Delete',
                        danger: true,
                        height: 72,
                        radius: 18,
                        onTap: () => _delete(v, d),
                      ),
                    ] else ...[
                      ActionTile(
                        icon: LucideIcons.pencil,
                        label: 'Rename',
                        height: 72,
                        radius: 18,
                        onTap: () => gated(() => _rename(v, d)),
                      ),
                      ActionTile(
                        icon: LucideIcons.refreshCw,
                        label: 'Replace',
                        height: 72,
                        radius: 18,
                        onTap: () => gated(() => _replace(d)),
                      ),
                    ],
                  ]),
                  if (!d.isArchived) ...[
                    if (d.expiry != null) ...[
                      const SizedBox(height: 18),
                      Text(
                        'Replacing with a renewed copy moves this version to History and clears the warning.',
                        style: TextStyle(fontSize: 13, color: context.colors.muted, height: 1.5),
                      ),
                    ],
                    const SizedBox(height: 18),
                    if (group != null || d.locked)
                      SwitchRow(
                        icon: guarded ? LucideIcons.lock : LucideIcons.lockOpen,
                        title: guarded ? 'Locked for editing' : 'Unlocked for editing',
                        subtitle: guarded ? 'Unlock to rename, replace or delete' : 'Locks again when you leave',
                        value: !guarded,
                        onChanged: (b) => setState(() => _unlocked = b),
                      ),
                    if (group == null) ...[
                      if (d.locked) const SizedBox(height: 10),
                      SwitchRow(
                        icon: LucideIcons.shieldCheck,
                        title: 'Keep locked',
                        subtitle: 'Ask to unlock before any change',
                        value: d.locked,
                        onChanged: guarded
                            ? null
                            : (b) async {
                                d.locked = b;
                                _unlocked = false;
                                await v.save();
                              },
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: PillButton(
                            label: 'Edit details',
                            icon: LucideIcons.slidersHorizontal,
                            dark: false,
                            height: 48,
                            onTap: () => gated(() => showUploadSheet(context, editing: d)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: PillButton(
                            label: 'Delete',
                            icon: LucideIcons.trash2,
                            dark: false,
                            danger: true,
                            height: 48,
                            onTap: () => gated(() => _delete(v, d)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Row(
          children: [
            Expanded(
              child: PillButton(
                label: 'Open document',
                onTap: () => go(context, ViewerScreen(path: path, title: d.name, docId: d.id, profileId: d.profileId)),
              ),
            ),
            const SizedBox(width: 10),
            CircleBtn(
              icon: LucideIcons.externalLink,
              label: 'Open with another app',
              size: 60,
              onTap: () async {
                final err = await v.files.openExternal(path);
                if (err != null && context.mounted) toast(context, 'No app could open it: $err');
              },
            ),
          ],
        ),
      ),
    ),
    );
  }

  Future<void> _download(DocumentProvider v, Doc d) async {
    final ext = d.ext.isEmpty ? '' : '.${d.ext}';
    if (await v.files.saveCopy(v.absPath(d), fileName: '${d.name}$ext') && mounted) toast(context, 'Saved a copy');
  }

  Future<void> _share(DocumentProvider v, Doc d) async {
    final path = v.absPath(d);
    if (!d.isImage || d.sizeBytes < 600 * 1024) return v.files.share([path], text: d.name);
    final small = await pickFromSheet<bool>(
      context,
      title: 'Share ${d.name}',
      options: {
        false: ('Original · ${fmtSize(d.sizeBytes)}', LucideIcons.image),
        true: ('Smaller copy for chats & email', LucideIcons.minimize2),
      },
    );
    if (small == false) await v.files.share([path], text: d.name);
    if (small == true && mounted) {
      final small = await runBusy(context, () => v.files.compressImage(path));
      if (small != null) await v.files.share([small], text: d.name);
    }
  }

  /// The old copy moves to History, so the page goes on with the new one.
  Future<void> _replace(Doc d) async {
    final renewed = await showUploadSheet(context, replacing: d);
    if (renewed == null || !mounted) return;
    setState(() {
      _docId = renewed.id;
      _unlocked = false;
    });
  }

  Future<void> _rename(DocumentProvider v, Doc d) async {
    final name = await askText(context, title: 'Rename document', initial: d.name);
    if (name == null) return;
    d.name = name;
    await v.save();
  }

  Future<void> _delete(DocumentProvider v, Doc d) async {
    if (!await confirm(
      context,
      title: 'Delete ${d.name}?',
      body: 'The file is removed from your vault folder. You can undo for a few seconds.',
    )) {
      return;
    }
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    v.deleteDocLater(d);
    offerUndo(messenger, '${d.name} deleted', v.undoDelete);
  }
}

class _Info extends StatelessWidget {
  const _Info(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: context.colors.surface, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 13, color: context.colors.muted)),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// Dark header showing the first page / the photo.
class _Preview extends StatelessWidget {
  const _Preview({required this.doc, required this.path});

  final Doc doc;
  final String path;

  @override
  Widget build(BuildContext context) {
    Widget page;
    if (!File(path).existsSync()) {
      page = const _Missing();
    } else if (doc.isImage) {
      page = Image(image: thumbnail(File(path), doc.id, 800), fit: BoxFit.cover, errorBuilder: (_, _, _) => const _Missing());
    } else if (doc.isPdf) {
      page = PdfDocumentViewBuilder.file(
        path,
        errorBuilder: (context, _, _) =>
            Center(child: Icon(CategoryStyle.of(doc.category).icon, size: 64, color: context.colors.onPaper)),
        builder: (context, pdf) => pdf == null
            ? Center(child: CircularProgressIndicator(color: context.colors.onStrongMuted))
            : PdfPageView(
                 document: pdf,
                 pageNumber: 1,
                 alignment: Alignment.topCenter,
                 backgroundColor: context.colors.paper,
               ),
      );
    } else {
      page = Center(child: Icon(CategoryStyle.of(doc.category).icon, size: 64, color: context.colors.onPaper));
    }
    return Semantics(
      label: 'Preview of ${doc.name}',
      child: ColoredBox(
        color: context.colors.preview,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: 110),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
              child: Container(color: context.colors.paper, width: 220, height: 250, child: page),
            ),
          ),
        ),
      ),
    );
  }
}

class _Missing extends StatelessWidget {
  const _Missing();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.all(16),
      child: Center(
        child: Text(
          'File missing from the vault folder',
          textAlign: TextAlign.center,
          style: TextStyle(color: context.colors.onPaper),
        ),
      ),
    );
  }
}
