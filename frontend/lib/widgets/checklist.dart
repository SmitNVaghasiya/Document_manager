import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/category.dart';
import '../models/document.dart';
import '../providers/document_provider.dart';
import '../screens/profile_edit_screen.dart';
import '../screens/storage_screen.dart';
import '../screens/upload_screen.dart';
import '../utils/constants.dart';
import '../utils/theme.dart';
import 'ui.dart';

const _labels = {
  StartStep.document: 'Add your first document',
  StartStep.person: 'Add a family member',
  StartStep.backup: 'Save a backup outside the app',
  StartStep.reminder: 'Add an expiry date to get a reminder',
};

/// First steps on Home. Ticks itself from the vault, can be hidden, goes away when finished.
class GettingStarted extends StatelessWidget {
  const GettingStarted({super.key});

  @override
  Widget build(BuildContext context) {
    final v = context.watch<DocumentProvider>();
    final done = v.stepsDone;
    final next = StartStep.values.where((s) => !done.contains(s)).firstOrNull;
    return Tile(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TwoLine(
                  title: 'Getting started',
                  subtitle: '${done.length} of ${StartStep.values.length} done',
                  titleSize: 16,
                ),
              ),
              CircleBtn(
                icon: LucideIcons.x,
                label: 'Hide getting started',
                bg: Colors.transparent,
                iconSize: 18,
                onTap: v.hideChecklist,
              ),
            ],
          ),
          for (final step in StartStep.values)
            _Step(
              label: _labels[step]!,
              done: done.contains(step),
              next: step == next,
              onTap: () => _start(context, step),
            ),
        ],
      ),
    );
  }

  Future<void> _start(BuildContext context, StartStep step) async {
    final v = context.read<DocumentProvider>();
    switch (step) {
      case StartStep.document:
        await showUploadSheet(context);
      case StartStep.person:
        go(context, ProfileEditScreen(profile: v.newProfile()));
      case StartStep.backup:
        await backUpNow(context);
      case StartStep.reminder:
        // Grouped and locked documents are edited behind their own unlock, so they are not offered here.
        final undated = v.sorted(
          v.allDocs.where((d) => d.expiry == null && d.groupId == null && !d.locked),
          SortOrder.newest,
        );
        if (undated.isEmpty) {
          await showUploadSheet(context);
          return;
        }
        final doc = await pickFromSheet<Doc>(
          context,
          title: 'Which one expires?',
          options: {for (final d in undated.take(6)) d: (d.name, CategoryStyle.of(d.category).icon)},
        );
        if (doc != null && context.mounted) await showUploadSheet(context, editing: doc);
    }
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.label, required this.done, required this.next, required this.onTap});

  final String label;
  final bool done;
  final bool next;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      checked: done,
      child: InkWell(
        onTap: done ? null : onTap,
        borderRadius: BorderRadius.circular(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              Icon(
                done ? LucideIcons.circleCheck : LucideIcons.circle,
                size: 22,
                color: done
                    ? context.colors.ok
                    : next
                    ? context.colors.ink
                    : context.colors.dashed,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: next ? FontWeight.w700 : FontWeight.w500,
                    color: done ? context.colors.muted : context.colors.ink,
                  ),
                ),
              ),
              if (!done) const Padding(padding: EdgeInsets.all(8), child: Icon(LucideIcons.chevronRight, size: 18)),
            ],
          ),
        ),
      ),
    );
  }
}
