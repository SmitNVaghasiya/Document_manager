import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../providers/document_provider.dart';
import '../utils/theme.dart';
import '../widgets/document_tile.dart';
import '../widgets/group_tile.dart';
import '../widgets/ui.dart';

/// Home search pill. Flutter's [SearchAnchor] opens the full-screen
/// search view; results come from [DocumentProvider.search].
class DocSearchBar extends StatelessWidget {
  const DocSearchBar({super.key, this.trailing});

  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return SearchAnchor(
      viewBackgroundColor: context.colors.bg,
      viewHintText: 'Search name, category or person',
      viewElevation: 0,
      headerTextStyle: TextStyle(fontSize: 16, color: context.colors.ink),
      builder: (context, controller) => Semantics(
        container: true,
        button: true,
        label: 'Search documents', // the hint is only drawn, a screen reader does not get it
        onTap: controller.openView,
        child: SearchBar(
          hintText: 'Search documents',
          onTap: controller.openView,
          readOnly: true, // else it takes the focus back later and the keyboard covers the bottom bar
          leading: const Padding(padding: EdgeInsets.only(left: 6), child: Icon(LucideIcons.search, size: 22)),
          trailing: [?trailing],
          elevation: const WidgetStatePropertyAll(0),
          backgroundColor: WidgetStatePropertyAll(context.colors.surface),
          constraints: const BoxConstraints(minHeight: 56),
          padding: const WidgetStatePropertyAll(EdgeInsets.only(left: 14, right: 6)),
          hintStyle: WidgetStatePropertyAll(TextStyle(fontSize: 16, color: context.colors.muted)),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
        ),
      ),
      suggestionsBuilder: (context, controller) {
        final v = context.read<DocumentProvider>();
        final q = controller.text.trim().toLowerCase();
        if (q.isEmpty) return const [];
        final groups = v.groups.where((g) => g.name.toLowerCase().contains(q));
        final docs = v.search(q);
        if (groups.isEmpty && docs.isEmpty) {
          return const [
            Padding(
              padding: EdgeInsets.all(20),
              child: EmptyState(
                icon: LucideIcons.searchX,
                title: 'No matches',
                body: 'Try another word, or switch profile on Home.',
              ),
            ),
          ];
        }
        Widget row(Widget child) => Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: child);
        return [
          const SizedBox(height: 8),
          for (final g in groups) row(GroupRow(group: g)),
          for (final d in docs)
            row(
              DocRow(
                doc: d,
                muted: d.isArchived,
                onTap: () {
                  controller.closeView(null);
                  openDoc(context, d);
                },
              ),
            ),
        ];
      },
    );
  }
}
