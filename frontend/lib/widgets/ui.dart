import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/profile.dart';
import '../providers/document_provider.dart';
import '../utils/constants.dart';
import '../utils/theme.dart';

/// Shared building blocks. Each wraps a stock Flutter widget with the
/// DocVault design values, so the look is changed in one place.

void go(BuildContext context, Widget page) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

/// Covers a locked person's page again once the app has relocked, keeping whatever is underneath.
class ProfileGuard extends StatelessWidget {
  const ProfileGuard({super.key, required this.profileId, required this.child});

  final String? profileId;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final v = context.watch<DocumentProvider>();
    final pr = v.profileById(profileId);
    if (pr == null || v.isUnlocked(pr)) return child;
    return Scaffold(
      appBar: AppBar(),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: EmptyState(
            icon: LucideIcons.lock,
            title: '${pr.name} is locked',
            body: 'Use your fingerprint, face or phone PIN to see these documents.',
            action: PillButton(label: 'Unlock', height: 56, onTap: () => v.unlockProfile(pr)),
          ),
        ),
      ),
    );
  }
}

/// Rounded tappable surface used for every card/row in the design.
class Tile extends StatelessWidget {
  const Tile({
    super.key,
    required this.child,
    this.onTap,
    this.color,
    this.radius = 20,
    this.padding = const EdgeInsets.all(12),
    this.border,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color? color;
  final double radius;
  final EdgeInsetsGeometry padding;
  final BorderSide? border;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color ?? context.colors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius), side: border ?? BorderSide.none),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Round icon button (back, pin, close...). Stock [IconButton].
class CircleBtn extends StatelessWidget {
  const CircleBtn({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.bg,
    this.fg,
    this.size = 48,
    this.iconSize = 22,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? bg;
  final Color? fg;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      tooltip: label,
      icon: Icon(icon),
      iconSize: iconSize,
      style: IconButton.styleFrom(
        backgroundColor: bg ?? context.colors.surface,
        foregroundColor: fg ?? context.colors.ink,
        fixedSize: Size.square(size),
        minimumSize: Size.square(size),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}

/// Full-width pill button. Stock [FilledButton]; [dark] false = white.
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    this.onTap,
    this.icon,
    this.dark = true,
    this.height = 60,
    this.busy = false,
    this.danger = false,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool dark;
  final double height;
  final bool busy;

  /// Red label, for delete.
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final fg = dark
        ? context.colors.onInk
        : danger
        ? context.colors.danger
        : context.colors.ink;
    return FilledButton(
      onPressed: busy ? () {} : onTap,
      style: FilledButton.styleFrom(
        backgroundColor: dark ? context.colors.ink : context.colors.surface,
        foregroundColor: fg,
        disabledBackgroundColor: context.colors.disabled,
        disabledForegroundColor: context.colors.muted2,
        minimumSize: Size.fromHeight(height),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: const StadiumBorder(),
        textStyle: TextStyle(fontFamily: AppTheme.font, fontSize: height >= 56 ? 16 : 14, fontWeight: FontWeight.w600),
      ),
      child: busy
          ? SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: fg))
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
                Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
              ],
            ),
    );
  }
}

/// Small pill button (Unlock, Snooze, Add page, Share...). Stock [FilledButton].
class SoftPill extends StatelessWidget {
  const SoftPill({super.key, required this.label, required this.onTap, this.dark = false, this.height = 44});

  final String label;
  final VoidCallback? onTap;
  final bool dark;
  final double height;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: dark ? context.colors.ink : context.colors.bg,
        foregroundColor: dark ? context.colors.onInk : context.colors.ink,
        minimumSize: Size(0, height),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        shape: const StadiumBorder(),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: const TextStyle(fontFamily: AppTheme.font, fontSize: 13, fontWeight: FontWeight.w600),
      ),
      child: Text(label),
    );
  }
}

/// Selectable pill for categories, relations, filters. Stock [ChoiceChip];
/// [dashed] renders the "+ New" action chip.
class ChoicePill extends StatelessWidget {
  const ChoicePill({
    super.key,
    required this.label,
    required this.selected,
    this.onTap,
    this.dashed = false,
    this.height = 44,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final bool dashed;
  final double height;

  @override
  Widget build(BuildContext context) {
    final pad = EdgeInsets.symmetric(horizontal: 10, vertical: (height - 32) / 2);
    if (dashed) {
      return ActionChip(
        label: Text(label),
        onPressed: onTap,
        padding: pad,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        backgroundColor: Colors.transparent,
        side: BorderSide(color: context.colors.dashed, width: 1.5),
        shape: const StadiumBorder(),
        labelStyle: TextStyle(fontSize: 13, color: context.colors.muted),
      );
    }
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: onTap == null ? null : (_) => onTap!(),
      showCheckmark: false,
      padding: pad,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      selectedColor: context.colors.ink,
      backgroundColor: context.colors.surface,
      side: BorderSide.none,
      shape: const StadiumBorder(),
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
        color: selected ? context.colors.onInk : context.colors.ink,
      ),
    );
  }
}

/// Grey track with a white thumb ("Remind before expiry"). Custom because
/// [SegmentedButton] can't draw the inset thumb from the design.
class Segmented<T> extends StatelessWidget {
  const Segmented({super.key, required this.options, required this.value, required this.onChanged});

  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: context.colors.line, borderRadius: BorderRadius.circular(28)),
      child: Row(
        children: [
          for (final e in options.entries)
            Expanded(
              child: Semantics(
                selected: e.key == value,
                button: true,
                child: Material(
                  color: e.key == value ? context.colors.segment : Colors.transparent,
                  borderRadius: BorderRadius.circular(24),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onChanged(e.key),
                    child: SizedBox(
                      height: 48,
                      child: Center(
                        child: Text(
                          e.value,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: e.key == value ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Row with title/subtitle and a stock [Switch] (styled in AppTheme).
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    this.onChanged,
    this.icon,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Tile(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        radius: 22,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            if (icon != null) ...[Icon(icon, size: 22), const SizedBox(width: 12)],
            Expanded(
              child: TwoLine(title: title, subtitle: subtitle),
            ),
            const SizedBox(width: 12),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

class TwoLine extends StatelessWidget {
  const TwoLine({
    super.key,
    required this.title,
    this.subtitle,
    this.titleSize = 15,
    this.subtitleColor,
    this.maxLines = 1,
  });

  final String title;
  final String? subtitle;
  final double titleSize;
  final Color? subtitleColor;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: titleSize, fontWeight: FontWeight.w600),
        ),
        if (subtitle != null && subtitle!.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            subtitle!,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, color: subtitleColor ?? context.colors.muted),
          ),
        ],
      ],
    );
  }
}

/// Big screen heading ("Library", "Reminders") with optional subtitle/actions.
class PageTitle extends StatelessWidget {
  const PageTitle(this.title, {super.key, this.subtitle, this.actions = const []});

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.headlineMedium),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: TextStyle(fontSize: 13, color: context.colors.muted)),
              ],
            ],
          ),
        ),
        for (var i = 0; i < actions.length; i++) ...[if (i > 0) const SizedBox(width: 8), actions[i]],
      ],
    );
  }
}

/// Small bold label above a form field.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
    );
  }
}

class IconBadge extends StatelessWidget {
  const IconBadge({
    super.key,
    required this.icon,
    required this.bg,
    required this.fg,
    this.size = 44,
    this.radius = 14,
    this.iconSize = 22,
  });

  final IconData icon;
  final Color bg;
  final Color fg;
  final double size;
  final double radius;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(radius)),
      child: Icon(icon, size: iconSize, color: fg),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill(this.text, {super.key, this.bg, this.fg, this.height = 26});

  final String text;
  final Color? bg;
  final Color? fg;
  final double height;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: bg ?? context.colors.warnBg, borderRadius: BorderRadius.circular(height / 2)),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fg ?? context.colors.accent),
            ),
          ),
        ),
      ),
    );
  }
}

/// Profile initial on its colour. Stock [CircleAvatar].
class Avatar extends StatelessWidget {
  const Avatar(this.profile, {super.key, this.size = 40});

  final Profile profile;
  final double size;

  @override
  Widget build(BuildContext context) {
    final avatars = context.colors.avatars;
    final (bg, fg) = avatars[profile.color % avatars.length];
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: bg,
      foregroundColor: fg,
      child: Text(
        initials(profile.name).characters.first,
        textScaler: TextScaler.noScaling, // the circle does not grow with the text size
        style: TextStyle(fontSize: size * 0.38, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Vertical icon + label button (Export PDF / Download / Share ...).
class ActionTile extends StatelessWidget {
  const ActionTile({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.height = 84,
    this.radius = 20,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final double height;
  final double radius;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final fg = onTap == null
        ? context.colors.dashed
        : danger
        ? context.colors.danger
        : context.colors.ink;
    return Tile(
      onTap: onTap,
      radius: radius,
      padding: EdgeInsets.zero,
      child: SizedBox(
        height: height,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: fg),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: fg),
            ),
          ],
        ),
      ),
    );
  }
}

/// Evenly spaced row of [ActionTile]s.
class ActionRow extends StatelessWidget {
  const ActionRow(this.tiles, {super.key, this.gap = 10});

  final List<Widget> tiles;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < tiles.length; i++) ...[if (i > 0) SizedBox(width: gap), Expanded(child: tiles[i])],
      ],
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing, this.size = 20});

  final String text;
  final Widget? trailing;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: size, fontWeight: FontWeight.w700),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class LinkButton extends StatelessWidget {
  const LinkButton(this.label, {super.key, required this.onTap, this.arrow = true});

  final String label;
  final VoidCallback onTap;
  final bool arrow;

  @override
  Widget build(BuildContext context) {
    final style = TextButton.styleFrom(
      foregroundColor: context.colors.accent,
      textStyle: const TextStyle(fontFamily: AppTheme.font, fontSize: 14, fontWeight: FontWeight.w600),
      minimumSize: const Size(44, 44),
      padding: const EdgeInsets.only(left: 12, right: 4),
    );
    return arrow
        ? TextButton.icon(
            onPressed: onTap,
            style: style,
            iconAlignment: IconAlignment.end,
            icon: const Icon(LucideIcons.arrowRight, size: 18),
            label: Text(label),
          )
        : TextButton(onPressed: onTap, style: style, child: Text(label));
  }
}

/// Grey informational row (e.g. "Saved in folder DocVault / Mom /").
class NoteRow extends StatelessWidget {
  const NoteRow({super.key, required this.icon, required this.child, this.color});

  final IconData icon;
  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(color: color ?? context.colors.line, borderRadius: BorderRadius.circular(22)),
      child: Row(
        children: [
          Icon(icon, size: 22),
          const SizedBox(width: 12),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.body, this.action});

  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Tile(
      radius: 24,
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          IconBadge(icon: icon, bg: context.colors.bg, fg: context.colors.ink, size: 56, radius: 18, iconSize: 26),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: context.colors.muted, height: 1.4),
          ),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }
}

/// The same spacing for rows put straight into a ListView, which then builds only the visible ones.
List<Widget> spaced(Iterable<Widget> rows, {double gap = 8}) => [
  for (final (i, row) in rows.indexed) ...[if (i > 0) SizedBox(height: gap), row],
];

/// Vertical list with even spacing (design uses 8px between rows).
class Gapped extends StatelessWidget {
  const Gapped(this.children, {super.key, this.gap = 8});

  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[if (i > 0) SizedBox(height: gap), children[i]],
      ],
    );
  }
}

/// Bottom sheet with the design's handle, title and padding.
Future<T?> showAppSheet<T>(BuildContext context, {String? title, required WidgetBuilder builder}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.viewInsetsOf(ctx).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
          ],
          Flexible(child: SingleChildScrollView(child: builder(ctx))),
        ],
      ),
    ),
  );
}

/// One option row inside a picker sheet.
class SheetOption extends StatelessWidget {
  const SheetOption({
    super.key,
    required this.label,
    required this.onTap,
    this.leading,
    this.selected = false,
    this.trailingText,
  });

  final String label;
  final VoidCallback onTap;
  final Widget? leading;
  final bool selected;
  final String? trailingText;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? context.colors.onInk : context.colors.ink;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        selected: selected,
        child: Tile(
          onTap: onTap,
          color: selected ? context.colors.ink : context.colors.surface,
          padding: const EdgeInsets.fromLTRB(10, 0, 16, 0),
          child: SizedBox(
            height: 60,
            child: IconTheme.merge(
              data: IconThemeData(color: fg),
              child: Row(
                children: [
                  if (leading != null) ...[leading!, const SizedBox(width: 12)] else const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: fg),
                    ),
                  ),
                  if (trailingText != null)
                    Text(
                      trailingText!,
                      style: TextStyle(
                        fontSize: 14,
                        color: selected ? context.colors.onInkMuted : context.colors.muted,
                      ),
                    ),
                  const SizedBox(width: 8),
                  SizedBox(width: 24, child: selected ? const Icon(LucideIcons.check) : null),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lets the person pick one option from a sheet. Returns the chosen key.
Future<T?> pickFromSheet<T>(
  BuildContext context, {
  required String title,
  required Map<T, (String, IconData)> options,
  String? note,
}) {
  return showAppSheet<T>(
    context,
    title: title,
    builder: (ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (note != null) ...[
          Text(note, style: TextStyle(fontSize: 15, color: context.colors.muted)),
          const SizedBox(height: 12),
        ],
        for (final e in options.entries)
          SheetOption(label: e.value.$1, leading: Icon(e.value.$2), onTap: () => Navigator.pop(ctx, e.key)),
      ],
    ),
  );
}

void toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Goes with [DocumentProvider.deleteDocLater]: the file is still there while this shows.
void offerUndo(ScaffoldMessengerState messenger, String message, VoidCallback undo) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 6), // a second less than the provider waits
        persist: false,
        action: SnackBarAction(label: 'Undo', onPressed: undo),
      ),
    );
}

String errorText(Object e) => e is FormatException ? e.message : '$e';

/// Runs [task] behind a blocking spinner; shows errors as a snackbar.
Future<T?> runBusy<T>(BuildContext context, Future<T> Function() task, {String? done}) async {
  final nav = Navigator.of(context, rootNavigator: true);
  final messenger = ScaffoldMessenger.of(context);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: Center(child: CircularProgressIndicator(color: context.colors.onStrong)),
    ),
  );
  try {
    final r = await task();
    nav.pop();
    if (done != null) messenger.showSnackBar(SnackBar(content: Text(done)));
    return r;
  } catch (e) {
    nav.pop();
    messenger.showSnackBar(SnackBar(content: Text('Something went wrong: ${errorText(e)}')));
    return null;
  }
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  String action = 'Delete',
  bool danger = true,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body, style: TextStyle(fontSize: 15, color: context.colors.muted, height: 1.4)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: TextButton.styleFrom(foregroundColor: danger ? context.colors.danger : context.colors.ink),
          child: Text(action),
        ),
      ],
    ),
  );
  return ok ?? false;
}

Future<String?> askText(
  BuildContext context, {
  required String title,
  String initial = '',
  String action = 'Save',
  String hint = '',
}) async {
  final ctrl = TextEditingController(text: initial);
  final v = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(hintText: hint),
        onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: Text(action)),
      ],
    ),
  );
  return (v == null || v.isEmpty) ? null : v;
}

class Chevron extends StatelessWidget {
  const Chevron({super.key});

  @override
  Widget build(BuildContext context) => Icon(LucideIcons.chevronRight, size: 20, color: context.colors.muted);
}
