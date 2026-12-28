import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../providers/document_provider.dart';
import '../widgets/document_tile.dart';
import '../widgets/group_tile.dart';
import '../widgets/ui.dart';
import 'home_screen.dart';
import 'shell.dart';
import 'upload_screen.dart';

/// Everything in the vault: documents or groups, filterable by category.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  bool _showGroups = false;
  String? _category;

  @override
  Widget build(BuildContext context) {
    final v = context.watch<DocumentProvider>();
    final allDocs = v.allDocs;
    final allGroups = v.groups;
    final used = {...allDocs.map((d) => d.category), ...allGroups.map((g) => g.category)}.toList()..sort();
    if (_category != null && !used.contains(_category)) _category = null;
    final docs = allDocs.where((d) => _category == null || d.category == _category).toList();
    final groups = allGroups.where((g) => _category == null || g.category == _category).toList();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, navClearance),
      children: [
        PageTitle(
          'Library',
          actions: [
            CircleBtn(
              icon: LucideIcons.folderPlus,
              label: 'New group',
              onTap: () async {
                final g = await showNewGroupSheet(context);
                if (g != null && context.mounted) openGroup(context, g);
              },
            ),
            CircleBtn(icon: LucideIcons.arrowUpDown, label: 'Sort', onTap: () => showSortSheet(context)),
          ],
        ),
        const SizedBox(height: 16),
        Segmented<bool>(
          options: {false: 'Documents · ${allDocs.length}', true: 'Groups · ${allGroups.length}'},
          value: _showGroups,
          onChanged: (b) => setState(() => _showGroups = b),
        ),
        if (used.isNotEmpty) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              children: [
                ChoicePill(label: 'All', selected: _category == null, onTap: () => setState(() => _category = null)),
                for (final c in used) ...[
                  const SizedBox(width: 8),
                  ChoicePill(label: c, selected: _category == c, onTap: () => setState(() => _category = c)),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        if (_showGroups) ...[
          if (groups.isEmpty)
            EmptyState(
              icon: LucideIcons.folderPlus,
              title: 'No groups yet',
              body:
                  'Groups keep related files together in your own order, like semester results or house tax receipts.',
              action: PillButton(
                label: 'New group',
                height: 52,
                onTap: () async {
                  final g = await showNewGroupSheet(context);
                  if (g != null && context.mounted) openGroup(context, g);
                },
              ),
            ),
          ...spaced([for (final g in groups) GroupRow(group: g)]),
        ] else ...[
          if (docs.isEmpty)
            EmptyState(
              icon: LucideIcons.fileText,
              title: 'No documents',
              body: 'Add one with the + button below.',
              action: PillButton(label: 'Add document', height: 52, onTap: () => showUploadSheet(context)),
            ),
          ...spaced([for (final d in docs) DocRow(doc: d)]),
        ],
      ],
    );
  }
}
