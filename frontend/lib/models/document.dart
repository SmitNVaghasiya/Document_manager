import 'package:path/path.dart' as p;

/// none = no date, valid = fine for now, soon = inside the reminder window.
enum ExpiryState { none, valid, soon, expired }

/// One stored file plus everything DocVault knows about it.
/// [path] is relative to the vault root (posix separators) so the vault
/// folder can be moved to another device and still resolve.
class Doc {
  Doc({
    required this.id,
    required this.name,
    required this.category,
    required this.profileId,
    required this.path,
    required this.addedAt,
    this.groupId,
    this.expiry,
    this.remind = true,
    this.pinnedAt,
    this.order = 0,
    this.sizeBytes = 0,
    this.pages = 1,
    this.locked = false,
    this.archivedAt,
    this.archivedNote,
    this.snoozedUntil,
  });

  final String id;
  String name;
  String category;
  String profileId;
  String? groupId;
  String path;
  final DateTime addedAt;
  DateTime? expiry;
  bool remind;
  DateTime? pinnedAt;
  int order;
  int sizeBytes;
  int pages;
  bool locked;
  DateTime? archivedAt;
  String? archivedNote;
  DateTime? snoozedUntil;

  bool get pinned => pinnedAt != null;
  bool get isArchived => archivedAt != null;
  String get ext => p.extension(path).replaceFirst('.', '').toLowerCase();
  bool get isPdf => ext == 'pdf';
  bool get isImage => const {'jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp', 'heic'}.contains(ext);

  /// Whole days until expiry (negative once expired), or null without a date.
  int? daysLeft([DateTime? now]) {
    final e = expiry;
    if (e == null) return null;
    final n = now ?? DateTime.now();
    return DateTime(e.year, e.month, e.day).difference(DateTime(n.year, n.month, n.day)).inDays;
  }

  bool isExpired([DateTime? now]) => (daysLeft(now) ?? 1) < 0;

  bool isSnoozed([DateTime? now]) => snoozedUntil != null && snoozedUntil!.isAfter(now ?? DateTime.now());

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'profileId': profileId,
        'groupId': groupId,
        'path': path,
        'addedAt': addedAt.toIso8601String(),
        'expiry': expiry?.toIso8601String(),
        'remind': remind,
        'pinnedAt': pinnedAt?.toIso8601String(),
        'order': order,
        'sizeBytes': sizeBytes,
        'pages': pages,
        'locked': locked,
        'archivedAt': archivedAt?.toIso8601String(),
        'archivedNote': archivedNote,
        'snoozedUntil': snoozedUntil?.toIso8601String(),
      };

  factory Doc.fromJson(Map<String, dynamic> j) {
    DateTime? d(String k) => j[k] == null ? null : DateTime.tryParse(j[k] as String);
    return Doc(
      id: j['id'] as String,
      name: j['name'] as String? ?? 'Untitled',
      category: j['category'] as String? ?? 'Other',
      profileId: j['profileId'] as String,
      groupId: j['groupId'] as String?,
      path: j['path'] as String,
      addedAt: d('addedAt') ?? DateTime.now(),
      expiry: d('expiry'),
      remind: j['remind'] as bool? ?? true,
      pinnedAt: d('pinnedAt'),
      order: (j['order'] as num?)?.toInt() ?? 0,
      sizeBytes: (j['sizeBytes'] as num?)?.toInt() ?? 0,
      pages: (j['pages'] as num?)?.toInt() ?? 1,
      locked: j['locked'] as bool? ?? false,
      archivedAt: d('archivedAt'),
      archivedNote: j['archivedNote'] as String?,
      snoozedUntil: d('snoozedUntil'),
    );
  }
}
