import 'package:flutter/material.dart';

import '../core/bangla.dart';
import '../core/notifications.dart';
import '../core/theme.dart';
import '../data/database.dart';
import '../data/models.dart';
import 'widgets.dart';

/// বিল রিমাইন্ডার স্ক্রিন।
class BillsScreen extends StatefulWidget {
  const BillsScreen({super.key, this.onChanged});
  final VoidCallback? onChanged;

  @override
  State<BillsScreen> createState() => _BillsScreenState();
}

class _BillsScreenState extends State<BillsScreen> {
  List<Bill> _bills = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final bills = await AppDatabase.instance.bills();
    if (mounted) {
      setState(() {
        _bills = bills;
        _loading = false;
      });
    }
  }

  DateTime _nextDue(Bill bill) {
    var due = bill.dueDate;
    final now = DateTime.now();
    while (bill.repeatsMonthly &&
        DateTime(due.year, due.month, due.day)
            .isBefore(DateTime(now.year, now.month, now.day))) {
      due = DateTime(due.year, due.month + 1, due.day);
    }
    return due;
  }

  Future<void> _togglePaid(Bill bill) async {
    final db = AppDatabase.instance;
    if (!bill.paid) {
      // পরিশোধ হলে ব্যয় হিসেবে যোগ হয়।
      await db.saveTx(Tx(
        type: TxType.expense,
        title: bill.name,
        category: 'বিল',
        amountPoisha: bill.amountPoisha,
        date: DateTime.now(),
      ));
    }
    final updated = Bill(
      id: bill.id,
      name: bill.name,
      amountPoisha: bill.amountPoisha,
      dueDate: bill.repeatsMonthly && !bill.paid
          ? DateTime(bill.dueDate.year, bill.dueDate.month + 1, bill.dueDate.day)
          : bill.dueDate,
      repeatsMonthly: bill.repeatsMonthly,
      paid: bill.repeatsMonthly ? false : !bill.paid,
    );
    await db.saveBill(updated);
    await BillNotifications.scheduleFor(updated);
    await _load();
    widget.onChanged?.call();
  }

  Future<void> _openForm({Bill? bill}) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => BillFormScreen(bill: bill)),
    );
    if (saved == true) {
      await _load();
      widget.onChanged?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('বিল রিমাইন্ডার')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openForm(),
        tooltip: 'বিল যোগ করুন',
        child: const Icon(Icons.add),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _bills.isEmpty
              ? const EmptyState(
                  icon: Icons.notifications,
                  message: 'কোনো বিল নেই। বিদ্যুৎ, গ্যাস, ইন্টারনেটের বিল যোগ করুন, তারিখের আগে মনে করিয়ে দেব।')
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  itemCount: _bills.length,
                  itemBuilder: (context, i) {
                    final bill = _bills[i];
                    final due = _nextDue(bill);
                    final overdue = !bill.paid &&
                        DateTime(due.year, due.month, due.day)
                            .isBefore(DateTime.now());
                    return Card(
                      child: ListTile(
                        leading: Icon(
                          bill.paid ? Icons.check_circle : Icons.schedule,
                          color: bill.paid
                              ? AppColors.income
                              : overdue
                                  ? AppColors.expense
                                  : AppColors.warning,
                        ),
                        title: Text(bill.name),
                        subtitle: Text(
                            '${formatTaka(bill.amountPoisha)} · শেষ তারিখ ${formatDate(due)}'
                            '${bill.repeatsMonthly ? ' · প্রতি মাসে' : ''}'
                            '${overdue ? ' · তারিখ পেরিয়ে গেছে' : ''}'),
                        trailing: TextButton(
                          onPressed: () => _togglePaid(bill),
                          child: Text(bill.paid ? 'বাকি করুন' : 'পরিশোধ'),
                        ),
                        onTap: () => _openForm(bill: bill),
                      ),
                    );
                  },
                ),
    );
  }
}

class BillFormScreen extends StatefulWidget {
  const BillFormScreen({super.key, this.bill});
  final Bill? bill;

  @override
  State<BillFormScreen> createState() => _BillFormScreenState();
}

class _BillFormScreenState extends State<BillFormScreen> {
  late final TextEditingController _name;
  late final TextEditingController _amount;
  late DateTime _due;
  late bool _monthly;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.bill?.name ?? '');
    _amount = TextEditingController(
        text: widget.bill == null ? '' : '${widget.bill!.amountPoisha / 100}');
    _due = widget.bill?.dueDate ?? DateTime.now();
    _monthly = widget.bill?.repeatsMonthly ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = parseTaka(_amount.text);
    if (_name.text.trim().isEmpty || amount == null || amount <= 0) {
      showSnack(context, 'নাম ও টাকা ঠিকমতো দিন');
      return;
    }
    final id = await AppDatabase.instance.saveBill(Bill(
      id: widget.bill?.id,
      name: _name.text.trim(),
      amountPoisha: amount,
      dueDate: _due,
      repeatsMonthly: _monthly,
      paid: widget.bill?.paid ?? false,
    ));
    await BillNotifications.requestPermission();
    await BillNotifications.scheduleFor(Bill(
      id: id,
      name: _name.text.trim(),
      amountPoisha: amount,
      dueDate: _due,
      repeatsMonthly: _monthly,
    ));
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _delete() async {
    if (widget.bill?.id == null) return;
    final ok = await confirmDialog(context, 'বিল মুছবেন?', 'বিলটি মুছে যাবে।');
    if (!ok) return;
    await BillNotifications.cancelFor(widget.bill!.id!);
    await AppDatabase.instance.deleteBill(widget.bill!.id!);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.bill == null ? 'বিল যোগ করুন' : 'বিল সম্পাদনা'),
        actions: [
          if (widget.bill != null)
            IconButton(icon: const Icon(Icons.delete), onPressed: _delete),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'বিলের নাম'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
                labelText: 'টাকা', prefixText: '৳ '),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: Text('শেষ তারিখ: ${formatDate(_due)}')),
              TextButton(
                onPressed: () async {
                  final picked = await pickDate(context, _due);
                  if (picked != null) setState(() => _due = picked);
                },
                child: const Text('তারিখ বাছুন'),
              ),
            ],
          ),
          SwitchListTile(
            title: const Text('প্রতি মাসে একই তারিখে'),
            value: _monthly,
            onChanged: (v) => setState(() => _monthly = v),
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _save, child: const Text('সেভ করুন')),
        ],
      ),
    );
  }
}
