import 'package:document_manager/services/auth_service.dart';
import 'package:document_manager/services/notification_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

/// One reminder as Android would get it: wall-clock time plus zone name.
typedef Reminder = ({int id, String title, String body, String at, String zone});

/// The real [NotificationService] with the real Android plugin code on top of a recorded phone.
/// Only the "are we on a phone" answer is replaced, so no production code changes.
class PhoneNotifications extends NotificationService {
  @override
  bool get supported => true;
}

/// Plays the Android side of flutter_local_notifications and flutter_timezone.
class FakePhone {
  FakePhone({this.zone = 'Asia/Kolkata', this.allowed = true}) {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(_tz, (_) async => {'identifier': zone});
    m.setMockMethodCallHandler(_plugin, _onCall);
    addTearDown(() {
      m.setMockMethodCallHandler(_tz, null);
      m.setMockMethodCallHandler(_plugin, null);
    });
  }

  static const _tz = MethodChannel('flutter_timezone');
  static const _plugin = MethodChannel('dexterous.com/flutter/local_notifications');

  String zone;
  bool allowed;

  /// Throws on the n-th schedule call (1-based), as a killed app or a full alarm list would.
  int? failAt;
  final calls = <String>[];
  final Map<int, Reminder> _pending = {};

  List<Reminder> get pending => _pending.values.toList()..sort((a, b) => a.at.compareTo(b.at));

  Future<Object?> _onCall(MethodCall c) async {
    calls.add(c.method);
    switch (c.method) {
      case 'cancelAllPendingNotifications':
        _pending.clear();
      case 'cancel':
        _pending.remove((c.arguments as Map)['id']);
      case 'zonedSchedule':
        if (calls.where((m) => m == 'zonedSchedule').length == failAt) {
          throw PlatformException(code: 'error', message: 'Maximum limit of concurrent alarms 500 reached');
        }
        final a = c.arguments as Map;
        _pending[a['id'] as int] = (
          id: a['id'] as int,
          title: a['title'] as String,
          body: a['body'] as String,
          at: a['scheduledDateTime'] as String,
          zone: a['timeZoneName'] as String,
        );
      case 'pendingNotificationRequests':
        return [for (final r in _pending.values) {'id': r.id, 'title': r.title, 'body': r.body, 'payload': ''}];
      case 'requestNotificationsPermission' || 'areNotificationsEnabled':
        return allowed;
      case 'openAppNotificationSettings' || 'initialize':
        return true;
    }
    return null;
  }
}

/// A lock prompt the test answers by hand.
class FakeAuth extends AuthService {
  FakeAuth(this._ask);

  final Future<bool> Function(String reason) _ask;

  @override
  Future<bool> get isSupported async => true;

  @override
  Future<bool> authenticate(String reason) async {
    busy = true;
    try {
      return await _ask(reason);
    } finally {
      busy = false;
    }
  }
}
