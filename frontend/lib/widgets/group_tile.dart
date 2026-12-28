import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/category.dart';
import '../models/document.dart';
import '../models/document_group.dart';
import '../providers/document_provider.dart';
import '../screens/group_detail_screen.dart';
import '../utils/constants.dart';
import '../utils/theme.dart';
import 'document_tile.dart';
import 'ui.dart';

void openGroup(BuildContext context, Group g) => go(context, GroupDetailScreen(groupId: g.id));

/// 220×136 card in the home "Pinned" strip. [item] is a [Group] or [Doc].
class PinnedCard extends StatelessWidget {
  const PinnedCard({super.key, required this.item, this.dark = false});

  final Object item;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final vault = context.read<DocumentProvider>();
    final String title;
    final String sub;
    final String category;
    final CategoryStyle style;
    final VoidCallback onTap;
    if (item case final Group g) {
      title = g.name;
      sub = '${g.category} · ${plural(vault.docsInGroup(g.id).length, 'file')}';
      category = g.category;
      style = CategoryStyle.of(category);
      onTap = () => openGroup(context, g);
    } else {
      final d = item as Doc;
      title = d.name;
      sub = '${d.category} · ${d.ext.toUpperCase()}';
      category = d.category;
      style = CategoryStyle.of(category);
      onTap = () => openDoc(context, d);
    }
    final fg = dark ? context.colors.onStrong : context.colors.ink;
    final (badgeBg, badgeFg) = context.colors.category(category);
    return SizedBox(
      width: 220,
      child: Tile(
        onTap: onTap,
        color: dark ? context.colors.strong : context.colors.surface,
        radius: 28,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconBadge(icon: style.icon, bg: badgeBg, fg: badgeFg, radius: 16),
                const Spacer(),
                Semantics(
                  label: 'Pinned',
                  child: Icon(Icons.favorite, size: 24, color: fg),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: fg),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: dark ? context.colors.onStrongMuted : context.colors.muted),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class GroupRow extends StatelessWidget {
  const GroupRow({super.key, required this.group});

  final Group group;

  @override
  Widget build(BuildContext context) {
    final vault = context.read<DocumentProvider>();
    final (badgeBg, badgeFg) = context.colors.category(group.category);
    final owner = vault.profileById(group.profileId);
    final n = vault.docsInGroup(group.id).length;
    return Tile(
      onTap: () => openGroup(context, group),
      child: Row(
        children: [
          IconBadge(icon: LucideIcons.folder, bg: badgeBg, fg: badgeFg),
          const SizedBox(width: 12),
          Expanded(
            child: TwoLine(
              title: group.name,
              subtitle: '${group.category} · ${owner?.label ?? ''} · ${plural(n, 'file')}',
              titleSize: 16,
            ),
          ),
          if (group.pinned) const Padding(padding: EdgeInsets.only(left: 8), child: Icon(Icons.favorite, size: 18)),
          const SizedBox(width: 4),
          const Chevron(),
        ],
      ),
    );
  }
}
