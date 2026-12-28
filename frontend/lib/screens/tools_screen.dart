import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path/path.dart' as p;
import 'package:pdfrx/pdfrx.dart';
import 'package:provider/provider.dart';

import '../providers/document_provider.dart';
import '../utils/constants.dart';
import '../utils/theme.dart';
import '../widgets/custom_app_bar.dart';
import '../widgets/ui.dart';
import 'upload_screen.dart';

/// Separate workspace for PDF/image tools. Works on copies, never on vault files.
class ToolsScreen extends StatelessWidget {
  const ToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final v = context.read<DocumentProvider>();
    final files = v.files;

    Future<void> photosToPdf() async {
      final picked = await files.pickFiles(imagesOnly: true);
      if (picked.isEmpty || !context.mounted) return;
      final out = await runBusy(context, () => files.combinePicked(picked, 'Photos'));
      if (out != null && context.mounted) {
        await showToolResult(context, out, '${plural(picked.length, 'photo')} → 1 PDF');
      }
    }

    Future<void> merge() async {
      final picked = await files.pickFiles(pdfOnly: true);
      if (!context.mounted || picked.isEmpty) return;
      if (picked.length < 2) return toast(context, 'Pick at least two PDFs');
      final out = await runBusy(context, () => files.combinePicked(picked, 'Merged'));
      if (out != null && context.mounted) await showToolResult(context, out, '${picked.length} PDFs merged');
    }

    Future<void> extract() async {
      final picked = await files.pickFiles(pdfOnly: true);
      if (picked.isEmpty || !context.mounted) return;
      final path = await files.materialize(picked.first);
      if (context.mounted) {
        go(context, ExtractPagesScreen(pdfPath: path, name: picked.first.name));
      }
    }

    Future<void> compress() async {
      final picked = await files.pickFiles(imagesOnly: true);
      if (picked.isEmpty || !context.mounted) return;
      final src = await files.materialize(picked.first);
      final before = await File(src).length();
      if (!context.mounted) return;
      final out = await runBusy(context, () => files.compressImage(src));
      if (out == null || !context.mounted) return;
      final after = await File(out).length();
      if (context.mounted) await showToolResult(context, out, '${fmtSize(before)} → ${fmtSize(after)}');
    }

    return AppPage(
      header: const TopBar(title: 'PDF tools'),
      children: [
        Text(
          'Make PDFs and smaller copies without leaving the app. Tools work on copies, so your vault files are never changed here.',
          style: TextStyle(fontSize: 15, color: context.colors.muted, height: 1.5),
        ),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.15,
          children: [
            _ToolTile(
              icon: LucideIcons.images,
              title: 'Photos to PDF',
              body: 'Turn photos into one PDF',
              onTap: photosToPdf,
            ),
            _ToolTile(icon: LucideIcons.combine, title: 'Merge PDFs', body: 'Join PDFs in order', onTap: merge),
            _ToolTile(
              icon: LucideIcons.scissors,
              title: 'Extract pages',
              body: 'Keep only the pages you need',
              onTap: extract,
            ),
            _ToolTile(
              icon: LucideIcons.minimize2,
              title: 'Compress image',
              body: 'Smaller copy for sharing',
              onTap: compress,
            ),
          ],
        ),
        const NoteRow(
          icon: LucideIcons.info,
          child: Text(
            'To combine files already in your vault, open a group and tap Export PDF.',
            style: TextStyle(fontSize: 14, height: 1.4),
          ),
        ),
      ],
    );
  }
}

class _ToolTile extends StatelessWidget {
  const _ToolTile({required this.icon, required this.title, required this.body, required this.onTap});

  final IconData icon;
  final String title;
  final String body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tile(
      onTap: onTap,
      radius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(icon: icon, bg: context.colors.bg, fg: context.colors.ink),
          const Spacer(),
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(body, maxLines: 2, style: TextStyle(fontSize: 13, color: context.colors.muted)),
        ],
      ),
    );
  }
}

/// What to do with a tool's output file.
Future<void> showToolResult(BuildContext context, String path, String summary) async {
  final v = context.read<DocumentProvider>();
  final choice = await pickFromSheet<String>(
    context,
    title: 'Done',
    note: summary,
    options: {
      'vault': ('Save to vault', LucideIcons.filePlus),
      'share': ('Share', LucideIcons.share2),
      'save': ('Save a copy', LucideIcons.download),
    },
  );
  if (!context.mounted) return;
  switch (choice) {
    case 'vault':
      await showUploadSheet(context, files: [XFile(path)], name: p.basenameWithoutExtension(path));
    case 'share':
      await v.files.share([path]);
    case 'save':
      if (await v.files.saveCopy(path) && context.mounted) toast(context, 'Saved');
  }
}

class ExtractPagesScreen extends StatefulWidget {
  const ExtractPagesScreen({super.key, required this.pdfPath, required this.name});

  final String pdfPath;
  final String name;

  @override
  State<ExtractPagesScreen> createState() => _ExtractPagesScreenState();
}

class _ExtractPagesScreenState extends State<ExtractPagesScreen> {
  final _selected = <int>{};

  Future<void> _extract() async {
    final files = context.read<DocumentProvider>().files;
    final pages = _selected.toList()..sort();
    final base = p.basenameWithoutExtension(widget.name);
    final out = await runBusy(
      context,
      () async => files.extractPages(widget.pdfPath, pages, await files.tempPath('$base (pages).pdf')),
    );
    if (out != null && mounted) await showToolResult(context, out, '${plural(pages.length, 'page')} extracted');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: TopBar(title: 'Extract pages', subtitle: 'Tap the pages to keep'),
            ),
            Expanded(
              child: PdfDocumentViewBuilder.file(
                widget.pdfPath,
                errorBuilder: (_, error, _) => Center(
                  child: Text(
                    error is PdfPasswordException ? 'This PDF has a password' : 'This PDF could not be opened',
                    style: TextStyle(color: context.colors.muted),
                  ),
                ),
                builder: (context, doc) {
                  if (doc == null) return const Center(child: CircularProgressIndicator());
                  return GridView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 0.72,
                    ),
                    itemCount: doc.pages.length,
                    itemBuilder: (_, i) {
                      final n = i + 1;
                      final on = _selected.contains(n);
                      return Semantics(
                        selected: on,
                        button: true,
                        label: 'Page $n',
                        child: GestureDetector(
                          onTap: () => setState(() => on ? _selected.remove(n) : _selected.add(n)),
                          child: Container(
                            decoration: BoxDecoration(
                              color: context.colors.paper,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                 color: on ? context.colors.ink : context.colors.line,
                                 width: on ? 3 : 1,
                               ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: PdfPageView(document: doc, pageNumber: n, maximumDpi: 72),
                                ),
                                Positioned(
                                  right: 6,
                                  bottom: 6,
                                  child: StatusPill(
                                    '$n',
                                    bg: on ? context.colors.ink : context.colors.line,
                                    fg: on ? context.colors.onInk : context.colors.ink,
                                    height: 24,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: PillButton(
          label: _selected.isEmpty ? 'Select pages' : 'Extract ${plural(_selected.length, 'page')}',
          onTap: _selected.isEmpty ? null : _extract,
        ),
      ),
    );
  }
}
