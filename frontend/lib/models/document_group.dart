/// An ordered set of documents, e.g. "College results".
/// Groups are always locked for editing until unlocked on screen, so files
/// can't be renamed, reordered or deleted by accident.
class Group {
  Group({
    required this.id,
    required this.name,
    required this.category,
    required this.profileId,
    required this.createdAt,
    this.pinnedAt,
  });

  final String id;
  String name;
  String category;
  String profileId;
  final DateTime createdAt;
  DateTime? pinnedAt;

  bool get pinned => pinnedAt != null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'profileId': profileId,
        'createdAt': createdAt.toIso8601String(),
        'pinnedAt': pinnedAt?.toIso8601String(),
      };

  factory Group.fromJson(Map<String, dynamic> j) => Group(
        id: j['id'] as String,
        name: j['name'] as String? ?? 'Group',
        category: j['category'] as String? ?? 'Other',
        profileId: j['profileId'] as String,
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
        pinnedAt: j['pinnedAt'] == null ? null : DateTime.tryParse(j['pinnedAt'] as String),
      );
}
