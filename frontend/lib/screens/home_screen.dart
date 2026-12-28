import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../providers/document_provider.dart';
import '../utils/constants.dart';
import '../utils/theme.dart';
import '../widgets/checklist.dart';
import '../widgets/document_tile.dart';
import '../widgets/group_tile.dart';
import '../widgets/ui.dart';
import 'profile_edit_screen.dart';
import 'search_screen.dart';
import 'shell.dart';
import 'upload_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final v = context.watch<DocumentProvider>();
    final pinned = v.pinnedItems;
    final recent = v.recent;
    final active = v.activeProfile;
    final locked = v.profiles.any((pr) => !v.isUnlocked(pr) && v.docCount(pr.id) > 0);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, navClearance),
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                label: 'Viewing documents for ${active?.label ?? 'Everyone'}. Change family member',
                child: InkWell(
                  onTap: () => showProfileSwitcher(context),
                  borderRadius: BorderRadius.circular(16),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('Hello, ${v.me.name}', style: TextStyle(fontSize: 13, color: context.colors.muted)),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                active?.label ?? 'Everyone',
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.headlineSmall,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(LucideIcons.chevronDown, size: 22),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Profile and settings',
              onPressed: () => shellTab.value = Tabs.more,
              style: IconButton.styleFrom(backgroundColor: context.colors.ink, fixedSize: const Size.square(52)),
              icon: Text(
                initials(v.me.name),
                textScaler: TextScaler.noScaling,
                style: TextStyle(color: context.colors.onInk, fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        DocSearchBar(
          trailing: CircleBtn(
            icon: LucideIcons.slidersHorizontal,
            label: 'Filter and sort',
            bg: context.colors.bg,
            size: 44,
            iconSize: 20,
            onTap: () => showSortSheet(context),
          ),
        ),
        if (v.attentionCount > 0 && !v.bannerDismissed) ...[const SizedBox(height: 16), const _ExpiryBanner()],
        if (v.showChecklist) ...[const SizedBox(height: 16), const GettingStarted()],
        if (pinned.isNotEmpty) ...[
          const SizedBox(height: 16),
          const SectionTitle('Pinned'),
          const SizedBox(height: 16),
          SizedBox(
            height: 76 + MediaQuery.textScalerOf(context).scale(60), // 136 at normal text size
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: pinned.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (_, i) => PinnedCard(item: pinned[i], dark: i == 0),
            ),
          ),
        ],
        // A brand new vault needs one invitation to add a document, not two.
        if (v.data.docs.isNotEmpty || !v.showChecklist) ...[
          const SizedBox(height: 16),
          SectionTitle(
            'Recent',
            trailing: recent.isEmpty ? null : LinkButton('See all', onTap: () => shellTab.value = Tabs.library),
          ),
          const SizedBox(height: 16),
          if (recent.isEmpty)
            EmptyState(
              icon: LucideIcons.filePlus,
              title: active != null
                  ? 'Nothing here yet'
                  : locked
                  ? 'Locked documents are hidden'
                  : 'Your vault is empty',
              body: active == null && locked
                  ? 'Tap the name at the top and choose a person to unlock them.'
                  : 'Take a photo or choose a file. DocVault keeps it sorted, reminds you before it expires and backs it up as a plain folder.',
              action: PillButton(
                label: 'Add document',
                icon: LucideIcons.plus,
                height: 52,
                onTap: () => showUploadSheet(context),
              ),
            )
          else
            Gapped([for (final d in recent) DocRow(doc: d)]),
        ],
      ],
    );
  }
}

class _ExpiryBanner extends StatelessWidget {
  const _ExpiryBanner();

  @override
  Widget build(BuildContext context) {
    final v = context.watch<DocumentProvider>();
    final expired = v.expired;
    final soon = v.expiringSoon;
    final first = expired.isNotEmpty ? expired.first : soon.first;
    final whose = v.profileById(first.profileId)?.possessive(first.name.toLowerCase()) ?? first.name;
    final title = expired.isEmpty
        ? '${plural(soon.length, 'document')} expiring soon'
        : soon.isEmpty
        ? '${plural(expired.length, 'document')} expired'
        : '${v.attentionCount} documents need attention';
    return Tile(
      color: context.colors.warnBg,
      radius: 22,
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      onTap: () => shellTab.value = Tabs.reminders,
      child: Row(
        children: [
          IconBadge(
            icon: LucideIcons.clock,
            bg: context.colors.surface,
            fg: context.colors.accent,
            size: 40,
            radius: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TwoLine(
              title: title,
              subtitle: '$whose · ${expiryText(first)}',
              subtitleColor: context.colors.accent,
            ),
          ),
          CircleBtn(
            icon: LucideIcons.x,
            label: 'Dismiss expiry banner',
            bg: Colors.transparent,
            size: 44,
            iconSize: 18,
            onTap: v.dismissBanner,
          ),
        ],
      ),
    );
  }
}

Future<void> showProfileSwitcher(BuildContext context) {
  return showAppSheet<void>(
    context,
    title: 'Viewing documents for',
    builder: (ctx) {
      final v = ctx.watch<DocumentProvider>();
      Future<void> pick(String? id) async {
        final ok = await v.setActiveProfile(id);
        if (ok && ctx.mounted) Navigator.pop(ctx);
      }

      final total = v.profiles.fold<int>(0, (n, p) => n + v.docCount(p.id));
      return Column(
        children: [
          SheetOption(
            label: 'Everyone',
            selected: v.activeProfileId == null,
            trailingText: '$total',
            leading: IconBadge(
              icon: LucideIcons.users,
              bg: context.colors.line,
              fg: context.colors.ink,
              size: 40,
              radius: 20,
            ),
            onTap: () => pick(null),
          ),
          for (final p in v.profiles)
            SheetOption(
              label: p.label,
              selected: v.activeProfileId == p.id,
              trailingText: v.isUnlocked(p) ? '${v.docCount(p.id)}' : 'Locked',
              leading: Avatar(p),
              onTap: () => pick(p.id),
            ),
          const SizedBox(height: 4),
          PillButton(
            label: 'Add family member',
            icon: LucideIcons.plus,
            dark: false,
            height: 56,
            onTap: () {
              Navigator.pop(ctx);
              go(context, ProfileEditScreen(profile: v.newProfile()));
            },
          ),
        ],
      );
    },
  );
}

Future<void> showSortSheet(BuildContext context) {
  return showAppSheet<void>(
    context,
    title: 'Sort documents',
    builder: (ctx) {
      final v = ctx.watch<DocumentProvider>();
      return Column(
        children: [
          for (final s in SortOrder.values)
            SheetOption(
              label: s.label,
              selected: v.sort == s,
              onTap: () {
                v.setSort(s);
                Navigator.pop(ctx);
              },
            ),
        ],
      );
    },
  );
}
