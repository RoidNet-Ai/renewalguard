import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// One reminder the app intends to deliver, worked out from the person's own
/// records. Pure data: the planning below has no plugin in it, so the rules can
/// be tested on a laptop with a frozen clock.
@immutable
class ReminderPlan {
  const ReminderPlan({
    required this.id,
    required this.when,
    required this.recordId,
    required this.title,
    required this.body,
  });

  final int id;
  final DateTime when;
  final String recordId;
  final String title;
  final String body;

  @override
  String toString() => 'ReminderPlan($id, $when, $recordId)';
}

/// What to remind about, from the records themselves.
///
/// Two reminders per record at most: a few days before the date, and on the
/// morning of the date. Nothing in the past is scheduled, so a person who
/// restores three years of history does not get three years of notifications.
/// Ids are derived from the record id, so rescheduling replaces a record's
/// reminder instead of stacking a second copy of it.
List<ReminderPlan> planReminders({
  required List<Map<String, dynamic>> records,
  required String dueField,
  required DateTime now,
  required String Function(Map<String, dynamic> record) titleOf,
  required String Function(
    Map<String, dynamic> record,
    DateTime due,
    int daysBefore,
  )
  bodyOf,
  int daysBefore = 3,
  int hour = 9,
}) {
  final out = <ReminderPlan>[];
  for (final record in records) {
    final raw = record[dueField];
    final due = raw is String && raw.isNotEmpty ? DateTime.tryParse(raw) : null;
    if (due == null) continue;
    final recordId = '${record['id'] ?? ''}';
    if (recordId.isEmpty) continue;

    final offsets = <int>[daysBefore, 0];
    for (final offset in offsets) {
      final day = DateTime(
        due.year,
        due.month,
        due.day,
      ).subtract(Duration(days: offset));
      final when = DateTime(day.year, day.month, day.day, hour);
      // Strictly in the future: a reminder for a moment that has passed is a
      // notification that fires the instant it is scheduled, which reads as a
      // bug to the person holding the phone.
      if (!when.isAfter(now)) continue;
      out.add(
        ReminderPlan(
          id: _idFor(recordId, offset),
          when: when,
          recordId: recordId,
          title: titleOf(record),
          body: bodyOf(record, due, offset),
        ),
      );
    }
  }
  out.sort((a, b) => a.when.compareTo(b.when));
  return out;
}

/// A stable id per record and offset: same record, same slot, same id, so a
/// reschedule overwrites rather than duplicates. Kept inside the 32-bit range
/// Android notification ids live in.
int _idFor(String recordId, int offset) {
  var hash = 0x811c9dc5;
  for (final unit in recordId.codeUnits) {
    hash = (hash ^ unit) * 0x01000193 & 0x7fffffff;
  }
  return (hash + offset) & 0x7fffffff;
}

/// The plugin, and the one place the app talks to it.
///
/// Nothing here needs the network and nothing is tracked: a local notification
/// is the app talking to the phone it is installed on.
class Reminders {
  Reminders._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static const AndroidNotificationDetails _android = AndroidNotificationDetails(
    'reminders',
    'Reminders',
    channelDescription: 'Dates from your own records',
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
  );

  static const NotificationDetails _details = NotificationDetails(
    android: _android,
    iOS: DarwinNotificationDetails(),
  );

  static Future<void> init() async {
    if (_ready) return;
    try {
      tzdata.initializeTimeZones();
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      _ready = true;
    } catch (e) {
      debugPrint('Reminders: init failed $e');
    }
  }

  /// Asked in context, the first time a dated record is saved, not on launch.
  static Future<bool> ensurePermission() async {
    await init();
    if (!_ready) return false;
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android != null)
        return await android.requestNotificationsPermission() ?? false;
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      if (ios != null)
        return await ios.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            ) ??
            false;
    } catch (e) {
      debugPrint('Reminders: permission failed $e');
    }
    return false;
  }

  /// Replace every scheduled reminder with the current plan.
  static Future<void> reschedule(List<ReminderPlan> plan) async {
    await init();
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
      for (final reminder in plan) {
        await _plugin.zonedSchedule(
          id: reminder.id,
          title: reminder.title,
          body: reminder.body,
          scheduledDate: _when(reminder.when),
          notificationDetails: _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
      debugPrint('Reminders: ${plan.length} scheduled');
    } catch (e) {
      debugPrint('Reminders: reschedule failed $e');
    }
  }

  static tz.TZDateTime _when(DateTime at) => tz.TZDateTime.from(at, tz.local);

  /// What the app schedules right now, from the records it holds.
  static List<ReminderPlan> plan({
    required List<Map<String, dynamic>> records,
    required String dueField,
    required String Function(Map<String, dynamic>) titleOf,
    required String Function(Map<String, dynamic>, DateTime, int) bodyOf,
    DateTime? now,
  }) => planReminders(
    records: records,
    dueField: dueField,
    now: now ?? clock.now(),
    titleOf: titleOf,
    bodyOf: bodyOf,
  );
}
