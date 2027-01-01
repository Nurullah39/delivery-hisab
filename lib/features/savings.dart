import 'package:flutter/material.dart';

import '../core/bangla.dart';
import '../core/theme.dart';
import '../data/database.dart';
import '../data/logic.dart';
import '../data/models.dart';
import 'widgets.dart';

class GoalStatus {
  const GoalStatus({
    required this.goal,
    required this.cycle,
    required this.savedBeforeToday,
    required this.savedToday,
  });
  final SavingsGoal goal;
  final CycleInfo cycle;
  final int savedBeforeToday;
  final int savedToday;

  int get targetToday => dailySavingsTarget(
        totalPoisha: goal.totalPoisha,
        savedBeforeTodayPoisha: savedBeforeToday,
        daysLeftIncludingToday: cycle.daysLeftIncludingToday,
      );
  int get dueToday {
    final due = targetToday - savedToday;
    return due < 0 ? 0 : due;
  }

  int get savedTotal => savedBeforeToday + savedToday;
}

Future<List<GoalStatus>> loadGoalStatuses() async {
  final db = AppDatabase.instance;
  final goals = await db.savingsGoals();
  final today = DateTime.now();
  final result = <GoalStatus>[];
  for (final goal in goals) {
    final cycle = currentCycle(goal, today);
    final deposits = await db.depositsInCycle(
        goal.id!, cycle.start, cycle.endExclusive, today);
    result.add(GoalStatus(
      goal: goal,
      cycle: cycle,
      savedBeforeToday: deposits.beforeToday,
      savedToday: deposits.today,
    ));
  }
  return result;
}

/// জমা খাত স্ক্রিন: ভাড়া/কিস্তি/বিলের দৈনিক জমা লক্ষ্য।
class SavingsScreen extends StatefulWidget {
  const SavingsScreen({super.key, this.onChanged});
  final VoidCallback? onChanged;

  @override
  State<SavingsScreen> createState() => _SavingsScreenState();
}

class _SavingsScreenState extends State<SavingsScreen> {
  List<GoalStatus> _statuses = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final statuses = await loadGoalStatuses();
    if (mounted) {
      setState(() {
        _statuses = statuses;
        _loading = false;
      });
    }
  }

  Future<void> _deposit(GoalStatus status, {int? preset}) async {
    final controller = TextEditingController(
        text: '${(preset ?? status.dueToday) / 100}');
    final amount = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${status.goal.name} — আজকের জমা'),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'টাকা', prefixText: '৳ '),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, parseTaka(controller.text)),
            child: const Text('জমা দিন'),
          ),
        ],
      ),
    );
    if (amount == null || amount <= 0) return;
    await AppDatabase.instance
        .addDeposit(status.goal, amount, DateTime.now());
    await _load();
    widget.onChanged?.call();
    if (mounted) showSnack(context, 'জমা যোগ হয়েছে');
  }

  Future<void> _depositAll() async {
    final due = _statuses.where((s) => s.dueToday > 0).toList();
    if (due.isEmpty) {
      showSnack(context, 'আজ আর কোনো জমা বাকি নেই');
      return;
    }
    final total = due.fold(0, (s, e) => s + e.dueToday);
    final ok = await confirmDialog(context, 'সব জমা একসাথে?',
        '${toBanglaDigits('${due.length}')}টি খাতে মোট ${formatTaka(total)} জমা হবে।');
    if (!ok) return;
    for (final status in due) {
      await AppDatabase.instance
          .addDeposit(status.goal, status.dueToday, DateTime.now());
    }
    await _load();
    widget.onChanged?.call();
    if (mounted) showSnack(context, 'সব জমা যোগ হয়েছে');
  }

  Future<void> _openGoalForm({SavingsGoal? goal}) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => GoalFormScreen(goal: goal)),
    );
    if (saved == true) {
      await _load();
      widget.onChanged?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalTarget =
        _statuses.fold(0, (s, e) => s + e.targetToday);
    final totalDue = _statuses.fold(0, (s, e) => s + e.dueToday);
    return Scaffold(
      appBar: AppBar(title: const Text('দৈনিক জমা')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openGoalForm(),
        tooltip: 'জমা খাত যোগ করুন',
        child: const Icon(Icons.add),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _statuses.isEmpty
              ? const EmptyState(
                  icon: Icons.savings,
                  message:
                      'কোনো জমা খাত নেই। বাড়ি ভাড়া, কিস্তি বা বিলের খাত যোগ করুন, প্রতিদিন কত জমাতে হবে অ্যাপ হিসাব করে দেবে।')
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  children: [
                    Card(
                      color: AppColors.primary.withValues(alpha: 0.08),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('আজকের মোট জমা লক্ষ্য ${formatTaka(totalTarget)}',
                                style: Theme.of(context).textTheme.titleMedium),
                            Text('আজ বাকি ${formatTaka(totalDue)}'),
                            const SizedBox(height: 8),
                            FilledButton.icon(
                              onPressed: _depositAll,
                              icon: const Icon(Icons.done_all),
                              label: const Text('বাকি সব একসাথে জমা দিন'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final s in _statuses)
                      Card(
                        child: ListTile(
                          title: Text(s.goal.name),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                  'জমা ${formatTaka(s.savedTotal)} / ${formatTaka(s.goal.totalPoisha)}'
                                  ' · চক্রের ${toBanglaDigits('${s.cycle.dayIndex}')}/${toBanglaDigits('${s.cycle.totalDays}')} দিন'
                                  ' · দেওয়ার তারিখ ${formatDateShort(s.cycle.dueDate)}'),
                              const SizedBox(height: 6),
                              progressBar(s.goal.totalPoisha == 0
                                  ? 0
                                  : s.savedTotal / s.goal.totalPoisha),
                              const SizedBox(height: 6),
                              Text(
                                  'আজকের লক্ষ্য ${formatTaka(s.targetToday)} · আজ জমা ${formatTaka(s.savedToday)} · বাকি ${formatTaka(s.dueToday)}'),
                            ],
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.edit),
                            onPressed: () => _openGoalForm(goal: s.goal),
                          ),
                          onTap: () => _deposit(s),
                        ),
                      ),
                  ],
                ),
    );
  }
}

class GoalFormScreen extends StatefulWidget {
  const GoalFormScreen({super.key, this.goal});
  final SavingsGoal? goal;

  @override
  State<GoalFormScreen> createState() => _GoalFormScreenState();
}

class _GoalFormScreenState extends State<GoalFormScreen> {
  late final TextEditingController _name;
  late final TextEditingController _total;
  late CycleType _cycle;
  late int _startValue;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.goal?.name ?? '');
    _total = TextEditingController(
        text: widget.goal == null ? '' : '${widget.goal!.totalPoisha / 100}');
    _cycle = widget.goal?.cycle ?? CycleType.monthly;
    _startValue = widget.goal?.startValue ?? 1;
  }

  @override
  void dispose() {
    _name.dispose();
    _total.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final total = parseTaka(_total.text);
    if (_name.text.trim().isEmpty || total == null || total <= 0) {
      showSnack(context, 'নাম ও মোট টাকা ঠিকমতো দিন');
      return;
    }
    await AppDatabase.instance.saveGoal(SavingsGoal(
      id: widget.goal?.id,
      name: _name.text.trim(),
      totalPoisha: total,
      cycle: _cycle,
      startValue: _startValue,
    ));
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _delete() async {
    if (widget.goal?.id == null) return;
    final ok = await confirmDialog(
        context, 'খাত মুছবেন?', 'খাত ও তার জমার রেকর্ড মুছে যাবে।');
    if (!ok) return;
    await AppDatabase.instance.deleteGoal(widget.goal!.id!);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.goal == null ? 'জমা খাত যোগ করুন' : 'জমা খাত সম্পাদনা'),
        actions: [
          if (widget.goal != null)
            IconButton(icon: const Icon(Icons.delete), onPressed: _delete),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _name,
            decoration: const InputDecoration(
                labelText: 'খাতের নাম (যেমন: বাড়ি ভাড়া, কিস্তি ১)'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _total,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
                labelText: 'চক্রে মোট দেয় টাকা', prefixText: '৳ '),
          ),
          const SizedBox(height: 16),
          SegmentedButton<CycleType>(
            segments: const [
              ButtonSegment(value: CycleType.weekly, label: Text('সাপ্তাহিক')),
              ButtonSegment(value: CycleType.monthly, label: Text('মাসিক')),
            ],
            selected: {_cycle},
            onSelectionChanged: (s) => setState(() {
              _cycle = s.first;
              _startValue = 1;
            }),
          ),
          const SizedBox(height: 16),
          if (_cycle == CycleType.weekly)
            DropdownButtonFormField<int>(
              initialValue: _startValue.clamp(1, 7),
              decoration: const InputDecoration(labelText: 'চক্র শুরুর বার'),
              items: [
                for (var i = 1; i <= 7; i++)
                  DropdownMenuItem(
                      value: i, child: Text(banglaWeekdays[i - 1])),
              ],
              onChanged: (v) => setState(() => _startValue = v ?? 1),
            )
          else
            DropdownButtonFormField<int>(
              initialValue: _startValue.clamp(1, 28),
              decoration: const InputDecoration(labelText: 'চক্র শুরুর তারিখ'),
              items: [
                for (var i = 1; i <= 28; i++)
                  DropdownMenuItem(
                      value: i, child: Text(toBanglaDigits('$i তারিখ'))),
              ],
              onChanged: (v) => setState(() => _startValue = v ?? 1),
            ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _save, child: const Text('সেভ করুন')),
        ],
      ),
    );
  }
}
