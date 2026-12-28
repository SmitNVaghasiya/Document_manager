import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../providers/document_provider.dart';
import '../utils/theme.dart';
import '../widgets/ui.dart';
import 'home_screen.dart';
import 'library_screen.dart';
import 'more_screen.dart';
import 'reminders_screen.dart';
import 'upload_screen.dart';

/// Selected bottom-nav tab. Screens set it to jump between tabs.
final shellTab = ValueNotifier<int>(0);

abstract final class Tabs {
  static const home = 0, library = 1, reminders = 2, more = 3;
}

/// Space to leave under scrolling content so the floating nav never covers it.
const navClearance = 124.0;

class Shell extends StatelessWidget {
  const Shell({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: shellTab,
      builder: (context, tab, _) => PopScope(
        canPop: tab == Tabs.home,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) shellTab.value = Tabs.home;
        },
        // Nav lives in bottomNavigationBar (not a Stack) so floating snackbars sit above it.
        child: Scaffold(
          extendBody: true,
          body: SafeArea(
            bottom: false,
            child: IndexedStack(
              index: tab,
              children: const [_PullToReload(HomeScreen()), _PullToReload(LibraryScreen()), RemindersScreen(), MoreScreen()],
            ),
          ),
          bottomNavigationBar: SafeArea(
            minimum: const EdgeInsets.fromLTRB(20, 0, 20, 28),
            child: _NavBar(tab: tab),
          ),
        ),
      ),
    );
  }
}

/// Pulling the page down reads the vault folder again.
class _PullToReload extends StatelessWidget {
  const _PullToReload(this.page);

  final Widget page;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async {
        try {
          await context.read<DocumentProvider>().reload();
        } catch (e) {
          if (context.mounted) toast(context, errorText(e));
        }
      },
      child: page,
    );
  }
}

class _NavBar extends StatelessWidget {
  const _NavBar({required this.tab});

  final int tab;

  @override
  Widget build(BuildContext context) {
    final alert = context.select<DocumentProvider, bool>((v) => v.attentionCount > 0);
    Widget item(int index, IconData icon, String label, {bool dot = false}) {
      final selected = tab == index;
      return IconButton(
        tooltip: label,
        isSelected: selected,
        onPressed: () => shellTab.value = index,
        style: IconButton.styleFrom(
          fixedSize: const Size.square(52),
          backgroundColor: selected ? context.colors.onStrong : Colors.transparent,
          foregroundColor: selected ? context.colors.strong : context.colors.onStrong,
        ),
        icon: Badge(
          isLabelVisible: dot,
          smallSize: 9,
          backgroundColor: context.colors.badge,
          child: Icon(icon, size: 24),
        ),
      );
    }

    return Container(
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(color: context.colors.strong, borderRadius: BorderRadius.circular(36)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          item(Tabs.home, LucideIcons.house, 'Home'),
          item(Tabs.library, LucideIcons.folder, 'Library'),
          IconButton(
            tooltip: 'Add document',
            onPressed: () => showUploadSheet(context),
            style: IconButton.styleFrom(
              fixedSize: const Size.square(52),
              foregroundColor: context.colors.onStrong,
              side: BorderSide(color: context.colors.muted, width: 1.5),
            ),
            icon: const Icon(LucideIcons.plus, size: 24),
          ),
          item(Tabs.reminders, LucideIcons.bell, 'Reminders', dot: alert),
          item(Tabs.more, LucideIcons.layoutGrid, 'More'),
        ],
      ),
    );
  }
}
