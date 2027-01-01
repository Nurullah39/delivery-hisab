import 'package:flutter/material.dart';

import 'core/app_config.dart';
import 'core/notifications.dart';
import 'core/settings.dart';
import 'core/theme.dart';
import 'data/models.dart';
import 'features/baki.dart';
import 'features/delivery.dart';
import 'features/home.dart';
import 'features/reports.dart';
import 'features/transactions.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppSettings.instance.load();
  await BillNotifications.initialize();
  await BillNotifications.syncAll();
  runApp(const DeliveryHisabApp());
}

class DeliveryHisabApp extends StatefulWidget {
  const DeliveryHisabApp({super.key});

  @override
  State<DeliveryHisabApp> createState() => _DeliveryHisabAppState();
}

class _DeliveryHisabAppState extends State<DeliveryHisabApp> {
  final _settings = AppSettings.instance;
  bool _unlocked = false;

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

  @override
  Widget build(BuildContext context) {
    final locked = _settings.lockEnabled && !_unlocked;
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: _settings.themeMode,
      home: locked
          ? LockScreen(onUnlocked: () => setState(() => _unlocked = true))
          : const MainShell(),
    );
  }
}

class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.onUnlocked});
  final VoidCallback onUnlocked;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    if (AppSettings.instance.fingerprintEnabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _tryBiometric());
    }
  }

  Future<void> _tryBiometric() async {
    if (await BiometricAuth.authenticate()) widget.onUnlocked();
  }

  Future<void> _submit() async {
    if (await AppSettings.instance.checkPin(_controller.text.trim())) {
      widget.onUnlocked();
    } else {
      setState(() => _error = 'PIN মিলল না, আবার চেষ্টা করুন');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock, size: 56, color: AppColors.primaryLight),
              const SizedBox(height: 16),
              Text(AppConfig.appName,
                  style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 24),
              TextField(
                controller: _controller,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: InputDecoration(
                  labelText: 'আপনার PIN দিন',
                  errorText: _error,
                ),
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: _submit, child: const Text('খুলুন')),
              if (AppSettings.instance.fingerprintEnabled)
                TextButton.icon(
                  onPressed: _tryBiometric,
                  icon: const Icon(Icons.fingerprint),
                  label: const Text('ফিঙ্গারপ্রিন্ট দিয়ে খুলুন'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// নিচের নেভিগেশন: হোম | হিসাব | বাকি | ডেলিভারি (ঐচ্ছিক) | রিপোর্ট + ＋
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  int _refreshTick = 0;

  void _changed() => setState(() => _refreshTick++);

  Future<void> _openTxForm(TxType type, {String? category}) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            TxFormScreen(initialType: type, initialCategory: category),
      ),
    );
    if (saved == true) _changed();
  }

  void _openAddMenu(bool deliveryEnabled) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.arrow_upward),
              title: const Text('ব্যয় যোগ করুন'),
              onTap: () {
                Navigator.pop(sheetContext);
                _openTxForm(TxType.expense);
              },
            ),
            ListTile(
              leading: const Icon(Icons.arrow_downward),
              title: const Text('আয় যোগ করুন'),
              onTap: () {
                Navigator.pop(sheetContext);
                _openTxForm(TxType.income);
              },
            ),
            ListTile(
              leading: const Icon(Icons.shopping_basket),
              title: const Text('বাজার খরচ যোগ করুন'),
              onTap: () {
                Navigator.pop(sheetContext);
                _openTxForm(TxType.expense, category: 'বাজার');
              },
            ),
            ListTile(
              leading: const Icon(Icons.people),
              title: const Text('বাকি যোগ করুন'),
              onTap: () {
                Navigator.pop(sheetContext);
                setState(() => _index = 2);
              },
            ),
            if (deliveryEnabled)
              ListTile(
                leading: const Icon(Icons.delivery_dining),
                title: const Text('ডেলিভারি অর্ডার যোগ করুন'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  setState(() => _index = 3);
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final deliveryEnabled = AppSettings.instance.deliveryEnabled;
    final pages = <Widget>[
      HomeScreen(key: ValueKey('home-$_refreshTick'), onChanged: _changed),
      TransactionsScreen(
          key: ValueKey('tx-$_refreshTick'), onChanged: _changed),
      BakiScreen(key: ValueKey('baki-$_refreshTick'), onChanged: _changed),
      if (deliveryEnabled)
        DeliveryScreen(
            key: ValueKey('delivery-$_refreshTick'), onChanged: _changed),
      ReportsScreen(key: ValueKey('reports-$_refreshTick')),
    ];
    if (_index >= pages.length) _index = 0;
    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openAddMenu(deliveryEnabled),
        tooltip: 'যোগ করুন',
        child: const Icon(Icons.add),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.home), label: 'হোম'),
          const NavigationDestination(
              icon: Icon(Icons.list_alt), label: 'হিসাব'),
          const NavigationDestination(
              icon: Icon(Icons.people), label: 'বাকি'),
          if (deliveryEnabled)
            const NavigationDestination(
                icon: Icon(Icons.delivery_dining), label: 'ডেলিভারি'),
          const NavigationDestination(
              icon: Icon(Icons.bar_chart), label: 'রিপোর্ট'),
        ],
      ),
    );
  }
}
