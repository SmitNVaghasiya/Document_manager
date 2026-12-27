import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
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
    final style = CategoryStyle.of(doc.category);
    final sub =
        subtitle ??
        '${doc.category} · ${vault.ownerLabel(doc)} · ${doc.expiry != null ? 'Expires ${fmtDate(doc.expiry!)}' : 'Added ${fmtDate(doc.addedAt)}'}';
    return Tile(
      color: muted ? AppColors.line : AppColors.surface,
      onTap: onTap ?? () => openDoc(context, doc),
      child: Row(
        children: [
          IconBadge(
            icon: style.icon,
            bg: muted ? AppColors.surface : style.bg,
            fg: muted ? AppColors.muted2 : style.fg,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TwoLine(
              title: doc.name,
              subtitle: sub,
              titleSize: 16,
              subtitleColor: muted ? AppColors.muted2 : AppColors.muted,
            ),
          ),
          if (doc.pinned && trailing == null) const Icon(Icons.favorite, size: 18, color: AppColors.ink),
          ?trailing,
        ],
      ),
    );
  }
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
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.accent),
        ),
        Text(days == 1 ? 'day left' : 'days left', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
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
Widget? expiryPill(DocumentProvider v, Doc d, {double height = 30, bool withName = false}) {
  final left = d.daysLeft() ?? 0;
  return switch (v.expiryState(d)) {
    ExpiryState.expired => StatusPill(
      withName ? '${d.name} expired' : 'Expired',
      bg: AppColors.dangerBg,
      fg: AppColors.danger,
      height: height,
    ),
    ExpiryState.soon => StatusPill(
      withName ? '${d.name} · ${expiryText(d)}' : (left == 0 ? 'Expires today' : 'Expires in ${plural(left, 'day')}'),
      height: height,
    ),
    ExpiryState.valid => withName ? null : StatusPill('Valid', bg: AppColors.okBg, fg: AppColors.ok, height: height),
    ExpiryState.none => null,
  };
}

void openDoc(BuildContext context, Doc doc) => go(context, DocumentViewScreen(docId: doc.id));

const chevron = Icon(LucideIcons.chevronRight, size: 20, color: AppColors.muted);
