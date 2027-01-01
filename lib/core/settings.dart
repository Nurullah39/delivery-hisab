import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';

import '../data/database.dart';
import 'bangla.dart';

/// অ্যাপের সেটিংস: থিম, অঙ্ক, বাজার বাজেট, নিজের PIN ও ফিঙ্গারপ্রিন্ট লক।
/// PIN কখনো সরাসরি বা হার্ডকোডেড থাকে না — ব্যবহারকারীর নিজের PIN-এর
/// salt-সহ iterated SHA-256 হ্যাশ সংরক্ষণ হয়।
class AppSettings extends ChangeNotifier {
  AppSettings._();
  static final AppSettings instance = AppSettings._();

  ThemeMode themeMode = ThemeMode.system;
  bool banglaDigits = true;
  bool pinEnabled = false;
  bool fingerprintEnabled = false;
  bool deliveryEnabled = true;
  int bazarMonthlyPoisha = 1200000; // ১২,০০০৳
  int bazarDailyPoisha = 40000; // ৪০০৳
  String? _pinHash;

  bool get lockEnabled => pinEnabled;

  Future<void> load() async {
    final db = AppDatabase.instance;
    themeMode = switch (await db.setting('theme_mode')) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    banglaDigits = (await db.setting('bangla_digits')) != '0';
    useBanglaDigits = banglaDigits;
    pinEnabled = (await db.setting('pin_enabled')) == '1';
    fingerprintEnabled = (await db.setting('fingerprint_enabled')) == '1';
    deliveryEnabled = (await db.setting('delivery_enabled')) != '0';
    bazarMonthlyPoisha =
        int.tryParse(await db.setting('bazar_monthly') ?? '') ?? bazarMonthlyPoisha;
    bazarDailyPoisha =
        int.tryParse(await db.setting('bazar_daily') ?? '') ?? bazarDailyPoisha;
    _pinHash = await db.setting('pin_hash');
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode;
    notifyListeners();
    await AppDatabase.instance.setSetting('theme_mode', mode.name);
  }

  Future<void> setBanglaDigits(bool value) async {
    banglaDigits = value;
    useBanglaDigits = value;
    notifyListeners();
    await AppDatabase.instance.setSetting('bangla_digits', value ? '1' : '0');
  }

  Future<void> setDeliveryEnabled(bool value) async {
    deliveryEnabled = value;
    notifyListeners();
    await AppDatabase.instance
        .setSetting('delivery_enabled', value ? '1' : '0');
  }

  Future<void> setBazarBudget(int monthlyPoisha, int dailyPoisha) async {
    bazarMonthlyPoisha = monthlyPoisha;
    bazarDailyPoisha = dailyPoisha;
    notifyListeners();
    final db = AppDatabase.instance;
    await db.setSetting('bazar_monthly', '$monthlyPoisha');
    await db.setSetting('bazar_daily', '$dailyPoisha');
  }

  // ---- PIN -----------------------------------------------------------
  static const _iterations = 60000;

  static String _hash(String pin, String saltHex, int iterations) {
    List<int> bytes = utf8.encode('delivery_hisab:$saltHex:$pin');
    for (var i = 0; i < iterations; i++) {
      bytes = sha256.convert(bytes).bytes;
    }
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static String _newHash(String pin) {
    final random = Random.secure();
    final salt = List<int>.generate(16, (_) => random.nextInt(256))
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    return 'v1:$salt:$_iterations:${_hash(pin, salt, _iterations)}';
  }

  Future<bool> checkPin(String pin) async {
    final stored = _pinHash;
    if (stored == null || stored.isEmpty) return false;
    final parts = stored.split(':');
    if (parts.length != 4) return false;
    final iterations = int.tryParse(parts[2]) ?? _iterations;
    return _hash(pin, parts[1], iterations) == parts[3];
  }

  Future<void> setPin(String pin) async {
    _pinHash = _newHash(pin);
    pinEnabled = true;
    notifyListeners();
    final db = AppDatabase.instance;
    await db.setSetting('pin_hash', _pinHash!);
    await db.setSetting('pin_enabled', '1');
  }

  Future<void> disablePin() async {
    pinEnabled = false;
    fingerprintEnabled = false;
    _pinHash = null;
    notifyListeners();
    final db = AppDatabase.instance;
    await db.setSetting('pin_enabled', '0');
    await db.setSetting('fingerprint_enabled', '0');
    await db.setSetting('pin_hash', '');
  }

  Future<void> setFingerprintEnabled(bool value) async {
    fingerprintEnabled = value;
    notifyListeners();
    await AppDatabase.instance
        .setSetting('fingerprint_enabled', value ? '1' : '0');
  }
}
