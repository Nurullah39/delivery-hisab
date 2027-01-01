import 'package:flutter/material.dart';

import '../core/app_config.dart';
import '../core/bangla.dart';
import '../core/settings.dart';
import '../core/theme.dart';
import '../data/database.dart';
import '../data/logic.dart';
import '../data/models.dart';
import 'bills.dart';
import 'savings.dart';
import 'settings_screen.dart';
import 'transactions.dart';
import 'widgets.dart';

/// হোম: আজকের বাজার বাজেট, দৈনিক জমা, মাসের সারসংক্ষেপ, আসন্ন বিল।
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.onChanged});
  final VoidCallback? onChanged;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _loading = true;
  List<BazarDay> _bazarDays = [];
  int _monthSpent = 0;
  List<GoalStatus> _goals = [];
  int _monthIncome = 0;
  int _monthExpense = 0;
  List<Bill> _upcomingBills = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = AppDatabase.instance;
    final settings = AppSettings.instance;
    final now = DateTime.now();
    final spentByDay = await db.bazarSpentByDay(now);
    final days = bazarBudgetDays(
      dailyAllocationPoisha: settings.bazarDailyPoisha,
      spentByDay: spentByDay,
      today: now,
    );
    final goals = await loadGoalStatuses();
    final txs = await db.allTx();
    var income = 0;
    var expense = 0;
    for (final tx in txs) {
      if (tx.date == null ||
          tx.date!.year != now.year ||
          tx.date!.month != now.month) {
        continue;
      }
      if (tx.type == TxType.income) income += tx.amountPoisha;
      if (tx.type == TxType.expense) expense += tx.amountPoisha;
    }
    final bills = await db.bills();
    if (mounted) {
      setState(() {
        _bazarDays = days;
        _monthSpent = spentByDay.values.fold(0, (s, v) => s + v);
        _goals = goals;
        _monthIncome = income;
        _monthExpense = expense;
        _upcomingBills = bills.where((b) => !b.paid).take(3).toList();
        _loading = false;
      });
    }
  }

  Future<void> _refresh() async {
    await _load();
    widget.onChanged?.call();
  }

  Future<void> _addBazarExpense() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const TxFormScreen(
            initialType: TxType.expense, initialCategory: 'বাজার'),
      ),
    );
    if (saved == true) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;
    final today = _bazarDays.isEmpty ? null : _bazarDays.last;
    final last7 = _bazarDays.length > 7
        ? _bazarDays.sublist(_bazarDays.length - 7)
        : _bazarDays;
    final totalDue = _goals.fold(0, (s, g) => s + g.dueToday);
    final totalTarget = _goals.fold(0, (s, g) => s + g.targetToday);

    return Scaffold(
      appBar: AppBar(
        title: Text('${AppConfig.appName} · ${AppConfig.tagline}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'সেটিংস',
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
              await _refresh();
            },
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: [
                  // বাজার বাজেট কার্ড
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('আজকের বাজার বাজেট',
                                  style:
                                      Theme.of(context).textTheme.titleMedium),
                              const Icon(Icons.shopping_basket,
                                  color: AppColors.accent),
                            ],
                          ),
                          if (today != null) ...[
                            Text(
                              today.remainingPoisha >= 0
                                  ? 'আজ আরও ${formatTaka(today.remainingPoisha)} খরচ করা যাবে'
                                  : 'আজ ${formatTaka(-today.remainingPoisha)} বেশি খরচ হয়েছে',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: today.remainingPoisha >= 0
                                    ? AppColors.income
                                    : AppColors.expense,
                              ),
                            ),
                            const SizedBox(height: 8),
                            progressBar(
                              today.budgetPoisha <= 0
                                  ? 1
                                  : today.spentPoisha / today.budgetPoisha,
                              color: today.remainingPoisha >= 0
                                  ? AppColors.income
                                  : AppColors.expense,
                            ),
                            const SizedBox(height: 8),
                            Text(
                                'আজকের বাজেট ${formatTaka(today.budgetPoisha)}'
                                ' (বরাদ্দ ${formatTaka(settings.bazarDailyPoisha)}'
                                '${today.budgetPoisha - settings.bazarDailyPoisha >= 0 ? ' + আগের বাকি ${formatTaka(today.budgetPoisha - settings.bazarDailyPoisha)}' : ' − আগের ঘাটতি ${formatTaka(settings.bazarDailyPoisha - today.budgetPoisha)}'})'
                                ' · আজ খরচ ${formatTaka(today.spentPoisha)}'),
                            Text(
                                'মাসে খরচ ${formatTaka(_monthSpent)} / ${formatTaka(settings.bazarMonthlyPoisha)}'
                                ' · মাসের বাকি ${formatTaka(settings.bazarMonthlyPoisha - _monthSpent)}'),
                          ],
                          const SizedBox(height: 8),
                          FilledButton.icon(
                            onPressed: _addBazarExpense,
                            icon: const Icon(Icons.add),
                            label: const Text('বাজার খরচ যোগ করুন'),
                          ),
                          ExpansionTile(
                            title: const Text('শেষ ৭ দিন'),
                            children: [
                              for (final d in last7.reversed)
                                ListTile(
                                  dense: true,
                                  title: Text(formatDateShort(d.date)),
                                  subtitle: Text(
                                      'বাজেট ${formatTaka(d.budgetPoisha)} · খরচ ${formatTaka(d.spentPoisha)}'),
                                  trailing: Text(
                                    formatTaka(d.remainingPoisha, sign: true),
                                    style: TextStyle(
                                      color: d.remainingPoisha >= 0
                                          ? AppColors.income
                                          : AppColors.expense,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // দৈনিক জমা কার্ড
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.savings,
                          color: AppColors.primaryLight),
                      title: const Text('দৈনিক জমা (ভাড়া/কিস্তি)'),
                      subtitle: Text(_goals.isEmpty
                          ? 'কোনো জমা খাত নেই — ট্যাপ করে যোগ করুন'
                          : 'আজকের লক্ষ্য ${formatTaka(totalTarget)} · বাকি ${formatTaka(totalDue)}'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) =>
                                  SavingsScreen(onChanged: _refresh)),
                        );
                        await _load();
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  // মাসের সারসংক্ষেপ
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('এই মাসের হিসাব',
                              style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              StatBox(
                                  label: 'আয়',
                                  poisha: _monthIncome,
                                  color: AppColors.income),
                              StatBox(
                                  label: 'ব্যয়',
                                  poisha: _monthExpense,
                                  color: AppColors.expense),
                              StatBox(
                                  label: 'নিট',
                                  poisha: _monthIncome - _monthExpense),
                            ],
                          ),
                          const Text(
                              'ট্রান্সফার ও ঋণ নিটে ধরা হয় না, তাই নিট আসল অবস্থা দেখায়।',
                              style: TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // বিল
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.notifications,
                          color: AppColors.warning),
                      title: const Text('বিল রিমাইন্ডার'),
                      subtitle: Text(_upcomingBills.isEmpty
                          ? 'আসন্ন বিল নেই — ট্যাপ করে যোগ করুন'
                          : _upcomingBills
                              .map((b) =>
                                  '${b.name} ${formatTaka(b.amountPoisha)} (${formatDateShort(b.dueDate)})')
                              .join(' · ')),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) =>
                                  BillsScreen(onChanged: _refresh)),
                        );
                        await _load();
                      },
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
