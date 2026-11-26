import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'util.dart';

/// Persistent storage: SharedPreferences for app data, secure storage for API keys.
class Store {
  late SharedPreferences _p;
  final FlutterSecureStorage _secure = const FlutterSecureStorage();

  Future<void> init() async {
    _p = await SharedPreferences.getInstance();
  }

  List<Map<String, dynamic>> readList(String key) {
    final s = _p.getString(key);
    if (s == null) return [];
    try {
      return (jsonDecode(s) as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    } catch (e) {
      debugPrint('Store.readList($key) failed: $e');
      return [];
    }
  }

  Future<void> writeList(String key, List<Map<String, dynamic>> v) async {
    await _p.setString(key, jsonEncode(v));
  }

  Map<String, dynamic>? readMap(String key) {
    final s = _p.getString(key);
    if (s == null) return null;
    try {
      return Map<String, dynamic>.from(jsonDecode(s) as Map);
    } catch (e) {
      debugPrint('Store.readMap($key) failed: $e');
      return null;
    }
  }

  Future<void> writeMap(String key, Map<String, dynamic> v) async {
    await _p.setString(key, jsonEncode(v));
  }

  String? getString(String key) => _p.getString(key);
  Future<void> setString(String key, String v) async {
    await _p.setString(key, v);
  }

  int? getInt(String key) => _p.getInt(key);
  Future<void> setInt(String key, int v) async {
    await _p.setInt(key, v);
  }

  bool getBool(String key) => _p.getBool(key) ?? false;
  Future<void> setBool(String key, bool v) async {
    await _p.setBool(key, v);
  }

  Future<void> remove(String key) async {
    await _p.remove(key);
  }

  Future<String?> secureRead(String key) async {
    try {
      return await _secure.read(key: key);
    } catch (e) {
      debugPrint('secureRead failed: $e');
      return null;
    }
  }

  Future<bool> secureWrite(String key, String value) async {
    try {
      await _secure.write(key: key, value: value);
      return true;
    } catch (e) {
      debugPrint('secureWrite failed: $e');
      return false;
    }
  }
}

class Security {
  static String newSalt() {
    final r = Random.secure();
    final bytes = List<int>.generate(16, (_) => r.nextInt(256));
    return base64UrlEncode(bytes);
  }

  /// Salted, iterated SHA-256. Passwords are never stored in plain text.
  static String hash(String password, String salt) {
    var d = utf8.encode('$salt:$password');
    for (var i = 0; i < 3000; i++) {
      d = Uint8List.fromList(sha256.convert(d).bytes);
    }
    return base64UrlEncode(d);
  }
}

class NotificationService {
  final FlutterLocalNotificationsPlugin _p = FlutterLocalNotificationsPlugin();
  bool ready = false;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'bill_reminder',
      'یادآوری قبض',
      channelDescription: 'یادآوری زمان پرداخت قبض برق',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  Future<void> init() async {
    try {
      tzdata.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Tehran'));
      await _p.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );
      ready = true;
    } catch (e) {
      debugPrint('Notification init failed: $e');
      ready = false;
    }
  }

  Future<bool> requestPermission() async {
    if (!ready) return false;
    try {
      final a = _p.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final r = await a?.requestNotificationsPermission();
      return r ?? false;
    } catch (e) {
      debugPrint('Permission request failed: $e');
      return false;
    }
  }

  Future<void> cancelReminders() async {
    if (!ready) return;
    try {
      for (var i = 0; i < 12; i++) {
        await _p.cancel(100 + i);
      }
    } catch (e) {
      debugPrint('cancel failed: $e');
    }
  }

  /// Schedules one notification for each of the next 12 Jalali months.
  /// Returns the number of notifications scheduled (0 on failure).
  Future<int> scheduleReminders(int jalaliDay, int hour, int minute) async {
    if (!ready) return 0;
    await cancelReminders();
    var count = 0;
    try {
      final now = tz.TZDateTime.now(tz.local);
      final today = jalaliOf(DateTime(now.year, now.month, now.day));
      var jy = today[0];
      var jm = today[1];
      for (var i = 0; i < 13 && count < 12; i++) {
        final g = toGregorian(jy, jm, jalaliDay);
        final when = tz.TZDateTime(tz.local, g[0], g[1], g[2], hour, minute);
        if (when.isAfter(now)) {
          await _p.zonedSchedule(
            100 + count,
            'یادآوری پرداخت قبض برق',
            'زمان پرداخت قبض برق فرا رسیده است.',
            when,
            _details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          );
          count++;
        }
        jm++;
        if (jm > 12) {
          jm = 1;
          jy++;
        }
      }
    } catch (e) {
      debugPrint('schedule failed: $e');
      return 0;
    }
    return count;
  }
}
