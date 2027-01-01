import 'package:flutter/material.dart';

import '../core/bangla.dart';
import '../core/theme.dart';
import '../data/database.dart';
import '../data/models.dart';
import 'widgets.dart';

/// হিসাব ট্যাব: খোঁজা, ছাঁকনি, চলতি ব্যালেন্সসহ লেনদেন তালিকা।
class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key, this.onChanged});
  final VoidCallback? onChanged;

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  List<Tx> _all = [];
  bool _loading = true;
  String _query = '';
  TxType? _typeFilter;
  bool _newestFirst = true;
  int _showCount = 80;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final txs = await AppDatabase.instance.allTx();
    if (mounted) {
      setState(() {
        _all = txs;
        _loading = false;
      });
    }
  }

  List<Tx> get _filtered {
    var list = _all.where((tx) {
      if (_typeFilter != null && tx.type != _typeFilter) return false;
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return tx.title.toLowerCase().contains(q) ||
          tx.category.toLowerCase().contains(q) ||
          tx.note.toLowerCase().contains(q) ||
          '${tx.amountPoisha ~/ 100}'.contains(q);
    }).toList();
    list.sort((a, b) {
      final ad = a.date, bd = b.date;
      if (ad == null && bd == null) return (b.id ?? 0).compareTo(a.id ?? 0);
      if (ad == null) return 1;
      if (bd == null) return -1;
      return _newestFirst ? bd.compareTo(ad) : ad.compareTo(bd);
    });
    return list;
  }

  /// প্রতিটি এন্ট্রি পর্যন্ত চলতি ব্যালেন্স (নিটে ধরা ধরনগুলো)।
  Map<int, int> get _runningBalance {
    final chronological = [..._all]
      ..sort((a, b) {
        final ad = a.date, bd = b.date;
        if (ad == null && bd == null) return (a.id ?? 0).compareTo(b.id ?? 0);
        if (ad == null) return -1;
        if (bd == null) return 1;
        final c = ad.compareTo(bd);
        return c != 0 ? c : (a.id ?? 0).compareTo(b.id ?? 0);
      });
    var balance = 0;
    final map = <int, int>{};
    for (final tx in chronological) {
      if (tx.type.countsInNet) balance += tx.signedPoisha;
      if (tx.id != null) map[tx.id!] = balance;
    }
    return map;
  }

  Future<void> _openForm({Tx? tx, TxType? initialType, String? category}) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => TxFormScreen(
            tx: tx, initialType: initialType, initialCategory: category),
      ),
    );
    if (saved == true) {
      await _load();
      widget.onChanged?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final list = _filtered;
    final balances = _runningBalance;
    final income = list
        .where((t) => t.type == TxType.income)
        .fold(0, (s, t) => s + t.amountPoisha);
    final expense = list
        .where((t) => t.type == TxType.expense)
        .fold(0, (s, t) => s + t.amountPoisha);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'নাম, খাত বা টাকা দিয়ে খুঁজুন',
              prefixIcon: Icon(Icons.search),
              isDense: true,
            ),
            onChanged: (v) => setState(() {
              _query = v.trim();
              _showCount = 80;
            }),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('সব'),
                selected: _typeFilter == null,
                onSelected: (_) => setState(() => _typeFilter = null),
              ),
              for (final t in TxType.values) ...[
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(t.label),
                  selected: _typeFilter == t,
                  onSelected: (_) => setState(() => _typeFilter = t),
                ),
              ],
              const SizedBox(width: 8),
              ActionChip(
                avatar: Icon(
                    _newestFirst ? Icons.arrow_downward : Icons.arrow_upward,
                    size: 16),
                label: Text(_newestFirst ? 'নতুন আগে' : 'পুরোনো আগে'),
                onPressed: () => setState(() => _newestFirst = !_newestFirst),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              StatBox(label: 'আয়', poisha: income, color: AppColors.income),
              StatBox(label: 'ব্যয়', poisha: expense, color: AppColors.expense),
              StatBox(label: 'নিট', poisha: income - expense),
              Text('${toBanglaDigits('${list.length}')}টি'),
            ],
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? const EmptyState(
                  icon: Icons.receipt_long,
                  message: 'কোনো হিসাব নেই। নিচের + বোতামে প্রথম হিসাব যোগ করুন।')
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                  itemCount:
                      list.length > _showCount ? _showCount + 1 : list.length,
                  itemBuilder: (context, i) {
                    if (i >= _showCount) {
                      return TextButton(
                        onPressed: () => setState(() => _showCount += 80),
                        child: const Text('আরও দেখুন'),
                      );
                    }
                    final tx = list[i];
                    final isIncome = tx.type == TxType.income;
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: (isIncome
                                  ? AppColors.income
                                  : AppColors.expense)
                              .withValues(alpha: 0.15),
                          child: Icon(
                            isIncome ? Icons.arrow_downward : Icons.arrow_upward,
                            color:
                                isIncome ? AppColors.income : AppColors.expense,
                          ),
                        ),
                        title: Text(tx.title),
                        subtitle: Text(
                            '${tx.category} · ${formatDate(tx.date)}'
                            '${tx.excludeFromBazar ? ' · বাজেটে বাদ' : ''}'),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              formatTaka(
                                  isIncome ? tx.amountPoisha : -tx.amountPoisha),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: isIncome
                                    ? AppColors.income
                                    : AppColors.expense,
                              ),
                            ),
                            if (tx.id != null && balances[tx.id] != null)
                              Text('ব্যালেন্স ${formatTaka(balances[tx.id]!)}',
                                  style: Theme.of(context).textTheme.bodySmall),
                          ],
                        ),
                        onTap: () => _openForm(tx: tx),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

/// লেনদেন যোগ/সম্পাদনা ফর্ম: টাইটেল × খাত, অটো-সাজেশন।
class TxFormScreen extends StatefulWidget {
  const TxFormScreen({super.key, this.tx, this.initialType, this.initialCategory});
  final Tx? tx;
  final TxType? initialType;
  final String? initialCategory;

  @override
  State<TxFormScreen> createState() => _TxFormScreenState();
}

class _TxFormScreenState extends State<TxFormScreen> {
  late TxType _type;
  late final TextEditingController _title;
  late final TextEditingController _category;
  late final TextEditingController _amount;
  late final TextEditingController _note;
  DateTime? _date;
  bool _excludeBazar = false;
  List<String> _titles = [];
  List<String> _categories = [];

  static const _defaultCategories = [
    'বাজার', 'ভাড়া', 'বিল', 'যাতায়াত', 'খাবার', 'ওষুধ',
    'বেতন', 'ব্যবসা', 'দৈনিক জমা', 'অন্যান্য',
  ];

  @override
  void initState() {
    super.initState();
    final tx = widget.tx;
    _type = tx?.type ?? widget.initialType ?? TxType.expense;
    _title = TextEditingController(text: tx?.title ?? '');
    _category = TextEditingController(
        text: tx?.category ?? widget.initialCategory ?? '');
    _amount = TextEditingController(
        text: tx == null ? '' : '${tx.amountPoisha / 100}');
    _note = TextEditingController(text: tx?.note ?? '');
    _date = tx?.date ?? DateTime.now();
    _excludeBazar = tx?.excludeFromBazar ?? false;
    _loadSuggestions();
  }

  Future<void> _loadSuggestions() async {
    final db = AppDatabase.instance;
    final titles = await db.distinctTitles();
    final categories = await db.distinctCategories();
    if (mounted) {
      setState(() {
        _titles = titles;
        _categories = {...categories, ..._defaultCategories}.toList();
      });
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _category.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = parseTaka(_amount.text);
    if (_title.text.trim().isEmpty || _category.text.trim().isEmpty) {
      showSnack(context, 'টাইটেল ও খাত দুটোই দিন');
      return;
    }
    if (amount == null || amount <= 0) {
      showSnack(context, 'সঠিক টাকার অঙ্ক দিন');
      return;
    }
    await AppDatabase.instance.saveTx(Tx(
      id: widget.tx?.id,
      type: _type,
      title: _title.text.trim(),
      category: _category.text.trim(),
      amountPoisha: amount,
      date: _date,
      note: _note.text.trim(),
      excludeFromBazar: _category.text.trim() == 'বাজার' && _excludeBazar,
    ));
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _delete() async {
    if (widget.tx?.id == null) return;
    final ok = await confirmDialog(
        context, 'মুছে ফেলবেন?', 'এই হিসাবটি মুছে যাবে।');
    if (!ok) return;
    await AppDatabase.instance.deleteTx(widget.tx!.id!);
    if (mounted) Navigator.pop(context, true);
  }

  Widget _suggestionField(
    TextEditingController controller,
    String label,
    List<String> options,
  ) {
    return Autocomplete<String>(
      initialValue: TextEditingValue(text: controller.text),
      optionsBuilder: (value) => options.where(
          (o) => o.toLowerCase().contains(value.text.toLowerCase())),
      onSelected: (v) => controller.text = v,
      fieldViewBuilder: (context, textController, focusNode, onSubmit) {
        textController.text = controller.text;
        textController.selection =
            TextSelection.collapsed(offset: textController.text.length);
        return TextField(
          controller: textController,
          focusNode: focusNode,
          decoration: InputDecoration(labelText: label),
          onChanged: (v) => controller.text = v,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.tx == null ? 'হিসাব যোগ করুন' : 'হিসাব সম্পাদনা'),
        actions: [
          if (widget.tx != null)
            IconButton(icon: const Icon(Icons.delete), onPressed: _delete),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<TxType>(
            segments: [
              for (final t in TxType.values)
                ButtonSegment(value: t, label: Text(t.label)),
            ],
            selected: {_type},
            onSelectionChanged: (s) => setState(() => _type = s.first),
          ),
          const SizedBox(height: 16),
          _suggestionField(_title, 'টাইটেল (ব্যক্তি/হিসাবের নাম)', _titles),
          const SizedBox(height: 12),
          _suggestionField(_category, 'খাত', _categories),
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
              Expanded(child: Text('তারিখ: ${formatDate(_date)}')),
              TextButton(
                onPressed: () async {
                  final picked =
                      await pickDate(context, _date ?? DateTime.now());
                  if (picked != null) setState(() => _date = picked);
                },
                child: const Text('তারিখ বাছুন'),
              ),
              TextButton(
                onPressed: () => setState(() => _date = null),
                child: const Text('তারিখ নেই'),
              ),
            ],
          ),
          if (_category.text.trim() == 'বাজার')
            CheckboxListTile(
              title: const Text('বাজার বাজেটে ধরো না'),
              value: _excludeBazar,
              onChanged: (v) => setState(() => _excludeBazar = v ?? false),
            ),
          TextField(
            controller: _note,
            decoration: const InputDecoration(labelText: 'নোট (ঐচ্ছিক)'),
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _save, child: const Text('সেভ করুন')),
        ],
      ),
    );
  }
}
