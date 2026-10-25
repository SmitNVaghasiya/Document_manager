/// A family member. Each profile gets its own folder inside the vault.
class Profile {
  Profile({
    required this.id,
    required this.name,
    this.relation = 'Other',
    this.color = 0,
    this.locked = false,
    this.remindDays = 30,
    this.isMe = false,
  });

  final String id;
  String name;
  String relation;
  int color;
  bool locked;
  int remindDays;
  final bool isMe;

  /// How the profile is shown in lists: "Me" for yourself.
  String get label => isMe ? 'Me' : name;

  /// "Your passport" / "Mom's passport".
  String possessive(String thing) => isMe ? 'Your $thing' : "$name's $thing";

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'relation': relation,
        'color': color,
        'locked': locked,
        'remindDays': remindDays,
        'isMe': isMe,
      };

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: j['id'] as String,
        name: j['name'] as String? ?? 'Unnamed',
        relation: j['relation'] as String? ?? 'Other',
        color: (j['color'] as num?)?.toInt() ?? 0,
        locked: j['locked'] as bool? ?? false,
        remindDays: (j['remindDays'] as num?)?.toInt() ?? 30,
        isMe: j['isMe'] as bool? ?? false,
      );
}
