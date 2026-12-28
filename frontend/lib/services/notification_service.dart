import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/document.dart';
import '../models/profile.dart';

/// Schedules expiry reminders on the device (Android / iOS / macOS).
class NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  bool get supported => Platform.isAndroid || Platform.isIOS || Platform.isMacOS;

  Future<void> init() async {
    if (!supported || _ready) return;
    tzdata.initializeTimeZones();
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: darwin,
        macOS: darwin,
      ),
    );
    _ready = true;
  }

  /// Read before every run: the phone may have travelled since the last one.
  Future<void> _useLocalZone() async {
    try {
      tz.setLocalLocation(tz.getLocation((await FlutterTimezone.getLocalTimezone()).identifier));
    } catch (_) {
      // Unknown zone name: keep UTC, reminders may be a few hours off.
    }
  }

  /// False when the phone does not let DocVault notify.
  Future<bool> requestPermission() async {
    if (!_ready) return true;
    final android = await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    final ios = await _plugin
        .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: true, sound: true);
    return android ?? ios ?? true;
  }

  /// The phone's own page for DocVault's notifications. Android asks only twice; after that this is the only way.
  Future<void> openSettings() => _plugin.openAppNotificationSettings();

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'expiry',
      'Expiry reminders',
      channelDescription: 'Reminds you before documents expire',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
    macOS: DarwinNotificationDetails(),
  );

  /// Clears and re-creates every reminder. Cheap enough to call after each save.
  Future<void> reschedule(List<Doc> docs, List<Profile> profiles) async {
    if (!_ready) return;
    await _useLocalZone();
    final now = tz.TZDateTime.now(tz.local);
    final remindDays = {for (final p in profiles) p.id: p.remindDays};
    final owner = {for (final p in profiles) p.id: p};
    final jobs = <(tz.TZDateTime, String, String, int)>[];

    for (final d in docs) {
      final e = d.expiry;
      if (e == null || !d.remind || d.isArchived) continue;
      final pr = owner[d.profileId];
      // A locked person's document is not named where anyone can read it.
      final label = pr?.possessive(pr.locked ? 'document' : d.name) ?? d.name;
      final window = remindDays[d.profileId] ?? 30;
      final steps = {window, if (window > 7) 7, 0};
      var k = 0;
      for (final daysBefore in steps) {
        final at = tz.TZDateTime(tz.local, e.year, e.month, e.day - daysBefore, 9);
        if (at.isAfter(now)) {
          final body = daysBefore == 0 ? 'Expires today. Upload the renewed copy.' : 'Expires in $daysBefore days.';
          jobs.add((at, label, body, (d.id.hashCode & 0x0FFFFFFF) * 4 + k));
        }
        k++;
      }
      final s = d.snoozedUntil;
      if (s != null && s.isAfter(e)) {
        final at = tz.TZDateTime(tz.local, s.year, s.month, s.day, 9);
        if (at.isAfter(now)) {
          jobs.add((at, label, 'Snooze is over. Upload the renewed copy.', (d.id.hashCode & 0x0FFFFFFF) * 4 + 3));
        }
      }
    }
    jobs.sort((a, b) => a.$1.compareTo(b.$1));
    // iOS keeps at most 64 pending notifications.
    final keep = jobs.take(60).toList();
    // Drop only what is no longer wanted; the same id replaces. An app killed in between has lost none.
    final ids = {for (final j in keep) j.$4 & 0x7FFFFFFF};
    for (final old in await _plugin.pendingNotificationRequests()) {
      if (!ids.contains(old.id)) await _plugin.cancel(id: old.id);
    }
    for (final (at, title, body, id) in keep) {
      try {
        await _plugin.zonedSchedule(
          id: id & 0x7FFFFFFF,
          scheduledDate: at,
          notificationDetails: _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: title,
          body: body,
        );
      } catch (e) {
        debugPrint('Reminder skipped: $e');
      }
    }
  }
}
