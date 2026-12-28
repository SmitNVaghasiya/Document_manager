import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:provider/provider.dart';

import '../providers/document_provider.dart';
import '../services/file_service.dart';
import '../utils/theme.dart';
import '../widgets/document_tile.dart' show docImage;
import '../widgets/ui.dart';

/// Full-screen in-app viewer: PDFs (zoom, scroll) and images (pinch zoom).
class ViewerScreen extends StatelessWidget {
  const ViewerScreen({super.key, required this.path, required this.title, this.docId = '', this.profileId});

  final String path;
  final String title;
  final String docId;
  final String? profileId;

  @override
  Widget build(BuildContext context) {
    final files = context.read<DocumentProvider>().files;
    Future<void> openWith() async {
      final err = await files.openExternal(path);
      if (err != null && context.mounted) toast(context, 'No app could open it: $err');
    }

    Widget other(String title) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: EmptyState(
            icon: LucideIcons.fileText,
            title: title,
            body: 'Open it with another app on your device.',
            action: PillButton(label: 'Open with…', height: 52, onTap: openWith),
          ),
        ),
      );
    Widget body;
    if (!File(path).existsSync()) {
      body = const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: EmptyState(
            icon: LucideIcons.searchX,
            title: 'File missing',
            body: 'It is no longer in the vault folder.',
          ),
        ),
      );
    } else if (isPdfPath(path)) {
      body = PdfViewer.file(
        path,
        params: PdfViewerParams(
          backgroundColor: context.colors.preview,
          errorBannerBuilder: (_, error, _, _) =>
              other(error is PdfPasswordException ? 'This PDF has a password' : 'This PDF could not be shown'),
        ),
      );
    } else if (isImagePath(path)) {
      body = InteractiveViewer(
        maxScale: 6,
        child: Center(
          child: Image(
            image: docImage(File(path), docId),
            errorBuilder: (_, _, _) => other('This photo could not be shown'),
          ),
        ),
      );
    } else {
      body = other('No preview for this file type');
    }
    return ProfileGuard(
      profileId: profileId,
      child: Scaffold(
      backgroundColor: context.colors.preview,
      appBar: AppBar(
        backgroundColor: context.colors.strong,
        foregroundColor: context.colors.onStrong,
        title: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        actions: [
          IconButton(
            tooltip: 'Share',
            icon: const Icon(LucideIcons.share2),
            onPressed: () => files.share([path], text: title),
          ),
          IconButton(
            tooltip: 'Open with another app',
            icon: const Icon(LucideIcons.externalLink),
            onPressed: openWith,
          ),
        ],
      ),
      body: body,
    ),
    );
  }
}
