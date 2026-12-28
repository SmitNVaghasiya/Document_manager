import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/document.dart';
import '../models/profile.dart';
import '../providers/document_provider.dart';
import '../utils/constants.dart';
import '../utils/theme.dart';
import '../widgets/custom_app_bar.dart';
import '../widgets/document_tile.dart';
import '../widgets/ui.dart';
import 'profile_edit_screen.dart';

class FamilyScreen extends StatelessWidget {
  const FamilyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final v = context.watch<DocumentProvider>();
    void edit(Profile p) => go(context, ProfileEditScreen(profile: p));

    return AppPage(
      header: TopBar(
        title: 'Family',
        trailing: CircleBtn(
          icon: LucideIcons.userPlus,
          label: 'Add family member',
          bg: context.colors.ink,
          fg: context.colors.onInk,
          onTap: () => edit(v.newProfile()),
        ),
      ),
      bottom: PillButton(label: 'Add family member', icon: LucideIcons.plus, onTap: () => edit(v.newProfile())),
      children: [
        Text(
          'One app for everyone at home. Each person has their own documents, reminders and optional lock.',
          style: TextStyle(fontSize: 15, color: context.colors.muted, height: 1.5),
        ),
        for (final p in v.profiles) _ProfileRow(profile: p, onTap: () => edit(p)),
        const NoteRow(
          icon: LucideIcons.folderTree,
          child: Text(
            'Each profile is its own folder on your phone, so backups stay sorted by person.',
            style: TextStyle(fontSize: 14, height: 1.4),
          ),
        ),
      ],
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({required this.profile, required this.onTap});

  final Profile profile;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final v = context.read<DocumentProvider>();
    final n = v.docCount(profile.id);
    final mine = v.data.docs.where(
      (d) => d.profileId == profile.id && !d.isArchived && d.expiry != null && !v.isDeleting(d.id),
    ).toList()
      ..sort((a, b) => a.expiry!.compareTo(b.expiry!));
    // A locked person's row says nothing about what they keep.
    final urgent = mine
        .where((d) => v.isUnlocked(profile))
        .where((d) => const {ExpiryState.soon, ExpiryState.expired}.contains(v.expiryState(d)))
        .firstOrNull;
    final badge = urgent == null ? null : expiryPill(context, v, urgent, withName: true, height: 24);

    return Tile(
      onTap: onTap,
      radius: 24,
      padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
      child: Row(
        children: [
          Avatar(profile, size: 56),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: profile.name,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                      ),
                      if (profile.isMe)
                        TextSpan(
                          text: ' · You',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: context.colors.muted),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 3),
                Text(plural(n, 'document'), style: TextStyle(fontSize: 14, color: context.colors.muted)),
                if (badge != null) ...[const SizedBox(height: 3), badge],
              ],
            ),
          ),
          if (profile.locked)
            Padding(
              padding: EdgeInsets.only(right: 8),
              child: Icon(LucideIcons.lock, size: 18, color: context.colors.muted),
            ),
          const Chevron(),
        ],
      ),
    );
  }
}
