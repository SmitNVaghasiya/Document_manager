import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/category.dart';
import '../models/document.dart';
import '../providers/document_provider.dart';
import '../screens/document_view_screen.dart';
import '../utils/constants.dart';
import '../utils/theme.dart';
import 'ui.dart';

/// "Blood test report / Medical · Dad · Added 22 Oct 2026" row.
class DocRow extends StatelessWidget {
  const DocRow({super.key, required this.doc, this.subtitle, this.trailing, this.onTap, this.muted = false});

  final Doc doc;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final vault = context.read<DocumentProvider>();
    final sub =
        subtitle ??
        '${doc.category} · ${vault.ownerLabel(doc)} · ${doc.expiry != null ? 'Expires ${fmtDate(doc.expiry!)}' : 'Added ${fmtDate(doc.addedAt)}'}';
    return Tile(
      color: muted ? context.colors.line : context.colors.surface,
      onTap: onTap ?? () => openDoc(context, doc),
      child: Row(
        children: [
          DocIcon(doc, muted: muted),
          const SizedBox(width: 12),
          Expanded(
            child: TwoLine(
              title: doc.name,
              subtitle: sub,
              titleSize: 16,
              subtitleColor: muted ? context.colors.muted2 : context.colors.muted,
            ),
          ),
          if (doc.pinned && trailing == null) Icon(Icons.favorite, size: 18, color: context.colors.ink),
          ?trailing,
        ],
      ),
    );
  }
}

/// The picture at the start of a row: a small copy of an image document, otherwise the category icon.
/// Nothing is written to disk: the small copy only lives in Flutter's memory cache.
/// A locked person's documents never get one, unlocked or not.
class DocIcon extends StatelessWidget {
  const DocIcon(this.doc, {super.key, this.muted = false});

  final Doc doc;
  final bool muted;

  static const size = 44.0;

  @override
  Widget build(BuildContext context) {
    final vault = context.read<DocumentProvider>();
    final (bg, fg) = context.colors.category(doc.category);
    final icon = IconBadge(
      icon: CategoryStyle.of(doc.category).icon,
      bg: muted ? context.colors.surface : bg,
      fg: muted ? context.colors.muted2 : fg,
    );
    if (!doc.isImage || (vault.profileById(doc.profileId)?.locked ?? false)) return icon;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Image(
        image: thumbnail(File(vault.absPath(doc)), doc.id, (size * MediaQuery.devicePixelRatioOf(context)).round()),
        width: size,
        height: size,
        fit: BoxFit.cover,
        excludeFromSemantics: true,
        frameBuilder: (_, image, frame, loadedAtOnce) => frame == null && !loadedAtOnce ? icon : image,
        errorBuilder: (_, _, _) => icon, // missing or unreadable file
      ),
    );
  }
}

/// The image decoded only [width] pixels wide, so a long list does not hold full photos in memory.
ImageProvider thumbnail(File file, String docId, int width) => ResizeImage(_DocImage(file, docId), width: width);

/// The whole image, for the viewer.
ImageProvider docImage(File file, String docId) => _DocImage(file, docId);

/// Cached by document as well as by path: a later document can get a deleted one's file name.
class _DocImage extends FileImage {
  const _DocImage(super.file, this.docId);

  final String docId;

  @override
  bool operator ==(Object other) => other is _DocImage && other.docId == docId && super == other;

  @override
  int get hashCode => Object.hash(super.hashCode, docId);
}

/// Days-left counter shown on reminder rows.
class DaysLeft extends StatelessWidget {
  const DaysLeft(this.days, {super.key});

  final int days;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          '$days',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: context.colors.accent),
        ),
        Text(days == 1 ? 'day left' : 'days left', style: TextStyle(fontSize: 12, color: context.colors.muted)),
      ],
    );
  }
}

/// "18 days left" / "expires today" / "expired 3 Oct 2026".
String expiryText(Doc d) {
  final left = d.daysLeft();
  if (left == null) return '';
  if (left < 0) return 'expired ${fmtDate(d.expiry!)}';
  if (left == 0) return 'expires today';
  return '${plural(left, 'day')} left';
}

/// Coloured pill for a document's expiry (null when nothing to show).
/// [withName] gives the compact "Passport · 18 days left" form.
Widget? expiryPill(BuildContext context, DocumentProvider v, Doc d, {double height = 30, bool withName = false}) {
  final left = d.daysLeft() ?? 0;
  return switch (v.expiryState(d)) {
    ExpiryState.expired => StatusPill(
      withName ? '${d.name} expired' : 'Expired',
      bg: context.colors.dangerBg,
      fg: context.colors.danger,
      height: height,
    ),
    ExpiryState.soon => StatusPill(
      withName ? '${d.name} · ${expiryText(d)}' : (left == 0 ? 'Expires today' : 'Expires in ${plural(left, 'day')}'),
      height: height,
    ),
    ExpiryState.valid =>
      withName ? null : StatusPill('Valid', bg: context.colors.okBg, fg: context.colors.ok, height: height),
    ExpiryState.none => null,
  };
}

void openDoc(BuildContext context, Doc doc) => go(context, DocumentViewScreen(docId: doc.id));
