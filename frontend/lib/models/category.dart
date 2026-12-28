import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Icon of a document category. Its colours are in the theme: `context.colors.category(name)`.
class CategoryStyle {
  const CategoryStyle(this.icon);
  final IconData icon;

  static const defaults = ['Education', 'Medical', 'ID', 'Property', 'Finance', 'Vehicle', 'Other'];

  static const _styles = {
    'Education': CategoryStyle(LucideIcons.graduationCap),
    'Medical': CategoryStyle(LucideIcons.squarePlus),
    'ID': CategoryStyle(LucideIcons.idCard),
    'Property': CategoryStyle(LucideIcons.house),
    'Finance': CategoryStyle(LucideIcons.wallet),
    'Vehicle': CategoryStyle(LucideIcons.car),
  };
  static const _fallback = CategoryStyle(LucideIcons.folder);

  static CategoryStyle of(String category) => _styles[category] ?? _fallback;
}
