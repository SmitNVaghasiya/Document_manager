import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../utils/theme.dart';
import 'ui.dart';

/// Header row from the design: round back button, centred title, optional action.
class TopBar extends StatelessWidget {
  const TopBar({super.key, required this.title, this.subtitle, this.trailing, this.onBack, this.showBack = true});

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onBack;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (showBack)
          CircleBtn(icon: LucideIcons.chevronLeft, label: 'Back', onTap: onBack ?? () => Navigator.maybePop(context))
        else
          const SizedBox(width: 48),
        Expanded(
          child: Column(
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
                ),
              ],
            ],
          ),
        ),
        trailing ?? const SizedBox(width: 48),
      ],
    );
  }
}

/// Standard page: grey background, safe area, 20px gutters, optional bottom bar.
class AppPage extends StatelessWidget {
  const AppPage({super.key, required this.children, this.bottom, this.gap = 16, this.header});

  final Widget? header;
  final List<Widget> children;
  final Widget? bottom;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            if (header != null) Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: header),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(20, header == null ? 12 : gap, 20, bottom == null ? 32 : 120),
                children: [
                  for (var i = 0; i < children.length; i++) ...[if (i > 0) SizedBox(height: gap), children[i]],
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: bottom == null
          ? null
          : SafeArea(minimum: const EdgeInsets.fromLTRB(20, 8, 20, 20), child: bottom!),
    );
  }
}
