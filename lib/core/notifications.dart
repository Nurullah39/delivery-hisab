import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:local_auth/local_auth.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../core/app_config.dart';
import '../data/database.dart';
import '../data/models.dart';
import 'bangla.dart';

/// বিল রিমাইন্ডার নোটিফিকেশন। exact alarm নয় (inexact), তাই
/// SCHEDULE_EXACT_ALARM অনুমতি লাগবে না। সময় অঞ্চল Asia/Dhaka।
abstract final class BillNotifications {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'bill_reminders',
      'বিল রিমাইন্ডার',
      channelDescription: 'বিলের শেষ তারিখের আগে মনে করিয়ে দেয়',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
  );

  static Future<void> initialize() async {
    if (_ready) return;
    try {
      tz_data.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Dhaka'));
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  static Future<bool> requestPermission() async {
    await initialize();
    if (!_ready) return false;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return await android?.requestNotificationsPermission() ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> scheduleFor(Bill bill) async {
    await initialize();
    if (!_ready || bill.id == null) return;
    try {
      await _plugin.cancel(id: 200000 + bill.id!);
      if (bill.paid && !bill.repeatsMonthly) return;
      final now = DateTime.now();
      var due = bill.dueDate;
      while (bill.repeatsMonthly &&
          DateTime(due.year, due.month, due.day)
              .isBefore(DateTime(now.year, now.month, now.day))) {
        due = DateTime(due.year, due.month + 1, due.day);
      }
      var remindAt = DateTime(due.year, due.month, due.day - 1, 9);
      if (!remindAt.isAfter(now)) {
        if (!DateTime(due.year, due.month, due.day, 23, 59).isAfter(now)) {
          return;
        }
        remindAt = now.add(const Duration(minutes: 1));
      }
      await _plugin.zonedSchedule(
        id: 200000 + bill.id!,
        title: 'বিলের তারিখ আসছে: ${bill.name}',
        body: '${formatTaka(bill.amountPoisha)} · শেষ তারিখ ${formatDateShort(due)}',
        scheduledDate: tz.TZDateTime.from(remindAt, tz.local),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (_) {
      // অনুমতি না থাকলে চুপচাপ বাদ; মূল অ্যাপ চলবে।
    }
  }

  static Future<void> cancelFor(int billId) async {
    await initialize();
    if (!_ready) return;
    try {
      await _plugin.cancel(id: 200000 + billId);
    } catch (_) {}
  }

  static Future<void> syncAll() async {
    try {
      for (final bill in await AppDatabase.instance.bills()) {
        await scheduleFor(bill);
      }
    } catch (_) {}
  }
}

/// ফিঙ্গারপ্রিন্ট লক; ব্যর্থ হলে PIN-ই বিকল্প পথ।
abstract final class BiometricAuth {
  static final _auth = LocalAuthentication();

  static Future<bool> isAvailable() async {
    try {
      if (!await _auth.canCheckBiometrics) return false;
      return (await _auth.getAvailableBiometrics()).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> authenticate() async {
    try {
      return await _auth.authenticate(
        localizedReason: '${AppConfig.appName} খুলতে ফিঙ্গারপ্রিন্ট দিন',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false;
    }
  }
}
