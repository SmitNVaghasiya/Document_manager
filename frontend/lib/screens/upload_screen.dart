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
/// Gives the document that was added, or null when nothing was.
Future<Doc?> showUploadSheet(
  BuildContext context, {
  List<XFile>? files,
  String? groupId,
  String? profileId,
  String? category,
  String? name,
  Doc? replacing,
  Doc? editing,
  Map<String, dynamic>? draft,
}) async {
  final vault = context.read<DocumentProvider>();
  // One unfinished add at a time: a second would take the place of the first and its photos.
  if (draft == null && editing == null && vault.draft != null) {
    if (!await offerDraft(context) || !context.mounted) return null;
  }
  final added = await showModalBottomSheet<Doc>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    // The sheet's own drag closes it with Navigator.pop, past any PopScope. [_Handle] asks first.
    enableDrag: false,
    showDragHandle: false,
    builder: (_) => UploadSheet(
      initialFiles: files ?? const [],
      groupId: groupId,
      profileId: profileId,
      category: category,
      name: name,
      replacing: replacing,
      editing: editing,
      draft: draft,
    ),
  );
  if (editing == null) await vault.dropDraft();
  return added;
}

/// Offers the add that Android cut short, once per start.
class DraftOffer extends StatefulWidget {
  const DraftOffer({super.key, required this.child});

  final Widget child;

  @override
  State<DraftOffer> createState() => _DraftOfferState();
}

class _DraftOfferState extends State<DraftOffer> {
  @override
  void initState() {
    super.initState();
    if (context.read<DocumentProvider>().draft == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => offerDraft(context));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Asks what to do with an unfinished add, and goes on with it if wanted. The draft stays until it is decided.
/// True when there is none any more and a new add can start.
Future<bool> offerDraft(BuildContext context) async {
  final vault = context.read<DocumentProvider>();
  final d = vault.draft!;
  if (d['camera'] == true) {
    final lost = await vault.files.lostPhotos().catchError((_) => <XFile>[]);
    d['files'] = [...d['files'] as List, for (final f in lost) f.path];
    d['camera'] = false;
    await vault.keepDraft(d);
  }
  final left = (d['files'] as List).cast<String>().where((f) => File(f).existsSync());
  if (left.isEmpty && d['name'] == '') {
    await vault.dropDraft(); // the camera was opened and closed, nothing more
    return true;
  }
  if (!context.mounted) return false;
  // No name here: the document may belong to a locked person.
  final go = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      title: const Text('Finish adding your document?'),
      content: const Text('The app was closed before it was saved. What you added is still here.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Throw away')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Continue')),
      ],
    ),
  );
  if (go == null) return false;
  if (!go) {
    await vault.dropDraft();
    return true;
  }
  final owner = vault.profileById(d['profileId'] as String?);
  if (owner != null && !await vault.unlockProfile(owner)) return false;
  if (!context.mounted) return false;
  final old = vault.data.docs.where((e) => e.id == d['replacing']).firstOrNull;
  await showUploadSheet(context, draft: d, replacing: old);
  return false;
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
    this.draft,
  });

  final List<XFile> initialFiles;
  final String? groupId;
  final String? profileId;
  final String? category;
  final String? name;
  final Doc? replacing;
  final Doc? editing;
  final Map<String, dynamic>? draft;

  @override
  State<UploadSheet> createState() => _UploadSheetState();
}

typedef _Fields = ({
  String name,
  DateTime? expiry,
  String category,
  String profileId,
  String? groupId,
  bool remind,
});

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
  late final _Fields _atStart;
  late final AppLifecycleListener _leaving;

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
    _atStart = _fields;
    if (widget.draft case final d?) {
      _files = [
        for (final f in (d['files'] as List).cast<String>())
          if (File(f).existsSync()) XFile(f),
      ];
      _name.text = d['name'] as String;
      _category = d['category'] as String;
      _profileId = vault.profileById(d['profileId'] as String)?.id ?? _profileId;
      _groupId = vault.groupById(d['groupId'] as String?)?.id;
      _expiry = DateTime.tryParse(d['expiry'] as String? ?? '');
      _remind = d['remind'] as bool;
      _combine = d['combine'] as bool || _files.length < 2;
      _fromCamera = d['fromCamera'] as bool;
      if (!vault.categories.contains(_category)) _extraCategories.add(_category);
    }
    _leaving = AppLifecycleListener(onHide: _keepDraft);
  }

  Future<void> _keepDraft({bool camera = false}) async {
    if (widget.editing != null || _saving) return;
    if (!_dirty && !camera) return _inCamera ? null : vault.dropDraft();
    if (camera) _inCamera = true;
    await vault.keepDraft({
      'files': [for (final f in _files) f.path],
      'name': _name.text,
      'category': _category,
      'profileId': _profileId,
      'groupId': _groupId,
      'expiry': _expiry?.toIso8601String(),
      'remind': _remind,
      'combine': _combine,
      'fromCamera': _fromCamera || _inCamera && _files.isEmpty,
      'replacing': widget.replacing?.id,
      'camera': _inCamera,
    });
  }

  bool _inCamera = false;

  _Fields get _fields => (
    name: _name.text.trim(),
    expiry: _expiry,
    category: _category,
    profileId: _profileId,
    groupId: _groupId,
    remind: _remind,
  );

  /// Something would be lost. For a new document a tapped category alone is not worth a question.
  bool get _dirty => widget.editing != null
      ? _fields != _atStart
      : _files.isNotEmpty || _fields.name != _atStart.name || _expiry != _atStart.expiry;

  /// Every way out but a finished save comes here: X, Back, a tap outside, a swipe down.
  Future<void> _close() async {
    if (_saving) return;
    final sure =
        !_dirty ||
        await confirm(
          context,
          title: widget.editing != null ? 'Leave without saving?' : 'Throw this away?',
          body: 'What you filled in here is not saved yet.',
          action: widget.editing != null ? 'Leave' : 'Throw away',
        );
    if (sure && mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    _leaving.dispose();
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
      await _keepDraft(camera: true);
      final f = await vault.files.takePhoto();
      if (f != null) _addFiles([f], camera: true);
    } catch (e) {
      if (mounted) toast(context, 'Camera failed: ${errorText(e)}');
    } finally {
      _inCamera = false;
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

  Future<void> _changeExpiry() async {
    final change = await pickFromSheet<bool>(
      context,
      title: 'Expiry date',
      options: {true: ('Change date', LucideIcons.calendar), false: ('Remove expiry date', LucideIcons.x)},
    );
    if (!mounted || change == null) return;
    if (change) return _pickExpiry();
    setState(() => _expiry = null);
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
      return g.profileId == _profileId && !vault.isDeleting(g.id) && (owner == null || vault.isUnlocked(owner));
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
    Doc? added;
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
        final docs = await vault.addDocuments(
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
        added = docs.firstOrNull;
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
      Navigator.pop(context, added);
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
            PopScope(
              canPop: false,
              onPopInvokedWithResult: (didPop, _) {
                if (!didPop) _close();
              },
              child: _Handle(
                onClose: _close,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(_title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                    ),
                    CircleBtn(icon: LucideIcons.x, label: 'Close', onTap: _close),
                  ],
                ),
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
                            child: _BigChoice(icon: LucideIcons.camera, label: 'Take photo', onTap: _takePhoto),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: _BigChoice(icon: LucideIcons.filePlus, label: 'Choose file', onTap: _chooseFiles),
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
                        onClear: () => setState(() {
                          // A name that came from the file goes with it; a typed one stays.
                          if (_name.text == p.basenameWithoutExtension(_files.first.name)) _name.clear();
                          _files = [];
                        }),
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
                    onTap: _expiry == null ? _pickExpiry : _changeExpiry,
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

/// The bar and title on top of the sheet. Pull it down to close.
class _Handle extends StatefulWidget {
  const _Handle({required this.onClose, required this.child});

  final VoidCallback onClose;
  final Widget child;

  @override
  State<_Handle> createState() => _HandleState();
}

class _HandleState extends State<_Handle> {
  double _pulled = 0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragStart: (_) => _pulled = 0,
      onVerticalDragUpdate: (d) => _pulled += d.primaryDelta!,
      onVerticalDragEnd: (_) {
        if (_pulled > 80) widget.onClose();
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Column(
          children: [
            SizedBox(
              height: 48,
              child: Center(
                child: Container(
                  width: 32,
                  height: 4,
                  decoration: BoxDecoration(color: context.colors.muted, borderRadius: BorderRadius.circular(2)),
                ),
              ),
            ),
            widget.child,
          ],
        ),
      ),
    );
  }
}

class _BigChoice extends StatelessWidget {
  const _BigChoice({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Soft on purpose: "Save document" is the one dark button on this sheet.
    return Tile(
      onTap: onTap,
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
              Icon(icon, size: 24),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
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
                style: TextStyle(fontSize: 15, color: muted ? context.colors.muted : context.colors.ink),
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
              color: context.colors.line,
              child: canPreview
                  ? Image.file(File(first.path), fit: BoxFit.cover, cacheWidth: 120)
                  : Icon(LucideIcons.fileText, size: 18, color: context.colors.muted2),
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
          Text(
            'Keep related files together and in your own order, like semester results or tax receipts.',
            style: TextStyle(fontSize: 14, color: context.colors.muted, height: 1.4),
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
