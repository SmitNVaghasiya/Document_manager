import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../models/document.dart';
import '../models/document_group.dart';
import '../providers/document_provider.dart';
import '../services/file_service.dart';
import '../utils/constants.dart';
import '../utils/theme.dart';
import '../widgets/ui.dart';

/// Opens the "Add document" sheet.
/// - [replacing]: upload a renewed copy; the old one moves to History.
/// - [editing]: change details of an existing document (no file picking).
Future<void> showUploadSheet(
  BuildContext context, {
  List<XFile>? files,
  String? groupId,
  String? profileId,
  String? category,
  String? name,
  Doc? replacing,
  Doc? editing,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => UploadSheet(
      initialFiles: files ?? const [],
      groupId: groupId,
      profileId: profileId,
      category: category,
      name: name,
      replacing: replacing,
      editing: editing,
    ),
  );
}

class UploadSheet extends StatefulWidget {
  const UploadSheet({
    super.key,
    this.initialFiles = const [],
    this.groupId,
    this.profileId,
    this.category,
    this.name,
    this.replacing,
    this.editing,
  });

  final List<XFile> initialFiles;
  final String? groupId;
  final String? profileId;
  final String? category;
  final String? name;
  final Doc? replacing;
  final Doc? editing;

  @override
  State<UploadSheet> createState() => _UploadSheetState();
}

class _UploadSheetState extends State<UploadSheet> {
  late final DocumentProvider vault = context.read<DocumentProvider>();
  final _name = TextEditingController();
  late List<XFile> _files = [...widget.initialFiles];
  bool _fromCamera = false;
  late bool _combine = true;
  late String _category;
  late String _profileId;
  String? _groupId;
  DateTime? _expiry;
  bool _remind = true;
  bool _saving = false;
  final _extraCategories = <String>[];

  Doc? get _base => widget.editing ?? widget.replacing;

  @override
  void initState() {
    super.initState();
    final group = vault.groupById(widget.groupId);
    final base = _base;
    _profileId = base?.profileId ?? group?.profileId ?? widget.profileId ?? vault.activeProfileId ?? vault.me.id;
    _category = base?.category ?? group?.category ?? widget.category ?? 'Other';
    _groupId = base?.groupId ?? group?.id;
    _name.text = widget.name ?? base?.name ?? '';
    if (widget.editing != null) {
      _expiry = widget.editing!.expiry;
      _remind = widget.editing!.remind;
    }
    _combine = _files.length > 1;
    if (_name.text.isEmpty && _files.isNotEmpty) _name.text = p.basenameWithoutExtension(_files.first.name);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _addFiles(List<XFile> picked, {required bool camera}) {
    if (picked.isEmpty) return;
    setState(() {
      if (_files.isEmpty) {
        _fromCamera = camera;
        _combine = camera;
        if (_name.text.isEmpty && !camera) _name.text = p.basenameWithoutExtension(picked.first.name);
      }
      _files = [..._files, ...picked];
      if (_files.length > 1 && camera) _combine = true;
    });
  }

  Future<void> _takePhoto() async {
    try {
      final f = await vault.files.takePhoto();
      if (f != null) _addFiles([f], camera: true);
    } catch (e) {
      if (mounted) toast(context, 'Camera failed: ${errorText(e)}');
    }
  }

  Future<void> _chooseFiles() async {
    try {
      _addFiles(await vault.files.pickFiles(), camera: false);
    } catch (e) {
      if (mounted) toast(context, 'Could not open files: ${errorText(e)}');
    }
  }

  Future<void> _pickExpiry() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _expiry ?? DateTime(now.year + 1, now.month, now.day),
      firstDate: DateTime(now.year - 30),
      lastDate: DateTime(now.year + 60),
      helpText: 'Expiry date',
    );
    if (d != null) setState(() => _expiry = d);
  }

  Future<void> _newCategory() async {
    final c = await askText(context, title: 'New category', hint: 'e.g. Receipts', action: 'Add');
    if (c == null) return;
    setState(() {
      if (!vault.categories.contains(c) && !_extraCategories.contains(c)) _extraCategories.add(c);
      _category = c;
      _groupId = null;
    });
  }

  Future<void> _pickProfile() async {
    final id = await showAppSheet<String>(
      context,
      title: 'Belongs to',
      builder: (ctx) => Column(
        children: [
          for (final pr in vault.profiles)
            SheetOption(
              label: pr.label,
              leading: Avatar(pr),
              selected: pr.id == _profileId,
              onTap: () => Navigator.pop(ctx, pr.id),
            ),
        ],
      ),
    );
    if (id == null || id == _profileId) return;
    setState(() {
      _profileId = id;
      if (vault.groupById(_groupId)?.profileId != id) _groupId = null;
    });
  }

  Future<void> _pickGroup() async {
    final groups = vault.data.groups.where((g) {
      final owner = vault.profileById(g.profileId);
      return g.profileId == _profileId && (owner == null || vault.isUnlocked(owner));
    }).toList();
    final result = await showAppSheet<Object>(
      context,
      title: 'Add to group',
      builder: (ctx) => Column(
        children: [
          SheetOption(label: 'None', selected: _groupId == null, onTap: () => Navigator.pop(ctx, '')),
          for (final g in groups)
            SheetOption(
              label: g.name,
              trailingText: g.category,
              selected: g.id == _groupId,
              onTap: () => Navigator.pop(ctx, g),
            ),
          PillButton(
            label: 'New group',
            icon: LucideIcons.folderPlus,
            dark: false,
            height: 56,
            onTap: () => Navigator.pop(ctx, #create),
          ),
        ],
      ),
    );
    if (!mounted || result == null) return;
    if (result == '') {
      setState(() => _groupId = null);
    } else if (result is Group) {
      setState(() {
        _groupId = result.id;
        _category = result.category;
      });
    } else if (result == #create) {
      final name = await askText(context, title: 'New group', hint: 'e.g. College results', action: 'Create');
      if (name == null) return;
      final g = await vault.createGroup(name, _category, _profileId);
      setState(() => _groupId = g.id);
    }
  }

  Future<void> _save() async {
    final separate = _files.length > 1 && !_combine;
    if (widget.editing == null && _files.isEmpty) return toast(context, 'Take a photo or choose a file first');
    if (!separate && _name.text.trim().isEmpty) return toast(context, 'Give the document a name');
    setState(() => _saving = true);
    try {
      if (widget.editing case final d?) {
        await vault.updateDetails(
          d,
          name: _name.text.trim(),
          category: _category,
          profileId: _profileId,
          groupId: _groupId,
          expiry: _expiry,
          remind: _remind,
        );
      } else {
        await vault.addDocuments(
          picked: _files,
          combine: _combine,
          name: _name.text.trim(),
          category: _category,
          profileId: _profileId,
          groupId: _groupId,
          expiry: _expiry,
          remind: _remind,
          replacing: widget.replacing,
        );
      }
      if (!mounted) return;
      final msg = widget.editing != null
          ? 'Details saved'
          : widget.replacing != null
          ? 'Renewed copy saved. Old one moved to History.'
          : separate
          ? '${_files.length} documents saved'
          : 'Saved to your vault';
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        toast(context, 'Could not save: ${errorText(e)}');
      }
    }
  }

  String get _title => widget.editing != null
      ? 'Edit details'
      : widget.replacing != null
      ? 'Upload renewed copy'
      : 'Add document';

  @override
  Widget build(BuildContext context) {
    final v = context.watch<DocumentProvider>();
    final profile = v.profileById(_profileId) ?? v.me;
    final group = v.groupById(_groupId);
    final categories = {...v.categories, ..._extraCategories};
    final separate = _files.length > 1 && !_combine;
    final remindLabel = AppConstants.remindOptions[profile.remindDays] ?? '${profile.remindDays} days';

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.92),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(_title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                  ),
                  CircleBtn(icon: LucideIcons.x, label: 'Close', onTap: () => Navigator.pop(context)),
                ],
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                children: [
                  if (widget.editing == null) ...[
                    Row(
                      children: [
                        if (v.files.canUseCamera) ...[
                          Expanded(
                            child: _BigChoice(
                              icon: LucideIcons.camera,
                              label: 'Take photo',
                              dark: true,
                              onTap: _takePhoto,
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: _BigChoice(
                            icon: LucideIcons.filePlus,
                            label: 'Choose file',
                            dark: !v.files.canUseCamera,
                            onTap: _chooseFiles,
                          ),
                        ),
                      ],
                    ),
                    if (_files.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _PickedSummary(
                        files: _files,
                        camera: _fromCamera,
                        combine: _combine,
                        onAdd: _fromCamera ? _takePhoto : _chooseFiles,
                        onClear: () => setState(() => _files = []),
                      ),
                      if (_files.length > 1) ...[
                        const SizedBox(height: 10),
                        SwitchRow(
                          title: 'Combine into one PDF',
                          subtitle: _combine ? 'Pages in the order added' : 'Each file becomes its own document',
                          value: _combine,
                          onChanged: (b) => setState(() => _combine = b),
                        ),
                      ],
                    ],
                    const SizedBox(height: 16),
                  ],
                  if (!separate) ...[
                    FieldLabel('Name'),
                    TextField(
                      controller: _name,
                      textCapitalization: TextCapitalization.sentences,
                      style: const TextStyle(fontSize: 15),
                      decoration: const InputDecoration(hintText: 'e.g. Passport'),
                    ),
                    const SizedBox(height: 16),
                  ],
                  FieldLabel('Category'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final c in categories)
                        ChoicePill(
                          label: c,
                          selected: c == _category,
                          onTap: () => setState(() {
                            if (c != _category && group != null) _groupId = null;
                            _category = c;
                          }),
                        ),
                      ChoicePill(label: '+ New', selected: false, dashed: true, onTap: _newCategory),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FieldLabel('Belongs to'),
                            _PickerField(text: profile.label, onTap: _pickProfile),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FieldLabel('Group (optional)'),
                            _PickerField(text: group?.name ?? 'None', muted: group == null, onTap: _pickGroup),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Tile(
                    onTap: _pickExpiry,
                    radius: 18,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: TwoLine(
                            title: 'Expiry date',
                            subtitle: _expiry == null
                                ? 'None · tap to add one and get reminders'
                                : '${fmtDate(_expiry!)} · ${_remind ? 'remind $remindLabel before' : 'no reminder'}',
                            titleSize: 14,
                          ),
                        ),
                        if (_expiry != null) ...[
                          CircleBtn(
                            icon: LucideIcons.x,
                            label: 'Remove expiry date',
                            bg: Colors.transparent,
                            size: 40,
                            iconSize: 16,
                            onTap: () => setState(() => _expiry = null),
                          ),
                          const SizedBox(width: 4),
                        ],
                        Switch(
                          value: _expiry != null && _remind,
                          onChanged: (b) async {
                            if (_expiry != null) return setState(() => _remind = b);
                            await _pickExpiry();
                            if (_expiry != null) setState(() => _remind = true);
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              child: PillButton(
                label: widget.editing != null
                    ? 'Save changes'
                    : separate
                    ? 'Save ${_files.length} documents'
                    : widget.replacing != null
                    ? 'Save renewed copy'
                    : 'Save document',
                busy: _saving,
                onTap: _save,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BigChoice extends StatelessWidget {
  const _BigChoice({required this.icon, required this.label, required this.onTap, this.dark = false});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? Colors.white : AppColors.ink;
    return Tile(
      onTap: onTap,
      color: dark ? AppColors.ink : AppColors.surface,
      radius: 22,
      padding: EdgeInsets.zero,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 84, minWidth: double.infinity),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: fg, size: 24),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(color: fg, fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PickerField extends StatelessWidget {
  const _PickerField({required this.text, required this.onTap, this.muted = false});

  final String text;
  final VoidCallback onTap;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Tile(
      onTap: onTap,
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: SizedBox(
        height: 50,
        child: Row(
          children: [
            Expanded(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 15, color: muted ? AppColors.muted : AppColors.ink),
              ),
            ),
            const Icon(LucideIcons.chevronDown, size: 18),
          ],
        ),
      ),
    );
  }
}

class _PickedSummary extends StatelessWidget {
  const _PickedSummary({
    required this.files,
    required this.camera,
    required this.combine,
    required this.onAdd,
    required this.onClear,
  });

  final List<XFile> files;
  final bool camera;
  final bool combine;
  final VoidCallback onAdd;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final first = files.first;
    final n = files.length;
    final title = n == 1
        ? (camera ? '1 photo captured' : first.name)
        : (camera ? '$n photos captured' : '$n files selected');
    final sub = n == 1
        ? (camera
              ? 'Add more pages to save them as one PDF'
              : p.extension(first.name).replaceFirst('.', '').toUpperCase())
        : (combine ? 'Will be saved as one PDF' : 'Will be saved as $n documents');
    final canPreview = first.path.isNotEmpty && isImagePath(first.path);
    return Tile(
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Container(
              width: 36,
              height: 44,
              color: AppColors.line,
              child: canPreview
                  ? Image.file(File(first.path), fit: BoxFit.cover, cacheWidth: 120)
                  : const Icon(LucideIcons.fileText, size: 18, color: AppColors.muted2),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TwoLine(title: title, subtitle: sub, titleSize: 14),
          ),
          SoftPill(label: camera ? 'Add page' : 'Add file', onTap: onAdd),
          CircleBtn(
            icon: LucideIcons.x,
            label: 'Remove files',
            bg: Colors.transparent,
            size: 40,
            iconSize: 16,
            onTap: onClear,
          ),
        ],
      ),
    );
  }
}

/// Small sheet to create a group from the Library.
Future<Group?> showNewGroupSheet(BuildContext context) {
  final vault = context.read<DocumentProvider>();
  final name = TextEditingController();
  var category = 'Education';
  var profileId = vault.activeProfileId ?? vault.me.id;
  return showAppSheet<Group>(
    context,
    title: 'New group',
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Keep related files together and in your own order, like semester results or tax receipts.',
            style: TextStyle(fontSize: 14, color: AppColors.muted, height: 1.4),
          ),
          const SizedBox(height: 16),
          FieldLabel('Name'),
          TextField(
            controller: name,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'e.g. College results'),
          ),
          const SizedBox(height: 16),
          FieldLabel('Category'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in vault.categories)
                ChoicePill(label: c, selected: c == category, onTap: () => setState(() => category = c)),
            ],
          ),
          const SizedBox(height: 16),
          FieldLabel('Belongs to'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final pr in vault.profiles)
                ChoicePill(
                  label: pr.label,
                  selected: pr.id == profileId,
                  onTap: () => setState(() => profileId = pr.id),
                ),
            ],
          ),
          const SizedBox(height: 20),
          PillButton(
            label: 'Create group',
            onTap: () async {
              if (name.text.trim().isEmpty) return toast(ctx, 'Give the group a name');
              final g = await vault.createGroup(name.text, category, profileId);
              if (ctx.mounted) Navigator.pop(ctx, g);
            },
          ),
        ],
      ),
    ),
  );
}
