import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:intl/intl.dart';

abstract final class AppConstants {
  static const appName = 'DocVault';
  static const vaultFolderName = 'DocVault';
  static const manifestName = 'docvault.json';
  static const historyFolder = 'History';
  static const manifestVersion = 1;

  // Device-only preferences (the vault itself lives in docvault.json).
  static const prefVaultPath = 'vault_path';
  static const prefSort = 'sort_order';
  static const prefAppLock = 'app_lock';
  static const prefLastBackup = 'last_backup';
  static const prefChecklistHidden = 'checklist_hidden';
  static const prefTheme = 'theme_mode';
  static const prefDraft = 'upload_draft';

  static const relations = ['Parent', 'Spouse', 'Child', 'Sibling', 'Other'];
  static const remindOptions = {7: '1 week', 14: '2 weeks', 30: '1 month'};
  static const snoozeDays = 7;
}

enum SortOrder {
  priority('Pinned first'),
  newest('Newest first'),
  oldest('Oldest first'),
  name('Name A–Z'),
  expiry('Expiring soonest');

  const SortOrder(this.label);
  final String label;
}

final _date = DateFormat('d MMM yyyy');
String fmtDate(DateTime d) => _date.format(d);

String fmtSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
  if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
}

String plural(int n, String word) => '$n $word${n == 1 ? '' : 's'}';

String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.characters.first.toUpperCase();
  return (parts.first.characters.first + parts.last.characters.first).toUpperCase();
}
