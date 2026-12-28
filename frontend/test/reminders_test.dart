import 'package:document_manager/models/document.dart';
import 'package:document_manager/models/profile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

import 'phone_support.dart';

Doc doc(String id, DateTime? expiry, {String profile = 'me'}) => Doc(
  id: id,
  name: 'Passport $id',
  category: 'ID',
  profileId: profile,
  path: 'Asha/ID/$id.pdf',
  addedAt: DateTime(2026),
  expiry: expiry,
);

Profile me({int days = 30}) => Profile(id: 'me', name: 'Asha', isMe: true, remindDays: days);

DateTime inDays(int n) {
  final t = DateTime.now();
  return DateTime(t.year, t.month, t.day + n);
}

String iso(DateTime d, [int hour = 9]) =>
    DateTime(d.year, d.month, d.day, hour).toIso8601String().split('.').first;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('control: Asia/Kolkata gets three reminders at 09:00 Indian time', () async {
    final phone = FakePhone();
    final n = PhoneNotifications();
    await n.init();
    final e = inDays(100);
    await n.reschedule([doc('a', e)], [me()]);
    expect(phone.pending.map((r) => (r.at, r.zone)), [
      (iso(inDays(70)), 'Asia/Kolkata'),
      (iso(inDays(93)), 'Asia/Kolkata'),
      (iso(e), 'Asia/Kolkata'),
    ]);
  });

  test('a phone that calls its zone Asia/Calcutta is reminded at 09:00 Indian time', () async {
    final phone = FakePhone(zone: 'Asia/Calcutta');
    final n = PhoneNotifications();
    await n.init();
    await n.reschedule([doc('a', inDays(100))], [me()]);
    expect(phone.pending.map((r) => r.zone).toSet(), {'Asia/Calcutta'});
  });

  test('old and alias zone names a phone may report are known', () async {
    FakePhone();
    await PhoneNotifications().init();
    final known = tz.timeZoneDatabase.locations.keys;
    for (final z in ['Asia/Calcutta', 'Canada/Eastern', 'America/Montreal', 'US/Eastern', 'Asia/Muscat', 'GMT']) {
      expect(known, contains(z));
    }
  });

  test('09:00 stays 09:00 across a clock change', () async {
    final phone = FakePhone(zone: 'America/Toronto');
    final n = PhoneNotifications();
    await n.init();
    // Every expiry over the next year: some windows cross March or November.
    for (var i = 40; i < 400; i += 10) {
      await n.reschedule([doc('a', inDays(i))], [me()]);
      expect(phone.pending.map((r) => r.at.substring(11)).toSet(), {'09:00:00'}, reason: 'expiry ${inDays(i)}');
    }
  });

  test('snoozing an expired document reminds again when the snooze ends', () async {
    final phone = FakePhone();
    final n = PhoneNotifications();
    await n.init();
    final d = doc('a', inDays(-3))..snoozedUntil = DateTime.now().add(const Duration(days: 7));
    await n.reschedule([d], [me()]);
    expect(phone.pending.single.at, iso(inDays(7)));
  });

  test('a snoozed document that has not expired still gets its reminders', () async {
    final phone = FakePhone();
    final n = PhoneNotifications();
    await n.init();
    final d = doc('a', inDays(5))..snoozedUntil = DateTime.now().add(const Duration(days: 2));
    await n.reschedule([d], [me()]);
    expect(phone.pending, hasLength(1));
  });

  test('one refused alarm does not take the other reminders with it', () async {
    final phone = FakePhone()..failAt = 2;
    final n = PhoneNotifications();
    await n.init();
    await n.reschedule([doc('a', inDays(100)), doc('b', inDays(200))], [me()]).catchError((_) {});
    expect(phone.pending, hasLength(5));
  });

  test('old reminders are only dropped once the new ones are set', () async {
    final phone = FakePhone();
    final n = PhoneNotifications();
    await n.init();
    final docs = [doc('a', inDays(100)), doc('b', inDays(200))];
    await n.reschedule(docs, [me()]);
    // Same list saved again, app killed after the first alarm.
    phone
      ..calls.clear()
      ..failAt = 2;
    await n.reschedule(docs, [me()]).catchError((_) {});
    expect(phone.pending, hasLength(6), reason: 'an app killed in the middle has lost reminders it already had');
  });

  test('a document that was deleted or renewed no longer reminds', () async {
    final phone = FakePhone();
    final n = PhoneNotifications();
    await n.init();
    final (a, b) = (doc('a', inDays(100)), doc('b', inDays(200)));
    await n.reschedule([a, b], [me()]);
    b.archivedAt = DateTime.now();
    await n.reschedule([a, b], [me()]);
    expect(phone.pending.map((r) => r.title).toSet(), {'Your Passport a'});
    await n.reschedule([], [me()]);
    expect(phone.pending, isEmpty);
  });

  test("a locked person's reminder does not name the document", () async {
    final phone = FakePhone();
    final n = PhoneNotifications();
    await n.init();
    await n.reschedule([doc('a', inDays(100), profile: 'mom')], [Profile(id: 'mom', name: 'Mom', locked: true)]);
    expect(phone.pending.map((r) => r.title).toSet(), {"Mom's document"});
  });

  test('travelling: the zone is read again while the app stays open', () async {
    final phone = FakePhone();
    final n = PhoneNotifications();
    await n.init();
    phone.zone = 'America/Toronto';
    await n.init();
    await n.reschedule([doc('a', inDays(100))], [me()]);
    expect(phone.pending.first.zone, 'America/Toronto');
  });

  test('days left counts calendar days, whatever the clock does', () {
    // Run with TZ=America/Toronto. 14 March 2027: clocks go forward. 7 November 2027: back.
    expect(doc('a', DateTime(2027, 3, 15)).daysLeft(DateTime(2027, 3, 14, 8)), 1);
    expect(doc('a', DateTime(2027, 4, 1)).daysLeft(DateTime(2027, 3, 1, 8)), 31);
    expect(doc('a', DateTime(2027, 11, 8)).daysLeft(DateTime(2027, 11, 7, 8)), 1);
    // Expired yesterday across the forward change must count as expired.
    expect(doc('a', DateTime(2027, 3, 14)).daysLeft(DateTime(2027, 3, 15, 8)), -1);
    expect(doc('a', DateTime(2027, 3, 14)).isExpired(DateTime(2027, 3, 15, 8)), isTrue);
  });
}
