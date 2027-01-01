import 'package:flutter/material.dart';

import '../core/app_config.dart';
import '../core/bangla.dart';
import '../core/notifications.dart';
import '../core/settings.dart';
import '../data/backup.dart';
import 'widgets.dart';

/// সেটিংস: বাজার বাজেট, থিম, অঙ্ক, ডেলিভারি মডিউল, নিজের PIN লক, ব্যাকআপ।
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _settings = AppSettings.instance;

  @override
  void initState() {
    super.initState();
    _settings.addListener(_rebuild);
  }

  @override
  void dispose() {
    _settings.removeListener(_rebuild);
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  Future<void> _editBazarBudget() async {
    final monthly = TextEditingController(
        text: '${_settings.bazarMonthlyPoisha / 100}');
    final daily =
        TextEditingController(text: '${_settings.bazarDailyPoisha / 100}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('বাজার বাজেট'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: monthly,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                  labelText: 'মাসিক বাজেট', prefixText: '৳ '),
            ),
            TextField(
              controller: daily,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                  labelText: 'দৈনিক বরাদ্দ', prefixText: '৳ '),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('বাতিল')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('সেভ করুন')),
        ],
      ),
    );
    if (ok != true) return;
    final m = parseTaka(monthly.text);
    final d = parseTaka(daily.text);
    if (m == null || d == null) {
      if (mounted) showSnack(context, 'সঠিক টাকার অঙ্ক দিন');
      return;
    }
    await _settings.setBazarBudget(m, d);
  }

  Future<String?> _askPin(String title) async {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration: const InputDecoration(labelText: '৪–৬ সংখ্যার PIN'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('ঠিক আছে'),
          ),
        ],
      ),
    );
  }

  Future<void> _setupPin() async {
    final pin = await _askPin('নিজের PIN বসান');
    if (pin == null) return;
    if (pin.length < 4) {
      if (mounted) showSnack(context, 'PIN কমপক্ষে ৪ সংখ্যার হতে হবে');
      return;
    }
    final again = await _askPin('PIN আবার দিন');
    if (again != pin) {
      if (mounted) showSnack(context, 'দুইবার PIN মিলল না');
      return;
    }
    await _settings.setPin(pin);
    if (mounted) showSnack(context, 'PIN লক চালু হয়েছে');
  }

  Future<void> _disablePin() async {
    final pin = await _askPin('বর্তমান PIN দিন');
    if (pin == null) return;
    if (!await _settings.checkPin(pin)) {
      if (mounted) showSnack(context, 'PIN মিলল না');
      return;
    }
    await _settings.disablePin();
    if (mounted) showSnack(context, 'PIN লক বন্ধ হয়েছে');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('সেটিংস')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.shopping_basket),
              title: const Text('বাজার বাজেট'),
              subtitle: Text(
                  'মাসিক ${formatTaka(_settings.bazarMonthlyPoisha)} · দৈনিক ${formatTaka(_settings.bazarDailyPoisha)}'),
              trailing: const Icon(Icons.edit),
              onTap: _editBazarBudget,
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.brightness_6),
                  title: const Text('থিম'),
                  trailing: SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(
                          value: ThemeMode.system, label: Text('সিস্টেম')),
                      ButtonSegment(
                          value: ThemeMode.light, label: Text('হালকা')),
                      ButtonSegment(
                          value: ThemeMode.dark, label: Text('গাঢ়')),
                    ],
                    selected: {_settings.themeMode},
                    onSelectionChanged: (s) =>
                        _settings.setThemeMode(s.first),
                  ),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.pin),
                  title: const Text('বাংলা অঙ্ক'),
                  value: _settings.banglaDigits,
                  onChanged: _settings.setBanglaDigits,
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.delivery_dining),
                  title: const Text('ডেলিভারি মডিউল'),
                  subtitle: const Text('বন্ধ করলে ডেলিভারি ট্যাব লুকিয়ে যাবে'),
                  value: _settings.deliveryEnabled,
                  onChanged: _settings.setDeliveryEnabled,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.lock),
                  title: const Text('নিজের PIN লক'),
                  subtitle: const Text('অ্যাপ খুলতে আপনার বসানো PIN লাগবে'),
                  value: _settings.pinEnabled,
                  onChanged: (v) => v ? _setupPin() : _disablePin(),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.fingerprint),
                  title: const Text('ফিঙ্গারপ্রিন্ট লক'),
                  subtitle: const Text('PIN চালু থাকলেই ব্যবহার করা যাবে'),
                  value: _settings.fingerprintEnabled,
                  onChanged: !_settings.pinEnabled
                      ? null
                      : (v) async {
                          if (v && !await BiometricAuth.isAvailable()) {
                            if (mounted) {
                              showSnack(context,
                                  'এই ফোনে ফিঙ্গারপ্রিন্ট বসানো নেই');
                            }
                            return;
                          }
                          await _settings.setFingerprintEnabled(v);
                        },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.backup),
                  title: const Text('ব্যাকআপ শেয়ার করুন (JSON)'),
                  onTap: () => BackupService.shareBackup(),
                ),
                ListTile(
                  leading: const Icon(Icons.save),
                  title: const Text('ব্যাকআপ ফোনে সেভ করুন'),
                  onTap: () async {
                    final saved = await BackupService.saveBackup();
                    if (mounted) {
                      showSnack(context,
                          saved ? 'ব্যাকআপ সেভ হয়েছে' : 'সেভ বাতিল হয়েছে');
                    }
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.restore),
                  title: const Text('ব্যাকআপ ফেরত আনুন'),
                  subtitle:
                      const Text('সতর্কতা: বর্তমান সব তথ্য মুছে ব্যাকআপ বসবে'),
                  onTap: () async {
                    final ok = await confirmDialog(context, 'ব্যাকআপ ফেরত আনবেন?',
                        'বর্তমান সব তথ্য মুছে ব্যাকআপের তথ্য বসবে।');
                    if (!ok) return;
                    try {
                      final done = await BackupService.importFromFile();
                      await _settings.load();
                      if (mounted) {
                        showSnack(context,
                            done ? 'ব্যাকআপ ফেরত এসেছে' : 'বাতিল হয়েছে');
                      }
                    } on FormatException catch (e) {
                      if (mounted) showSnack(context, e.message);
                    }
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.table_chart),
                  title: const Text('হিসাবের CSV রপ্তানি'),
                  onTap: () => BackupService.shareTxCsv(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            '${AppConfig.appName} · অফলাইন-প্রথম, সব তথ্য এই ফোনেই থাকে। '
            'লগইন ছাড়াই চলে; অ্যাপ মুছলে ব্যাকআপ ছাড়া তথ্য হারাবে।',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
