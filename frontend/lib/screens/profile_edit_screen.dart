import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/profile.dart';
import '../providers/document_provider.dart';
import '../services/storage_service.dart';
import '../utils/constants.dart';
import '../utils/theme.dart';
import '../widgets/custom_app_bar.dart';
import '../widgets/ui.dart';

/// Add or edit a family member. Edits a draft and only writes on Save.
class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key, required this.profile});

  final Profile profile;

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  late final DocumentProvider vault = context.read<DocumentProvider>();
  late final _name = TextEditingController(text: widget.profile.name);
  late int _color = widget.profile.color;
  late String _relation = widget.profile.relation;
  late int _remind = AppConstants.remindOptions.containsKey(widget.profile.remindDays) ? widget.profile.remindDays : 30;
  late bool _locked = widget.profile.locked;
  bool _saving = false;

  bool get _isNew => !vault.profiles.contains(widget.profile);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _toggleLock(bool on) async {
    if (!await vault.auth.isSupported) {
      if (mounted) toast(context, 'Set up a fingerprint or screen lock on this device first');
      return;
    }
    if (await vault.auth.authenticate(on ? 'Confirm to lock this profile' : 'Confirm to remove the lock')) {
      setState(() => _locked = on);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final p = widget.profile;
    final before = (p.name, p.color, p.relation, p.remindDays, p.locked);
    p
      ..name = _name.text
      ..color = _color
      ..relation = p.isMe ? 'Me' : _relation
      ..remindDays = _remind
      ..locked = _locked;
    String? err;
    try {
      err = await vault.saveProfile(p);
    } catch (e) {
      err = 'Could not save: ${errorText(e)}';
    }
    if (!mounted) return;
    if (err != null) {
      p
        ..name = before.$1
        ..color = before.$2
        ..relation = before.$3
        ..remindDays = before.$4
        ..locked = before.$5;
      setState(() => _saving = false);
      return toast(context, err);
    }
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    final n = vault.docCount(widget.profile.id);
    final old = vault.data.docs.where((d) => d.profileId == widget.profile.id && d.isArchived).length;
    final what = [
      if (n > 0) plural(n, 'document'),
      if (old > 0) '${plural(old, 'old copy').replaceFirst('copys', 'copies')} in History',
    ].join(' and ');
    final ok = await confirm(
      context,
      title: 'Remove ${widget.profile.name}?',
      body: what.isEmpty
          ? 'This profile has no documents.'
          : 'Their $what will be deleted from your vault folder. This cannot be undone.',
      action: 'Remove',
    );
    if (!ok) return;
    final removed = await vault.deleteProfile(widget.profile);
    if (!mounted) return;
    if (!removed) return toast(context, 'Unlock ${widget.profile.name} to remove this profile');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    final preview = Profile(id: p.id, name: _name.text.isEmpty ? '?' : _name.text, color: _color);
    final folder = StorageService.sanitize(_name.text.isEmpty ? 'Name' : _name.text);

    return AppPage(
      header: TopBar(title: _isNew ? 'Add family member' : 'Edit profile'),
      bottom: Row(
        children: [
          if (!_isNew && !p.isMe) ...[
            CircleBtn(
              icon: LucideIcons.trash2,
              label: 'Remove profile',
              fg: context.colors.danger,
              size: 60,
              onTap: _delete,
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: PillButton(label: 'Save profile', busy: _saving, onTap: _save),
          ),
        ],
      ),
      children: [
        Row(
          children: [
            Avatar(preview, size: 80),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FieldLabel('Colour'),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (var i = 0; i < context.colors.avatars.length; i++)
                        Semantics(
                          button: true,
                          selected: i == _color,
                          label: profilePaletteNames[i],
                          child: GestureDetector(
                            onTap: () => setState(() => _color = i),
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                // The pale tint in light, the bright one in dark, so the four can be told apart.
                                color: Theme.of(context).brightness == Brightness.light
                                    ? context.colors.avatars[i].$1
                                    : context.colors.avatars[i].$2,
                                shape: BoxShape.circle,
                                border: i == _color ? Border.all(color: context.colors.ink, width: 3) : null,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const FieldLabel('Name'),
            TextField(
              controller: _name,
              autofocus: _isNew,
              textCapitalization: TextCapitalization.words,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(fontSize: 16),
              decoration: const InputDecoration(
                hintText: 'e.g. Mom',
                contentPadding: EdgeInsets.symmetric(horizontal: 18, vertical: 18),
              ),
            ),
          ],
        ),
        if (!p.isMe)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const FieldLabel('Relation'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final r in AppConstants.relations)
                    ChoicePill(label: r, selected: r == _relation, onTap: () => setState(() => _relation = r)),
                ],
              ),
            ],
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const FieldLabel('Remind before expiry'),
            Segmented<int>(
              options: AppConstants.remindOptions,
              value: _remind,
              onChanged: (d) => setState(() => _remind = d),
            ),
          ],
        ),
        SwitchRow(
          icon: LucideIcons.fingerprint,
          title: 'Lock this profile',
          subtitle: 'Fingerprint or phone PIN to open',
          value: _locked,
          onChanged: _toggleLock,
        ),
        NoteRow(
          icon: LucideIcons.folder,
          child: TwoLine(
            title: '${AppConstants.vaultFolderName} / $folder /',
            subtitle: 'Saved in folder',
            subtitleColor: context.colors.muted2,
          ),
        ),
      ],
    );
  }
}
