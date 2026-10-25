import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Look of a document category: icon plus its tinted background/foreground.
class CategoryStyle {
  const CategoryStyle(this.icon, this.bg, this.fg);
  final IconData icon;
  final Color bg;
  final Color fg;

  static const defaults = ['Education', 'Medical', 'ID', 'Property', 'Finance', 'Vehicle', 'Other'];

  static const _styles = {
    'Education': CategoryStyle(LucideIcons.graduationCap, Color(0xFFDCE8FF), Color(0xFF2B4C9B)),
    'Medical': CategoryStyle(LucideIcons.squarePlus, Color(0xFFFFE1DA), Color(0xFFA13A22)),
    'ID': CategoryStyle(LucideIcons.idCard, Color(0xFFFFF0C9), Color(0xFF7A4F00)),
    'Property': CategoryStyle(LucideIcons.house, Color(0xFFE2F1E4), Color(0xFF2F6B3A)),
    'Finance': CategoryStyle(LucideIcons.wallet, Color(0xFFEDE4FF), Color(0xFF5B3A9B)),
    'Vehicle': CategoryStyle(LucideIcons.car, Color(0xFFD9F2F0), Color(0xFF0F5F58)),
  };
  static const _fallback = CategoryStyle(LucideIcons.folder, Color(0xFFE8E9EA), Color(0xFF4A4D50));

  static CategoryStyle of(String category) => _styles[category] ?? _fallback;
}
