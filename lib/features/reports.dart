import 'package:flutter/material.dart';

import '../core/bangla.dart';
import '../core/theme.dart';
import '../data/backup.dart';
import '../data/database.dart';
import '../data/models.dart';
import 'widgets.dart';

/// রিপোর্ট ট্যাব: মাসিক টেবিল ও ক্রমযোজিত ব্যালেন্স, টাইটেল/খাত অনুযায়ী,
/// মাসিক বার চার্ট, CSV রপ্তানি।
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  List<Tx> _txs = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final txs = await AppDatabase.instance.allTx();
    if (mounted) {
      setState(() {
        _txs = txs;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_txs.isEmpty) {
      return const EmptyState(
          icon: Icons.bar_chart,
          message: 'রিপোর্টের জন্য আগে কিছু হিসাব যোগ করুন।');
    }

    // মাস অনুযায়ী
    final months = <(int, int), ({int income, int expense, int count})>{};
    var undatedIncome = 0;
    var undatedExpense = 0;
    for (final tx in _txs) {
      if (!tx.type.countsInNet) continue;
      if (tx.date == null) {
        if (tx.type == TxType.income) {
          undatedIncome += tx.amountPoisha;
        } else {
          undatedExpense += tx.amountPoisha;
        }
        continue;
      }
      final key = (tx.date!.year, tx.date!.month);
      final cur = months[key] ?? (income: 0, expense: 0, count: 0);
      months[key] = (
        income: cur.income + (tx.type == TxType.income ? tx.amountPoisha : 0),
        expense:
            cur.expense + (tx.type == TxType.expense ? tx.amountPoisha : 0),
        count: cur.count + 1,
      );
    }
    final monthKeys = months.keys.toList()
      ..sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
    var cumulative = 0;
    final cumulativeByMonth = <(int, int), int>{};
    for (final key in monthKeys) {
      cumulative += months[key]!.income - months[key]!.expense;
      cumulativeByMonth[key] = cumulative;
    }
    final maxAmount = months.values.fold(
        1, (m, v) => v.income > m ? v.income : (v.expense > m ? v.expense : m));

    Map<String, ({int income, int expense, int count})> groupBy(
        String Function(Tx) keyOf) {
      final map = <String, ({int income, int expense, int count})>{};
      for (final tx in _txs) {
        if (!tx.type.countsInNet) continue;
        final key = keyOf(tx);
        final cur = map[key] ?? (income: 0, expense: 0, count: 0);
        map[key] = (
          income: cur.income + (tx.type == TxType.income ? tx.amountPoisha : 0),
          expense:
              cur.expense + (tx.type == TxType.expense ? tx.amountPoisha : 0),
          count: cur.count + 1,
        );
      }
      return map;
    }

    final byTitle = groupBy((t) => t.title);
    final byCategory = groupBy((t) => t.category);

    Widget groupSection(
        String title, Map<String, ({int income, int expense, int count})> map) {
      final entries = map.entries.toList()
        ..sort((a, b) => b.value.count.compareTo(a.value.count));
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              for (final e in entries)
                ListTile(
                  dense: true,
                  title: Text(e.key),
                  subtitle: Text(
                      'আয় ${formatTaka(e.value.income)} · ব্যয় ${formatTaka(e.value.expense)} · ${toBanglaDigits('${e.value.count}')}টি'),
                  trailing: Text(
                    formatTaka(e.value.income - e.value.expense, sign: true),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('মাসিক আয় বনাম ব্যয়',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                for (final key in monthKeys.reversed.take(6)) ...[
                  Text(monthLabel(key.$1, key.$2)),
                  Row(children: [
                    const SizedBox(width: 36, child: Text('আয়')),
                    Expanded(
                        child: progressBar(months[key]!.income / maxAmount,
                            color: AppColors.income)),
                    const SizedBox(width: 8),
                    Text(formatTaka(months[key]!.income)),
                  ]),
                  Row(children: [
                    const SizedBox(width: 36, child: Text('ব্যয়')),
                    Expanded(
                        child: progressBar(months[key]!.expense / maxAmount,
                            color: AppColors.expense)),
                    const SizedBox(width: 8),
                    Text(formatTaka(months[key]!.expense)),
                  ]),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('মাস অনুযায়ী ও ক্রমযোজিত ব্যালেন্স',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                for (final key in monthKeys.reversed)
                  ListTile(
                    dense: true,
                    title: Text(monthLabel(key.$1, key.$2)),
                    subtitle: Text(
                        'আয় ${formatTaka(months[key]!.income)} · ব্যয় ${formatTaka(months[key]!.expense)} · নিট ${formatTaka(months[key]!.income - months[key]!.expense, sign: true)}'),
                    trailing: Text(formatTaka(cumulativeByMonth[key]!),
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                if (undatedIncome > 0 || undatedExpense > 0)
                  ListTile(
                    dense: true,
                    title: const Text('তারিখ নেই'),
                    subtitle: Text(
                        'আয় ${formatTaka(undatedIncome)} · ব্যয় ${formatTaka(undatedExpense)}'),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        groupSection('টাইটেল অনুযায়ী', byTitle),
        const SizedBox(height: 12),
        groupSection('খাত অনুযায়ী', byCategory),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => BackupService.shareTxCsv(),
          icon: const Icon(Icons.table_chart),
          label: const Text('হিসাবের CSV রপ্তানি'),
        ),
      ],
    );
  }
}
