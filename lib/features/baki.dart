import 'package:flutter/material.dart';

import '../core/bangla.dart';
import '../core/theme.dart';
import '../data/database.dart';
import '../data/models.dart';
import 'widgets.dart';

/// বাকি ট্যাব: ব্যক্তি অনুযায়ী পাওনা-দেনা, আংশিক শোধ।
class BakiScreen extends StatefulWidget {
  const BakiScreen({super.key, this.onChanged});
  final VoidCallback? onChanged;

  @override
  State<BakiScreen> createState() => _BakiScreenState();
}

class _BakiScreenState extends State<BakiScreen> {
  List<Person> _persons = [];
  List<Baki> _baki = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = AppDatabase.instance;
    final persons = await db.persons();
    final baki = await db.bakiList();
    if (mounted) {
      setState(() {
        _persons = persons;
        _baki = baki;
        _loading = false;
      });
    }
  }

  int _netFor(int personId) {
    var net = 0;
    for (final b in _baki.where((b) => b.personId == personId)) {
      net += b.receivable ? b.remainingPoisha : -b.remainingPoisha;
    }
    return net;
  }

  Future<void> _addPerson() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('নতুন ব্যক্তি'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'নাম'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('যোগ করুন'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    await AppDatabase.instance.savePerson(
        Person(name: name, colorIndex: _persons.length % tagColors.length));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final totalReceivable = _baki
        .where((b) => b.receivable)
        .fold(0, (s, b) => s + b.remainingPoisha);
    final totalPayable = _baki
        .where((b) => !b.receivable)
        .fold(0, (s, b) => s + b.remainingPoisha);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              StatBox(
                  label: 'মোট পাব',
                  poisha: totalReceivable,
                  color: AppColors.income),
              StatBox(
                  label: 'মোট দেব',
                  poisha: totalPayable,
                  color: AppColors.expense),
              IconButton(
                icon: const Icon(Icons.person_add),
                tooltip: 'ব্যক্তি যোগ করুন',
                onPressed: _addPerson,
              ),
            ],
          ),
        ),
        Expanded(
          child: _persons.isEmpty
              ? const EmptyState(
                  icon: Icons.people,
                  message: 'কোনো ব্যক্তি নেই। ওপরের বোতামে ব্যক্তি যোগ করে বাকি লিখুন।')
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                  itemCount: _persons.length,
                  itemBuilder: (context, i) {
                    final person = _persons[i];
                    final net = _netFor(person.id!);
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor:
                              tagColor(person.colorIndex).withValues(alpha: 0.2),
                          child: Text(person.name.characters.first,
                              style: TextStyle(
                                  color: tagColor(person.colorIndex),
                                  fontWeight: FontWeight.bold)),
                        ),
                        title: Text(person.name),
                        subtitle: Text(net > 0
                            ? 'আমি পাব ${formatTaka(net)}'
                            : net < 0
                                ? 'আমি দেব ${formatTaka(-net)}'
                                : 'হিসাব সমান'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => PersonDetailScreen(
                                  person: person,
                                  onChanged: widget.onChanged),
                            ),
                          );
                          await _load();
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class PersonDetailScreen extends StatefulWidget {
  const PersonDetailScreen({super.key, required this.person, this.onChanged});
  final Person person;
  final VoidCallback? onChanged;

  @override
  State<PersonDetailScreen> createState() => _PersonDetailScreenState();
}

class _PersonDetailScreenState extends State<PersonDetailScreen> {
  List<Baki> _baki = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final baki =
        await AppDatabase.instance.bakiList(personId: widget.person.id);
    if (mounted) {
      setState(() {
        _baki = baki;
        _loading = false;
      });
    }
  }

  Future<void> _addBaki(bool receivable) async {
    final amountController = TextEditingController();
    final noteController = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(receivable ? 'বাকি দিলাম (পাব)' : 'বাকি নিলাম (দেব)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amountController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration:
                  const InputDecoration(labelText: 'টাকা', prefixText: '৳ '),
            ),
            TextField(
              controller: noteController,
              decoration: const InputDecoration(labelText: 'নোট (ঐচ্ছিক)'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('বাতিল')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('যোগ করুন')),
        ],
      ),
    );
    if (ok != true) return;
    final amount = parseTaka(amountController.text);
    if (amount == null || amount <= 0) {
      if (mounted) showSnack(context, 'সঠিক টাকার অঙ্ক দিন');
      return;
    }
    await AppDatabase.instance.addBaki(Baki(
      personId: widget.person.id!,
      receivable: receivable,
      amountPoisha: amount,
      date: DateTime.now(),
      note: noteController.text.trim(),
    ));
    await _load();
    widget.onChanged?.call();
  }

  Future<void> _pay(Baki baki) async {
    final controller =
        TextEditingController(text: '${baki.remainingPoisha / 100}');
    final amount = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(baki.receivable ? 'টাকা পেলাম' : 'টাকা দিলাম'),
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
            child: const Text('শোধ করুন'),
          ),
        ],
      ),
    );
    if (amount == null || amount <= 0) return;
    await AppDatabase.instance.addBakiPayment(BakiPayment(
      bakiId: baki.id!,
      amountPoisha: amount,
      date: DateTime.now(),
    ));
    await _load();
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final net = _baki.fold(
        0, (s, b) => s + (b.receivable ? b.remainingPoisha : -b.remainingPoisha));
    return Scaffold(
      appBar: AppBar(title: Text(widget.person.name)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      net > 0
                          ? 'আমি পাব ${formatTaka(net)}'
                          : net < 0
                              ? 'আমি দেব ${formatTaka(-net)}'
                              : 'হিসাব সমান',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _addBaki(true),
                        icon: const Icon(Icons.arrow_upward),
                        label: const Text('বাকি দিলাম'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _addBaki(false),
                        icon: const Icon(Icons.arrow_downward),
                        label: const Text('বাকি নিলাম'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_baki.isEmpty)
                  const EmptyState(
                      icon: Icons.receipt,
                      message: 'এই ব্যক্তির কোনো বাকি নেই।'),
                for (final b in _baki)
                  Card(
                    child: ListTile(
                      title: Text(
                          '${b.receivable ? 'পাব' : 'দেব'} ${formatTaka(b.remainingPoisha)}'
                          '${b.settled ? ' (শোধ হয়েছে)' : ''}'),
                      subtitle: Text(
                          'মোট ${formatTaka(b.amountPoisha)} · শোধ ${formatTaka(b.paidPoisha)}'
                          ' · ${formatDate(b.date)}'
                          '${b.note.isEmpty ? '' : ' · ${b.note}'}'),
                      trailing: b.settled
                          ? const Icon(Icons.check_circle,
                              color: AppColors.income)
                          : TextButton(
                              onPressed: () => _pay(b),
                              child: const Text('শোধ'),
                            ),
                      onLongPress: () async {
                        final ok = await confirmDialog(context, 'মুছবেন?',
                            'এই বাকি ও তার শোধের রেকর্ড মুছে যাবে।');
                        if (!ok) return;
                        await AppDatabase.instance.deleteBaki(b.id!);
                        await _load();
                        widget.onChanged?.call();
                      },
                    ),
                  ),
              ],
            ),
    );
  }
}
