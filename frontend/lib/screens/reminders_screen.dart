import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/category.dart';
import '../models/document.dart';
import '../providers/document_provider.dart';
import '../utils/constants.dart';
import '../utils/theme.dart';
import '../widgets/document_tile.dart';
import '../widgets/ui.dart';
import 'shell.dart';
import 'upload_screen.dart';

/// "Reminders": expired, expiring soon, upcoming and history.
class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  bool _history = false;

  @override
  Widget build(BuildContext context) {
    final v = context.watch<DocumentProvider>();
    final expired = v.expired;
    final soon = v.expiringSoon;
    final upcoming = v.upcoming;
    final snoozed = v.snoozedExpired;
    final history = v.history;
    final active = expired.length + soon.length;
    final window = AppConstants.remindOptions[v.me.remindDays] ?? '${v.me.remindDays} days';

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, navClearance),
      children: [
        PageTitle(
          'Reminders',
          subtitle: 'Alerts start $window before expiry',
          actions: [
            CircleBtn(icon: LucideIcons.settings, label: 'Reminder settings', onTap: () => _showSettings(context)),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            ChoicePill(
              label: 'Active · ${active + upcoming.length + snoozed.length}', // = rows shown in this tab
              selected: !_history,
              height: 48,
              onTap: () => setState(() => _history = false),
            ),
            const SizedBox(width: 8),
            ChoicePill(
              label: 'History · ${history.length}',
              selected: _history,
              height: 48,
              onTap: () => setState(() => _history = true),
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (_history) ...[
          if (history.isEmpty)
            const EmptyState(
              icon: LucideIcons.history,
              title: 'No history yet',
              body: 'When you upload a renewed copy, the old one is kept here instead of being deleted.',
            ),
          ...spaced([for (final d in history) _HistoryRow(doc: d)]),
        ] else ...[
          if (active == 0 && upcoming.isEmpty && snoozed.isEmpty)
            const EmptyState(
              icon: LucideIcons.bellRing,
              title: 'Nothing is expiring',
              body: 'Add an expiry date to passports, insurance or licences and DocVault will remind you in time.',
            ),
          if (expired.isNotEmpty) ...[
            const SectionTitle('Expired', size: 16),
            const SizedBox(height: 12),
            Gapped(gap: 10, [for (final d in expired) _ExpiredCard(doc: d)]),
            const SizedBox(height: 18),
          ],
          if (soon.isNotEmpty) ...[
            const SectionTitle('Expiring soon', size: 16),
            const SizedBox(height: 12),
            Gapped([
              for (final d in soon)
                DocRow(
                  doc: d,
                  subtitle: '${v.ownerLabel(d)} · ${fmtDate(d.expiry!)}',
                  trailing: DaysLeft(d.daysLeft()!),
                ),
            ]),
            const SizedBox(height: 18),
          ],
          if (upcoming.isNotEmpty || snoozed.isNotEmpty) ...[
            const SectionTitle('Later', size: 16),
            const SizedBox(height: 12),
            Gapped([
              for (final d in [...snoozed, ...upcoming])
                DocRow(
                  doc: d,
                  subtitle: d.isSnoozed()
                      ? '${v.ownerLabel(d)} · snoozed until ${fmtDate(d.snoozedUntil!)}'
                      : '${v.ownerLabel(d)} · expires ${fmtDate(d.expiry!)}',
                ),
            ]),
            const SizedBox(height: 18),
          ],
          if (history.isNotEmpty) ...[
            SectionTitle(
              'Recently moved to history',
              size: 16,
              trailing: LinkButton('See all', arrow: false, onTap: () => setState(() => _history = true)),
            ),
            const SizedBox(height: 8),
            _HistoryRow(doc: history.first),
          ],
        ],
      ],
    );
  }

  Future<void> _showSettings(BuildContext context) {
    final v = context.read<DocumentProvider>();
    return showAppSheet<void>(
      context,
      title: 'Remind before expiry',
      builder: (ctx) {
        final vv = ctx.watch<DocumentProvider>();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Each person can have their own reminder window.', style: TextStyle(color: AppColors.muted)),
            const SizedBox(height: 16),
            for (final pr in vv.profiles) ...[
              Row(
                children: [
                  Avatar(pr, size: 32),
                  const SizedBox(width: 10),
                  Text(pr.label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                ],
              ),
              const SizedBox(height: 8),
              Segmented<int>(
                options: AppConstants.remindOptions,
                value: AppConstants.remindOptions.containsKey(pr.remindDays) ? pr.remindDays : 30,
                onChanged: (d) {
                  pr.remindDays = d;
                  vv.save();
                },
              ),
              const SizedBox(height: 16),
            ],
            if (v.notifications.supported)
              PillButton(
                label: 'Allow notifications',
                icon: LucideIcons.bellRing,
                dark: false,
                height: 52,
                onTap: () async {
                  await v.notifications.requestPermission();
                  await v.save();
                  if (ctx.mounted) Navigator.pop(ctx);
                },
              ),
          ],
        );
      },
    );
  }
}

class _ExpiredCard extends StatelessWidget {
  const _ExpiredCard({required this.doc});

  final Doc doc;

  @override
  Widget build(BuildContext context) {
    final v = context.read<DocumentProvider>();
    final style = CategoryStyle.of(doc.category);
    return Tile(
      radius: 24,
      padding: const EdgeInsets.all(16),
      border: const BorderSide(color: AppColors.dangerBorder, width: 1.5),
      onTap: () => openDoc(context, doc),
      child: Column(
        children: [
          Row(
            children: [
              IconBadge(icon: style.icon, bg: style.bg, fg: style.fg),
              const SizedBox(width: 12),
              Expanded(
                child: TwoLine(title: doc.name, subtitle: '${v.ownerLabel(doc)} · expired ${fmtDate(doc.expiry!)}'),
              ),
              ?expiryPill(v, doc, height: 26),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: PillButton(
                  label: 'Upload renewed copy',
                  height: 48,
                  onTap: () => showUploadSheet(context, replacing: doc),
                ),
              ),
              const SizedBox(width: 8),
              SoftPill(
                label: 'Snooze',
                height: 48,
                onTap: () async {
                  await v.snooze(doc);
                  if (context.mounted) toast(context, 'Snoozed for ${AppConstants.snoozeDays} days');
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.doc});

  final Doc doc;

  @override
  Widget build(BuildContext context) {
    final v = context.read<DocumentProvider>();
    return DocRow(
      doc: doc,
      muted: true,
      subtitle: '${v.ownerLabel(doc)} · ${doc.archivedNote ?? 'moved ${fmtDate(doc.archivedAt!)}'}',
    );
  }
}
