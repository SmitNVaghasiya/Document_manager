import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:provider/provider.dart';

import '../providers/document_provider.dart';
import '../services/file_service.dart';
import '../utils/theme.dart';
import '../widgets/ui.dart';

/// Full-screen in-app viewer: PDFs (zoom, scroll) and images (pinch zoom).
class ViewerScreen extends StatelessWidget {
  const ViewerScreen({super.key, required this.path, required this.title, this.profileId});

  final String path;
  final String title;
  final String? profileId;

  @override
  Widget build(BuildContext context) {
    final files = context.read<DocumentProvider>().files;
    Widget body;
    if (isPdfPath(path)) {
      body = PdfViewer.file(path, params: PdfViewerParams(backgroundColor: context.colors.preview));
    } else if (isImagePath(path)) {
      body = InteractiveViewer(maxScale: 6, child: Center(child: Image.file(File(path))));
    } else {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: EmptyState(
            icon: LucideIcons.fileText,
            title: 'No preview for this file type',
            body: 'Open it with another app on your device.',
            action: PillButton(label: 'Open with…', height: 52, onTap: () => files.openExternal(path)),
          ),
        ),
      );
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
            onPressed: () => files.openExternal(path),
          ),
        ],
      ),
      body: body,
    ),
    );
  }
}
